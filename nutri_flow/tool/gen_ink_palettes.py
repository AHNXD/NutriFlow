"""Generates lib/ui_v2/theme/ink_palettes.dart from four seed colours per
palette (brand, accent, paper, ink) plus macro and danger hues.

Every other slot is derived, and every text colour is *solved*: its
lightness moves (hue and saturation kept) until it reaches the target
contrast against every background it is drawn on. The script fails if any
pair cannot be solved, so the output is AA by construction; the Dart test
test/ui_v2/ink_contrast_test.dart re-checks the result.

    python3 tool/gen_ink_palettes.py > lib/ui_v2/theme/ink_palettes.dart
    python3 tool/gen_ink_palettes.py --python > ../NutriFlow-backend/app/pdf_palettes.py
"""

from __future__ import annotations

import colorsys
import sys

AA = 4.51  # ratios are measured on the final 8-bit hex, so this is exact


def rgb(h: str) -> tuple[float, float, float]:
    h = h.lstrip("#")
    return tuple(int(h[i : i + 2], 16) / 255 for i in (0, 2, 4))  # type: ignore


def hexs(c: tuple[float, float, float]) -> str:
    return "#%02X%02X%02X" % tuple(round(max(0, min(1, x)) * 255) for x in c)


def lum(h: str) -> float:
    def f(c: float) -> float:
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = rgb(h)
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)


def cr(a: str, b: str) -> float:
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def hls(h: str) -> tuple[float, float, float]:
    return colorsys.rgb_to_hls(*rgb(h))


def with_l(h: str, l: float, s: float | None = None) -> str:
    hh, _, ss = hls(h)
    return hexs(colorsys.hls_to_rgb(hh, max(0.0, min(1.0, l)), ss if s is None else s))


def shift(h: str, dl: float) -> str:
    _, l, _ = hls(h)
    return with_l(h, l + dl)


def mix(a: str, b: str, t: float) -> str:
    """t=0 → a, t=1 → b."""
    ra, rb = rgb(a), rgb(b)
    return hexs(tuple(x + (y - x) * t for x, y in zip(ra, rb)))  # type: ignore


def solve(h: str, bgs: list[str], target: float = AA, prefer: str | None = None) -> str | None:
    """Moves `h`'s lightness until it reaches `target` against every bg.
    Tries the direction away from the backgrounds first."""
    _, l0, _ = hls(h)
    if all(cr(h, b) >= target for b in bgs):
        return h
    bg_l = sum(hls(b)[1] for b in bgs) / len(bgs)
    dirs = [1, -1] if (prefer == "up" or (prefer is None and bg_l < 0.5)) else [-1, 1]
    for d in dirs:
        l = l0
        while 0.0 <= l <= 1.0:
            c = with_l(h, l)
            if all(cr(c, b) >= target for b in bgs):
                return c
            l += 0.004 * d
    return None


def must(c: str | None, what: str) -> str:
    if c is None:
        sys.exit(f"cannot solve {what}")
    return c


PALETTES = {
    "ocean": dict(
        brand="#2452E0", accent="#2FD8A0", paper="#F4F6FB", ink="#0B1020",
        protein="#F0654A", carbs="#F2B233", fat="#E8508F", fiber="#8DBF3A",
        danger="#D8432F",
    ),
    "sunset": dict(
        brand="#C4532B", accent="#6E9440", paper="#FBF5EC", ink="#1A120E",
        protein="#2F7FD8", carbs="#E9A825", fat="#2AA7A0", fiber="#E3779F",
        danger="#B3261E",
    ),
    "midnight": dict(
        brand="#1A2336", accent="#FF6B57", paper="#F7F5F2", ink="#0F1115",
        protein="#F2A93B", carbs="#5B8DEF", fat="#8BC34A", fiber="#2FB5A0",
        danger="#C8243A",
    ),
}

WHITE = "#FFFFFF"


