"""Output schemas v1 (PROJECT1_PLAN.md §5.8).

Two layers: the JSON Schema sent as `output_config.format` (only what structured outputs support: no length or range
keywords, additionalProperties false, every property required), and Pydantic models that add the range and length
checks the schema can't express. A Pydantic failure is retried once, then the run fails as ai_invalid_output.
"""

from __future__ import annotations

import copy
from typing import Any, ClassVar, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

SCHEMA_VERSION = "v2"  # v2: ConsultAnswer.scope; quotes over 300 characters fail verification instead of validation

# The consultant's scope decision (guardrail): anything but in_scope is answered with the app's refusal, not the text.
SCOPES: tuple[str, ...] = ("in_scope", "off_topic", "other_jurisdiction", "system_request")

_DEFS: dict[str, Any] = {
    "cite": {
        "type": "object",
        "additionalProperties": False,
        "required": ["ref", "quote"],
        "properties": {"ref": {"type": "string", "pattern": "^[SD][0-9]{1,3}$"}, "quote": {"type": "string"}},
    },
    "para": {
        "type": "object",
        "additionalProperties": False,
        "required": ["text", "legal_claim", "citations"],
        "properties": {
            "text": {"type": "string"},
            "legal_claim": {"type": "boolean"},
            "citations": {"type": "array", "items": {"$ref": "#/$defs/cite"}},
        },
    },
}

CONSULT_SCHEMA: dict[str, Any] = {
    "type": "object",
    "additionalProperties": False,
    "required": ["scope", "answerable", "answer", "suggest_lawyer", "follow_ups"],
    "properties": {
        "scope": {"type": "string", "enum": list(SCOPES)},
        "answerable": {"type": "boolean"},
        "answer": {"type": "array", "items": {"$ref": "#/$defs/para"}},
        "suggest_lawyer": {"type": "boolean"},
        "follow_ups": {"type": "array", "items": {"type": "string"}},
    },
    "$defs": _DEFS,
}


