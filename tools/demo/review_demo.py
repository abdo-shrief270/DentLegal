#!/usr/bin/env python3
"""Synthetic demo data for the store review account, through the public API exactly as the Dental Consent app does.

Signs in with the review account, then:
  1. makes sure it owns a review clinic (created once, by name);
  2. adds synthetic patients (re-runs reuse them: a 409 duplicate answers with the existing id);
  3. scans the synthetic exam sheets in tools/demo/samples, so those patients have a kept sheet;
  4. creates consents: one finalised (signed, with its PDF), one awaiting the doctor, one draft.

Draft templates are usable only in a demo clinic. On the first run the clinic is not one yet: the script stops after
the patients and asks for «عرض توضيحي» in the portal (Clinics). Run it again afterwards for the consents.

Every name, ID number and phone number here is invented (synthetic data only). Standard library only.

Environment: DEMO_API (default https://api.dent-legal.com), DEMO_LOGIN, DEMO_PASSWORD.
"""

from __future__ import annotations

import contextlib
import hashlib
import itertools
import json
import os
import struct
import sys
import time
import urllib.error
import urllib.request
import uuid
import zlib
from pathlib import Path

API = os.environ.get("DEMO_API", "https://api.dent-legal.com").rstrip("/") + "/api/v1"
VERSION = "1.1.0 (2)"
CLINIC_NAME = "عيادة المراجعة التجريبية"
SAMPLES = Path(__file__).resolve().parent / "samples"

# Invented people: national IDs 10000xxxxx (valid check digit), mobiles 0500000xxx. The first three match the sample exam sheets.
PATIENTS = [
    {
        "full_name": "سلمى فهد التجريبي",
        "national_id": "1000000115",
        "mobile": "0500000117",
        "age": 34,
        "medical_file_no": "DEMO-1001",
        "sheet": "exam-sheet-1.png",
    },
    {
        "full_name": "خالد سعد التجريبي",
        "national_id": "1000000214",
        "mobile": "0500000125",
        "age": 41,
        "medical_file_no": "DEMO-1002",
        "sheet": "exam-sheet-2.png",
    },
    {
        "full_name": "نورة عبدالله التجريبي",
        "national_id": "1000000313",
        "mobile": "0500000133",
        "age": 27,
        "medical_file_no": "DEMO-1003",
        "sheet": "exam-sheet-3.png",
    },
    {
        "full_name": "فيصل ناصر التجريبي",
        "national_id": "1000000412",
        "mobile": "0500000141",
        "age": 52,
        "medical_file_no": "DEMO-1004",
    },
    {
        "full_name": "ريم ماجد التجريبي",
        "national_id": "1000000511",
        "mobile": "0500000158",
        "age": 19,
        "medical_file_no": "DEMO-1005",
    },
]


class ApiError(Exception):
    def __init__(self, status: int, body: dict):
        self.status, self.body = status, body
        err = body.get("error", {}) if isinstance(body, dict) else {}
        self.code = err.get("code", "")
        super().__init__(f"HTTP {status} {self.code}: {err.get('message', body)}")


class Client:
    def __init__(self) -> None:
        self.token: str | None = None
        self.clinic: str | None = None

    def call(
        self,
        method: str,
        path: str,
        body: dict | None = None,
        files: dict[str, tuple[str, bytes, str]] | None = None,
        fields: dict | None = None,
    ):
        headers = {
            "Accept": "application/json",
            "X-App-Version": VERSION,
            "Accept-Language": "ar",
            # Cloudflare in front of the API refuses Python's default User-Agent (error 1010).
            "User-Agent": "DentalConsent-review-demo/1.0",
        }
        if self.token:
            headers["Authorization"] = f"Bearer {self.token}"
        if self.clinic:
            headers["X-Clinic-Id"] = self.clinic
        data = None
        if files is not None:
            boundary = uuid.uuid4().hex
            parts = []
            for k, v in (fields or {}).items():
                parts.append(
                    f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode()
                )
            for k, (name, content, ctype) in files.items():
                parts.append(
                    f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"; filename="{name}"\r\nContent-Type: {ctype}\r\n\r\n'.encode()
                    + content
                    + b"\r\n"
                )
            data = b"".join(parts) + f"--{boundary}--\r\n".encode()
            headers["Content-Type"] = f"multipart/form-data; boundary={boundary}"
        elif body is not None:
            data = json.dumps(body).encode()
            headers["Content-Type"] = "application/json"
        req = urllib.request.Request(
            API + path, data=data, method=method, headers=headers
        )
        try:
            with urllib.request.urlopen(req, timeout=90) as r:
                raw = r.read()
                return json.loads(raw) if raw else None
        except urllib.error.HTTPError as e:
            raw = e.read()
            try:
                parsed = json.loads(raw)
            except ValueError:
                parsed = {"error": {"message": raw[:200].decode(errors="replace")}}
            raise ApiError(e.code, parsed) from None