def derive(p: dict) -> tuple[dict, dict]:
    paper, ink, brand, accent0 = p["paper"], p["ink"], p["brand"], p["accent"]

    # ---- neutrals ----
    L = {}
    L["canvas"] = paper
    L["surface"] = mix(WHITE, paper, 0.25)
    L["sunken"] = shift(paper, -0.045)
    L["hairline"] = shift(paper, -0.11)
    L["ink"] = ink

    D = {}
    D["canvas"] = with_l(ink, 0.075, min(hls(ink)[2], 0.35))
    D["surface"] = with_l(ink, 0.11, min(hls(ink)[2], 0.30))
    D["sunken"] = with_l(ink, 0.15, min(hls(ink)[2], 0.25))
    D["hairline"] = with_l(ink, 0.22, min(hls(ink)[2], 0.22))
    D["ink"] = mix(paper, WHITE, 0.3)

    for M, bgs in ((L, ("canvas", "surface", "sunken")), (D, ("canvas", "surface", "sunken"))):
        back = [M[k] for k in bgs]
        assert all(cr(M["ink"], b) >= AA for b in back)
        # Muted text: the ink pulled toward the page, as far as AA allows.
        c = M["ink"]
        t = 0.75
        while t > 0:
            tinted = mix(M["ink"], M["canvas"], t)
            if all(cr(tinted, b) >= AA for b in back):
                c = tinted
                break
            t -= 0.01
        M["inkMuted"] = c

    # ---- inverse (the always-dark chrome) ----
    L["inverse"] = ink
    D["inverse"] = with_l(ink, 0.21, min(hls(ink)[2], 0.22))
    for M in (L, D):
        M["onInverse"] = D["ink"]
        M["onInverseMuted"] = must(
            solve(mix(D["ink"], M["inverse"], 0.35), [M["inverse"]], prefer="up"), "onInverseMuted"
        )

    # ---- accent: lit to read on every dark surface it sits on ----
    accent = must(
        solve(accent0, [L["inverse"], D["inverse"], D["canvas"], D["surface"]], prefer="up"),
        "accent",
    )
    on_accent = ink if cr(ink, accent) >= AA else WHITE
    assert cr(on_accent, accent) >= AA

    # ---- brand surfaces (hero tile, brand cards) ----
    for M, dark in ((L, False), (D, True)):
        b = brand
        if dark:
            # Keep the brand tile visible against the dark page.
            while cr(b, D["canvas"]) < 1.7:
                b = shift(b, 0.01)
        deep = shift(b, -0.05)
        M["brand"], M["brandDeep"] = b, deep
        on_brand = WHITE if min(cr(WHITE, b), cr(WHITE, deep)) >= AA else ink
        if min(cr(on_brand, b), cr(on_brand, deep)) < AA:
            on_brand = must(solve(D["ink"], [b, deep], prefer="up"), "onBrand")
        M["onBrand"] = on_brand
        # Secondary text on brand: a tint toward the brand where AA allows;
        # where no tint passes (a mid-tone brand), the full on-brand colour.
        c = on_brand
        t = 0.6
        while t > 0:
            tinted = mix(on_brand, b, t)
            if min(cr(tinted, b), cr(tinted, deep)) >= AA:
                c = tinted
                break
            t -= 0.01
        M["onBrandMuted"] = c
        # Key numbers on brand: the accent hue if it can reach AA there,
        # otherwise the plain on-brand colour.
        oba = solve(accent0, [b, deep], prefer="up" if hls(b)[1] < 0.5 else "down")
        if oba is None or hls(oba)[1] > 0.93:
            oba = on_brand
        M["onBrandAccent"] = oba

    # ---- primary action ----
    L["primary"], L["onPrimary"] = L["brand"], L["onBrand"]
    D["primary"], D["onPrimary"] = accent, on_accent
    for M in (L, D):
        assert cr(M["onPrimary"], M["primary"]) >= AA

    # ---- progress, selection, accent ----
    L["progress"] = L["brand"]
    D["progress"] = accent
    L["selected"], L["onSelected"], L["selectedMark"] = ink, D["ink"], accent
    D["selected"], D["onSelected"], D["selectedMark"] = D["ink"], ink, ink
    for M in (L, D):
        M["accent"], M["onAccent"] = accent, on_accent

    # ---- danger ----
    fill = must(solve(p["danger"], [WHITE], prefer="down"), "danger fill")
    for M, dark in ((L, False), (D, True)):
        M["danger"], M["onDanger"] = fill, WHITE
        M["dangerText"] = must(
            solve(p["danger"], [M["canvas"], M["surface"], M["sunken"]], prefer="up" if dark else "down"),
            "dangerText",
        )

    # ---- macros: fills keep their hue; text variants are solved ----
    for k in ("protein", "carbs", "fat", "fiber"):
        L[k] = p[k]
        D[k] = p[k] if cr(p[k], D["surface"]) >= 3 else must(solve(p[k], [D["surface"]], 3, "up"), k)
        L[k + "Text"] = must(solve(p[k], [L["canvas"], L["surface"]], prefer="down"), k + "Text")
        D[k + "Text"] = must(solve(p[k], [D["canvas"], D["surface"]], prefer="up"), k + "Text")

    # ---- states and depth ----
    L["shadow"] = L["scrim"] = ink
    D["shadow"] = D["scrim"] = with_l(ink, 0.02)
    for M in (L, D):
        M["disabled"], M["onDisabled"] = M["sunken"], M["inkMuted"]
    L["pressed"] = ("#" + "14" + ink.lstrip("#"))  # ink at 8 %
    D["pressed"] = ("#" + "1A" + paper.lstrip("#"))  # paper at 10 %
    return L, D


