"""The PDF colours (app/themes.py): the brand theme is the app's palette,
the offered set fits the brand guide (no blue, readable text, clearly
different colours), and every older id still prints."""

import colorsys
import math
import re

import pytest

from app.pdf_palettes import PALETTE
from app.themes import DEFAULT_THEME, OFFERED_THEMES, THEMES, get_theme

HEX = re.compile(r"^#[0-9A-F]{6}$")
ROLES = ("primary", "secondary", "dark", "soft", "tint")
LEGACY = ("emerald", "ocean", "sunset", "orchid", "rose", "gold", "sand", "charcoal")
MACROS = ("protein", "carbs", "fat", "fiber")


def _rgb(hex_: str) -> tuple[float, float, float]:
    return tuple(int(hex_[i : i + 2], 16) / 255 for i in (1, 3, 5))


def _luminance(hex_: str) -> float:
    def lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = map(lin, _rgb(hex_))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a: str, b: str) -> float:
    hi, lo = sorted((_luminance(a), _luminance(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def is_blue(hex_: str) -> bool:
    """The app's rule (nutri_flow/test/theme/brand_test.dart, _isBlue): a
    hue over 180 and up to 300 degrees, unless the colour is a neutral
    grey (channel spread under 1.5 of 255)."""
    channels = _rgb(hex_)
    spread = (max(channels) - min(channels)) * 255
    hue = colorsys.rgb_to_hls(*channels)[0] * 360
    return spread >= 1.5 and 180 < hue <= 300


def _lab(hex_: str) -> tuple[float, float, float]:
    def lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = map(lin, _rgb(hex_))
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883

    def f(t: float) -> float:
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116

    return 116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))


def distance(a: str, b: str) -> float:
    """CIE76 colour difference; above ~10 two swatches read as different
    colours at a glance, the offered set keeps 20."""
    return math.dist(_lab(a), _lab(b))


# ------------------------------------------------------------------ brand


def test_the_brand_theme_is_the_apps_palette():
    t = THEMES["nutriflow"]
    assert t["primary"] == PALETTE["companion"] == "#1A7053"
    assert t["secondary"] == PALETTE["accent"] == "#2FD8A0"
    assert t["dark"] == PALETTE["brandDeep"]
    assert t["soft"] == PALETTE["canvas"]
    # Halfway between canvas and hairline.
    assert t["tint"] == "#DCE8E2"
    assert _luminance(PALETTE["canvas"]) > _luminance(t["tint"]) > _luminance(PALETTE["hairline"])


def test_the_brand_theme_is_the_default_and_offered_first():
    assert DEFAULT_THEME == "nutriflow"
    assert OFFERED_THEMES[0] == DEFAULT_THEME
    assert get_theme(None) is THEMES["nutriflow"]
    assert get_theme("") is THEMES["nutriflow"]
    assert get_theme("no-such-colour") is THEMES["nutriflow"]


# ---------------------------------------------------------------- offered


def test_the_offered_set():
    assert OFFERED_THEMES == ("nutriflow", "terracotta", "amber", "berry", "graphite")
    assert len(set(OFFERED_THEMES)) == len(OFFERED_THEMES)
    assert not set(OFFERED_THEMES) & set(LEGACY)


@pytest.mark.parametrize("theme_id", OFFERED_THEMES)
def test_an_offered_colour_fits_the_brand(theme_id):
    t = THEMES[theme_id]
    assert set(t) == {"label", *ROLES}
    assert t["label"].strip()
    for role in ROLES:
        assert HEX.match(t[role]), (role, t[role])
        assert not is_blue(t[role]), (role, t[role])
    assert contrast("#FFFFFF", t["primary"]) >= 4.5
    assert contrast(t["dark"], t["soft"]) >= 4.5
    assert contrast(t["dark"], t["tint"]) >= 4.5
    # soft is the lightest fill, tint one step deeper.
    assert _luminance(t["soft"]) > _luminance(t["tint"]) > _luminance(t["primary"])


def test_the_offered_colours_are_clearly_different():
    primaries = {t: THEMES[t]["primary"] for t in OFFERED_THEMES}
    for a in OFFERED_THEMES:
        for b in OFFERED_THEMES:
            if a < b:
                assert distance(primaries[a], primaries[b]) >= 20, (a, b)
        # ...and from the macro colours the designs print beside them,
        # accent included: a macro ring next to an accent of the same hue
        # would not say which is which.
        for macro in MACROS:
            for role in ("primary", "secondary"):
                assert distance(THEMES[a][role], PALETTE[macro]) >= 20, (a, role, macro)


def test_graphite_is_a_green_grey_not_a_blue_grey():
    for role in ROLES:
        r, g, b = _rgb(THEMES["graphite"][role])
        assert g >= r and g >= b, role


# ----------------------------------------------------------------- legacy


@pytest.mark.parametrize("theme_id", LEGACY)
def test_an_older_id_still_prints_as_it_did(theme_id):
    assert get_theme(theme_id) is THEMES[theme_id]
    assert get_theme(theme_id)["primary"] != THEMES[DEFAULT_THEME]["primary"]


def test_every_theme_is_offered_or_legacy():
    assert set(THEMES) == set(OFFERED_THEMES) | set(LEGACY)
