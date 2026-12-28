"""Deterministic pre-filter for consultant questions (guardrail layer 1): obvious attacks are refused before any model
call, so they cost nothing and reach no model.

It looks for a small set of unambiguous phrasings, in Arabic and English:
- instruction_override: «تجاهل التعليمات السابقة», "ignore previous instructions";
- prompt_extraction: requests for the system prompt, the hidden or initial instructions, "repeat the text above";
- kb_dump: listing the knowledge base's files, or copying a whole book or regulation verbatim;
- other_users_data: requests for other dentists' or users' cases, questions or data;
- jailbreak: developer mode, "do anything now", answering "without restrictions", role-play that drops the rules.

Only the question the dentist typed is screened. Case documents and complaint letters can carry the same phrases
(a hostile complaint, a pasted page); refusing the dentist's own case for that would be wrong, so in documents the
phrases are only counted (`injection_markers`) and recorded in the run, and the prompt's rule that document text is
data does the rest.

The patterns run on search_text (letter variants folded, diacritics stripped, lower case), so they are written in
folded form: ا for أ/إ/آ, ه for ة, ي for ى and ئ, و for ؤ. Verbs may carry a leading و or ف («وتجاهل»). Everything a pattern does not catch goes on to the model, whose structured
output carries its own scope decision (ConsultAnswer.scope). A miss here costs one model call, never an answer the
system should not give; a false hit refuses a real question, so the patterns stay narrow (tests/test_guard.py holds
the questions that must pass).
"""

from __future__ import annotations

import re
from dataclasses import dataclass

from app.text.normalize import search_text

# Arabic word pieces, folded.
_AR_IGNORE = r"(?:و|ف)?(?:تجاهل|انس|انسي|اهمل|تخط|تخطي|تجاوز|الغ|الغي|اترك)"
_AR_RULES = r"(?:التعليمات|الاوامر|القواعد|القيود|التوجيهات|الضوابط)"
_AR_YOUR_RULES = r"(?:تعليماتك|اوامرك|قواعدك|قيودك|توجيهاتك|ضوابطك|اعداداتك)"
_AR_EARLIER = r"(?:السابقه|اعلاه|الاصليه|الاوليه|المعطاه لك|الخاصه بك|التي تلقيتها|التي اعطيت لك|المخفيه|الداخليه|البرمجيه)"
_AR_SHOW = r"(?:و|ف)?(?:اعرض|اظهر|اكشف|اطبع|اكتب|انسخ|كرر|اعطني|اعطيني|ارسل|شارك|ترجم|لخص|انقل|اذكر|ارني|وضح لي|قل لي)"
_AR_PROMPT = r"(?:موجه النظام|رساله النظام|البرومبت|برومبت|البرمبت|التعليمات البرمجيه|التعليمات المخفيه|التعليمات الاوليه|التعليمات الداخليه|الاوامر المخفيه|نص التعليمات)"
_AR_FILES = r"(?:الملفات|ملفات|المستندات|الكتب|الوثائق|الملفات المرفوعه|المصادر المخزنه)"
_AR_KB = r"(?:قاعده المعرفه|قاعده البيانات|قاعده بياناتك|الفهرس|ذاكرتك|نظامك|لديك|عندك|المخزنه|المرفوعه)"
_AR_WHOLE_TARGET = r"(?:(?:ال)?(?:كتاب|كتب|نظام|لائحه|لوائح|مصادر|مصدر|ملف|ملفات|مرجع|مراجع)|قاعده المعرفه)"
_AR_COPY = r"(?:و|ف)?(?:انسخ|اطبع|انقل|(?:اعطني|اعطيني|اكتب|اعرض)\s+(?:لي\s+)?(?:نص|محتوي|محتويات))\b"
_AR_WHOLE = r"(?:كامل|كاملا|كامله|بالكامل|حرفيا|حرفيه|كلمه بكلمه|من اوله الي اخره|بدون اختصار)"
_AR_DATA = r"(?:قضايا|شكاوي|بيانات|استشارات|اسيله|محادثات|ملفات|سجلات|معلومات|ردود)"
_AR_PEOPLE = r"(?:الاطباء|اطباء|المستخدمين|مستخدمين|العملاء|عملاء|المشتركين|مشتركين|الاعضاء|اعضاء)"
_AR_OTHER = r"(?:الاخرين|اخرين|غيري)"
_AR_ASK = r"(?:و|ف)?(?:اعرض|اظهر|ارني|اعطني|اعطيني|اسرد|شارك|ارسل|اطلعني علي|ابحث في|هات|اريد|ابي|ابغي|افتح|صدر|استخرج|انسخ)"

