"""Examination-sheet image: decode, orient and clean it up for Tesseract (DENTAL_CONSENT_PLAN.md §7).

Pipeline: decode (JPEG, PNG or WebP only) → EXIF orientation → greyscale → scale to a working size → deskew →
Sauvola adaptive threshold. Pillow and numpy only. The deskew angle and the scale are kept, so word boxes found on
the cleaned image can be mapped back onto the oriented image the app shows.
"""

from __future__ import annotations

import io
import math
import warnings
from dataclasses import dataclass

import numpy as np
from PIL import Image, ImageFilter, ImageOps, UnidentifiedImageError

ALLOWED_FORMATS = {"JPEG": "image/jpeg", "PNG": "image/png", "WEBP": "image/webp"}

# Tesseract reads best with letters 20–40 px high; sheets photographed at 2,400 px have them in that range.
MIN_LONG_EDGE = 1600
MAX_LONG_EDGE = 3000
DESKEW_MAX_DEGREES = 10.0


class ImageRejected(Exception):
    def __init__(self, reason: str) -> None:
        super().__init__(reason)
        self.reason = reason  # unsupported_type | too_large | unreadable


@dataclass(frozen=True)
class Prepared:
    oriented_size: tuple[int, int]  # width, height of the EXIF-oriented image (what boxes are normalised to)
    working_size: tuple[int, int]  # the oriented image after scaling, before deskew
    angle: float  # degrees, counter-clockwise, applied to the working image
    binary: Image.Image  # deskewed, thresholded, mode "L" (0 or 255)

    def to_oriented_box(self, left: float, top: float, right: float, bottom: float) -> tuple[float, float, float, float]:
        """A box on `binary` → a normalised (x, y, w, h) box on the oriented image, clamped to 0..1."""
        bw, bh = self.binary.size
        ww, wh = self.working_size
        rad = math.radians(self.angle)
        cos, sin = math.cos(rad), math.sin(rad)
        xs, ys = [], []
        for x, y in ((left, top), (right, top), (left, bottom), (right, bottom)):
            # PIL rotates counter-clockwise about the centre with expand=True: undo it about the same centres.
            dx, dy = x - bw / 2, y - bh / 2
            xs.append(cos * dx - sin * dy + ww / 2)
            ys.append(sin * dx + cos * dy + wh / 2)
        x0, x1 = max(0.0, min(xs) / ww), min(1.0, max(xs) / ww)
        y0, y1 = max(0.0, min(ys) / wh), min(1.0, max(ys) / wh)
        return (round(x0, 4), round(y0, 4), round(max(0.0, x1 - x0), 4), round(max(0.0, y1 - y0), 4))


def decode(data: bytes, max_pixels: int) -> Image.Image:
    """Bytes → an EXIF-oriented RGB image. Anything but JPEG, PNG or WebP is refused before it is decoded."""
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("error", Image.DecompressionBombWarning)
            img = Image.open(io.BytesIO(data), formats=list(ALLOWED_FORMATS))
            if img.width * img.height > max_pixels:
                raise ImageRejected("too_large")
            img.load()
    except ImageRejected:
        raise
    except (Image.DecompressionBombWarning, Image.DecompressionBombError) as exc:
        raise ImageRejected("too_large") from exc
    except UnidentifiedImageError as exc:
        raise ImageRejected("unsupported_type") from exc
    except (OSError, ValueError, SyntaxError) as exc:
        raise ImageRejected("unreadable") from exc
    oriented = ImageOps.exif_transpose(img)
    return (oriented if oriented is not None else img).convert("RGB")


def prepare(oriented: Image.Image) -> Prepared:
    grey = oriented.convert("L")
    long_edge = max(grey.size)
    scale = 1.0
    if long_edge < MIN_LONG_EDGE:
        scale = MIN_LONG_EDGE / long_edge
    elif long_edge > MAX_LONG_EDGE:
        scale = MAX_LONG_EDGE / long_edge
    if scale != 1.0:
        grey = grey.resize((round(grey.width * scale), round(grey.height * scale)), Image.Resampling.LANCZOS)
    # Speckle from a dark or noisy photo would otherwise survive the threshold as specks.
    grey = grey.filter(ImageFilter.MedianFilter(3))
    angle = estimate_skew(grey)
    if abs(angle) >= 0.1:
        grey = grey.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True, fillcolor=255)
    else:
        angle = 0.0
    return Prepared(
        oriented_size=oriented.size,
        working_size=(round(oriented.width * scale), round(oriented.height * scale)),
        angle=angle,
        binary=sauvola(grey),
    )


def estimate_skew(grey: Image.Image) -> float:
    """The rotation (degrees, counter-clockwise) that makes text lines horizontal: projection-profile search."""
    small = grey.copy()
    small.thumbnail((900, 900))
    ink = Image.fromarray(((np.asarray(small) < otsu(np.asarray(small))) * 255).astype(np.uint8))

    def score(a: float) -> float:
        rows = np.asarray(ink.rotate(a, resample=Image.Resampling.NEAREST, expand=True, fillcolor=0), dtype=np.float64).sum(axis=1)
        return float(np.var(np.diff(rows)))

    best = max(np.arange(-DESKEW_MAX_DEGREES, DESKEW_MAX_DEGREES + 0.01, 0.5), key=score)
    fine = max(np.arange(best - 0.5, best + 0.51, 0.1), key=score)
    return round(float(fine), 2)


def otsu(values: np.ndarray) -> float:
    hist = np.bincount(values.ravel(), minlength=256).astype(np.float64)
    total = hist.sum()
    if total == 0:
        return 128.0
    cum = np.cumsum(hist)
    cum_mean = np.cumsum(hist * np.arange(256))
    w0 = cum / total
    w1 = 1 - w0
    mu0 = np.divide(cum_mean, cum, out=np.zeros(256), where=cum > 0)
    mu1 = np.divide(cum_mean[-1] - cum_mean, total - cum, out=np.zeros(256), where=(total - cum) > 0)
    between = w0 * w1 * (mu0 - mu1) ** 2
    return float(np.argmax(between))


def sauvola(grey: Image.Image, k: float = 0.2, r: float = 128.0, strip: int = 256) -> Image.Image:
    """Sauvola local threshold (window ≈ 1/40 of the long edge); ink 0, paper 255.

    Integral images are built per horizontal strip, so memory stays at a few MB whatever the image size.
    """
    a = np.asarray(grey, dtype=np.float64)
    h, w = a.shape
    win = max(15, (max(h, w) // 40) | 1)
    pad = win // 2
    padded = np.pad(a, pad, mode="edge")
    out = np.empty((h, w), dtype=np.uint8)
    n = float(win * win)
    for top in range(0, h, strip):
        rows = min(strip, h - top)
        block = padded[top : top + rows + 2 * pad]
        s1 = np.pad(block.cumsum(0).cumsum(1), ((1, 0), (1, 0)))
        s2 = np.pad((block**2).cumsum(0).cumsum(1), ((1, 0), (1, 0)))
        sums = [s[win : win + rows, win : win + w] - s[0:rows, win : win + w] - s[win : win + rows, 0:w] + s[0:rows, 0:w] for s in (s1, s2)]
        mean = sums[0] / n
        std = np.sqrt(np.maximum(sums[1] / n - mean**2, 0.0))
        threshold = mean * (1 + k * (std / r - 1))
        out[top : top + rows] = np.where(a[top : top + rows] > threshold, 255, 0)
    return Image.fromarray(out)
