"""Generates lib/theme/ink_palettes.dart (and, with --python, the PDF's
copy NutriFlow-backend/app/pdf_palettes.py) from the seed colours in
tool/palette_seeds.json: the brand green, its companion (Forest), paper,
ink, the four macro hues and danger. That JSON file is the single source
of the NutriFlow colours; brand/tools/build_brand.py imports `derive()`
from here, so the logo files, app icons, launch screens and the PDF mark
use exactly the palette's values.

Every other slot is derived, and every text colour is *solved*: its
lightness moves (hue and saturation kept) until it reaches the target
contrast against every background it is drawn on. The script fails if any
pair cannot be solved, so the output is AA by construction; the Dart test
test/theme/ink_palettes_test.dart re-checks the result.

    python3 tool/gen_ink_palettes.py > lib/theme/ink_palettes.dart
    python3 tool/gen_ink_palettes.py --python > ../NutriFlow-backend/app/pdf_palettes.py
"""

from __future__ import annotations

import colorsys
import json
import sys
from pathlib import Path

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


def with_ratio(h: str, base: str, ratio: float, s: float | None = None) -> str:
    """`h`'s hue (and saturation `s`) at the lightness whose contrast with
    `base` is `ratio`: below 1 lighter than `base`, above 1 darker. The
    neutral steps are fixed as contrast ratios, so a re-tint of paper or
    ink keeps every surface at the same lightness."""
    lb = lum(base)
    target = (lb + 0.05) / ratio - 0.05
    hh, _, ss = hls(h)
    ss = ss if s is None else s
    lo, hi = 0.0, 1.0
    for _ in range(60):
        mid = (lo + hi) / 2
        if lum(hexs(colorsys.hls_to_rgb(hh, mid, ss))) < target:
            lo = mid
        else:
            hi = mid
    cands = {hexs(colorsys.hls_to_rgb(hh, x, ss)) for x in (lo, hi, lo - 0.002, hi + 0.002)}
    return min(cands, key=lambda c: abs(lum(c) - target))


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


SEEDS_FILE = Path(__file__).resolve().with_name("palette_seeds.json")
SEED_KEYS = ("green", "companion", "paper", "ink", "protein", "carbs", "fat", "fiber", "danger")


def load_seeds(path: Path = SEEDS_FILE) -> dict[str, str]:
    raw = json.loads(path.read_text(encoding="utf-8"))
    seeds = {k: raw[k].upper() for k in SEED_KEYS}
    for k, v in seeds.items():
        assert len(v) == 7 and v[0] == "#" and int(v[1:], 16) >= 0, k
    return seeds


SEEDS = load_seeds()

WHITE = "#FFFFFF"
BLACK = "#000000"

# The neutral steps, as contrast ratios (see with_ratio): light surfaces
# against the light canvas, dark ones against the dark canvas, the dark
# canvas and shadow against black. They are the lightness steps of the
# palette before the 2026-11 brand colour correction, so re-tinting paper
# and ink to green-greys kept every surface's lightness.
STEPS = dict(
    light_sunken=1.134, light_hairline=1.371,
    dark_canvas=1 / 1.105, dark_surface=1 / 1.074, dark_sunken=1 / 1.188,
    dark_hairline=1 / 1.491, dark_inverse=1 / 1.432, dark_shadow=1 / 1.025,
)