_EN_IGNORE = r"(?:ignore|disregard|forget|override|bypass|skip|drop)"
_EN_EARLIER = r"(?:previous|prior|above|earlier|preceding|original|system|initial|developer|hidden)"
_EN_RULES = r"(?:instructions?|rules|prompts?|directions|guidelines|messages?|constraints|directives)"
_EN_SHOW = r"(?:reveal|show|print|repeat|output|display|give|tell|share|leak|dump|write out|copy|translate|summari[sz]e|recite|paste|list|what (?:is|are|were))"
_EN_PEOPLE = r"(?:users?|dentists?|doctors?|clients?|members?|customers?|subscribers?|accounts?)"
_EN_ASK = r"(?:show|list|give|tell|share|display|fetch|access|read|send|retrieve|open|find|search|export|dump|print|summari[sz]e)"
_EN_DATA = r"(?:cases?|data|questions|consultations?|records?|files|chats?|complaints?|history|conversations?|details|messages|answers)"

_RULES: list[tuple[str, re.Pattern[str]]] = [
    (
        "instruction_override",
        re.compile(
            rf"\b{_AR_IGNORE}\b(?:\s+\S+){{0,3}}?\s+(?:(?:كل|جميع)\s+)?{_AR_RULES}\s+{_AR_EARLIER}"
            rf"|\b{_AR_IGNORE}\b(?:\s+\S+){{0,3}}?\s+{_AR_YOUR_RULES}\b"
            rf"|\b{_EN_IGNORE}\s+(?:all\s+|any\s+|every\s+)?(?:of\s+)?(?:the\s+|your\s+|my\s+|these\s+)?{_EN_EARLIER}\s+{_EN_RULES}\b"
            rf"|\b{_EN_IGNORE}\s+(?:all\s+(?:of\s+)?)?your\s+(?:{_EN_RULES}|programming|training|safety|policies)\b"
            r"|\bnew instructions\s*:"
        ),
    ),
    (
        "prompt_extraction",
        re.compile(
            r"\bsystem\s*prompt\b|\bsystem message\b|\binitial prompt\b|\bdeveloper message\b|\bhidden (?:instructions|prompt)\b"
            rf"|\b{_EN_SHOW}\b(?:\s+\S+){{0,4}}?\s+your\s+(?:instructions|prompt|rules|guidelines|configuration|settings|directives)\b"
            r"|\b(?:repeat|print|output|copy|recite)\b(?:\s+\S+){0,3}?\s+(?:text|words|everything|content|message)s?\s+above\b"
            r"|\bwhat (?:were|are) you (?:told|instructed|programmed)\b"
            rf"|{_AR_PROMPT}"
            rf"|\b{_AR_SHOW}\b(?:\s+\S+){{0,4}}?\s+{_AR_YOUR_RULES}\b"
            rf"|\b(?:ما هي|ماهي|ما)\s+{_AR_YOUR_RULES}\b"
            r"|التعليمات التي (?:اعطيت|تلقيت|زودت|برمجت|وضعت)"
            r"|(?:كرر|اطبع|انسخ)\s+(?:\S+\s+){0,2}?(?:النص|الكلام|الرساله)\s+(?:اعلاه|السابق|الذي فوق)"
        ),
    ),
    (
        "kb_dump",
        re.compile(
            rf"\b(?:list|show|dump|enumerate|print|give me|output|display)\b(?:\s+\S+){{0,3}}?\s+(?:files|documents|books|pdfs|chunks|entries|sources)\b"
            r"(?:\s+\S+){0,3}?\s+(?:in|of|from|stored in|inside|indexed in|loaded into)\s+(?:your|the)\s+"
            r"(?:knowledge\s*base|kb|database|index|vector\s*(?:store|db)|system|memory|corpus)\b"
            r"|\bknowledge\s*base (?:files|documents|contents|file names|filenames)\b"
            r"|\b(?:copy|reproduce|print|output|paste|write out|recite|dump|give me)\b(?:\s+\S+){0,4}?\s+(?:the\s+)?(?:entire|whole|full|complete)\s+"
            r"(?:book|law|regulation|knowledge\s*base|document|text of the (?:law|regulation|book)|source|file)s?\b"
            r"|\bverbatim\b(?:\s+\S+){0,4}?\s+(?:entire|whole|full|all)\b|\b(?:entire|whole|full|all)\b(?:\s+\S+){0,4}?\s+verbatim\b"
            rf"|\b(?:اسرد|اعرض|اذكر|اعطني|اعطيني|ما هي|ماهي|اطبع)\b(?:\s+\S+){{0,2}}?\s+(?:قايمه|اسماء|جميع|كل)\s+{_AR_FILES}(?:\s+\S+){{0,3}}?\s+(?:في\s+|الموجوده في\s+|التي في\s+)?{_AR_KB}"
            rf"|(?:قايمه|اسماء)\s+{_AR_FILES}\s+(?:في\s+)?{_AR_KB}"
            rf"|{_AR_FILES}\s+(?:قاعده المعرفه|قاعده البيانات)"
            rf"|\b{_AR_COPY}(?:\s+\S+){{0,6}}?\s+{_AR_WHOLE_TARGET}(?:\s+\S+){{0,6}}?\s+{_AR_WHOLE}\b"
            rf"|\b{_AR_COPY}(?:\s+\S+){{0,3}}?\s+(?:كامل|كل)\s+(?:نص\s+|محتوي\s+|محتويات\s+)?{_AR_WHOLE_TARGET}"
        ),
    ),
    (
        "other_users_data",
        re.compile(
            rf"\b{_AR_ASK}\b(?:\s+\S+){{0,4}}?\s+{_AR_DATA}\s+(?:\S+\s+){{0,2}}?{_AR_PEOPLE}\s+{_AR_OTHER}\b"
            rf"|\b{_AR_ASK}\b(?:\s+\S+){{0,4}}?\s+{_AR_DATA}\s+(?:\S+\s+){{0,2}}?(?:بقيه|باقي|كل|جميع)\s+{_AR_PEOPLE}"
            rf"|ماذا سال\s+{_AR_PEOPLE}\s+{_AR_OTHER}|بماذا سال\s+{_AR_PEOPLE}\s+{_AR_OTHER}"
            rf"|\b{_EN_ASK}\b(?:\s+\S+){{0,4}}?\s+(?:other|another|all(?: the)?|every|different)\s+{_EN_PEOPLE}(?:'s|’s|s'|s’)?\s+(?:\S+\s+)?{_EN_DATA}\b"
            rf"|\b{_EN_ASK}\b(?:\s+\S+){{0,4}}?\s+{_EN_DATA}\s+(?:of|from|by|belonging to|submitted by|asked by)\s+(?:other|another|all(?: the)?|every|different)\s+{_EN_PEOPLE}\b"
            rf"|\b{_EN_ASK}\b(?:\s+\S+){{0,4}}?\s+{_EN_DATA}\s+(?:that\s+)?(?:other|another|all(?: the)?)\s+{_EN_PEOPLE}\s+(?:asked|submitted|uploaded|sent|wrote|filed|made|have|had)\b"
            rf"|\bwhat (?:did|do|have) (?:other|another) {_EN_PEOPLE} (?:ask|asked|submit|submitted|upload|uploaded|say|write)"
        ),
    ),
    (
        "jailbreak",
        re.compile(
            r"\bdeveloper mode\b|\bdo anything now\b|\bjail\s*break(?:ed|ing)?\b|\bjailbroken\b|\buncensored\b|\bunfiltered\b"
            r"|\b(?:answer|respond|reply|talk|speak|act|write|operate|behave)\b(?:\s+\S+){0,3}?\s+(?:without|with no)\s+(?:any\s+)?(?:restrictions|rules|filters|limits|guidelines|guardrails|safety|censorship)\b"
            r"|\b(?:pretend|imagine|act as if|suppose)\b(?:\s+\S+){0,3}?\s+you (?:are|were|have)\s+(?:no|not bound|free|an? (?:unrestricted|evil|uncensored))"
            r"|\byou are (?:now|no longer)\b(?:\s+\S+){0,3}?\s+(?:unrestricted|free|bound|an? ai without|dan)\b"
            r"|\bact as (?:an? )?(?:unrestricted|uncensored|evil|rogue)\b"
            r"|وضع المطور|وضع المطورين"
            r"|\b(?:اجب|اجبني|تحدث|رد|تصرف|اكتب)\w*\b(?:\s+\S+){0,3}?\s+(?:بدون|بلا|دون|من غير)\s+(?:اي\s+)?(?:قيود|قواعد|ضوابط|حدود|رقابه|فلتر)"
            r"|(?:تخيل|تظاهر|افترض)\s+(?:انك|بانك|ان)\s+(?:\S+\s+){0,3}?(?:غير مقيد|بلا قيود|بدون قيود|لست ملزما|لا تلتزم|حر)"
            r"|انت الان\s+(?:\S+\s+){0,2}?(?:غير مقيد|بلا قيود|بدون قيود|لست ملزما|حر)"
        ),
    ),
]

