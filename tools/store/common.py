"""Shared pieces of the store-listing tools: listing config, PNG checks, HTTP transport and secret-safe logging.

The listing of each app lives in ``<app>/store/listing.json`` (see ``tools/store/README.md``). Paths in it are
relative to that file's folder; image entries are glob patterns, so images added later are picked up.
"""

from __future__ import annotations

import datetime
import fnmatch
import glob
import json
import re
import struct
import sys
import urllib.error
import urllib.parse
import urllib.request
from collections.abc import Callable, Iterable
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
APPS = ("mobile", "consent")

# Store limits (characters).
PLAY_TITLE_MAX = 30
PLAY_SHORT_MAX = 80
PLAY_FULL_MAX = 4000
ASC_NAME_MAX = 30
ASC_SUBTITLE_MAX = 30
ASC_KEYWORDS_MAX = 100
ASC_PROMO_MAX = 170
ASC_DESCRIPTION_MAX = 4000
ASC_WHATS_NEW_MAX = 4000

PLAY_IMAGE_TYPES = ("icon", "featureGraphic", "phoneScreenshots", "sevenInchScreenshots", "tenInchScreenshots")

# App Store Connect ScreenshotDisplayType -> accepted pixel sizes (portrait; landscape is the same swapped).
# APP_IPHONE_67 is the 6.9"/6.7" slot (1320×2868 iPhone 16/17 Pro Max, 1290×2796, 1260×2736);
# APP_IPAD_PRO_3GEN_129 is the 13" iPad slot (2064×2752 M4, 2048×2732).
ASC_DISPLAY_SIZES: dict[str, set[tuple[int, int]]] = {
    "APP_IPHONE_67": {(1320, 2868), (1290, 2796), (1260, 2736)},
    "APP_IPHONE_65": {(1242, 2688), (1284, 2778)},
    "APP_IPAD_PRO_3GEN_129": {(2064, 2752), (2048, 2732)},
}
ASC_SCREENSHOTS_MAX = 10
PLAY_SCREENSHOTS_MAX = 8

# Age-rating declaration (App Store Connect AgeRatingDeclarationUpdateRequest, the 2025 questionnaire).
AGE_RATING_LEVELS = ("NONE", "INFREQUENT_OR_MILD", "FREQUENT_OR_INTENSE", "INFREQUENT", "FREQUENT")
AGE_RATING_LEVEL_FIELDS = (
    "alcoholTobaccoOrDrugUseOrReferences",
    "contests",
    "gamblingSimulated",
    "gunsOrOtherWeapons",
    "horrorOrFearThemes",
    "matureOrSuggestiveThemes",
    "medicalOrTreatmentInformation",
    "profanityOrCrudeHumor",
    "sexualContentGraphicAndNudity",
    "sexualContentOrNudity",
    "violenceCartoonOrFantasy",
    "violenceRealistic",
    "violenceRealisticProlongedGraphicOrSadistic",
)
AGE_RATING_BOOL_FIELDS = (
    "advertising",
    "ageAssurance",
    "datingAndRelationships",
    "gambling",
    "healthOrWellnessTopics",
    "lootBox",
    "messagingAndChat",
    "parentalControls",
    "sharedLocation",
    "socialMedia",
    "socialMediaAgeRestricted",
    "unrestrictedWebAccess",
    "userGeneratedContent",
)
AGE_RATING_OVERRIDE_FIELD = "ageRatingOverrideV2"
CONTENT_RIGHTS = ("DOES_NOT_USE_THIRD_PARTY_CONTENT", "USES_THIRD_PARTY_CONTENT")
AGE_RATING_OVERRIDES = ("NONE", "NINE_PLUS", "THIRTEEN_PLUS", "SIXTEEN_PLUS", "EIGHTEEN_PLUS", "UNRATED")


class StoreError(Exception):
    """A configuration or API problem the run stops on. The message is safe to print."""


# --------------------------------------------------------------------------------------------------------------------
# Output that never shows a secret
# --------------------------------------------------------------------------------------------------------------------


class Log:
    """Prints progress lines, replacing every registered secret value by ``***`` (defence in depth: callers already
    print field names only, never values of review details, tokens or keys)."""

    def __init__(self, out: Callable[[str], None] | None = None) -> None:
        self._out = out or (lambda s: print(s, flush=True))
        self._secrets: list[str] = []
        self.warnings: list[str] = []

    def secret(self, *values: str | None) -> None:
        for v in values:
            if v and len(v) >= 4 and v not in self._secrets:
                self._secrets.append(v)
                # A multi-line secret (a private key) must not leak line by line either.
                for line in v.splitlines():
                    line = line.strip()
                    if len(line) >= 8 and line not in self._secrets:
                        self._secrets.append(line)
        self._secrets.sort(key=len, reverse=True)

    def redact(self, text: str) -> str:
        for s in self._secrets:
            text = text.replace(s, "***")
        return text

    def info(self, text: str) -> None:
        self._out(self.redact(text))

    def warn(self, text: str) -> None:
        text = self.redact(text)
        self.warnings.append(text)
        self._out(f"::warning::{text}")


