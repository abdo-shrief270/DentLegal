"""docgen OCR rules and image handling without Tesseract (DENTAL_CONSENT_PLAN.md §7)."""

from __future__ import annotations

import io
import math
import struct
import zlib

import pytest
from PIL import Image

from app.docgen import ocr_rules as R
from app.docgen.image import ImageRejected, Prepared, decode, estimate_skew, prepare
from app.docgen.ocr import EMPTY, Line, Word, extract_fields, find_anchors

PLAIN = Prepared(oriented_size=(1000, 1000), working_size=(1000, 1000), angle=0.0, binary=Image.new("L", (1000, 1000), 255))


def word(text: str, left: int, top: int = 100, width: int | None = None, conf: float = 95, height: int = 30) -> Word:
    return Word(text, conf, left, top, width if width is not None else 14 * max(len(text), 2), height, 0, R.normalise_token(text))


def lines_of(*rows: list[Word]) -> list[Line]:
    out = []
    for i, row in enumerate(rows):
        out.append(
            Line(words=sorted((Word(w.text, w.conf, w.left, w.top, w.width, w.height, i, w.norm) for w in row), key=lambda w: w.left))
        )
    return out


def fields(*rows: list[Word]) -> dict[str, dict[str, object]]:
    return {k: v.as_dict() for k, v in extract_fields(lines_of(*rows), PLAIN, 0.80).items()}


# --- national ID -----------------------------------------------------------------------------------------------


@pytest.mark.parametrize(
    ("value", "ok"), [("1000000008", True), ("2000000006", True), ("1098765439", True), ("1098765431", False), ("123", False)]
)
def test_saudi_id_checksum(value: str, ok: bool) -> None:
    assert R.saudi_id_checksum_ok(value) is ok


def test_valid_id_is_certain_and_a_bad_check_digit_is_flagged_but_never_corrected() -> None:
    good = fields([word("National", 50), word("ID:", 180), word("1098765439", 260, conf=96)])["national_id"]
    assert good["value"] == "1098765439" and good["uncertain"] is False and good["confidence"] == 0.96
    bad = fields([word("National", 50), word("ID:", 180), word("1098765431", 260, conf=96)])["national_id"]
    assert bad["value"] == "1098765431" and bad["uncertain"] is True


def test_arabic_indic_digits_are_converted_and_grouped_digits_joined() -> None:
    row = [word("١٠٩٨٧٦٥٤٣٩", 500), word("الهوية:", 720, width=90), word("رقم", 820, width=50)]
    assert fields(row)["national_id"]["value"] == "1098765439"
    grouped = fields([word("ID", 40), word("No:", 80), word("1098", 160, width=60), word("765", 230, width=45), word("439", 285, width=45)])
    assert grouped["national_id"]["value"] == "1098765439"


def test_wrong_length_or_prefix_is_returned_as_read_and_uncertain() -> None:
    for value in ("109876543", "3098765439", "1O98765439"):
        got = fields([word("ID", 40), word("No:", 80), word(value, 160)])["national_id"]
        assert got["value"] == value and got["uncertain"] is True


# --- labels and positions ----------------------------------------------------------------------------------------


def test_arabic_label_value_is_to_its_left_in_reading_order() -> None:
    row = [
        word("العتيبي", 400, width=110),
        word("فهد", 520, width=50),
        word("سلمى", 585, width=70),
        word("المريض:", 700, width=110),
        word("اسم", 820, width=50),
    ]
    got = fields(row)["full_name"]
    assert got["value"] == "سلمى فهد العتيبي" and got["uncertain"] is False
    assert got["box"] == {"x": 0.4, "y": 0.1, "w": 0.255, "h": 0.03}


def test_english_label_value_is_to_its_right_and_stops_at_the_next_label() -> None:
    row = [
        word("Patient", 40),
        word("name:", 150),
        word("Reem", 240),
        word("Saad", 310),
        word("Alharbi", 380),
        word("Age:", 520),
        word("34", 580),
    ]
    assert fields(row)["full_name"]["value"] == "Reem Saad Alharbi"


def test_value_on_the_line_below_the_label() -> None:
    label = [word("File", 40), word("number", 110)]
    below = [word("MRN-20431", 45, top=150, width=140)]
    got = fields(label, below)["medical_file_no"]
    assert got["value"] == "MRN-20431" and got["box"] is not None


def test_a_row_of_labels_below_is_not_a_value() -> None:
    label = [word("File", 40), word("No:", 110)]
    below = [word("Doctor", 45, top=150), word("name:", 140, top=150), word("Dr", 230, top=150), word("Sami", 280, top=150)]
    assert fields(label, below)["medical_file_no"] == EMPTY.as_dict()


def test_label_read_as_one_word_and_common_misreads_still_match() -> None:
    assert fields([word("FileNo:", 40, width=100), word("DC-13307", 170, width=120)])["medical_file_no"]["value"] == "DC-13307"
    assert fields([word("IO", 40), word("No:", 80), word("1098765439", 160)])["national_id"]["value"] == "1098765439"


