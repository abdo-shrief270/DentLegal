import json

import pytest

from common import Log, StoreError, check_asc_screenshot, check_play_image, load_listing, png_size, resolve_groups
from helpers import make_app, write_png


@pytest.mark.parametrize("app", ["mobile", "consent"])
def test_repo_listings_are_valid(app):
    listing = load_listing(app)
    assert listing.play.language == "ar"
    assert listing.asc.locale == "ar-SA"
    assert listing.asc.privacy_policy_url == "https://dent-legal.com/privacy"
    assert listing.asc.primary_category == "BUSINESS"
    assert listing.play.package == listing.asc.bundle_id
    # Every image in the repo that matches has the size its store needs.
    for group, patterns in listing.play.images.items():
        for f in listing.files(patterns):
            check_play_image(group, f)
    for group, patterns in listing.asc.screenshots.items():
        for f in listing.files(patterns):
            check_asc_screenshot(group, f)


def test_texts_come_from_the_shared_files(tmp_path):
    make_app(tmp_path)
    listing = load_listing("mobile", root=tmp_path)
    assert listing.play.full_description == listing.asc.description == "وصف تجريبي للتطبيق."
    assert listing.asc.keywords == "تجربة,اختبار"
    assert listing.version == "1.2.3"


@pytest.mark.parametrize(
    ("section", "key", "limit", "label"),
    [
        ("google_play", "title", 30, "Google Play title"),
        ("google_play", "short_description", 80, "Google Play short description"),
        ("app_store", "subtitle", 30, "App Store subtitle"),
        ("app_store", "name", 30, "App Store name"),
    ],
)
def test_length_limits_on_listing_fields(tmp_path, section, key, limit, label):
    make_app(tmp_path, listing={section: {key: "ب" * limit}})
    load_listing("mobile", root=tmp_path)
    make_app(tmp_path, listing={section: {key: "ب" * (limit + 1)}})
    with pytest.raises(StoreError, match=label):
        load_listing("mobile", root=tmp_path)


@pytest.mark.parametrize(
    ("key", "limit", "label"), [("keywords", 100, "App Store keywords"), ("promotional_text", 170, "App Store promotional text")]
)
def test_length_limits_on_localization_file(tmp_path, key, limit, label):
    make_app(tmp_path, localization={key: "ك" * limit})
    load_listing("mobile", root=tmp_path)
    make_app(tmp_path, localization={key: "ك" * (limit + 1)})
    with pytest.raises(StoreError, match=label):
        load_listing("mobile", root=tmp_path)


def test_full_description_limit(tmp_path):
    store = make_app(tmp_path)
    (store / "google-play" / "full-description-ar.txt").write_text("و" * 4001, encoding="utf-8")
    with pytest.raises(StoreError, match="full description is 4001"):
        load_listing("mobile", root=tmp_path)


def test_age_rating_is_checked(tmp_path):
    store = make_app(tmp_path)
    data = json.loads((store / "listing.json").read_text(encoding="utf-8"))

    data["app_store"]["age_rating"]["violenceRealistic"] = "SOMETIMES"
    (store / "listing.json").write_text(json.dumps(data), encoding="utf-8")
    with pytest.raises(StoreError, match="violenceRealistic"):
        load_listing("mobile", root=tmp_path)

    data["app_store"]["age_rating"]["violenceRealistic"] = "NONE"
    data["app_store"]["age_rating"]["seventeenPlus"] = False  # the pre-2025 attribute
    (store / "listing.json").write_text(json.dumps(data), encoding="utf-8")
    with pytest.raises(StoreError, match="unknown attribute 'seventeenPlus'"):
        load_listing("mobile", root=tmp_path)

    del data["app_store"]["age_rating"]["seventeenPlus"]
    del data["app_store"]["age_rating"]["messagingAndChat"]
    (store / "listing.json").write_text(json.dumps(data), encoding="utf-8")
    with pytest.raises(StoreError, match="missing messagingAndChat"):
        load_listing("mobile", root=tmp_path)


