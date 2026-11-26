"""PDF color palettes. Keep in sync with the Dart side —
``nutri_flow/lib/theme/pdf_theme.dart`` — same ids, same hex values. The
`id` is what's stored in `plans.theme` and picks the palette injected into
the rendered PDF's CSS custom properties (see templates/base.html).

Palette is orthogonal to layout: any theme here can be combined with any
design in ``app/layouts.py``. That means no stylesheet may hardcode a brand
color — everything goes through --primary/--secondary/--dark/--soft/--tint.

    primary    the main brand color; headings, rules, badges
    secondary  the lighter end of every gradient, accent dots
    dark       deepest shade; text on soft backgrounds (must pass contrast)
    soft       near-white tint; card and banner fills
    tint       one step deeper than soft; borders, chips, table stripes

Offered vs. kept: the app offers only `OFFERED_THEMES` (the brand colours
first, the default), a small set that fits the brand guide: no blue, white
text on `primary` and `dark` text on `soft` at 4.5:1 or more
(tests/test_pdf_themes.py). The older ids stay here so plans saved with
them still print as they did; they are never offered again.

`nutriflow` is built from the app's own palette (`app/pdf_palettes.py`,
generated), so the brand theme cannot drift from the app: Forest as the
primary (white on the brand green itself is only 1.8:1), the brand green as
the secondary.
"""

from __future__ import annotations

from .pdf_palettes import PALETTE


def _mix(a: str, b: str) -> str:
    """The colour halfway between two #RRGGBB colours."""
    channels = (round((int(a[i : i + 2], 16) + int(b[i : i + 2], 16)) / 2) for i in (1, 3, 5))
    return "#" + "".join(f"{c:02X}" for c in channels)


THEMES: dict[str, dict[str, str]] = {
    # ------------------------------------------------------------ offered
    "nutriflow": {
        "label": "أخضر الهوية",
        "primary": PALETTE["companion"],
        "secondary": PALETTE["accent"],
        "dark": PALETTE["brandDeep"],
        "soft": PALETTE["canvas"],
        "tint": _mix(PALETTE["canvas"], PALETTE["hairline"]),
    },
    "terracotta": {
        "label": "طيني",
        "primary": "#A84A2E",
        "secondary": "#E3936F",
        "dark": "#71301C",
        "soft": "#FBF3EF",
        "tint": "#F2DDD2",
    },
    "amber": {
        "label": "كهرماني",
        "primary": "#8F5F0A",
        "secondary": "#C9A66B",
        "dark": "#5E3E06",
        "soft": "#FBF6EC",
        "tint": "#F1E2C2",
    },
    "berry": {
        "label": "توتي",
        "primary": "#9B2F62",
        "secondary": "#DA7DA6",
        "dark": "#661C40",
        "soft": "#FBF1F5",
        "tint": "#F1D8E3",
    },
    # A green-tinted grey (hue 150), never a blue-grey.
    "graphite": {
        "label": "رمادي",
        "primary": "#45514B",
        "secondary": "#8D9A93",
        "dark": "#27302B",
        "soft": "#F3F5F4",
        "tint": "#DFE5E2",
    },
    # ------------------------------------------- kept for existing plans
    "emerald": {
        "label": "زمردي",
        "primary": "#0F9D75",
        "secondary": "#14B8A6",
        "dark": "#0B6E54",
        "soft": "#ECFDF5",
        "tint": "#D1FAE5",
    },
    "ocean": {
        "label": "محيطي",
        "primary": "#0284C7",
        "secondary": "#38BDF8",
        "dark": "#075985",
        "soft": "#F0F9FF",
        "tint": "#E0F2FE",
    },
    "sunset": {
        "label": "غروب",
        "primary": "#EA580C",
        "secondary": "#F472B6",
        "dark": "#9A3412",
        "soft": "#FFF7ED",
        "tint": "#FFEDD5",
    },
    "orchid": {
        "label": "بنفسجي",
        "primary": "#4F46E5",
        "secondary": "#A855F7",
        "dark": "#3730A3",
        "soft": "#F5F3FF",
        "tint": "#EDE9FE",
    },
    "rose": {
        "label": "وردي",
        "primary": "#E11D48",
        "secondary": "#FB7185",
        "dark": "#9F1239",
        "soft": "#FFF1F2",
        "tint": "#FFE4E6",
    },
    "gold": {
        "label": "ذهبي",
        "primary": "#D97706",
        "secondary": "#FBBF24",
        "dark": "#92400E",
        "soft": "#FFFBEB",
        "tint": "#FEF3C7",
    },
    "sand": {
        "label": "رملي",
        "primary": "#C2643F",
        "secondary": "#E4A57D",
        "dark": "#8A4227",
        "soft": "#FBF4EE",
        "tint": "#F3E0D1",
    },
    "charcoal": {
        "label": "فحمي",
        "primary": "#3F4A5A",
        "secondary": "#7A889B",
        "dark": "#1E2733",
        "soft": "#F4F6F8",
        "tint": "#E3E8EE",
    },
}

# What the app offers, in order: the brand colours first (the default).
OFFERED_THEMES: tuple[str, ...] = ("nutriflow", "terracotta", "amber", "berry", "graphite")

DEFAULT_THEME = "nutriflow"


def get_theme(theme_id: str | None) -> dict[str, str]:
    return THEMES.get(theme_id or DEFAULT_THEME, THEMES[DEFAULT_THEME])
