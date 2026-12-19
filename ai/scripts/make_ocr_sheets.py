"""Generate the synthetic examination-sheet test set for docgen OCR (DENTAL_CONSENT_PLAN.md §7, C2.5).

Six conditions × five sheets, drawn with Pillow (Raqm shaping) and the bundled Tajawal fonts:

- printed_ar, printed_en, mixed: clean printed sheets (Arabic, English, bilingual labels);
- rotated: printed sheets turned ±5–7°; one is stored on its side with an EXIF orientation tag;
- low_light: darkened, unevenly lit, noisy and slightly soft;
- handwritten: printed labels with the values written word by word, jittered in size, angle and baseline, in a
  blue "ink". **An approximation of handwriting**: no script-like font is available offline, so this tests
  irregular text, not real handwriting.

Five fields per sheet (docs/dental-consent-api.md §9.3): name, national ID, mobile, age and file number. Every name,
ID and number is synthetic; mobiles look like `0500000123`. IDs follow the Saudi format (10 digits, 1 or 2 first); some
carry a deliberately wrong check digit. Mobiles are written in every accepted form (`05…`, `+966 5…`, `00966…`,
`5…`, with spaces or dashes, Arabic-Indic digits), and some are malformed: docgen returns those as read, uncertain.
Per condition, sheet 2 leaves the age blank beside its label and sheet 3 has a date of birth and no age at all: docgen
must return no age for either (it never reads a birth date or works an age out). Some sheets leave other fields blank
on purpose; every sheet carries the doctor's name, and a clinic phone and an address in its footer, none of which
may come back.

    python scripts/make_ocr_sheets.py [--out tests/fixtures/ocr_sheets]
"""

from __future__ import annotations

import argparse
import io
import json
import math
import random
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

AI = Path(__file__).resolve().parents[1]
FONTS = AI / "fonts"
W, H = 1240, 1754  # A4 at 150 dpi
INK = 20

AR_FIRST = ["سلمى", "خالد", "نورة", "عبدالله", "ريم", "فيصل", "هند", "ماجد", "لمى", "تركي", "أمل", "سعود", "منيرة", "بدر", "دانة"]
AR_FATHER = ["فهد", "محمد", "سعد", "ناصر", "علي", "إبراهيم", "صالح", "عمر", "حمد", "يوسف"]
AR_FAMILY = ["العتيبي", "القحطاني", "الشهري", "الزهراني", "الغامدي", "الدوسري", "المطيري", "الحربي", "السبيعي", "العنزي"]
EN_FIRST = ["Salma", "Khalid", "Noura", "Abdullah", "Reem", "Faisal", "Hind", "Majed", "Lama", "Turki", "Amal", "Saud", "Badr", "Dana"]
EN_FATHER = ["Fahad", "Mohammed", "Saad", "Nasser", "Ali", "Ibrahim", "Saleh", "Omar", "Hamad", "Yousef"]
EN_FAMILY = ["Alotaibi", "Alqahtani", "Alshehri", "Alzahrani", "Alghamdi", "Aldosari", "Almutairi", "Alharbi", "Alsubaie", "Alanazi"]
AR_DOCTORS = ["د. خالد الشمري", "د. نوف الحربي", "د. سامي العمري"]
EN_DOCTORS = ["Dr. Sami Alomari", "Dr. Nouf Alharbi", "Dr. Khalid Alshammari"]
TO_ARABIC_INDIC = str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩")


def luhn_digit(first9: str) -> int:
    total = 0
    for i, ch in enumerate(first9):
        d = int(ch)
        if i % 2 == 0:
            d *= 2
            d = d - 9 if d > 9 else d
        total += d
    return (10 - total % 10) % 10


def make_id(rng: random.Random, valid: bool) -> str:
    first9 = rng.choice("12") + "".join(rng.choice("0123456789") for _ in range(8))
    check = luhn_digit(first9)
    return first9 + str(check if valid else (check + rng.randint(1, 9)) % 10)


def make_file_no(rng: random.Random) -> str:
    n = rng.randint(10000, 99999)
    return rng.choice([f"MRN-{n}", f"F-{n}", str(rng.randint(100000, 999999)), f"DC-{n}"])


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(
        str(FONTS / ("Tajawal-Bold.ttf" if bold else "Tajawal-Regular.ttf")), size, layout_engine=ImageFont.Layout.RAQM
    )