def canonical_hash(document: dict) -> str:
    """docs/dental-consent-api.md §11 «Canonical document»: no logo url, sorted keys, no whitespace, SHA-256."""
    doc = json.loads(json.dumps(document))
    logo = (
        ((doc.get("header") or {}).get("clinic") or {}).get("logo")
        if isinstance(doc, dict)
        else None
    )
    if isinstance(logo, dict):
        logo.pop("url", None)
    text = json.dumps(doc, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def signature_png(seed: int, width: int = 1600, height: int = 500) -> bytes:
    """A synthetic signature: a dark zigzag stroke across a white box (no imaging library needed)."""
    px = bytearray(b"\xff" * (width * height))
    points, x = [], int(width * 0.1)
    for i in range(15):
        points.append((x, int(height * (0.25 if (i + seed) % 2 else 0.75)) + seed % 23))
        x += int(width * 0.055)
    for (x0, y0), (x1, y1) in itertools.pairwise(points):
        steps = max(abs(x1 - x0), abs(y1 - y0))
        for s in range(steps + 1):
            cx, cy = x0 + (x1 - x0) * s // steps, y0 + (y1 - y0) * s // steps
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    if 0 <= cy + dy < height and 0 <= cx + dx < width:
                        px[(cy + dy) * width + cx + dx] = 20
    raw = b"".join(
        b"\x00" + bytes(px[r * width : (r + 1) * width]) for r in range(height)
    )

    def chunk(kind: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + kind
            + data
            + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
        )

    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )


def log(msg: str) -> None:
    print(msg, flush=True)


def ensure_clinic(c: Client) -> dict:
    clinics = c.call("GET", "/dc/clinics")["data"]
    for clinic in clinics:
        if clinic["name_ar"] == CLINIC_NAME and clinic.get("my_role") == "owner":
            log(
                f"✓ العيادة موجودة: {CLINIC_NAME} (عرض توضيحي: {'نعم' if clinic['is_demo'] else 'لا'})"
            )
            return clinic
    clinic = c.call(
        "POST",
        "/dc/clinics",
        {
            "name_ar": CLINIC_NAME,
            "name_en": "Review Demo Clinic",
            "city": "الرياض",
            "address": "عنوان تجريبي",
            "phone": "0500000100",
        },
    )["data"]
    log(f"✓ اتعملت العيادة: {CLINIC_NAME}")
    return clinic


def ensure_patients(c: Client) -> list[dict]:
    out = []
    for p in PATIENTS:
        body = {k: v for k, v in p.items() if k != "sheet"} | {
            "mobile_owner": "patient",
            "id_document_checked": True,
        }
        try:
            data = c.call("POST", "/dc/patients", body)["data"]
            log(f"✓ مريض جديد: {p['full_name']}")
        except ApiError as e:
            if e.code not in ("patient_duplicate", "patient_file_no_exists"):
                raise
            data = c.call(
                "GET", f"/dc/patients/{e.body['error']['details']['patient_id']}"
            )["data"]
            log(f"✓ المريض موجود: {p['full_name']}")
        out.append(data | {"_sheet": p.get("sheet")})
    return out


def ensure_exam_sheets(c: Client, patients: list[dict]) -> None:
    for p in patients:
        if not p["_sheet"]:
            continue
        if c.call("GET", f"/dc/patients/{p['id']}/exam-sheets")["data"]:
            log(f"✓ ورقة الفحص موجودة: {p['full_name']}")
            continue
        image = (SAMPLES / p["_sheet"]).read_bytes()
        job = c.call(
            "POST", "/dc/ocr/jobs", files={"image": (p["_sheet"], image, "image/png")}
        )["data"]
        for _ in range(90):
            if job["status"] in ("completed", "failed", "expired", "confirmed"):
                break
            time.sleep(1)
            job = c.call("GET", f"/dc/ocr/jobs/{job['id']}")["data"]
        if job["status"] not in ("completed", "expired"):
            log(
                f"! قراءة ورقة الفحص لـ {p['full_name']} ما خلصتش ({job['status']} {job.get('error_code')}), اتخطّت"
            )
            continue
        c.call(
            "POST",
            f"/dc/ocr/jobs/{job['id']}/confirm",
            {"patient_id": p["id"], "corrected_fields": []},
        )
        log(f"✓ ورقة الفحص اتحفظت مع: {p['full_name']}")