# Text/background pairs every theme must pass (mirrored by the Dart test).
PAIRS = [
    ("ink", "canvas"), ("ink", "surface"), ("ink", "sunken"),
    ("inkMuted", "canvas"), ("inkMuted", "surface"), ("inkMuted", "sunken"),
    ("onBrand", "brand"), ("onBrand", "brandDeep"), ("onBrandMuted", "brand"),
    ("onBrandAccent", "brand"), ("onBrandAccent", "brandDeep"),
    ("onPrimary", "primary"), ("onAccent", "accent"),
    ("onInverse", "inverse"), ("onInverseMuted", "inverse"), ("accent", "inverse"),
    ("onSelected", "selected"), ("onDanger", "danger"),
    ("dangerText", "canvas"), ("dangerText", "surface"), ("dangerText", "sunken"),
    ("onDisabled", "disabled"),
] + [(m + "Text", bg) for m in ("protein", "carbs", "fat", "fiber") for bg in ("canvas", "surface")]

ORDER = [
    "canvas", "surface", "sunken", "hairline", "ink", "inkMuted", "brand", "brandDeep",
    "onBrand", "onBrandMuted", "onBrandAccent", "accent", "onAccent", "primary", "onPrimary",
    "progress", "inverse", "onInverse", "onInverseMuted", "protein", "carbs", "fat", "fiber",
    "proteinText", "carbsText", "fatText", "fiberText", "danger", "onDanger", "dangerText",
    "shadow", "scrim", "selected", "onSelected", "selectedMark", "pressed", "disabled",
    "onDisabled",
]


def dart_color(h: str) -> str:
    h = h.lstrip("#")
    return f"Color(0x{h.upper() if len(h) == 8 else 'FF' + h.upper()})"


def python_palettes() -> str:
    """The light values the PDF uses, for NutriFlow-backend/app/pdf_palettes.py."""
    keys = ["brand", "brandDeep", "onBrand", "onBrandMuted", "onBrandAccent", "canvas",
            "surface", "hairline", "ink", "inkMuted", "protein", "carbs", "fat", "fiber",
            "proteinText", "carbsText", "fatText", "fiberText", "dangerText"]
    lines = [
        '"""GENERATED by nutri_flow/tool/gen_ink_palettes.py --python — do not edit.',
        "",
        "The app's colour identities (light values), for the Fresh Ink PDF. Same",
        'source as lib/ui_v2/theme/ink_palettes.dart, so the two cannot drift."""',
        "",
        "PALETTES: dict[str, dict[str, str]] = {",
    ]
    for name, seeds in PALETTES.items():
        light, _ = derive(seeds)
        lines.append(f'    "{name}": {{')
        for k in keys:
            lines.append(f'        "{k}": "{light[k]}",')
        lines.append("    },")
    lines += ["}", "", 'DEFAULT_PALETTE = "ocean"', ""]
    return "\n".join(lines)


def main() -> None:
    if "--python" in sys.argv:
        print(python_palettes())
        return
    out = [
        "// GENERATED by tool/gen_ink_palettes.py — do not edit by hand.",
        "// Each palette starts from four seeds (brand, accent, paper, ink); every",
        "// text colour was solved to ≥ 4.5:1 on each background it sits on.",
        "",
        "import 'dart:ui' show Brightness, Color;",
        "",
        "import 'ink_tokens.dart';",
        "",
        "/// The three colour identities. TEMPORARY choice: the app ships one once",
        "/// the palette is decided (see the picker in Settings).",
        "enum InkPalette {",
        "  ocean('محيط', 'Ocean'),",
        "  sunset('غروب', 'Sunset'),",
        "  midnight('منتصف الليل', 'Midnight');",
        "",
        "  const InkPalette(this.labelAr, this.labelEn);",
        "  final String labelAr;",
        "  final String labelEn;",
        "",
        "  static InkPalette parse(String? v) =>",
        "      values.where((p) => p.name == v).firstOrNull ?? InkPalette.ocean;",
        "}",
        "",
        "InkColors inkColorsFor(InkPalette palette, Brightness brightness) =>",
        "    switch ((palette, brightness)) {",
    ]
    for name in PALETTES:
        out.append(f"      (InkPalette.{name}, Brightness.light) => _{name}Light,")
        out.append(f"      (InkPalette.{name}, Brightness.dark) => _{name}Dark,")
    out.append("    };")
    report = []
    for name, seeds in PALETTES.items():
        light, dark = derive(seeds)
        for mode, M in (("Light", light), ("Dark", dark)):
            worst = min((cr(M[a], M[b]), a, b) for a, b in PAIRS if len(M[a].lstrip("#")) == 6)
            report.append(f"{name}{mode}: worst {worst[0]:.2f} ({worst[1]}/{worst[2]})")
            if worst[0] < 4.5:
                sys.exit(f"{name}{mode} fails: {worst}")
            out.append("")
            out.append(f"const _{name}{mode} = InkColors(")
            for k in ORDER:
                out.append(f"  {k}: {dart_color(M[k])}, // {M[k]}")
            out.append(");")
    print("\n".join(out))
    print("\n".join(report), file=sys.stderr)


if __name__ == "__main__":
    main()