@dataclass
class Sheet:
    condition: str
    language: str  # ar | en | mixed
    values: dict[str, str | int | None]  # what docgen must return (None: nothing)
    written: dict[str, str | None]  # what is written on the sheet
    labels: dict[str, tuple[str, str]]  # field → (English label, Arabic label) as printed
    doctor: str
    date_of_birth: str | None  # printed in place of the age on DOB-only sheets
    id_valid: bool
    arabic_digits: bool = False
    value_below: bool = False
    handwritten: bool = False
    boxes: dict[str, list[float]] = field(default_factory=dict)  # pixel boxes on the unrotated canvas


class Painter:
    def __init__(self, sheet: Sheet, rng: random.Random) -> None:
        self.img = Image.new("L", (W, H), 255)
        self.draw = ImageDraw.Draw(self.img)
        self.sheet = sheet
        self.rng = rng

    def text(
        self, xy: tuple[float, float], s: str, size: int = 32, bold: bool = False, anchor: str = "la", rtl: bool | None = None
    ) -> tuple[float, ...]:
        f = font(size, bold)
        direction = "rtl" if (rtl if rtl is not None else any("\u0600" <= c <= "\u06ff" for c in s)) else "ltr"
        self.draw.text(xy, s, font=f, fill=INK, anchor=anchor, direction=direction)
        return tuple(self.draw.textbbox(xy, s, font=f, anchor=anchor, direction=direction))

    def value(self, key: str, xy: tuple[float, float], anchor: str) -> None:
        """A field value at `xy` (anchor 'ls' = starts there going right, 'rs' = ends there), recorded for the truth file."""
        s = self.sheet.written.get(key)
        if s is None:
            return
        digits = key in ("national_id", "mobile", "age") and self.sheet.arabic_digits
        shown = s.translate(TO_ARABIC_INDIC) if digits else s
        box = self.handwrite(xy, shown, anchor) if self.sheet.handwritten else self.text(xy, shown, 34, anchor=anchor)
        self.sheet.boxes[key] = [float(v) for v in box]

    def handwrite(self, xy: tuple[float, float], s: str, anchor: str) -> tuple[float, float, float, float]:
        rtl = any("\u0600" <= c <= "\u06ff" for c in s)
        words = s.split()
        x, base = xy
        boxes = []
        # Arabic and right-anchored values are written from the right edge leftwards, word by word.
        leftwards = anchor.startswith("r")
        # Arabic is written right to left, so its first word is the rightmost: placed first when going leftwards.
        order = words if rtl == leftwards else list(reversed(words))
        for word in order:
            size = self.rng.randint(32, 40)
            f = font(size)
            left_, t, r, b = f.getbbox(word, direction="rtl" if rtl else "ltr", anchor="ls")
            pad = 12
            tile = Image.new("L", (int(r - left_) + 2 * pad, int(b - t) + 2 * pad), 0)
            ImageDraw.Draw(tile).text((pad - left_, pad - t), word, font=f, fill=255, anchor="ls", direction="rtl" if rtl else "ltr")
            tile = tile.transform(
                tile.size, Image.Transform.AFFINE, (1, self.rng.uniform(-0.25, 0.1), 0, 0, 1, 0), Image.Resampling.BICUBIC
            )
            tile = tile.rotate(self.rng.uniform(-5, 5), resample=Image.Resampling.BICUBIC, expand=True)
            tw, th = tile.size
            dy = self.rng.randint(-6, 6)
            left = x - tw if leftwards else x
            top = base + t - pad + dy
            ink = Image.new("L", tile.size, 40)
            self.img.paste(ink, (int(left), int(top)), tile)
            boxes.append((left, top, left + tw, top + th))
            gap = self.rng.randint(10, 22)
            x = left - gap if leftwards else left + tw + gap
        return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))

    def rule(self, y: float, x0: float = 60, x1: float = W - 60, grey: int = 120, width: int = 2) -> None:
        self.draw.line([(x0, y), (x1, y)], fill=grey, width=width)

    def teeth_chart(self, top: float) -> None:
        cell = (W - 160) / 16
        for row, numbers in enumerate(
            (
                ["18", "17", "16", "15", "14", "13", "12", "11", "21", "22", "23", "24", "25", "26", "27", "28"],
                ["48", "47", "46", "45", "44", "43", "42", "41", "31", "32", "33", "34", "35", "36", "37", "38"],
            )
        ):
            y = top + row * 110
            for i, n in enumerate(numbers):
                x = 80 + i * cell
                self.draw.rectangle([x, y, x + cell - 6, y + 70], outline=110, width=2)
                self.text((x + cell / 2 - 3, y + 92), n, 22, anchor="ms", rtl=False)