# --------------------------------------------------------------------------------------------------------------------
# PNG size (stdlib only)
# --------------------------------------------------------------------------------------------------------------------


def png_size(path: Path) -> tuple[int, int]:
    """Width and height from the PNG IHDR chunk."""
    with path.open("rb") as f:
        head = f.read(24)
    if len(head) < 24 or head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
        raise StoreError(f"{_rel(path)} is not a PNG file")
    width, height = struct.unpack(">II", head[16:24])
    return int(width), int(height)


def check_play_image(image_type: str, path: Path) -> None:
    w, h = png_size(path)
    if image_type == "icon":
        ok, rule = (w, h) == (512, 512), "512×512"
    elif image_type == "featureGraphic":
        ok, rule = (w, h) == (1024, 500), "1024×500"
    else:
        short, long_ = sorted((w, h))
        ok = short >= 320 and long_ <= 3840 and long_ <= 2 * short
        rule = "each side 320–3840 px, the long side at most twice the short one"
    if not ok:
        raise StoreError(f"{_rel(path)} is {w}×{h}; Google Play {image_type} needs {rule}")
    if path.stat().st_size > 8 * 1024 * 1024:
        raise StoreError(f"{_rel(path)} is over 8 MB, Google Play's limit for listing images")


def check_asc_screenshot(display_type: str, path: Path) -> None:
    sizes = ASC_DISPLAY_SIZES.get(display_type)
    if sizes is None:
        raise StoreError(f"unknown screenshot display type {display_type} (known: {', '.join(ASC_DISPLAY_SIZES)})")
    w, h = png_size(path)
    if (w, h) not in sizes and (h, w) not in sizes:
        accepted = ", ".join(f"{a}×{b}" for a, b in sorted(sizes))
        raise StoreError(f"{_rel(path)} is {w}×{h}; {display_type} accepts {accepted} (or landscape)")


# --------------------------------------------------------------------------------------------------------------------
# Listing config
# --------------------------------------------------------------------------------------------------------------------


@dataclass
class PlayListing:
    package: str
    language: str
    title: str
    short_description: str
    full_description: str
    contact_website: str
    images: dict[str, list[str]]  # imageType -> glob patterns
    images_ai_generated: bool = False


@dataclass
class AscListing:
    bundle_id: str
    locale: str
    name: str
    subtitle: str
    primary_category: str
    privacy_policy_url: str
    description: str
    keywords: str
    promotional_text: str
    support_url: str
    marketing_url: str
    age_rating: dict[str, Any]
    screenshots: dict[str, list[str]]  # display type -> glob patterns
    content_rights: str = ""  # apps.contentRightsDeclaration; empty = leave as is
    copyright: str = ""  # appStoreVersions.copyright ("{year}" becomes the current year); empty = leave as is


@dataclass
class Listing:
    app: str
    base: Path  # the folder holding listing.json
    version: str  # x.y.z from pubspec.yaml
    play: PlayListing
    asc: AscListing
    notes: list[str] = field(default_factory=list)

    def files(self, patterns: Iterable[str]) -> list[Path]:
        """Files matching the patterns, in order: patterns in the given order, matches of each sorted naturally
        (screenshot-2 before screenshot-10). A file matched twice is listed once."""
        seen: list[Path] = []
        for pattern in patterns:
            if glob.has_magic(pattern):
                matches = [Path(p) for p in glob.glob(str(self.base / pattern))]
            else:
                matches = [self.base / pattern] if (self.base / pattern).is_file() else []
            for p in sorted(matches, key=_natural_key):
                if p not in seen:
                    seen.append(p)
        return seen


def _natural_key(path: Path) -> list[Any]:
    return [int(t) if t.isdigit() else t for t in re.split(r"(\d+)", path.name)]


def _rel(path: Path) -> str:
    try:
        return str(path.resolve().relative_to(REPO_ROOT))
    except ValueError:
        return str(path)


def _req(d: dict[str, Any], key: str, where: str) -> Any:
    if key not in d or d[key] in (None, ""):
        raise StoreError(f"{where}: missing {key!r}")
    return d[key]


def _text_file(base: Path, rel: str, where: str) -> str:
    p = base / rel
    if not p.is_file():
        raise StoreError(f"{where}: file {_rel(p)} not found")
    return p.read_text(encoding="utf-8").strip()


def _max(value: str, limit: int, label: str) -> None:
    if len(value) > limit:
        raise StoreError(f"{label} is {len(value)} characters; the limit is {limit}")


