"""PDF renderer bake-off (DENTAL_CONSENT_PLAN.md §8.4, DC-D2 and DC-D3).

Renders one synthetic bilingual consent page through docgen's own render path (subprocess, data:-only fetcher,
bundled Tajawal), then:

1. lists the fonts in the PDF and whether they are embedded (`pdffonts` if installed, else pypdfium2);
2. renders page 1 to PNG for a visual check (`pdftoppm` if installed, else pypdfium2);
3. renders the PDF/A-3b variant and reports whether it was produced with PDF/A identification, and validates it
   with veraPDF when `verapdf` is on the PATH.

    python scripts/pdf_bakeoff.py [--out /tmp/pdf-bakeoff]

Everything on the page is invented.
"""

from __future__ import annotations

import argparse
import base64
import ctypes
import io
import re
import shutil
import subprocess
import sys
import tempfile
import zlib
from pathlib import Path

AI = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AI))

from PIL import Image, ImageDraw  # noqa: E402

from app.docgen.pdf import render  # noqa: E402


def logo_data_uri() -> str:
    """A synthetic clinic logo (wider than tall, to check proportions are kept)."""
    img = Image.new("RGBA", (360, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([4, 4, 356, 156], radius=36, fill=(14, 116, 144, 255))
    d.ellipse([30, 30, 130, 130], fill=(255, 255, 255, 255))
    d.rectangle([160, 60, 330, 76], fill=(255, 255, 255, 255))
    d.rectangle([160, 90, 290, 106], fill=(255, 255, 255, 200))
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


def sample_html() -> str:
    return f"""<!doctype html>
<html lang="ar"><head><meta charset="utf-8"><title>Consent DC-2026-000123</title>
<style>
@page {{
  size: A4; margin: 22mm 16mm 24mm 16mm;
  @bottom-left {{ content: "Consent DC-2026-000123 · Page " counter(page) " of " counter(pages); font-size: 8.5pt; color: #555; }}
  @bottom-right {{ content: "صفحة " counter(page) " من " counter(pages) " · رقم الإقرار DC-2026-000123"; font-size: 8.5pt; color: #555; direction: rtl; }}
}}
body {{ font-size: 10.5pt; line-height: 1.55; color: #111; }}
header {{ text-align: center; margin-bottom: 8mm; }}
header img {{ height: 18mm; width: auto; }}
h1 {{ font-size: 15pt; margin: 3mm 0 0; }}
h2 {{ font-size: 12pt; margin: 4mm 0 2mm; }}
.meta {{ width: 100%; border-collapse: collapse; margin-bottom: 5mm; font-size: 9.5pt; }}
.meta td {{ border: 0.4pt solid #999; padding: 1.5mm 2.5mm; width: 50%; }}
.cols {{ display: flex; gap: 8mm; }}
.cols > section {{ flex: 1; }}
.ar {{ direction: rtl; text-align: right; }}
.en {{ direction: ltr; text-align: left; }}
.sign {{ margin-top: 8mm; display: flex; gap: 8mm; }}
.sign div {{ flex: 1; border-top: 0.6pt solid #333; padding-top: 2mm; font-size: 9pt; }}
</style></head>
<body>
<header>
  <img src="{logo_data_uri()}" alt="">
  <div><b>عيادة النخبة لطب الأسنان</b> — <b>Elite Dental Clinic</b></div>
  <h1>إقرار بالموافقة على خلع ضرس العقل · Consent to wisdom tooth extraction</h1>
</header>
<table class="meta">
  <tr><td class="en">Patient: Salma Fahad Alotaibi — ID 1098765439</td><td class="ar">المريضة: سلمى فهد العتيبي — الهوية ١٠٩٨٧٦٥٤٣٩</td></tr>
  <tr><td class="en">Date: 19/12/2026, 10:45 — Tooth 38 (FDI)</td><td class="ar">التاريخ: ١٩/١٢/٢٠٢٦م، الساعة 10:45 — السن رقم 38</td></tr>
</table>
<div class="cols">
  <section class="en">
    <h2>What the procedure involves</h2>
    <p>The dentist will remove tooth <b>38</b> under local anaesthesia (2 cartridges, 1.8 ml each). It usually takes 30–45 minutes.</p>
    <ul>
      <li>Swelling for 2–3 days is expected.</li>
      <li><b>Numbness</b> of the lip or tongue is rare (about 1%) and usually temporary.</li>
      <li>Call the clinic on 011 000 0000 if bleeding lasts more than 6 hours.</li>
    </ul>
    <p>I have read this form, asked my questions, and agree to the treatment.</p>
  </section>
  <section class="ar">
    <h2>ما يتضمنه الإجراء</h2>
    <p>سيقوم الطبيب بخلع السن رقم <b>38</b> تحت التخدير الموضعي (أمبولتان، ١٫٨ مل لكل منهما). يستغرق عادةً من 30 إلى 45 دقيقة.</p>
    <ul>
      <li>يُتوقع حدوث تورم لمدة ٢–٣ أيام.</li>
      <li><b>التنميل</b> في الشفة أو اللسان نادر (نحو 1٪) وغالبًا مؤقت.</li>
      <li>اتصل بالعيادة على الرقم 011 000 0000 إذا استمر النزيف أكثر من ٦ ساعات؟</li>
    </ul>
    <p>قرأتُ هذا الإقرار، وطرحتُ أسئلتي، وأوافق على العلاج «طوعًا» دون إكراه.</p>
  </section>
</div>
<div class="sign">
  <div class="en">Patient signature<br>Salma Fahad Alotaibi</div>
  <div class="ar">توقيع المريضة<br>سلمى فهد العتيبي</div>
</div>
</body></html>"""


def font_report(pdf_path: Path) -> str:
    if shutil.which("pdffonts"):
        out = subprocess.run(["pdffonts", str(pdf_path)], capture_output=True, text=True, check=False)  # noqa: S603,S607
        return "pdffonts:\n" + out.stdout
    import pypdfium2 as pdfium
    import pypdfium2.raw as raw

    names: set[str] = set()
    doc = pdfium.PdfDocument(str(pdf_path))
    for page in doc:
        tp = page.get_textpage()
        for i in range(tp.count_chars()):
            buf = ctypes.create_string_buffer(256)
            raw.FPDFText_GetFontInfo(tp.raw, i, buf, 256, ctypes.byref(ctypes.c_int()))
            if buf.value:
                names.add(buf.value.decode())
    return "pypdfium2 fonts (a SUBSET+ prefix means embedded subset): " + ", ".join(sorted(names))


def page_png(pdf_path: Path, png_path: Path) -> str:
    if shutil.which("pdftoppm"):
        subprocess.run(  # noqa: S603
            ["pdftoppm", "-png", "-r", "110", "-f", "1", "-l", "1", "-singlefile", str(pdf_path), str(png_path.with_suffix(""))],  # noqa: S607
            check=True,
        )
        return "pdftoppm"
    import pypdfium2 as pdfium

    pdfium.PdfDocument(str(pdf_path))[0].render(scale=110 / 72).to_pil().save(png_path)
    return "pypdfium2"


def pdfa_identification(pdf: bytes) -> str | None:
    """The pdfaid part/conformance from the XMP metadata (inflating streams when needed), or None."""
    chunks = [pdf]
    for m in re.finditer(rb"stream\r?\n", pdf):
        start = m.end()
        end = pdf.find(b"endstream", start)
        try:
            chunks.append(zlib.decompress(pdf[start:end]))
        except zlib.error:
            continue
    for chunk in chunks:
        part = re.search(rb"pdfaid:part(?:>|=\")(\d)", chunk)
        conf = re.search(rb"pdfaid:conformance(?:>|=\")([A-Za-z])", chunk)
        if part:
            return f"PDF/A-{part.group(1).decode()}{(conf.group(1).decode().lower() if conf else '')}"
    return None


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=Path, default=Path(tempfile.gettempdir()) / "pdf-bakeoff")
    args = parser.parse_args()
    out: Path = args.out
    out.mkdir(parents=True, exist_ok=True)
    html = sample_html()
    (out / "sample.html").write_text(html, encoding="utf-8")

    pdf = render(html, timeout=60, max_pages=10, max_pdf_bytes=30 * 1024 * 1024)
    (out / "sample.pdf").write_bytes(pdf)
    print(f"sample.pdf: {len(pdf):,} bytes, starts with {pdf[:8]!r}")
    print(font_report(out / "sample.pdf"))
    tool = page_png(out / "sample.pdf", out / "sample-p1.png")
    print(f"page 1 → {out / 'sample-p1.png'} ({tool})")

    try:
        pdfa = render(html, timeout=60, max_pages=10, max_pdf_bytes=30 * 1024 * 1024, pdf_variant="pdf/a-3b")
    except Exception as exc:
        print(f"PDF/A-3b: not produced ({type(exc).__name__}: {exc})")
        return
    (out / "sample-pdfa3b.pdf").write_bytes(pdfa)
    print(f"PDF/A-3b: produced, {len(pdfa):,} bytes; XMP identification: {pdfa_identification(pdfa) or 'missing'}")
    verapdf = shutil.which("verapdf")
    if verapdf:
        result = subprocess.run([verapdf, "--flavour", "3b", str(out / "sample-pdfa3b.pdf")], capture_output=True, text=True, check=False)  # noqa: S603
        print("veraPDF:", "compliant" if 'isCompliant="true"' in result.stdout else "NOT compliant", "\n" + result.stdout[-2000:])
    else:
        print("veraPDF: not installed here, so the PDF/A-3b file is not validated")


if __name__ == "__main__":
    main()