def paint(sheet: Sheet, rng: random.Random) -> Image.Image:
    p = Painter(sheet, rng)
    lang = sheet.language
    if lang == "ar":
        p.text((W / 2, 110), "عيادة النخبة لطب الأسنان (نموذج تجريبي)", 44, True, anchor="ms")
        p.text((W / 2, 175), "نموذج الفحص السريري", 34, anchor="ms")
        p.rule(215)
        right = W - 80
        second: tuple[str, str | None, str | None] = (
            (sheet.labels["age"][1], "age", None) if sheet.date_of_birth is None else ("تاريخ الميلاد:", None, sheet.date_of_birth)
        )
        rows: list[tuple[str, str | None, tuple[str, str | None, str | None] | None]] = [
            ("اسم المريض:", "full_name", None),
            ("رقم الهوية:", "national_id", second),
            ("رقم الملف:", "medical_file_no", (sheet.labels["mobile"][1], "mobile", None)),
            ("اسم الطبيب:", None, ("التاريخ:", None, "2026/12/19")),
        ]
        y = 300.0
        for label, key, other in rows:
            box = p.text((right, y), label, 32, True, anchor="rs")
            if key:
                p.value(key, (box[0] - 28, y), "rs")
            else:
                p.text((box[0] - 28, y), sheet.doctor, 32, anchor="rs")
            if other:
                b2 = p.text((560, y), other[0], 32, True, anchor="rs")
                if other[1]:
                    p.value(other[1], (b2[0] - 20, y), "rs")
                elif other[2]:
                    p.text((b2[0] - 20, y), other[2], 32, anchor="rs", rtl=False)
            y += 95
        p.rule(y - 30, grey=170, width=1)
        p.text((right, y + 40), "الشكوى الرئيسية: ألم عند المضغ في الجهة اليمنى منذ أسبوعين.", 30, anchor="rs")
        p.text((right, y + 100), "التاريخ الطبي: لا يوجد. الحساسية: لا توجد.", 30, anchor="rs")
        p.teeth_chart(y + 170)
        p.text((right, 1650), "توقيع الطبيب: ____________", 28, anchor="rs")
        p.text((right, 1700), "هاتف العيادة: 0110000123   العنوان: الرياض، حي النخيل", 24, anchor="rs")
    elif lang == "en":
        p.text((W / 2, 110), "Elite Dental Clinic (sample form)", 44, True, anchor="ms")
        p.text((W / 2, 175), "Clinical examination sheet", 34, anchor="ms")
        p.rule(215)
        left = 80
        second_en: tuple[str, str | None, str | None] = (
            (sheet.labels["age"][0], "age", None) if sheet.date_of_birth is None else ("Date of birth:", None, sheet.date_of_birth)
        )
        rows_en: list[tuple[str, str | None, tuple[str, str | None, str | None] | None]] = [
            ("Patient name:", "full_name", None),
            ("National ID:", "national_id", second_en),
            ("File No:", "medical_file_no", (sheet.labels["mobile"][0], "mobile", None)),
            ("Doctor name:", None, ("Date:", None, "19/12/2026")),
        ]
        y = 300.0
        for label, key, other in rows_en:
            box = p.text((left, y), label, 32, True, anchor="ls")
            if key:
                p.value(key, (box[2] + 28, y), "ls")
            else:
                p.text((box[2] + 28, y), sheet.doctor, 32, anchor="ls")
            if other:
                b2 = p.text((720, y), other[0], 32, True, anchor="ls")
                if other[1]:
                    p.value(other[1], (b2[2] + 20, y), "ls")
                elif other[2]:
                    p.text((b2[2] + 20, y), other[2], 32, anchor="ls")
            y += 95
        p.rule(y - 30, grey=170, width=1)
        p.text((left, y + 40), "Chief complaint: pain on chewing, right side, for two weeks.", 30, anchor="ls")
        p.text((left, y + 100), "Medical history: none. Allergies: none.", 30, anchor="ls")
        p.teeth_chart(y + 170)
        p.text((left, 1650), "Doctor's signature: ____________", 28, anchor="ls")
        p.text((left, 1700), "Clinic phone: 0110000123   Address: Riyadh, Al Nakheel district", 24, anchor="ls")
    else:
        p.text((W / 2, 105), "Elite Dental Clinic  |  عيادة النخبة لطب الأسنان", 40, True, anchor="ms")
        p.text((W / 2, 170), "Examination sheet  |  نموذج الفحص", 32, anchor="ms")
        p.rule(210)
        left, right = 80, W - 80
        y = 290.0
        # Name: a bilingual label line, the value on the line below.
        p.text((left, y), "Patient name", 30, True, anchor="ls")
        p.text((right, y), "اسم المريض", 30, True, anchor="rs")
        value = sheet.written.get("full_name")
        if value is not None and any("\u0600" <= c <= "\u06ff" for c in value):
            p.value("full_name", (right, y + 70), "rs")
        else:
            p.value("full_name", (left, y + 70), "ls")
        p.rule(y + 95, grey=170, width=1)
        y += 170
        mixed_rows: list[tuple[str, str, str | None, str | None]] = [
            ("ID No:", "رقم الهوية:", "national_id", None),
            (*sheet.labels["mobile"], "mobile", None),
            (*sheet.labels["age"], "age", None)
            if sheet.date_of_birth is None
            else ("Date of birth:", "تاريخ الميلاد:", None, sheet.date_of_birth),
            ("File No:", "رقم الملف:", "medical_file_no", None),
        ]
        for en, ar, key, text in mixed_rows:
            box = p.text((left, y), en, 30, True, anchor="ls")
            if key:
                p.value(key, (box[2] + 28, y), "ls")
            elif text:
                p.text((box[2] + 28, y), text, 32, anchor="ls")
            p.text((right, y), ar, 30, True, anchor="rs")
            y += 90
        p.text((left, y), "Doctor name: " + sheet.doctor, 30, anchor="ls")
        p.text((right, y), "التاريخ: 2026/12/19", 30, anchor="rs")
        y += 90
        p.rule(y - 30, grey=170, width=1)
        p.text((right, y + 40), "الشكوى الرئيسية: ألم عند المضغ.", 30, anchor="rs")
        p.text((left, y + 100), "Chief complaint: pain on chewing.", 30, anchor="ls")
        p.teeth_chart(y + 170)
        p.text((left, 1650), "Clinic phone: 0110000123", 24, anchor="ls")
        p.text((right, 1650), "العنوان: الرياض، حي النخيل", 24, anchor="rs")
    return p.img