def test_someone_elses_name_is_not_the_patients() -> None:
    doctor = [word("Doctor", 40), word("name:", 140), word("Sami", 230), word("Alomari", 300)]
    assert fields(doctor)["full_name"] == EMPTY.as_dict()
    arabic = [word("الشمري", 400, width=90), word("خالد", 500, width=60), word("الطبيب:", 700, width=100), word("اسم", 810, width=50)]
    assert fields(arabic)["full_name"] == EMPTY.as_dict()


def test_nothing_is_guessed() -> None:
    # A label with nothing beside or below it, specks Tesseract barely believes in, and no label at all.
    assert fields([word("Patient", 40), word("name:", 150), word("Age:", 700), word("34", 760)])["full_name"] == EMPTY.as_dict()
    assert fields([word("Patient", 40), word("name:", 150), word("i", 240, conf=12)])["full_name"] == EMPTY.as_dict()
    assert fields([word("Reem", 240), word("Alharbi", 320), word("1098765439", 500)]) == {f: EMPTY.as_dict() for f in R.FIELDS}


def test_name_with_noise_or_a_weak_word_is_uncertain() -> None:
    noisy = fields([word("Patient", 40), word("name:", 150), word("Reem", 240), word("Al#arbi", 310)])["full_name"]
    assert noisy["value"] == "Reem Al#arbi" and noisy["uncertain"] is True
    weak = fields(
        [word("Patient", 40), word("name:", 150), word("Reem", 240, conf=99), word("Saad", 310, conf=99), word("Alharbi", 380, conf=50)]
    )["full_name"]
    assert weak["confidence"] > 0.80 and weak["uncertain"] is True


def test_longest_anchor_wins() -> None:
    anchors = find_anchors(lines_of([word("National", 40), word("ID", 160), word("No:", 200), word("1098765439", 260)]))
    assert [(a.field, a.start, a.end) for a in anchors] == [("national_id", 0, 2)]


# --- images ------------------------------------------------------------------------------------------------------


def encode(img: Image.Image, fmt: str, **kwargs: object) -> bytes:
    buf = io.BytesIO()
    img.save(buf, fmt, **kwargs)
    return buf.getvalue()


def test_decode_accepts_jpeg_png_webp_and_refuses_the_rest() -> None:
    img = Image.new("RGB", (40, 30), "white")
    for fmt in ("JPEG", "PNG", "WEBP"):
        assert decode(encode(img, fmt), 10_000).size == (40, 30)
    for data, reason in (
        (encode(img, "GIF"), "unsupported_type"),
        (encode(img, "BMP"), "unsupported_type"),
        (b"%PDF-1.7 x", "unsupported_type"),
        (encode(img, "PNG")[:60], "unreadable"),
    ):
        with pytest.raises(ImageRejected) as exc:
            decode(data, 10_000)
        assert exc.value.reason == reason


def test_decode_refuses_huge_images_before_decoding_them() -> None:
    # A PNG that claims 8,000 × 8,000 pixels (64 MP) but carries almost no pixel data.
    def chunk(kind: bytes, body: bytes) -> bytes:
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))

    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", 8000, 8000, 8, 0, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(b"\0" * 64))
    )
    png += chunk(b"IEND", b"")
    with pytest.raises(ImageRejected) as exc:
        decode(png, 40_000_000)
    assert exc.value.reason == "too_large"


def test_exif_orientation_is_applied() -> None:
    upright = Image.new("RGB", (300, 100), "white")
    stored = upright.rotate(90, expand=True)
    exif = Image.Exif()
    exif[0x0112] = 6
    assert decode(encode(stored, "JPEG", exif=exif.tobytes()), 10**6).size == (300, 100)


def test_deskew_finds_the_angle_and_boxes_map_back_to_the_oriented_image() -> None:
    page = Image.new("L", (1200, 900), 255)
    from PIL import ImageDraw

    draw = ImageDraw.Draw(page)
    for y in range(100, 800, 60):
        draw.rectangle([100, y, 1100, y + 18], fill=0)
    tilted = page.rotate(-6, expand=True, fillcolor=255)
    assert estimate_skew(tilted.resize((tilted.width // 2, tilted.height // 2))) == pytest.approx(6, abs=0.3)

    prepared = prepare(tilted.convert("RGB"))
    assert prepared.angle == pytest.approx(6, abs=0.3)
    # The centre of the binary image maps to the centre of the oriented image, whatever the rotation.
    bw, bh = prepared.binary.size
    x, y, w, h = prepared.to_oriented_box(bw / 2 - 10, bh / 2 - 10, bw / 2 + 10, bh / 2 + 10)
    assert x + w / 2 == pytest.approx(0.5, abs=0.01) and y + h / 2 == pytest.approx(0.5, abs=0.01)
    # A point rotated forward by the same angle lands back where it started.
    rad = math.radians(prepared.angle)
    ww, wh = prepared.working_size
    px, py = 300.0, 200.0
    dx, dy = px - ww / 2, py - wh / 2
    fx, fy = math.cos(rad) * dx + math.sin(rad) * dy + bw / 2, -math.sin(rad) * dx + math.cos(rad) * dy + bh / 2
    x, y, _, _ = prepared.to_oriented_box(fx, fy, fx, fy)
    assert (x * ww, y * wh) == (pytest.approx(px, abs=2), pytest.approx(py, abs=2))
