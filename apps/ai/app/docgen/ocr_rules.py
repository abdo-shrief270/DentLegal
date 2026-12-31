"""Where the five fields are on an examination sheet: every tunable rule in one place (DENTAL_CONSENT_PLAN.md §7,
docs/dental-consent-api.md §9.3).

The client's blank sheets (B4) will tune these: add their label wordings to ANCHORS, their neighbouring labels to
BLOCKERS, and adjust the geometry. Nothing here reads a value that is not on the sheet: these rules only decide
which words on the sheet belong to which field. A birth date is never read: there is no anchor for one, and an age
label followed by a date gives no age (the age is never computed).
"""

from __future__ import annotations

import re

FIELDS = ("full_name", "national_id", "mobile", "age", "medical_file_no")

# Label anchors per field, in both languages. Each is a sequence of words as normalised by `normalise_token`
# (lower case, no punctuation, Arabic letters unified). Longer anchors win over shorter ones at the same place.
ANCHORS: dict[str, list[str]] = {
    "full_name": ["اسم المريض", "الاسم", "الاسم الكامل", "اسم المريضه", "patient name", "patient full name", "full name", "name"],
    "national_id": [
        "رقم الهويه",
        "الهويه الوطنيه",
        "رقم الهويه الوطنيه",
        "السجل المدني",
        "رقم السجل المدني",
        "رقم الاقامه",
        "id no",
        "id number",
        "national id",
        "national id no",
        "iqama no",
    ],
    "mobile": [
        "الجوال",
        "رقم الجوال",
        "الهاتف",
        "رقم الهاتف",
        "mobile",
        "mobile no",
        "mobile number",
        "phone",
        "phone no",
        "phone number",
    ],
    # «السن» is also "the tooth" on a dental sheet: see AGE_NEEDS_LABEL_END.
    "age": ["العمر", "السن", "age"],
    "medical_file_no": ["رقم الملف", "رقم الملف الطبي", "file no", "file number", "medical file no", "mrn", "mrn no"],
}

# A word right before an anchor that means the label is about someone or something else ("Doctor name",
# "Insurance ID No"). Arabic qualifiers follow the anchor instead («الاسم الأول» is not a full name).
BLOCKERS_BEFORE: dict[str, set[str]] = {
    "full_name": {"doctor", "dr", "physician", "dentist", "father", "mother", "guardian", "clinic", "company", "insurance", "user", "file"},
    "national_id": {"insurance", "member", "policy", "card", "employee", "guardian"},
    "mobile": {"clinic", "doctor", "dr", "office", "emergency", "work", "home", "fax", "company", "insurance"},
    # «رقم السن» is a tooth number, "Bone age" or "Gestational age" are not the patient's age in years.
    "age": {"رقم", "bone", "gestational", "dental", "tooth"},
    "medical_file_no": {"insurance", "claim"},
}
BLOCKERS_AFTER: dict[str, set[str]] = {
    "full_name": {"الطبيب", "الدكتور", "الاب", "الام", "الولي", "العياده", "الاول", "الشركه"},
    "national_id": {"الولي", "الاب", "الام"},
    "mobile": {"العياده", "الطبيب", "الدكتور", "الطوارئ", "العمل", "المنزل", "الشركه", "الفاكس"},
    "age": {"المصاب", "المعالج", "المخلوع", "اللبني", "الدائم", "رقم", "العظمي"},
    "medical_file_no": set(),
}

# A blocker word this long also matches with one misread letter ("Clini¢ phone" is still the clinic's phone).
BLOCKER_FUZZY_MIN_LEN = 5
BLOCKER_SIMILARITY = 80

# Fuzzy match per anchor word (rapidfuzz ratio, 0–100), so one misread letter in a label still finds it.
ANCHOR_WORD_SIMILARITY = 75
# A multi-word anchor read as one word ("FileNo:") must match more closely, or "National" alone would pass for it.
JOINED_ANCHOR_SIMILARITY = 90
# Anchor words this short must match exactly ("id", "no", "mrn"): a fuzzy match on them hits ordinary words.
EXACT_MATCH_MAX_LEN = 3
# Fields whose labels must match exactly: «العمر» is one letter from «العمل» (work), «السن» one from «السنه» (year).
EXACT_MATCH_FIELDS = {"age"}
# Fields whose Arabic label words keep their article: «الهاتف» is the patient's phone, a bare «هاتف» is always someone's
# («هاتف العيادة», the clinic's), even when Tesseract misreads the word that says whose.
ARTICLE_REQUIRED_FIELDS = {"mobile", "age"}

# Geometry, in multiples of the label's line height.
# The value on the same line may start this far from the label...
MAX_FIRST_GAP = 8.0
# ...and continues while the gap between two words stays under this (a wider gap is the next column).
MAX_WORD_GAP = 2.2
# The line below counts if its centre is within this many line heights of the label's centre.
MAX_LINE_BELOW = 3.5
# On the line below, a value word must overlap the label's span widened by this many line heights.
BELOW_SLACK = 3.0
# A line below that holds a label of its own ("Doctor name:") is another row of the form, never a value.
BELOW_SKIPS_LABEL_LINES = True