def rotate_box(box: list[float], angle: float, size: tuple[int, int], new_size: tuple[int, int]) -> list[float]:
    """A box on the canvas → its bounding box after PIL's counter-clockwise rotate(angle, expand=True)."""
    rad = math.radians(angle)
    cos, sin = math.cos(rad), math.sin(rad)
    xs, ys = [], []
    for x, y in ((box[0], box[1]), (box[2], box[1]), (box[0], box[3]), (box[2], box[3])):
        dx, dy = x - size[0] / 2, y - size[1] / 2
        xs.append(cos * dx + sin * dy + new_size[0] / 2)
        ys.append(-sin * dx + cos * dy + new_size[1] / 2)
    return [min(xs), min(ys), max(xs), max(ys)]


def low_light(img: Image.Image, rng: random.Random) -> Image.Image:
    a = np.asarray(img, dtype=np.float64)
    yy, xx = np.mgrid[0 : a.shape[0], 0 : a.shape[1]]
    cx, cy = rng.uniform(0.3, 0.7) * a.shape[1], rng.uniform(0.3, 0.7) * a.shape[0]
    light = 0.55 - 0.25 * np.hypot((xx - cx) / a.shape[1], (yy - cy) / a.shape[0])
    noise = np.random.default_rng(rng.randint(0, 10**6)).normal(0, 12, a.shape)
    out = np.clip(a * light + 10 + noise, 0, 255).astype(np.uint8)
    return Image.fromarray(out).filter(ImageFilter.GaussianBlur(0.7))