def test_unknown_groups_and_bad_urls(tmp_path):
    make_app(tmp_path, listing={"google_play": {"images": {"wallpaper": ["x.png"]}}})
    with pytest.raises(StoreError, match="unknown image type 'wallpaper'"):
        load_listing("mobile", root=tmp_path)
    make_app(tmp_path, listing={"app_store": {"screenshots": {"APP_IPHONE_99": ["x.png"]}}})
    with pytest.raises(StoreError, match="unknown display type"):
        load_listing("mobile", root=tmp_path)
    make_app(tmp_path, listing={"app_store": {"privacy_policy_url": "http://example.test/privacy"}})
    with pytest.raises(StoreError, match="https://"):
        load_listing("mobile", root=tmp_path)


def test_png_size_reads_ihdr(tmp_path):
    assert png_size(write_png(tmp_path / "a.png", 1320, 2868)) == (1320, 2868)
    (tmp_path / "b.png").write_bytes(b"GIF89a" + b"\x00" * 30)
    with pytest.raises(StoreError, match="not a PNG"):
        png_size(tmp_path / "b.png")


def test_image_sizes_are_enforced(tmp_path):
    check_play_image("featureGraphic", write_png(tmp_path / "f.png", 1024, 500))
    with pytest.raises(StoreError, match="1024×500"):
        check_play_image("featureGraphic", write_png(tmp_path / "g.png", 1000, 500))
    check_play_image("phoneScreenshots", write_png(tmp_path / "p.png", 1080, 1920))
    with pytest.raises(StoreError, match="twice"):
        check_play_image("phoneScreenshots", write_png(tmp_path / "q.png", 500, 1200))
    with pytest.raises(StoreError, match="512×512"):
        check_play_image("icon", write_png(tmp_path / "i.png", 1024, 1024))

    check_asc_screenshot("APP_IPHONE_67", write_png(tmp_path / "s.png", 1320, 2868))
    check_asc_screenshot("APP_IPHONE_67", write_png(tmp_path / "l.png", 2796, 1290))  # landscape
    check_asc_screenshot("APP_IPAD_PRO_3GEN_129", write_png(tmp_path / "ipad.png", 2064, 2752))
    with pytest.raises(StoreError, match="APP_IPHONE_67 accepts"):
        check_asc_screenshot("APP_IPHONE_67", write_png(tmp_path / "w.png", 1080, 1920))


def test_files_are_globbed_in_natural_order(tmp_path):
    store = make_app(tmp_path)
    for n in (10, 2, 1):
        write_png(store / "google-play" / f"screenshot-{n}-x.png", 1080, 1920)
    listing = load_listing("mobile", root=tmp_path)
    names = [p.name for p in listing.files(["google-play/screenshot-*.png"])]
    assert names == ["screenshot-1-x.png", "screenshot-2-x.png", "screenshot-10-x.png"]


def test_missing_group_is_skipped_or_strict(tmp_path):
    store = make_app(tmp_path)
    write_png(store / "google-play" / "screenshot-1.png", 1080, 1920)
    listing = load_listing("mobile", root=tmp_path)
    out = []
    log = Log(out.append)
    groups = resolve_groups(listing, listing.play.images, check_play_image, "Google Play", log, strict=False, max_files=8)
    assert list(groups) == ["phoneScreenshots"]
    assert any("featureGraphic" in w for w in log.warnings)
    assert any("tenInchScreenshots" in w for w in log.warnings)
    with pytest.raises(StoreError, match="no files for featureGraphic"):
        resolve_groups(listing, listing.play.images, check_play_image, "Google Play", Log(out.append), strict=True, max_files=8)


def test_wrong_size_in_a_group_is_refused(tmp_path):
    store = make_app(tmp_path)
    write_png(store / "app-store" / "iphone-69-1.png", 1080, 1920)
    listing = load_listing("mobile", root=tmp_path)
    with pytest.raises(StoreError, match=r"iphone-69-1\.png is 1080×1920"):
        resolve_groups(listing, listing.asc.screenshots, check_asc_screenshot, "App Store", Log(lambda s: None), strict=False, max_files=10)


def test_log_redacts_secrets():
    out = []
    log = Log(out.append)
    log.secret("p@ss-w0rd-123", "-----BEGIN PRIVATE KEY-----\nMIIEvQIBADANBgkqhkiG9w0BAQEFAASC\n-----END PRIVATE KEY-----")
    log.info("value p@ss-w0rd-123 and MIIEvQIBADANBgkqhkiG9w0BAQEFAASC")
    assert "p@ss" not in out[0]
    assert "MIIEvQ" not in out[0]
