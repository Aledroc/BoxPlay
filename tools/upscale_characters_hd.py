"""Upscale Boxhead character, zombie, devil, and shadow sprite sheets 2x to HD.

Uses zero-blur tolerance-aware Scale2x (EPX) + alpha hardening on character/enemy
sheets so Boxhead outlines and fills remain crisp, while using smooth Lanczos
for soft ground shadow sheets.
Idempotent: skips any PNG with width >= 2400 and any Rect2 region with w > 96.
"""

from __future__ import annotations

import re
from pathlib import Path
from PIL import Image

CHAR_DIR = Path(__file__).resolve().parent.parent / "assets" / "characters"

TARGETS: list[tuple[str, str, bool]] = [
    ("bambo_sheet.png", "bambo_frames.tres", True),
    ("bond_sheet.png", "bond_frames.tres", True),
    ("gijoe_sheet.png", "gijoe_frames.tres", True),
    ("swat_sheet.png", "swat_frames.tres", True),
    ("zombie_sheet.png", "zombie_frames.tres", True),
    ("devil_sheet.png", "devil_frames.tres", True),
    ("player_alt_shadow.png", "player_alt_shadow_frames.tres", False),
    ("player_std_shadow.png", "player_std_shadow_frames.tres", False),
    ("zombie_shadow.png", "zombie_shadow_frames.tres", False),
    ("devil_shadow.png", "devil_shadow_frames.tres", False),
]

RECT_RE = re.compile(r"region = Rect2\((\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)")
TOL = 18


def _scale2x_epx(im: Image.Image) -> Image.Image:
    w, h = im.size
    raw = bytearray(im.tobytes())

    # Alpha hardening removes fuzzy semi-transparent outline halos before Scale2x.
    for i in range(3, len(raw), 4):
        a = raw[i]
        if a < 80:
            raw[i] = 0
        elif a >= 170:
            raw[i] = 255

    # Rebuild cleaned 1x image so default 2x NEAREST baseline inherits hardened alpha.
    cleaned_1x = Image.frombytes("RGBA", (w, h), bytes(raw))
    out = bytearray(cleaned_1x.resize((w * 2, h * 2), Image.Resampling.NEAREST).tobytes())

    stride = w * 4
    out_stride = w * 8
    tol = TOL

    for y in range(1, h - 1):
        row_off = y * stride
        oy0 = (y * 2) * out_stride
        oy1 = oy0 + out_stride
        for x in range(1, w - 1):
            p = row_off + x * 4
            a = p - stride
            d = p + stride
            c = p - 4
            b = p + 4

            pa = raw[p + 3]
            aa = raw[a + 3]
            ba = raw[b + 3]
            ca = raw[c + 3]
            da = raw[d + 3]
            if pa == 0 and aa == 0 and ba == 0 and ca == 0 and da == 0:
                continue

            # Compare 4-neighbors within RGBA tolerance.
            ca_eq = (aa == 0 and ca == 0) or (
                abs(ca - aa) <= tol
                and abs(raw[c] - raw[a]) <= tol
                and abs(raw[c + 1] - raw[a + 1]) <= tol
                and abs(raw[c + 2] - raw[a + 2]) <= tol
            )
            ab_eq = (aa == 0 and ba == 0) or (
                abs(aa - ba) <= tol
                and abs(raw[a] - raw[b]) <= tol
                and abs(raw[a + 1] - raw[b + 1]) <= tol
                and abs(raw[a + 2] - raw[b + 2]) <= tol
            )
            dc_eq = (da == 0 and ca == 0) or (
                abs(da - ca) <= tol
                and abs(raw[d] - raw[c]) <= tol
                and abs(raw[d + 1] - raw[c + 1]) <= tol
                and abs(raw[d + 2] - raw[c + 2]) <= tol
            )
            bd_eq = (ba == 0 and da == 0) or (
                abs(ba - da) <= tol
                and abs(raw[b] - raw[d]) <= tol
                and abs(raw[b + 1] - raw[d + 1]) <= tol
                and abs(raw[b + 2] - raw[d + 2]) <= tol
            )

            ox0 = x * 8
            ox1 = ox0 + 4

            if ca_eq and not dc_eq and not ab_eq:
                out[oy0 + ox0 : oy0 + ox0 + 4] = raw[a : a + 4]
            if ab_eq and not ca_eq and not bd_eq:
                out[oy0 + ox1 : oy0 + ox1 + 4] = raw[b : b + 4]
            if dc_eq and not bd_eq and not ca_eq:
                out[oy1 + ox0 : oy1 + ox0 + 4] = raw[c : c + 4]
            if bd_eq and not ab_eq and not dc_eq:
                out[oy1 + ox1 : oy1 + ox1 + 4] = raw[d : d + 4]

    return Image.frombytes("RGBA", (w * 2, h * 2), bytes(out))


def upscale_png(path: Path, use_epx: bool) -> None:
    with Image.open(path) as im:
        im = im.convert("RGBA")
        w, h = im.size
        if w >= 2400:
            print(f"[SKIP PNG] {path.name} already HD ({w}x{h})")
            return
        new_w, new_h = w * 2, h * 2
        if new_w > 4096 or new_h > 4096:
            raise ValueError(f"{path.name} upscaled size {new_w}x{new_h} exceeds 4096px")

        if use_epx:
            up = _scale2x_epx(im)
        else:
            up = im.resize((new_w, new_h), Image.Resampling.LANCZOS)

        up.save(path)
        mode = "Scale2x" if use_epx else "Lanczos"
        print(f"[PNG 2x {mode}] {path.name}: {w}x{h} -> {new_w}x{new_h}")


def update_tres(path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    updated_count = 0

    def _repl(match: re.Match[str]) -> str:
        nonlocal updated_count
        x, y, w, h = (int(match.group(i)) for i in range(1, 5))
        if w <= 96:
            updated_count += 1
            return f"region = Rect2({x * 2}, {y * 2}, {w * 2}, {h * 2})"
        return match.group(0)

    new_text = RECT_RE.sub(_repl, text)
    if updated_count > 0:
        path.write_text(new_text, encoding="utf-8")
        print(f"[TRES 2x] {path.name}: scaled {updated_count} regions")
    else:
        print(f"[SKIP TRES] {path.name}: regions already HD")


def main() -> None:
    for png_name, tres_name, use_epx in TARGETS:
        upscale_png(CHAR_DIR / png_name, use_epx=use_epx)
        update_tres(CHAR_DIR / tres_name)


if __name__ == "__main__":
    main()
