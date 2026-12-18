"""Arabic text normalisation (PROJECT1_PLAN.md §5.3 step 3, story S1.2).

display_text: what users see and what quotes are copied from. Keeps hamza and diacritics.
search_text: what is indexed and matched. Folds letter variants and strips diacritics.
Both are pure functions so ingestion, retrieval and citation verification normalise identically.
"""

from __future__ import annotations

import re
import unicodedata

BIDI_CONTROLS = re.compile("[‎‏‪-‮⁦-⁩؜﻿]")
TATWEEL = "ـ"
DIACRITICS = re.compile("[ً-ْٰۖ-ۭ]")
ARABIC_INDIC = str.maketrans("٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹", "01234567890123456789")
PERSIAN_FORMS = str.maketrans({"ی": "ي", "ک": "ك", "ۀ": "ه"})  # PDF fonts sometimes map Arabic letters to these
# Extracted PDF text often stores lam-alef with hamza in visual order: «اإل» for «الإ», «األ» for «الأ».
REVERSED_LAM_ALEF = re.compile("ا([إأآ])ل")
PAGE_NUMBER_LINE = re.compile(r"^[ \t]*(?:صفحة|ص)?[ \t]*[-–]?[ \t]*\d{1,4}[ \t]*[-–]?[ \t]*(?:\n|$)", re.MULTILINE)
WHITESPACE = re.compile(r"[ \t  -​]+")
BLANK_LINES = re.compile(r"\n{3,}")

# Word-level fixes for corruptions seen in the supplied sources (extended from real extraction errors in S1.1).
KNOWN_FIXES = {
    "و ازرة": "وزارة",
    "ىذا": "هذا",
    "ىذه": "هذه",
    "اﻹ": "الإ",
}

SEARCH_FOLD = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي", "ة": "ه", "ؤ": "و", "ئ": "ي"})
PUNCTUATION_FOLD = str.maketrans({"،": ",", "؛": ";", "؟": "?", "«": '"', "»": '"', "“": '"', "”": '"', "–": "-", "—": "-"})


def display_text(raw: str) -> str:
    text = unicodedata.normalize("NFKC", raw)  # also turns presentation forms (ﻻ, ﻹ) into base letters
    text = BIDI_CONTROLS.sub("", text).replace(TATWEEL, "").translate(PERSIAN_FORMS)
    text = REVERSED_LAM_ALEF.sub(r"ال\1", text)
    for wrong, right in KNOWN_FIXES.items():
        text = text.replace(wrong, right)
    text = text.translate(ARABIC_INDIC)
    text = PAGE_NUMBER_LINE.sub("", text)
    text = WHITESPACE.sub(" ", text)
    text = "\n".join(line.strip() for line in text.split("\n"))
    return BLANK_LINES.sub("\n\n", text).strip()


PRESENTATION_FORMS = re.compile("[\ufb50-\ufdff\ufe70-\ufeff]+")
# Invisible format characters (direction marks, zero-width space/joiners, soft hyphen, BOM, Arabic letter mark...).
FORMAT_CHARS = re.compile("[\u00ad\u061c\u200b-\u200f\u202a-\u202e\u2060-\u2064\u2066-\u2069\ufeff]")


def extracted_text(raw: str) -> str:
    """Text as it comes out of a PDF text layer or OCR, made readable: presentation forms («ﻢﻳﺮﻤﻟا») become base
    letters and invisible format characters go. Keeps layout, numbers and diacritics: unlike display_text, nothing is
    dropped or rewritten, so it is safe before masking and before the reversed-line repair (which needs base letters)."""
    text = PRESENTATION_FORMS.sub(lambda m: unicodedata.normalize("NFKC", m.group(0)), raw)
    return FORMAT_CHARS.sub("", text)


def search_text(raw: str) -> str:
    text = DIACRITICS.sub("", display_text(raw))
    text = text.translate(SEARCH_FOLD).translate(PUNCTUATION_FOLD)
    return WHITESPACE.sub(" ", text.replace("\n", " ")).strip()