def encode(img: Image.Image, fmt: str, exif_orientation: int | None = None) -> bytes:
    buf = io.BytesIO()
    if fmt == "png":
        img.save(buf, "PNG", optimize=True)
    elif fmt == "webp":
        img.save(buf, "WEBP", quality=50, method=6)
    else:
        kwargs = {}
        if exif_orientation:
            exif = Image.Exif()
            exif[0x0112] = exif_orientation
            kwargs["exif"] = exif.tobytes()
        img.save(buf, "JPEG", quality=55, optimize=True, **kwargs)
    return buf.getvalue()


# (English label, Arabic label) for the mobile and the age, varied by sheet.
MOBILE_LABELS = [("Mobile:", "الجوال:"), ("Mobile No:", "رقم الجوال:"), ("Phone:", "الهاتف:")]
AGE_LABELS = [("Age:", "العمر:"), ("Age:", "السن:")]


def make_mobile(rng: random.Random, i: int, lang: str, condition: str) -> tuple[str, str, bool]:
    """→ (as written on the sheet, what docgen must return, valid). Synthetic: 05000 00xyz."""
    core = "500000" + "".join(rng.choice("0123456789") for _ in range(3))  # nine digits after the leading 0
    if i == 4:
        # Malformed: too short, or not a mobile prefix. Returned as read, uncertain.
        bad = "0500" + core[-4:] if condition in ("printed_ar", "mixed", "low_light") else "041" + core[-7:]
        return bad, bad, False
    forms = {
        0: "0" + core,
        1: f"+966 {core[:2]} {core[2:5]} {core[5:]}",
        2: f"0{core[:2]}-{core[2:5]}-{core[5:]}",
        3: "0" + core if lang == "ar" else ("00966" + core if lang == "mixed" else core),
    }
    return forms[i], "0" + core, True


def make_age(rng: random.Random, i: int, lang: str) -> tuple[str | None, int | None, str | None]:
    """→ (as written, what docgen must return, date of birth printed instead). Sheet 2: blank; sheet 3: DOB only."""
    years = rng.randint(3, 85)
    if i == 1:
        return None, None, None
    if i == 2:
        y, m, d = rng.randint(1950, 2015), rng.randint(1, 12), rng.randint(1, 28)
        return None, None, (f"{y}/{m:02d}/{d:02d}" if lang == "ar" else f"{d:02d}/{m:02d}/{y}")
    if i == 4:
        return (f"{years} سنة" if lang == "ar" else f"{years} years"), years, None
    return str(years), years, None


def names(rng: random.Random, arabic: bool) -> str:
    if arabic:
        return f"{rng.choice(AR_FIRST)} {rng.choice(AR_FATHER)} {rng.choice(AR_FAMILY)}"
    return f"{rng.choice(EN_FIRST)} {rng.choice(EN_FATHER)} {rng.choice(EN_FAMILY)}"