class _Strict(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class Cite(_Strict):
    ref: str = Field(pattern=r"^[SD][0-9]{1,3}$")
    # Verification caps a valid quote at 300 characters (MAX_QUOTE_CHARS) and asks the repair call to shorten a longer
    # one; only an absurd length fails validation here.
    quote: str = Field(min_length=10, max_length=1200)


class Para(_Strict):
    text: str = Field(min_length=1, max_length=3000)
    legal_claim: bool
    citations: list[Cite]


class ConsultAnswer(_Strict):
    # Required in the JSON schema; the default only keeps older recorded outputs readable.
    scope: Literal["in_scope", "off_topic", "other_jurisdiction", "system_request"] = "in_scope"
    answerable: bool
    answer: list[Para] = Field(min_length=1, max_length=6)
    suggest_lawyer: bool
    follow_ups: list[str] = Field(max_length=3)

    @field_validator("scope", mode="before")
    @classmethod
    def _norm_scope(cls, v: object) -> object:
        return _lower(v)

    @model_validator(mode="after")
    def _out_of_scope_is_unanswerable(self) -> ConsultAnswer:
        if self.out_of_scope:
            self.answerable = False
        return self

    @property
    def out_of_scope(self) -> bool:
        return self.scope != "in_scope"

    @field_validator("follow_ups")
    @classmethod
    def _short_follow_ups(cls, v: list[str]) -> list[str]:
        return [q for q in (s.strip() for s in v) if q][:3]


# --- case analysis ---------------------------------------------------------------------------------------------------

_ITEM_PROPERTIES: dict[str, Any] = {"text": {"type": "string"}, "citations": {"type": "array", "items": {"$ref": "#/$defs/cite"}}}
_ITEM: dict[str, Any] = {"type": "object", "additionalProperties": False, "required": ["text", "citations"], "properties": _ITEM_PROPERTIES}

CASE_ANALYSIS_SCHEMA: dict[str, Any] = {
    "type": "object",
    "additionalProperties": False,
    "required": [
        "position_strength",
        "risk_level",
        "summary",
        "strengths",
        "weaknesses",
        "recommended_actions",
        "missing_information",
        "sources_sufficient",
    ],
    "properties": {
        "position_strength": {"type": "integer", "description": "0-100"},
        "risk_level": {"type": "string", "enum": ["low", "medium", "high"]},
        "summary": {"type": "string"},
        "strengths": {"type": "array", "items": _ITEM},
        "weaknesses": {
            "type": "array",
            "items": {
                **_ITEM,
                "required": ["text", "severity", "citations"],
                "properties": {**_ITEM_PROPERTIES, "severity": {"type": "string", "enum": ["low", "medium", "high"]}},
            },
        },
        "recommended_actions": {
            "type": "array",
            "items": {
                **_ITEM,
                "required": ["text", "urgency", "citations"],
                "properties": {**_ITEM_PROPERTIES, "urgency": {"type": "string", "enum": ["urgent", "before_hearing", "normal"]}},
            },
        },
        "missing_information": {"type": "array", "items": {"type": "string"}},
        "sources_sufficient": {"type": "boolean"},
    },
    "$defs": _DEFS,
}


def _lower(v: object) -> object:
    return v.strip().lower() if isinstance(v, str) else v  # enum casing is not guaranteed by structured outputs


class Item(_Strict):
    text: str = Field(min_length=1, max_length=1500)
    citations: list[Cite]


class Weakness(Item):
    severity: Literal["low", "medium", "high"]

    @field_validator("severity", mode="before")
    @classmethod
    def _norm_severity(cls, v: object) -> object:
        return _lower(v)


class Action(Item):
    urgency: Literal["urgent", "before_hearing", "normal"]

    @field_validator("urgency", mode="before")
    @classmethod
    def _norm_urgency(cls, v: object) -> object:
        return _lower(v)


class CaseAnalysis(_Strict):
    position_strength: int = Field(ge=0, le=100)
    risk_level: Literal["low", "medium", "high"]
    summary: str = Field(min_length=20, max_length=3000)
    strengths: list[Item] = Field(max_length=12)
    weaknesses: list[Weakness] = Field(max_length=12)
    recommended_actions: list[Action] = Field(max_length=12)
    missing_information: list[str] = Field(max_length=12)
    sources_sufficient: bool

    @field_validator("risk_level", mode="before")
    @classmethod
    def _norm_risk_level(cls, v: object) -> object:
        return _lower(v)


# --- draft ------------------------------------------------------------------------------------------------------------

# Response types and the sections each one's draft has, in order. «general» is the original free-form reply (facts,
# defenses, requests); «statement» is the dentist's إفادة, following the template agreed with the client. The other types
# are the case stages (backend CaseStage): each has its own format. Only the إفادة's is the client's; the others are our
# provisional drafts until the client's lawyer reviews them. The settlement stage has no draft (guidance only).
RESPONSE_SECTIONS: dict[str, tuple[str, ...]] = {
    "general": ("facts", "defenses", "requests"),
    "statement": ("facts", "treatment", "complaint_response", "documents"),
    "report_statement": ("facts", "treatment", "complaint_response", "documents"),
    "investigation_statement": ("facts", "treatment", "investigation_answers", "documents"),
    "court_memo": ("facts", "defenses", "requests"),
    "conviction_appeal": ("judgment_summary", "objection_grounds", "requests"),
    "conviction_supreme_court": ("judgment_summary", "objection_grounds", "requests"),
    "violation_objection": ("violation_summary", "objection_grounds", "requests"),
    "discipline_appeal": ("decision_summary", "grievance_grounds", "requests"),
    "discipline_supreme_court": ("decision_summary", "grievance_grounds", "requests"),
    "insurance_claim": ("facts", "coverage", "requests", "documents"),
}
SECTION_ORDER = RESPONSE_SECTIONS["general"]
SECTION_KINDS: tuple[str, ...] = tuple(dict.fromkeys(k for kinds in RESPONSE_SECTIONS.values() for k in kinds))


def draft_schema(response_type: str = "general") -> dict[str, Any]:
    """The draft JSON schema with the section kinds of `response_type` only."""
    schema = copy.deepcopy(DRAFT_SCHEMA)
    schema["properties"]["sections"]["items"]["properties"]["kind"]["enum"] = list(RESPONSE_SECTIONS[response_type])
    return schema


DRAFT_SCHEMA: dict[str, Any] = {
    "type": "object",
    "additionalProperties": False,
    "required": ["title", "addressee", "salutation", "intro", "sections", "closing", "attachments", "unsupported_points"],
    "properties": {
        "title": {"type": "string"},
        "addressee": {"type": "string"},
        "salutation": {"type": "string"},
        "intro": {"$ref": "#/$defs/para"},
        "sections": {
            "type": "array",
            "items": {
                "type": "object",
                "additionalProperties": False,
                "required": ["kind", "heading", "paragraphs"],
                "properties": {
                    "kind": {"type": "string", "enum": list(SECTION_ORDER)},
                    "heading": {"type": "string"},
                    "paragraphs": {"type": "array", "items": {"$ref": "#/$defs/para"}},
                },
            },
        },
        "closing": {"type": "string"},
        "attachments": {"type": "array", "items": {"type": "string"}},
        "unsupported_points": {"type": "array", "items": {"type": "string"}},
    },
    "$defs": _DEFS,
}


class DraftSection(_Strict):
    kind: Literal[
        "facts",
        "defenses",
        "requests",
        "treatment",
        "complaint_response",
        "documents",
        "investigation_answers",
        "judgment_summary",
        "objection_grounds",
        "violation_summary",
        "decision_summary",
        "grievance_grounds",
        "coverage",
    ]
    heading: str = Field(min_length=3, max_length=120)
    paragraphs: list[Para] = Field(min_length=1, max_length=15)

    @field_validator("kind", mode="before")
    @classmethod
    def _norm_kind(cls, v: object) -> object:
        return _lower(v)


class DraftResponse(_Strict):
    ORDER: ClassVar[tuple[str, ...]] = RESPONSE_SECTIONS["general"]

    title: str = Field(min_length=5, max_length=300)
    addressee: str = Field(min_length=3, max_length=400)
    salutation: str = Field(max_length=200)
    intro: Para
    sections: list[DraftSection]
    closing: str = Field(max_length=500)
    attachments: list[str] = Field(max_length=20)
    unsupported_points: list[str] = Field(max_length=20)

    @field_validator("sections")
    @classmethod
    def _sections_in_order(cls, v: list[DraftSection]) -> list[DraftSection]:
        if tuple(s.kind for s in v) != cls.ORDER:
            raise ValueError(f"sections must be {', '.join(cls.ORDER)} in this order")
        return v

    def paragraphs(self) -> list[Para]:
        return [self.intro, *(p for s in self.sections for p in s.paragraphs)]


class StatementDraft(DraftResponse):
    """The dentist's إفادة (response type «statement»)."""

    ORDER: ClassVar[tuple[str, ...]] = RESPONSE_SECTIONS["statement"]


def _draft_model(response_type: str) -> type[DraftResponse]:
    """A DraftResponse whose sections must follow `response_type`'s order."""
    if response_type == "general":
        return DraftResponse
    if response_type == "statement":
        return StatementDraft
    name = "".join(w.title() for w in response_type.split("_")) + "Draft"
    return type(
        name,
        (DraftResponse,),
        {
            "__annotations__": {"ORDER": ClassVar[tuple[str, ...]]},
            "ORDER": RESPONSE_SECTIONS[response_type],
            "__doc__": f"Response type «{response_type}».",
        },
    )


DRAFT_MODELS: dict[str, type[DraftResponse]] = {t: _draft_model(t) for t in RESPONSE_SECTIONS}