def pick_procedures(c: Client) -> list[dict]:
    """Procedures whose template this clinic can use (drafts only in a demo clinic), by template code."""
    templates = c.call("GET", "/dc/templates?kind=procedure")["data"]
    by_proc = {t["procedure_id"]: t for t in templates if t.get("procedure_id")}
    procs = [p for p in c.call("GET", "/dc/procedures")["data"] if p["id"] in by_proc]
    return sorted(procs, key=lambda p: by_proc[p["id"]]["code"])


def consent_body(patient: dict, procedure: dict) -> dict:
    return {
        "patient_id": patient["id"],
        "kind": "treatment",
        "general_template_id": None,
        "procedures": [
            {
                "procedure_id": procedure["id"],
                "placeholders": {"tooth": "36", "area": "الفك السفلي"},
            }
        ],
        "local_anaesthesia": bool(procedure.get("local_anaesthesia_default")),
        "radiography": bool(procedure.get("radiography_default")),
        "ga_planned": False,
        "is_minor": False,
        "language_layout": "side_by_side",
        "identity_source": "manual",
        "ocr_job_id": None,
        "id_document_checked": True,
    }


def make_consent(
    c: Client, patient: dict, procedure: dict, stage: str, seed: int
) -> None:
    cid = c.call("POST", "/dc/consents", consent_body(patient, procedure))["data"]["id"]
    if stage != "draft":
        c.call("POST", f"/dc/consents/{cid}/preview", {})
        doc = c.call(
            "POST", f"/dc/consents/{cid}/present", {"signatory": {"role": "patient"}}
        )["data"]["document"]
        h = canonical_hash(doc)
        c.call(
            "POST",
            f"/dc/consents/{cid}/review-complete",
            {"revision_no": 1, "document_sha256": h},
        )
        c.call(
            "POST",
            f"/dc/consents/{cid}/signature",
            files={"image": ("signature.png", signature_png(seed), "image/png")},
            fields={"revision_no": 1},
        )
        c.call(
            "POST",
            f"/dc/consents/{cid}/confirm",
            {"revision_no": 1, "document_sha256": h, "agreed": True},
        )
        if stage == "signed":
            c.call(
                "POST",
                f"/dc/consents/{cid}/finalize",
                {"revision_no": 1, "document_sha256": h},
            )
    label = {
        "signed": "موقّع ونهائي",
        "awaiting": "مستني اعتماد الطبيب",
        "draft": "مسودة",
    }[stage]
    log(f"✓ إقرار {label}: {procedure['name_ar']} لـ {patient['full_name']}")


def ensure_consents(c: Client, patients: list[dict]) -> bool:
    if any(p.get("consents_count") for p in patients):
        log("✓ الإقرارات التجريبية موجودة بالفعل، مفيش حاجة تتضاف")
        return True
    procedures = pick_procedures(c)
    if not procedures:
        return False
    plan = [("signed", 0, 0), ("awaiting", 1, 1), ("draft", 2, 2)]
    for stage, pi, ri in plan:
        make_consent(
            c, patients[pi], procedures[ri % len(procedures)], stage, seed=pi + 1
        )
    return True


def main() -> int:
    login, password = (
        os.environ.get("DEMO_LOGIN", ""),
        os.environ.get("DEMO_PASSWORD", ""),
    )
    if not login or not password:
        log("DEMO_LOGIN و DEMO_PASSWORD مطلوبين.")
        return 2
    c = Client()
    session = c.call(
        "POST",
        "/auth/login",
        {
            "login": login,
            "password": password,
            "device": {
                "platform": "android",
                "name": "review-demo script",
                "app_version": VERSION,
            },
        },
    )["data"]
    c.token = session["token"]
    try:
        clinic = ensure_clinic(c)
        c.clinic = clinic["id"]
        patients = ensure_patients(c)
        ensure_exam_sheets(c, patients)
        if not ensure_consents(c, patients):
            log("")
            log("! مفيش قوالب متاحة للعيادة دي لسه.")
            log(
                f"  من الـ portal افتح «العيادات»، اضغط «عرض توضيحي» على «{CLINIC_NAME}»، وشغّل الـ workflow تاني."
            )
            return 3 if not clinic["is_demo"] else 4
        log("")
        log("خلصت. افتح Dental Consent بحساب المراجعة واختار العيادة.")
        return 0
    finally:
        with contextlib.suppress(ApiError, OSError):  # signing out is best effort
            c.call("POST", "/dc/auth/logout")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except ApiError as e:
        print(f"✗ {e}", file=sys.stderr)
        sys.exit(1)