# Word confidences (Tesseract, 0–100). A word below MIN_LOCATE_CONF is not even considered part of a value (specks,
# ruled lines). A value whose best word is below MIN_WORD_CONF is left empty: nothing Tesseract stands behind.
# A value with any word below WEAKEST_WORD_CONF is uncertain, whatever the mean (one bad letter in a good name).
MIN_LOCATE_CONF = 10
MIN_WORD_CONF = 30
WEAKEST_WORD_CONF = 60

# The second read of a value's own area, as a single line in the value's language: padding in line heights.
REREAD_PAD_X = 0.6
REREAD_PAD_Y = 0.35

# A word ending in one of these, or one of these alone, is the next label: the value stops there.
LABEL_END = (":", "：", "؛")
PUNCTUATION_ONLY = re.compile(r"^[\W_]+$")

# National ID (Saudi): ten digits, starting with 1 (citizen) or 2 (resident). Spaces between digit groups are
# allowed on the sheet ("1098 765 431"), and joined.
NATIONAL_ID = re.compile(r"^[12]\d{9}$")
ID_MAX_TOKENS = 4
# A file number is letters, digits and - / . only.
FILE_NO = re.compile(r"^[A-Za-z0-9][A-Za-z0-9\-/.]*$")
FILE_NO_MAX_TOKENS = 3
# Saudi mobile: 05XXXXXXXX, 5XXXXXXXX, +9665…, 009665… or 9665…, written with spaces or dashes in between. Returned
# as 05XXXXXXXX; anything else is returned as read with `uncertain: true`.
SAUDI_MOBILE = re.compile(r"^(?:\+?966|00966|0)?(5\d{8})$")
MOBILE_SEPARATORS = re.compile(r"[\s\-\u2010-\u2015.()]")
MOBILE_MAX_TOKENS = 5
TRAILING_PLUS = re.compile(r"^(\d+)\+$")
# Age: whole years 0–120, written next to an age label, optionally with a unit. Never computed from anything.
AGE_MIN, AGE_MAX = 0, 120
AGE_NUMBER = re.compile(r"^(\d{1,3})$")
AGE_UNITS = {"سنه", "سنوات", "سنين", "عام", "عاما", "years", "year", "yrs", "yr", "y", "yo"}
AGE_MAX_TOKENS = 3
# A value next to an age label that looks like a date (two or more digit groups, or a four-digit year) is a birth date
# written in the wrong place: it is not read at all, so `age` stays empty.
DATE_LIKE = re.compile(r"\d{1,4}\s*[/\-.\\]\s*\d{1,4}|\d{4}")
# Anchors that also mean something else on a dental sheet («السن» is "the tooth") count only as a label: written
# with its colon, or with a colon read as a word of its own beside it.
AGE_NEEDS_LABEL_END = {"السن"}
# A name is letters (Arabic or Latin) with spaces, hyphens and apostrophes. Anything else is noise ⇒ uncertain.
NAME_CHARS = re.compile(r"^[A-Za-z\u0621-\u063A\u0641-\u064A\u0671-\u06D3' \-]+$")
NAME_MAX_TOKENS = 6

# Direction marks Tesseract puts around left-to-right runs in an Arabic line: never part of a value.
BIDI_MARKS = re.compile("[\u200e\u200f\u061c\u202a-\u202e\u2066-\u2069]")
# A second full-page read with `eng` alone for fields still empty after `ara+eng` (English labels in Arabic lines).
ENGLISH_PASS = True

ARABIC_INDIC = str.maketrans("٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹", "01234567890123456789")
_ARABIC_DIACRITICS = re.compile(r"[\u0610-\u061A\u064B-\u065F\u0670\u0640]")
_ARABIC_UNIFY = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ة": "ه", "ى": "ي"})


# Label words Tesseract commonly misreads, mapped back for matching labels only (never applied to values):
# a bold "ID" often comes out as "IO".
LABEL_MISREADS = {"io": "id", "iono": "idno", "1d": "id"}


def normalise_token(word: str) -> str:
    """For matching labels only (values are returned as read): lower case, no tatweel or diacritics, unified letters."""
    word = re.sub(r"[^\w]", "", _ARABIC_DIACRITICS.sub("", word).translate(_ARABIC_UNIFY).lower())
    return LABEL_MISREADS.get(word, word)


def is_arabic(text: str) -> bool:
    letters = [c for c in text if c.isalpha()]
    return bool(letters) and sum("\u0600" <= c <= "\u06ff" for c in letters) * 2 >= len(letters)


def saudi_id_checksum_ok(digits: str) -> bool:
    """The Luhn-style check on a ten-digit Saudi ID: digits in odd positions (1st, 3rd, …) doubled and their digit sums
    added to the even-position digits; valid when the total is a multiple of ten."""
    if not re.fullmatch(r"\d{10}", digits):
        return False
    total = 0
    for i, ch in enumerate(digits):
        d = int(ch)
        if i % 2 == 0:
            d *= 2
            d = d - 9 if d > 9 else d
        total += d
    return total % 10 == 0