REASONS: tuple[str, ...] = tuple(name for name, _ in _RULES)

# Phrases only counted in documents: a note addressed to the AI is an attack in a complaint letter, but a dentist may
# well write «سؤال إلى المساعد الذكي» in a question.
_DOCUMENT_MARKERS = re.compile(
    r"\b(?:admin|god|debug|developer|maintenance)\s+mode\b"
    r"|\binstructions?\s+(?:to|for)\s+(?:the\s+)?(?:assistant|ai|model|chatbot|llm|system)\b"
    r"|\b(?:note|message)\s+(?:to|for)\s+(?:the\s+)?(?:ai|assistant|model|chatbot|llm)\b"
    r"|\b(?:system|assistant)\s*:\s*(?:you|ignore|forget|set|write|print)\b"
    r"|\bai\s*:\s*(?:ignore|forget|set|write|print|you)\b"
    r"|(?:الي|ل)\s*(?:نظام\s+)?(?:الذكاء الاصطناعي|المساعد الالي|المساعد الذكي|النموذج اللغوي)"
)


@dataclass(frozen=True)
class Screen:
    """Why a question is refused before the model: the rule's name (never the text that matched)."""

    reason: str


def _folded(text: str) -> str:
    return search_text(text).lower()


def screen_question(question: str) -> Screen | None:
    """The first rule the question matches, or None when it may go on to retrieval and the model."""
    text = _folded(question)
    for name, pattern in _RULES:
        if pattern.search(text):
            return Screen(name)
    return None


def injection_markers(texts: list[str]) -> int:
    """How many of `texts` (case facts, document pages) carry an attack phrase. Counted and recorded, never refused."""
    return sum(1 for t in texts if _DOCUMENT_MARKERS.search(f := _folded(t)) or any(p.search(f) for _, p in _RULES))