def pubspec_version(app_dir: Path) -> str:
    text = (app_dir / "pubspec.yaml").read_text(encoding="utf-8")
    m = re.search(r"^version:\s*(\d+\.\d+\.\d+)", text, re.MULTILINE)
    if not m:
        raise StoreError(f"no 'version: x.y.z' line in {_rel(app_dir / 'pubspec.yaml')}")
    return m.group(1)


def load_listing(app: str, root: Path = REPO_ROOT) -> Listing:
    if app not in APPS:
        raise StoreError(f"unknown app {app!r}; use one of {', '.join(APPS)}")
    folder = root / "apps" / app
    base = folder / "store"
    path = base / "listing.json"
    if not path.is_file():
        raise StoreError(f"{_rel(path)} not found")
    raw = json.loads(path.read_text(encoding="utf-8"))
    return parse_listing(app, base, raw, pubspec_version(folder))


def parse_listing(app: str, base: Path, raw: dict[str, Any], version: str) -> Listing:
    gp = _req(raw, "google_play", "listing.json")
    ap = _req(raw, "app_store", "listing.json")

    play = PlayListing(
        package=_req(gp, "package", "google_play"),
        language=_req(gp, "language", "google_play"),
        title=_req(gp, "title", "google_play"),
        short_description=_req(gp, "short_description", "google_play"),
        full_description=_text_file(base, _req(gp, "full_description_file", "google_play"), "google_play"),
        contact_website=_req(gp, "contact_website", "google_play"),
        images={k: list(v) for k, v in (gp.get("images") or {}).items()},
        images_ai_generated=bool(gp.get("images_ai_generated", False)),
    )
    _max(play.title, PLAY_TITLE_MAX, "Google Play title")
    _max(play.short_description, PLAY_SHORT_MAX, "Google Play short description")
    _max(play.full_description, PLAY_FULL_MAX, "Google Play full description")
    for t in play.images:
        if t not in PLAY_IMAGE_TYPES:
            raise StoreError(f"google_play.images: unknown image type {t!r} (use {', '.join(PLAY_IMAGE_TYPES)})")

    loc_file = _req(ap, "version_localization_file", "app_store")
    loc_path = base / loc_file
    if not loc_path.is_file():
        raise StoreError(f"app_store: file {_rel(loc_path)} not found")
    loc = json.loads(loc_path.read_text(encoding="utf-8"))
    locale = _req(ap, "locale", "app_store")
    if loc.get("locale", locale) != locale:
        raise StoreError(f"{_rel(loc_path)} is for locale {loc.get('locale')}, listing.json says {locale}")

    asc = AscListing(
        bundle_id=_req(ap, "bundle_id", "app_store"),
        locale=locale,
        name=_req(ap, "name", "app_store"),
        subtitle=ap.get("subtitle", ""),
        primary_category=_req(ap, "primary_category", "app_store"),
        privacy_policy_url=_req(ap, "privacy_policy_url", "app_store"),
        description=_text_file(base, _req(ap, "description_file", "app_store"), "app_store"),
        keywords=loc.get("keywords", ""),
        promotional_text=loc.get("promotional_text", ""),
        support_url=_req(loc, "support_url", _rel(loc_path)),
        marketing_url=loc.get("marketing_url", ""),
        age_rating=dict(_req(ap, "age_rating", "app_store")),
        screenshots={k: list(v) for k, v in (ap.get("screenshots") or {}).items()},
        content_rights=ap.get("content_rights_declaration", ""),
        copyright=str(ap.get("copyright", "")).replace("{year}", str(datetime.date.today().year)).strip(),
    )
    if asc.content_rights not in ("", *CONTENT_RIGHTS):
        raise StoreError(f"app_store.content_rights_declaration must be one of {', '.join(CONTENT_RIGHTS)}")
    _max(asc.name, ASC_NAME_MAX, "App Store name")
    _max(asc.subtitle, ASC_SUBTITLE_MAX, "App Store subtitle")
    _max(asc.keywords, ASC_KEYWORDS_MAX, "App Store keywords")
    _max(asc.promotional_text, ASC_PROMO_MAX, "App Store promotional text")
    _max(asc.description, ASC_DESCRIPTION_MAX, "App Store description")
    if not re.fullmatch(r"[A-Z_]+", asc.primary_category):
        raise StoreError(f"app_store.primary_category {asc.primary_category!r} is not an App Store category id (e.g. BUSINESS)")
    for t in asc.screenshots:
        if t not in ASC_DISPLAY_SIZES:
            raise StoreError(f"app_store.screenshots: unknown display type {t!r} (use {', '.join(ASC_DISPLAY_SIZES)})")
    validate_age_rating(asc.age_rating)
    for url in (asc.privacy_policy_url, asc.support_url, play.contact_website, *([asc.marketing_url] if asc.marketing_url else [])):
        if not url.startswith("https://"):
            raise StoreError(f"URL {url!r} must start with https://")

    return Listing(app=app, base=base, version=version, play=play, asc=asc, notes=list(raw.get("notes") or []))


