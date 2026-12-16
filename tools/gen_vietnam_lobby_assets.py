"""Generate 4x supersampled flat-vector Boxhead-style Vietnam War lobby assets.

All sprites use crisp dark outlines, flat cel-shaded volumes, and straight-on
2.5D/top-down Boxhead proportions so they render razor-sharp at scale 0.25.
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "lobby"
OUT_DIR.mkdir(parents=True, exist_ok=True)

OUTLINE = (18, 22, 16, 255)
BLACK = (12, 14, 12, 255)


def new_canvas(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def draw_poly(
    draw: ImageDraw.ImageDraw,
    pts: list[tuple[float, float]],
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] = OUTLINE,
    width: int = 5,
) -> None:
    draw.polygon(pts, fill=fill)
    if width > 0:
        closed = pts + [pts[0]]
        draw.line(closed, fill=outline, width=width, joint="curve")


def draw_box_25d(
    draw: ImageDraw.ImageDraw,
    x: float,
    y: float,
    w: float,
    h_front: float,
    depth: float,
    top_col: tuple[int, int, int, int],
    front_col: tuple[int, int, int, int],
    side_col: tuple[int, int, int, int] | None = None,
    bevel: float = 0.0,
    width: int = 5,
) -> None:
    """Draw a crisp 2.5D Boxhead rectangular block."""
    # Front face
    front = [(x, y + depth), (x + w, y + depth), (x + w, y + depth + h_front), (x, y + depth + h_front)]
    draw_poly(draw, front, front_col, width=width)
    # Top face
    top = [(x + bevel, y), (x + w + bevel, y), (x + w, y + depth), (x, y + depth)]
    draw_poly(draw, top, top_col, width=width)
    if side_col is not None and bevel != 0.0:
        side = [(x + w + bevel, y), (x + w + bevel, y + h_front), (x + w, y + depth + h_front), (x + w, y + depth)]
        draw_poly(draw, side, side_col, width=width)


def gen_terminal_start() -> None:
    """Vietnam PRC-25 military field radio on an olive ammo crate with whip antenna."""
    img, d = new_canvas(220, 260)

    # Tall whip antenna at top-left
    d.line([(62, 16), (68, 128)], fill=OUTLINE, width=9)
    d.line([(62, 16), (68, 128)], fill=(120, 128, 114, 255), width=4)
    d.ellipse([54, 10, 70, 26], fill=(215, 48, 40, 255), outline=OUTLINE, width=4)

    # Base olive ammo crate
    draw_box_25d(
        d, 34, 150, 152, 62, 34,
        top_col=(96, 116, 62, 255),
        front_col=(68, 86, 44, 255),
        width=6,
    )
    # Crate wood slats & stencil band
    d.line([(36, 202), (184, 202)], fill=OUTLINE, width=4)
    d.rectangle([50, 210, 170, 224], fill=(212, 180, 62, 255), outline=OUTLINE, width=4)

    # PRC-25 Radio body seated on crate
    draw_box_25d(
        d, 52, 92, 116, 66, 28,
        top_col=(110, 134, 72, 255),
        front_col=(78, 98, 52, 255),
        width=6,
    )
    # Recessed black dial plate
    d.rectangle([66, 126, 154, 176], fill=(32, 36, 30, 255), outline=OUTLINE, width=4)
    # Speaker grille circle
    d.ellipse([74, 134, 108, 168], fill=(64, 70, 60, 255), outline=OUTLINE, width=4)
    d.line([(80, 146), (102, 146)], fill=BLACK, width=3)
    d.line([(80, 156), (102, 156)], fill=BLACK, width=3)
    # Freq gauge & glowing red/green LEDs
    d.rectangle([116, 134, 146, 150], fill=(184, 212, 128, 255), outline=OUTLINE, width=3)
    d.ellipse([116, 156, 130, 170], fill=(48, 232, 92, 255), outline=OUTLINE, width=3)
    d.ellipse([134, 156, 148, 170], fill=(232, 54, 46, 255), outline=OUTLINE, width=3)

    # Coiled cable & H-250 handset hanging on right
    d.arc([152, 112, 190, 168], start=270, end=90, fill=OUTLINE, width=8)
    d.rectangle([156, 98, 176, 140], fill=(38, 42, 36, 255), outline=OUTLINE, width=4)

    img.save(OUT_DIR / "terminal_start.png")


def gen_terminal_mode() -> None:
    """Wooden Vietnam command board with olive netting and pinned mission cards."""
    img, d = new_canvas(220, 240)

    # Support wooden posts
    d.rectangle([42, 156, 62, 224], fill=(116, 82, 48, 255), outline=OUTLINE, width=5)
    d.rectangle([158, 156, 178, 224], fill=(116, 82, 48, 255), outline=OUTLINE, width=5)

    # Main angled board
    draw_box_25d(
        d, 26, 46, 168, 116, 22,
        top_col=(142, 102, 62, 255),
        front_col=(118, 84, 48, 255),
        width=6,
    )
    # Olive chalkboard / cork surface
    d.rectangle([38, 78, 182, 172], fill=(64, 82, 50, 255), outline=OUTLINE, width=5)

    # Camo netting drape across top-left corner
    draw_poly(
        d,
        [(34, 72), (112, 72), (76, 108), (34, 102)],
        fill=(84, 112, 54, 255),
        width=4,
    )

    # Pinned mission papers
    d.rectangle([50, 96, 104, 156], fill=(236, 226, 196, 255), outline=OUTLINE, width=4)
    d.line([(58, 112), (96, 112)], fill=(54, 54, 50, 255), width=4)
    d.line([(58, 126), (92, 126)], fill=(54, 54, 50, 255), width=4)
    d.line([(58, 140), (88, 140)], fill=(204, 48, 42, 255), width=4)

    d.rectangle([114, 92, 170, 152], fill=(224, 208, 164, 255), outline=OUTLINE, width=4)
    # Red star / target emblem on right card
    d.ellipse([128, 106, 156, 134], fill=(208, 46, 40, 255), outline=OUTLINE, width=3)

    # Red pushpins
    d.ellipse([72, 90, 84, 102], fill=(226, 42, 36, 255), outline=OUTLINE, width=3)
    d.ellipse([136, 86, 148, 98], fill=(226, 188, 42, 255), outline=OUTLINE, width=3)

    img.save(OUT_DIR / "terminal_mode.png")


def gen_terminal_map() -> None:
    """Folding wooden tactical table with Vietnam river/jungle topo map & compass."""
    img, d = new_canvas(260, 200)

    # Folding steel/wood X-legs underneath
    d.line([(46, 132), (76, 184)], fill=OUTLINE, width=12)
    d.line([(46, 132), (76, 184)], fill=(96, 102, 90, 255), width=6)
    d.line([(214, 132), (184, 184)], fill=OUTLINE, width=12)
    d.line([(214, 132), (184, 184)], fill=(96, 102, 90, 255), width=6)

    # Table frame
    draw_box_25d(
        d, 22, 42, 216, 30, 82,
        top_col=(148, 108, 66, 255),
        front_col=(104, 74, 42, 255),
        width=6,
    )

    # Parchment Vietnam map on top face
    d.rectangle([38, 52, 222, 114], fill=(228, 214, 174, 255), outline=OUTLINE, width=4)
    # Winding jungle river
    d.line([(54, 108), (94, 86), (144, 92), (182, 62), (208, 58)], fill=(68, 136, 172, 255), width=10)
    # Jungle contour patches
    d.ellipse([48, 58, 86, 84], fill=(124, 162, 88, 255))
    d.ellipse([142, 60, 174, 82], fill=(124, 162, 88, 255))
    # Route dashed line + red tactical X + pins
    d.line([(72, 94), (124, 74), (188, 84)], fill=(208, 42, 36, 255), width=4)
    d.ellipse([118, 68, 132, 82], fill=(220, 44, 38, 255), outline=OUTLINE, width=3)
    d.ellipse([182, 78, 196, 92], fill=(220, 44, 38, 255), outline=OUTLINE, width=3)

    # Brass compass in corner
    d.ellipse([188, 86, 214, 112], fill=(214, 182, 74, 255), outline=OUTLINE, width=4)
    d.ellipse([194, 92, 208, 106], fill=(240, 236, 220, 255), outline=OUTLINE, width=2)

    img.save(OUT_DIR / "terminal_map.png")


def gen_terminal_skin() -> None:
    """Vietnam military footlocker & gear rack with helmet, camo vest & dog tags."""
    img, d = new_canvas(220, 260)

    # Olive-drab footlocker base
    draw_box_25d(
        d, 30, 128, 160, 74, 36,
        top_col=(92, 114, 58, 255),
        front_col=(66, 84, 42, 255),
        width=6,
    )
    # Metal corner brackets & front latches
    d.rectangle([58, 164, 74, 182], fill=(176, 180, 166, 255), outline=OUTLINE, width=3)
    d.rectangle([146, 164, 162, 182], fill=(176, 180, 166, 255), outline=OUTLINE, width=3)

    # Steel gear rack frame behind footlocker
    d.line([(48, 40), (48, 134)], fill=OUTLINE, width=10)
    d.line([(48, 40), (48, 134)], fill=(86, 92, 82, 255), width=5)
    d.line([(172, 40), (172, 134)], fill=OUTLINE, width=10)
    d.line([(172, 40), (172, 134)], fill=(86, 92, 82, 255), width=5)
    d.line([(44, 42), (176, 42)], fill=OUTLINE, width=10)
    d.line([(44, 42), (176, 42)], fill=(102, 108, 96, 255), width=5)

    # Boxhead-style camo jacket hanging on rack
    d.rectangle([68, 52, 152, 126], fill=(116, 130, 76, 255), outline=OUTLINE, width=5)
    # Camo patches on vest
    d.ellipse([74, 62, 102, 84], fill=(78, 92, 46, 255))
    d.ellipse([116, 86, 146, 112], fill=(82, 66, 42, 255))
    d.line([(110, 54), (110, 124)], fill=OUTLINE, width=4)

    # M1 Steel Helmet sitting on top of footlocker/vest
    draw_box_25d(
        d, 74, 108, 72, 24, 24,
        top_col=(96, 124, 64, 255),
        front_col=(74, 96, 48, 255),
        width=5,
    )
    # Helmet camo band
    d.rectangle([76, 130, 144, 140], fill=(196, 174, 112, 255), outline=OUTLINE, width=3)

    img.save(OUT_DIR / "terminal_skin.png")


def gen_range_mat() -> None:
    """Vietnam firebase sandbag firing pit (680x560 -> 170x140 px at 0.25 scale)."""
    img, d = new_canvas(680, 560)

    # Recessed packed-dirt firing pit floor
    d.rectangle([14, 14, 666, 546], fill=(154, 132, 90, 255), outline=OUTLINE, width=6)
    d.rectangle([32, 32, 648, 528], fill=(174, 150, 106, 255), outline=(92, 76, 48, 255), width=4)

    # Stacked sandbag berm across the top edge (replaces yellow/black hazard stripes)
    bag_cols = [(196, 172, 120, 255), (176, 152, 102, 255)]
    x = 20
    idx = 0
    while x < 640:
        bw = 78
        col = bag_cols[idx % 2]
        d.rounded_rectangle([x, 10, x + bw, 46], radius=14, fill=col, outline=OUTLINE, width=5)
        d.rounded_rectangle([x + 6, 34, x + bw - 6, 62], radius=12, fill=bag_cols[(idx + 1) % 2], outline=OUTLINE, width=4)
        x += 72
        idx += 1

    # Wooden duckboard firing line along the bottom edge
    d.rectangle([28, 496, 652, 540], fill=(124, 88, 50, 255), outline=OUTLINE, width=5)
    for px in range(44, 646, 38):
        d.line([(px, 498), (px, 538)], fill=OUTLINE, width=4)

    # Three painted white/red firing lane markers (for 2 barrels + dummy)
    for cx in (148, 340, 532):
        d.line([(cx, 96), (cx, 464)], fill=(214, 52, 42, 210), width=6)
        for ty in (160, 276, 392):
            d.line([(cx - 34, ty), (cx + 34, ty)], fill=(214, 52, 42, 210), width=6)
        # Subtle white target bracket at barrel/dummy zone
        d.ellipse([cx - 26, 250, cx + 26, 302], outline=(238, 228, 200, 170), width=4)

    img.save(OUT_DIR / "range_mat.png")


def gen_palm_tree() -> None:
    """Boxhead flat-vector tropical Vietnam palm tree (320x320 -> 80x80 at 0.25 scale)."""
    img, d = new_canvas(320, 320)
    cx, cy = 160.0, 150.0

    # Ground shadow
    d.ellipse([78, 114, 254, 266], fill=(18, 28, 14, 72))

    # Slightly curved segmented trunk sticking down from canopy center
    trunk_segs = [
        [(144, 154), (176, 154), (172, 202), (140, 202)],
        [(140, 198), (172, 198), (168, 246), (134, 246)],
        [(134, 242), (168, 242), (166, 286), (130, 286)],
    ]
    for i, poly in enumerate(trunk_segs):
        col = (138, 98, 58, 255) if i % 2 == 0 else (118, 82, 46, 255)
        draw_poly(d, poly, fill=col, width=5)

    # Lower darker palm fronds
    angles_back = [25, 85, 145, 205, 265, 325]
    for deg in angles_back:
        rad = math.radians(deg)
        perp = rad + math.pi * 0.5
        tip = (cx + math.cos(rad) * 132.0, cy + math.sin(rad) * 124.0)
        mid1 = (cx + math.cos(rad) * 58.0 + math.cos(perp) * 28.0, cy + math.sin(rad) * 54.0 + math.sin(perp) * 28.0)
        mid2 = (cx + math.cos(rad) * 58.0 - math.cos(perp) * 28.0, cy + math.sin(rad) * 54.0 - math.sin(perp) * 28.0)
        draw_poly(d, [(cx, cy), mid1, tip, mid2], fill=(56, 108, 40, 255), width=5)

    # Upper brighter palm fronds
    angles_front = [0, 58, 118, 178, 238, 298]
    for deg in angles_front:
        rad = math.radians(deg)
        perp = rad + math.pi * 0.5
        tip = (cx + math.cos(rad) * 120.0, cy + math.sin(rad) * 110.0)
        mid1 = (cx + math.cos(rad) * 52.0 + math.cos(perp) * 24.0, cy + math.sin(rad) * 48.0 + math.sin(perp) * 24.0)
        mid2 = (cx + math.cos(rad) * 52.0 - math.cos(perp) * 24.0, cy + math.sin(rad) * 48.0 - math.sin(perp) * 24.0)
        draw_poly(d, [(cx, cy), mid1, tip, mid2], fill=(84, 152, 54, 255), width=5)
        # Center frond rib
        d.line([(cx, cy), (cx + math.cos(rad) * 98.0, cy + math.sin(rad) * 90.0)], fill=(122, 186, 78, 255), width=4)

    # Coconuts cluster at center crown
    for ox, oy in [(-10, -4), (10, -4), (0, 8)]:
        d.ellipse([cx + ox - 11, cy + oy - 11, cx + ox + 11, cy + oy + 11], fill=(92, 60, 32, 255), outline=OUTLINE, width=4)

    img.save(OUT_DIR / "palm_tree.png")


def gen_sandbag_wall() -> None:
    """Stacked Vietnam sandbag barricade (256x112 -> 64x28 at 0.25 scale)."""
    img, d = new_canvas(256, 112)
    # Soft shadow beneath wall
    d.rounded_rectangle([8, 66, 248, 104], radius=12, fill=(0, 0, 0, 56))
    # Bottom row of 3 bags
    for i, x0 in enumerate((10, 88, 166)):
        col = (176, 154, 106, 255) if i % 2 == 0 else (162, 140, 94, 255)
        d.rounded_rectangle([x0, 44, x0 + 80, 94], radius=16, fill=col, outline=OUTLINE, width=5)
        d.line([(x0 + 18, 68), (x0 + 62, 68)], fill=(124, 104, 66, 255), width=3)
    # Top row of 2 staggered bags
    for i, x0 in enumerate((46, 128)):
        col = (204, 182, 130, 255) if i == 0 else (194, 172, 120, 255)
        d.rounded_rectangle([x0, 14, x0 + 82, 62], radius=16, fill=col, outline=OUTLINE, width=5)
        d.line([(x0 + 18, 36), (x0 + 64, 36)], fill=(144, 122, 80, 255), width=3)

    img.save(OUT_DIR / "sandbag_wall.png")


def gen_ammo_crate() -> None:
    """Olive wooden Vietnam ammo crate (144x128 -> 36x32 at 0.25 scale)."""
    img, d = new_canvas(144, 128)
    d.rectangle([16, 86, 134, 118], fill=(0, 0, 0, 54))
    draw_box_25d(
        d, 16, 18, 112, 54, 32,
        top_col=(104, 126, 66, 255),
        front_col=(74, 92, 46, 255),
        width=5,
    )
    # Metal latches & yellow ordnance stripe
    d.rectangle([28, 72, 116, 84], fill=(214, 180, 56, 255), outline=OUTLINE, width=3)
    d.rectangle([42, 46, 56, 60], fill=(168, 172, 158, 255), outline=OUTLINE, width=3)
    d.rectangle([88, 46, 102, 60], fill=(168, 172, 158, 255), outline=OUTLINE, width=3)
    img.save(OUT_DIR / "ammo_crate.png")


def gen_helipad_lz() -> None:
    """Subtle weathered Vietnam LZ helipad marking for the sand clearing."""
    img, d = new_canvas(420, 420)
    ring_col = (236, 224, 188, 195)
    inner_col = (212, 166, 62, 180)
    d.ellipse([26, 26, 394, 394], outline=ring_col, width=18)
    d.ellipse([54, 54, 366, 366], outline=inner_col, width=8)
    # Crisp tactical "H"
    d.rectangle([126, 118, 160, 302], fill=ring_col)
    d.rectangle([260, 118, 294, 302], fill=ring_col)
    d.rectangle([126, 192, 294, 228], fill=ring_col)
    img.save(OUT_DIR / "helipad_lz.png")


def gen_vietnam_menu_frame() -> None:
    """Flat-vector Boxhead foliage + barbed wire frame (960x720, transparent center)."""
    w, h = 960, 720
    img, d = new_canvas(w, h)

    wire_dark = (34, 38, 32, 255)
    wire_light = (138, 146, 132, 255)
    brass = (212, 176, 64, 255)
    bracket_col = (74, 92, 52, 255)

    def draw_barbed_span(x0: float, y0: float, x1: float, y1: float, count: int, vertical: bool = False) -> None:
        # Subtle shadow behind wire
        d.line([(x0 + 2, y0 + 3), (x1 + 2, y1 + 3)], fill=(0, 0, 0, 75), width=8)
        # Dual twisted cable look
        pts_a: list[tuple[float, float]] = []
        pts_b: list[tuple[float, float]] = []
        steps = count * 4
        for s in range(steps + 1):
            t = s / float(steps)
            px = x0 + (x1 - x0) * t
            py = y0 + (y1 - y0) * t
            wobble = math.sin(t * count * math.pi * 2.0) * 4.0
            if vertical:
                pts_a.append((px + wobble, py))
                pts_b.append((px - wobble, py))
            else:
                pts_a.append((px, py + wobble))
                pts_b.append((px, py - wobble))
        d.line(pts_a, fill=OUTLINE, width=7, joint="curve")
        d.line(pts_a, fill=wire_dark, width=3, joint="curve")
        d.line(pts_b, fill=OUTLINE, width=7, joint="curve")
        d.line(pts_b, fill=wire_light, width=3, joint="curve")

        # Sharp metallic 4-point barbs & wire coils
        for i in range(1, count):
            t = i / float(count)
            bx = x0 + (x1 - x0) * t
            by = y0 + (y1 - y0) * t
            # Tight coil wrap
            d.ellipse([bx - 6, by - 6, bx + 6, by + 6], fill=wire_light, outline=OUTLINE, width=3)
            # Crossed spikes
            sp = 15.0
            draw_poly(d, [(bx - sp, by - sp), (bx - 2, by - 4), (bx + sp, by + sp), (bx + 2, by + 4)], fill=wire_light, width=3)
            draw_poly(d, [(bx + sp, by - sp), (bx + 4, by - 2), (bx - sp, by + sp), (bx - 4, by + 2)], fill=wire_light, width=3)

    # Top, bottom, left, right barbed wire perimeter
    draw_barbed_span(34, 28, w - 34, 28, 12, vertical=False)
    draw_barbed_span(34, h - 28, w - 34, h - 28, 12, vertical=False)
    draw_barbed_span(28, 34, 28, h - 34, 9, vertical=True)
    draw_barbed_span(w - 28, 34, w - 28, h - 34, 9, vertical=True)

    # Reinforced military corner brackets + brass rivets
    corners = [
        [(14, 14), (108, 14), (108, 42), (42, 42), (42, 108), (14, 108)],
        [(w - 14, 14), (w - 108, 14), (w - 108, 42), (w - 42, 42), (w - 42, 108), (w - 14, 108)],
        [(14, h - 14), (108, h - 14), (108, h - 42), (42, h - 42), (42, h - 108), (14, h - 108)],
        [(w - 14, h - 14), (w - 108, h - 14), (w - 108, h - 42), (w - 42, h - 42), (w - 42, h - 108), (w - 14, h - 108)],
    ]
    rivets = [
        (28, 28), (76, 28), (28, 76),
        (w - 28, 28), (w - 76, 28), (w - 28, 76),
        (28, h - 28), (76, h - 28), (28, h - 76),
        (w - 28, h - 28), (w - 76, h - 28), (w - 28, h - 76),
    ]
    for poly in corners:
        draw_poly(d, poly, fill=bracket_col, width=5)
    for rx, ry in rivets:
        d.ellipse([rx - 6, ry - 6, rx + 6, ry + 6], fill=brass, outline=OUTLINE, width=3)

    def draw_leaf(ox: float, oy: float, angle_deg: float, length: float, width_px: float, fill: tuple[int, int, int, int], rib: tuple[int, int, int, int] | None = None) -> None:
        rad = math.radians(angle_deg)
        perp = rad + math.pi * 0.5
        tip = (ox + math.cos(rad) * length, oy + math.sin(rad) * length)
        p1 = (ox + math.cos(rad) * (length * 0.42) + math.cos(perp) * width_px, oy + math.sin(rad) * (length * 0.42) + math.sin(perp) * width_px)
        p2 = (ox + math.cos(rad) * (length * 0.42) - math.cos(perp) * width_px, oy + math.sin(rad) * (length * 0.42) - math.sin(perp) * width_px)
        draw_poly(d, [(ox, oy), p1, tip, p2], fill=fill, width=4)
        if rib is not None:
            d.line([(ox, oy), (ox + math.cos(rad) * (length * 0.80), oy + math.sin(rad) * (length * 0.80))], fill=rib, width=3)

    # Boxhead jungle foliage clusters at all 4 corners + subtle mid-edge tufts
    leaf_dark = (52, 102, 38, 255)
    leaf_mid = (78, 146, 52, 255)
    leaf_rib = (122, 186, 78, 255)

    # Top-left cluster
    for ang, ln, wd in [(-8, 105, 18), (26, 86, 16), (62, 92, 17), (102, 98, 18)]:
        draw_leaf(24, 24, ang, ln, wd, leaf_dark)
    for ang, ln, wd in [(6, 92, 15), (42, 74, 14), (82, 84, 15)]:
        draw_leaf(24, 24, ang, ln, wd, leaf_mid, leaf_rib)

    # Top-right cluster
    for ang, ln, wd in [(188, 105, 18), (154, 86, 16), (118, 92, 17), (78, 98, 18)]:
        draw_leaf(w - 24, 24, ang, ln, wd, leaf_dark)
    for ang, ln, wd in [(174, 92, 15), (138, 74, 14), (98, 84, 15)]:
        draw_leaf(w - 24, 24, ang, ln, wd, leaf_mid, leaf_rib)

    # Bottom-left cluster
    for ang, ln, wd in [(8, 105, 18), (-26, 86, 16), (-62, 92, 17), (-102, 98, 18)]:
        draw_leaf(24, h - 24, ang, ln, wd, leaf_dark)
    for ang, ln, wd in [(-6, 92, 15), (-42, 74, 14), (-82, 84, 15)]:
        draw_leaf(24, h - 24, ang, ln, wd, leaf_mid, leaf_rib)

    # Bottom-right cluster
    for ang, ln, wd in [(172, 105, 18), (206, 86, 16), (242, 92, 17), (282, 98, 18)]:
        draw_leaf(w - 24, h - 24, ang, ln, wd, leaf_dark)
    for ang, ln, wd in [(186, 92, 15), (222, 74, 14), (262, 84, 15)]:
        draw_leaf(w - 24, h - 24, ang, ln, wd, leaf_mid, leaf_rib)

    # Small side & mid-top fern sprigs wrapping around the wire
    draw_leaf(w * 0.5 - 12, 22, 162, 66, 12, leaf_dark)
    draw_leaf(w * 0.5 + 12, 22, 18, 66, 12, leaf_mid, leaf_rib)
    draw_leaf(w * 0.5 - 12, h - 22, 198, 66, 12, leaf_dark)
    draw_leaf(w * 0.5 + 12, h - 22, -18, 66, 12, leaf_mid, leaf_rib)

    img.save(OUT_DIR / "vietnam_menu_frame.png")


def main() -> None:
    gen_terminal_start()
    gen_terminal_mode()
    gen_terminal_map()
    gen_terminal_skin()
    gen_range_mat()
    gen_palm_tree()
    gen_sandbag_wall()
    gen_ammo_crate()
    gen_helipad_lz()
    gen_vietnam_menu_frame()
    print(f"Generated Vietnam Boxhead lobby assets in {OUT_DIR}")


if __name__ == "__main__":
    main()