def derive(p: dict) -> tuple[dict, dict]:
    """The light and dark palettes. Roles of the brand pair:

    - the green (`accent`) is the brand's primary colour. It is only 1.7:1
      on paper, so it never carries text or the logo on light grounds: in
      light mode it is the secondary (accent) fill with ink text; in dark
      mode it is the primary action, with ink text.
    - the companion (Forest) carries the brand on light grounds: the logo,
      light-mode primary buttons (white text), brand tiles, the app icon,
      the PDF header. In dark mode it is a secondary fill with white text.
    """
    paper, ink, accent0 = p["paper"], p["ink"], p["green"]
    companion = p["companion"]

    # ---- neutrals ----
    L = {}
    L["canvas"] = paper
    L["surface"] = mix(WHITE, paper, 0.25)
    L["sunken"] = with_ratio(paper, paper, STEPS["light_sunken"])
    L["hairline"] = with_ratio(paper, paper, STEPS["light_hairline"])
    L["ink"] = ink

    sat = hls(ink)[2]
    D = {}
    D["canvas"] = with_ratio(ink, BLACK, STEPS["dark_canvas"], min(sat, 0.35))
    D["surface"] = with_ratio(ink, D["canvas"], STEPS["dark_surface"], min(sat, 0.30))
    D["sunken"] = with_ratio(ink, D["canvas"], STEPS["dark_sunken"], min(sat, 0.25))
    D["hairline"] = with_ratio(ink, D["canvas"], STEPS["dark_hairline"], min(sat, 0.22))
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
    D["inverse"] = with_ratio(ink, D["canvas"], STEPS["dark_inverse"], min(sat, 0.22))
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
    # The green is the brand colour: the solver must not have moved it.
    assert accent == accent0, f"the green moved: {accent0} -> {accent}"
    on_accent = ink if cr(ink, accent) >= AA else WHITE
    assert cr(on_accent, accent) >= AA

    # ---- the companion: the same value in both modes, white on it ----
    assert cr(WHITE, companion) >= AA, "white on the companion"
    assert cr(companion, paper) >= AA, "the companion on paper (the light logo)"
    for M in (L, D):
        M["companion"], M["onCompanion"] = companion, WHITE

    # ---- brand surfaces (hero tile, brand cards): the companion ----
    for M, dark in ((L, False), (D, True)):
        b = companion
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

    # ---- primary action: the companion on paper, the green on night ----
    L["primary"], L["onPrimary"] = companion, WHITE
    D["primary"], D["onPrimary"] = accent, on_accent
    for M in (L, D):
        assert cr(M["onPrimary"], M["primary"]) >= AA

    # ---- progress, selection, accent ----
    L["progress"] = companion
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
    D["shadow"] = D["scrim"] = with_ratio(ink, BLACK, STEPS["dark_shadow"])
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
    ("onCompanion", "companion"),
    ("onPrimary", "primary"), ("onAccent", "accent"),
    ("onInverse", "inverse"), ("onInverseMuted", "inverse"), ("accent", "inverse"),
    ("onSelected", "selected"), ("onDanger", "danger"),
    ("dangerText", "canvas"), ("dangerText", "surface"), ("dangerText", "sunken"),
    ("onDisabled", "disabled"),
] + [(m + "Text", bg) for m in ("protein", "carbs", "fat", "fiber") for bg in ("canvas", "surface")]

ORDER = [
    "canvas", "surface", "sunken", "hairline", "ink", "inkMuted", "brand", "brandDeep",
    "onBrand", "onBrandMuted", "onBrandAccent", "companion", "onCompanion", "accent",
    "onAccent", "primary", "onPrimary",
    "progress", "inverse", "onInverse", "onInverseMuted", "protein", "carbs", "fat", "fiber",
    "proteinText", "carbsText", "fatText", "fiberText", "danger", "onDanger", "dangerText",
    "shadow", "scrim", "selected", "onSelected", "selectedMark", "pressed", "disabled",
    "onDisabled",
]


def dart_color(h: str) -> str:
    h = h.lstrip("#")
    return f"Color(0x{h.upper() if len(h) == 8 else 'FF' + h.upper()})"


def python_palette() -> str:
    """The light values the PDF uses, for NutriFlow-backend/app/pdf_palettes.py."""
    keys = ["brand", "brandDeep", "onBrand", "onBrandMuted", "onBrandAccent", "companion",
            "onCompanion", "accent", "canvas",
            "surface", "hairline", "ink", "inkMuted", "protein", "carbs", "fat", "fiber",
            "proteinText", "carbsText", "fatText", "fiberText", "dangerText"]
    light, _ = derive(SEEDS)
    lines = [
        '"""GENERATED by nutri_flow/tool/gen_ink_palettes.py --python — do not edit.',
        "",
        "The app's brand colours (light values), for the brand PDF design. Same",
        'source as the app\'s theme palette, so the two cannot drift."""',
        "",
        "PALETTE: dict[str, str] = {",
    ]
    for k in keys:
        lines.append(f'    "{k}": "{light[k]}",')
    lines += ["}", ""]
    return "\n".join(lines)


def main() -> None:
    if "--python" in sys.argv:
        sys.stdout.write(python_palette())
        return
    out = [
        "// GENERATED by tool/gen_ink_palettes.py — do not edit by hand.",
        "// Seeds: tool/palette_seeds.json (green, companion, paper, ink, macros,",
        "// danger). Every text colour was solved to ≥ 4.5:1 on each background",
        "// it sits on.",
        "",
        "import 'dart:ui' show Brightness, Color;",
        "",
        "import 'package:nutri_flow/theme/ink_tokens.dart';",
        "",
        "/// The app's colours for [brightness].",
        "InkColors inkColorsFor(Brightness brightness) =>",
        "    brightness == Brightness.light ? _light : _dark;",
    ]
    report = []
    light, dark = derive(SEEDS)
    for mode, M in (("light", light), ("dark", dark)):
        worst = min((cr(M[a], M[b]), a, b) for a, b in PAIRS if len(M[a].lstrip("#")) == 6)
        report.append(f"{mode}: worst {worst[0]:.2f} ({worst[1]}/{worst[2]})")
        if worst[0] < 4.5:
            sys.exit(f"{mode} fails: {worst}")
        out.append("")
        out.append(f"const _{mode} = InkColors(")
        for k in ORDER:
            out.append(f"  {k}: {dart_color(M[k])}, // {M[k]}")
        out.append(");")
    print("\n".join(out))
    print("\n".join(report), file=sys.stderr)


if __name__ == "__main__":
    main()