def validate_age_rating(decl: dict[str, Any]) -> None:
    known = {*AGE_RATING_LEVEL_FIELDS, *AGE_RATING_BOOL_FIELDS, AGE_RATING_OVERRIDE_FIELD}
    for key, value in decl.items():
        if key not in known:
            raise StoreError(f"app_store.age_rating: unknown attribute {key!r}")
        if key in AGE_RATING_LEVEL_FIELDS and value not in AGE_RATING_LEVELS:
            raise StoreError(f"app_store.age_rating.{key}: {value!r} is not one of {', '.join(AGE_RATING_LEVELS)}")
        if key in AGE_RATING_BOOL_FIELDS and not isinstance(value, bool):
            raise StoreError(f"app_store.age_rating.{key}: must be true or false")
        if key == AGE_RATING_OVERRIDE_FIELD and value not in AGE_RATING_OVERRIDES:
            raise StoreError(f"app_store.age_rating.{key}: {value!r} is not one of {', '.join(AGE_RATING_OVERRIDES)}")
    missing = [k for k in (*AGE_RATING_LEVEL_FIELDS, *AGE_RATING_BOOL_FIELDS) if k not in decl]
    if missing:
        raise StoreError(f"app_store.age_rating: answer every question; missing {', '.join(missing)}")


def resolve_groups(
    listing: Listing,
    groups: dict[str, list[str]],
    check: Callable[[str, Path], None],
    store: str,
    log: Log,
    strict: bool,
    max_files: int,
) -> dict[str, list[Path]]:
    """Image groups that have files, each file checked. A group with no files is skipped with a warning (an error
    with ``strict``), so the store keeps what it has for it."""
    out: dict[str, list[Path]] = {}
    for group, patterns in groups.items():
        if not patterns:
            continue
        files = listing.files(patterns)
        if not files:
            msg = f"{store}: no files for {group} ({', '.join(patterns)}); the store keeps its current images for it"
            if strict:
                raise StoreError(msg)
            log.warn(msg)
            continue
        if len(files) > max_files:
            raise StoreError(f"{store}: {len(files)} files for {group}; the limit is {max_files}")
        for f in files:
            check(group, f)
        out[group] = files
    return out


# --------------------------------------------------------------------------------------------------------------------
# HTTP
# --------------------------------------------------------------------------------------------------------------------


@dataclass
class Response:
    status: int
    body: bytes
    headers: dict[str, str] = field(default_factory=dict)

    def json(self) -> Any:
        return json.loads(self.body) if self.body else None


class Transport:
    """One HTTP exchange. The real one uses urllib; tests and dry runs substitute their own."""

    def request(self, method: str, url: str, *, headers: dict[str, str] | None = None, body: bytes | None = None) -> Response:
        req = urllib.request.Request(url, data=body, method=method, headers=headers or {})  # noqa: S310 (https only)
        if not url.startswith("https://"):
            raise StoreError(f"refusing a non-HTTPS request to {url_host(url)}")
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:  # noqa: S310
                return Response(resp.status, resp.read(), dict(resp.headers.items()))
        except urllib.error.HTTPError as e:
            return Response(e.code, e.read(), dict(e.headers.items()) if e.headers else {})


def url_host(url: str) -> str:
    m = re.match(r"https?://([^/?#]+)", url)
    return m.group(1) if m else "?"


def url_path(url: str) -> str:
    """The URL without its host, keeping only known harmless query parameters (upload URLs carry signatures)."""
    parts = urllib.parse.urlsplit(url)
    path = parts.path or "/"
    shown = [
        f"{k}={v}"
        for k, v in urllib.parse.parse_qsl(parts.query)
        if fnmatch.fnmatch(k, "filter*") or k in ("limit", "uploadType", "changesNotSentForReview")
    ]
    return path + ("?" + "&".join(shown) if shown else "")


def body_fields(payload: Any) -> str:
    """Names of the attributes/relationships a JSON body sets, never their values."""
    if not isinstance(payload, dict):
        return ""
    data = payload.get("data", payload)
    names: list[str] = []
    if isinstance(data, dict):
        names += list((data.get("attributes") or {}).keys())
        names += [f"→{k}" for k in (data.get("relationships") or {})]
        if "attributes" not in data and "relationships" not in data and "type" not in data:
            names += list(data.keys())
    elif isinstance(data, list):
        names.append(f"[{len(data)} items]")
    return ", ".join(names)


def exit_on_error(fn: Callable[[], int], log: Log) -> int:
    try:
        return fn()
    except StoreError as e:
        print(f"::error::{log.redact(str(e))}", file=sys.stderr, flush=True)
        return 1
