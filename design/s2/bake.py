"""Bake the static S0 loom only. All text, cards, actions and effects are live."""
from pathlib import Path
import sys

from resvg_py import svg_to_bytes

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "s0"))
import loom as art


def bench():
    # Coordinates match the 1280 canvas with its existing 96 px camp navigation.
    s = art.group(art.table(1280), 0, -74)
    s += art.mandala(640, 136, 175)
    for side in (-1, 1):
        x = 640 + side * 335
        s += art.mandala(x, 136, 130, side < 0)
        s += art.strand(x - side * 41, 114, 640 + side * 78, 134, side)
        s += art.group(art.needle(82), x - side * 76, 94, 1, 24 if side < 0 else 156)
        s += art.group(art.curl(0, 0, .98, '#899a86'), x + side * 50, 231, side, ky=1, o=.64)
    s += art.box(0, 212, 1280, 198, '@fadeDeck')
    s += art.box(0, 396, 1280, 228, '@tray') + art.box(0, 396, 1280, 228, '@warp', o=.21)
    for y in (1, 397):
        s += art.line(0, y, 1280, y, '#a88763', 1.5)
        s += art.stitch(f'M0 {y+5}H1280', '#d5c3a8', 1, .53, '5 6')
    return s


if __name__ == "__main__":
    svg = art.root_svg(1280, 624, art.base_defs()+art.bench_defs(), bench())
    dest = art.ROOT / "game/art/cards/loom.png"
    dest.write_bytes(svg_to_bytes(svg_string=svg, skip_system_fonts=True))