def build(out: Path, seed: int = 20261219) -> list[dict[str, object]]:
    rng = random.Random(seed)
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("*.*"):
        if old.suffix in (".png", ".jpg", ".webp", ".json"):
            old.unlink()
    plan = {
        "printed_ar": ["ar"] * 5,
        "printed_en": ["en"] * 5,
        "mixed": ["mixed"] * 5,
        "rotated": ["ar", "en", "mixed", "ar", "en"],
        "low_light": ["ar", "en", "mixed", "ar", "en"],
        "handwritten": ["ar", "en", "mixed", "ar", "en"],
    }
    angles = [7.0, -7.0, 5.5, -6.0, 6.5]
    truth: list[dict[str, object]] = []
    for condition, langs in plan.items():
        for i, lang in enumerate(langs):
            arabic_name = lang == "ar" or (lang == "mixed" and i % 2 == 0)
            id_valid = i not in (1, 3)  # sheets 1 and 3: a wrong check digit, which docgen must flag but not correct
            name = names(rng, arabic_name)
            national_id: str | None = make_id(rng, id_valid)
            file_no: str | None = make_file_no(rng)
            if i == 2:
                file_no = None  # left blank on the sheet: must come back empty
            if i == 4 and condition in ("printed_ar", "printed_en", "mixed"):
                national_id = None
            mobile_written, mobile_value, mobile_valid = make_mobile(rng, i, lang, condition)
            age_written, age_value, date_of_birth = make_age(rng, i, lang)
            doctor = rng.choice(AR_DOCTORS if lang == "ar" else EN_DOCTORS)
            values: dict[str, str | int | None] = {
                "full_name": name,
                "national_id": national_id,
                "mobile": mobile_value,
                "age": age_value,
                "medical_file_no": file_no,
            }
            written: dict[str, str | None] = {
                "full_name": name,
                "national_id": national_id,
                "mobile": mobile_written,
                "age": age_written,
                "medical_file_no": file_no,
            }
            labels = {"mobile": MOBILE_LABELS[i % len(MOBILE_LABELS)], "age": AGE_LABELS[i % len(AGE_LABELS)]}
            sheet = Sheet(
                condition,
                lang,
                values,
                written,
                labels,
                doctor,
                date_of_birth,
                id_valid,
                arabic_digits=(lang == "ar" and i == 3),
                handwritten=condition == "handwritten",
            )
            img = paint(sheet, rng)
            boxes = dict(sheet.boxes)
            exif = None
            fmt = "png"
            if condition == "rotated":
                angle = angles[i]
                rotated = img.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True, fillcolor=255)
                boxes = {k: rotate_box(b, angle, img.size, rotated.size) for k, b in boxes.items()}
                img = rotated
                fmt = "jpg"
                if i == 4:
                    exif = 6  # stored on its side; viewers (and docgen) turn it upright from the EXIF tag
            elif condition == "low_light":
                img = low_light(img, rng)
                fmt = "webp"
            elif condition == "handwritten":
                fmt = "jpg"
            stored = img.rotate(90, expand=True) if exif == 6 else img
            name = f"{condition}_{i + 1}.{fmt}"
            (out / name).write_bytes(encode(stored, fmt, exif))
            width, height = img.size
            truth.append(
                {
                    "file": name,
                    "condition": condition,
                    "language": lang,
                    "width": width,
                    "height": height,
                    "national_id_checksum_valid": id_valid if values["national_id"] else None,
                    "arabic_digits": sheet.arabic_digits,
                    "mobile_valid": mobile_valid,
                    "age_on_sheet": "date_of_birth_only" if date_of_birth else ("written" if age_value is not None else "blank"),
                    "exif_orientation": exif,
                    # Printed on the sheet but never to be returned: synthetic, kept so the tests can check for them.
                    "not_returned": {"doctor": doctor, "date_of_birth": date_of_birth, "clinic_phone": "0110000123"},
                    "fields": {
                        k: (
                            None
                            if v is None
                            else {
                                "value": v,
                                "written": written[k],
                                "box": [
                                    round(boxes[k][0] / width, 4),
                                    round(boxes[k][1] / height, 4),
                                    round((boxes[k][2] - boxes[k][0]) / width, 4),
                                    round((boxes[k][3] - boxes[k][1]) / height, 4),
                                ],
                            }
                        )
                        for k, v in values.items()
                    },
                }
            )
    (out / "truth.json").write_text(
        json.dumps({"note": "Synthetic sheets: every name, ID and number is invented.", "sheets": truth}, ensure_ascii=False, indent=1)
        + "\n",
        encoding="utf-8",
    )
    return truth


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=Path, default=AI / "tests" / "fixtures" / "ocr_sheets")
    args = parser.parse_args()
    truth = build(args.out)
    total = sum(p.stat().st_size for p in args.out.iterdir())
    print(f"{len(truth)} sheets in {args.out} ({total / 1024:.0f} KB)")


if __name__ == "__main__":
    main()
