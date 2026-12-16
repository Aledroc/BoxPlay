"""Render native HD 3D-projected Boxhead sprite sheets for players, zombie, and devil.

Parses the existing SpriteFrames .tres atlases so every cell Rect2 matches the
exact Godot animation bindings, and renders clean 2x supersampled flat-vector
3D Boxhead cuboids with cel shading, face decals, weapons, and crisp ink outlines.
"""

from __future__ import annotations

import math
import re
import sys
from pathlib import Path
from PIL import Image, ImageDraw

CHAR_DIR = Path(__file__).resolve().parent.parent / "assets" / "characters"
INK = (16, 18, 14, 255)
VIEW_DIR = (0.0, 0.85, 0.55) # Camera sits toward +Y (south) and +Z (up)


def _clamp_col(col: tuple[int, int, int], mul: float) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(col[0] * mul))),
        max(0, min(255, int(col[1] * mul))),
        max(0, min(255, int(col[2] * mul))),
        255,
    )


def _rot_vec(v: tuple[float, float, float], pitch_deg: float, yaw_deg: float) -> tuple[float, float, float]:
    """Rotate local vector (lx=right, ly=forward, lz=up) around X (pitch) then Z (yaw)."""
    x, y, z = v
    if pitch_deg != 0.0:
        rp = math.radians(pitch_deg)
        cp, sp = math.cos(rp), math.sin(rp)
        y, z = y * cp - z * sp, y * sp + z * cp
    ry = math.radians(yaw_deg)
    # Forward axis when yaw=0 is +X (East), yaw=90 is +Y (South toward viewer)
    # Local +ly maps to (cos(ry), sin(ry)), local +lx maps to (-sin(ry), cos(ry))
    cy, sy = math.cos(ry), math.sin(ry)
    wx = -x * sy + y * cy
    wy = x * cy + y * sy
    return (wx, wy, z)


def _project(w: tuple[float, float, float], cx: float, cy: float, scale: float) -> tuple[float, float]:
    wx, wy, wz = w
    return (cx + wx * scale, cy + (wy * 0.55 - wz * 0.85) * scale)


class Cuboid:
    __slots__ = ("c", "s", "col", "pitch", "decals", "bias")

    def __init__(
        self,
        center: tuple[float, float, float],
        size: tuple[float, float, float],
        col: tuple[int, int, int],
        pitch: float = 0.0,
        decals: dict[str, list[tuple[tuple[float, float, float, float], tuple[int, int, int, int], bool]]] | None = None,
        bias: float = 0.0,
    ) -> None:
        self.c = center
        self.s = size
        self.col = col
        self.pitch = pitch
        self.decals = decals or {}
        self.bias = bias


def _draw_cuboids(
    draw: ImageDraw.ImageDraw,
    cuboids: list[Cuboid],
    body_pitch: float,
    yaw_deg: float,
    cx: float,
    cy: float,
    scale: float,
    outline_w: int,
) -> None:
    """Painter-sort cuboids and draw visible cel-shaded faces + decals."""
    # Precompute transformed vertices and sort by depth
    render_items: list[tuple[float, Cuboid, list[tuple[float, float, float]]]] = []
    hx_hy_hz_table = [
        (-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1),
        (-1, -1, 1),  (1, -1, 1),  (1, 1, 1),  (-1, 1, 1),
    ]
    for cb in cuboids:
        hx, hy, hz = cb.s[0] * 0.5, cb.s[1] * 0.5, cb.s[2] * 0.5
        verts_w: list[tuple[float, float, float]] = []
        for sx, sy, sz in hx_hy_hz_table:
            lx = sx * hx
            ly = sy * hy
            lz = sz * hz
            if cb.pitch != 0.0:
                rp = math.radians(cb.pitch)
                cp, sp = math.cos(rp), math.sin(rp)
                ly, lz = ly * cp - lz * sp, ly * sp + lz * cp
            lv = (cb.c[0] + lx, cb.c[1] + ly, cb.c[2] + lz)
            verts_w.append(_rot_vec(lv, body_pitch, yaw_deg))

        wc = _rot_vec(cb.c, body_pitch, yaw_deg)
        depth = wc[1] * VIEW_DIR[1] + wc[2] * VIEW_DIR[2] + cb.bias
        render_items.append((depth, cb, verts_w))

    render_items.sort(key=lambda item: item[0])

    # Face definitions: (name, vert_indices_CCW_outward, shade_mul, tangent_u, tangent_v)
    faces_def = [
        ("top",    (4, 5, 6, 7), 1.15),
        ("bottom", (3, 2, 1, 0), 0.72),
        ("front",  (3, 2, 6, 7), 1.00), # +ly (facing forward!)
        ("back",   (1, 0, 4, 5), 0.80), # -ly
        ("right",  (2, 1, 5, 6), 0.90), # +lx
        ("left",   (0, 3, 7, 4), 0.86), # -lx
    ]

    for _, cb, vw in render_items:
        # Compute box center in world space so face culling uses true outward vector
        bc_x = sum(v[0] for v in vw) * 0.125
        bc_y = sum(v[1] for v in vw) * 0.125
        bc_z = sum(v[2] for v in vw) * 0.125

        visible_faces: list[tuple[float, str, tuple[int, int, int, int], list[tuple[float, float]]]] = []
        for fname, idxs, shade in faces_def:
            p0, p1, p2, p3 = vw[idxs[0]], vw[idxs[1]], vw[idxs[2]], vw[idxs[3]]
            fc_x = (p0[0] + p1[0] + p2[0] + p3[0]) * 0.25
            fc_y = (p0[1] + p1[1] + p2[1] + p3[1]) * 0.25
            fc_z = (p0[2] + p1[2] + p2[2] + p3[2]) * 0.25
            # True outward vector from cuboid center to face center
            nx, ny, nz = fc_x - bc_x, fc_y - bc_y, fc_z - bc_z
            ndot = nx * VIEW_DIR[0] + ny * VIEW_DIR[1] + nz * VIEW_DIR[2]
            if ndot > 0.001:
                pts_2d = [_project(vw[i], cx, cy, scale) for i in idxs]
                fc_depth = fc_y * VIEW_DIR[1] + fc_z * VIEW_DIR[2]
                visible_faces.append((fc_depth, fname, _clamp_col(cb.col, shade), pts_2d))

        visible_faces.sort(key=lambda f: f[0])
        for _, fname, fcol, pts_2d in visible_faces:
            draw.polygon(pts_2d, fill=fcol)
            # Decals mapped bilinearly onto the face quad (u in [0..1] across p0->p1, v in [0..1] across p0->p3)
            if fname in cb.decals:
                q0, q1, q2, q3 = pts_2d
                for (u0, v0, u1, v1), dcol, bordered in cb.decals[fname]:
                    def lerp_quad(u: float, v: float) -> tuple[float, float]:
                        ax = q0[0] + (q1[0] - q0[0]) * u
                        ay = q0[1] + (q1[1] - q0[1]) * u
                        bx = q3[0] + (q2[0] - q3[0]) * u
                        by = q3[1] + (q2[1] - q3[1]) * u
                        return (ax + (bx - ax) * v, ay + (by - ay) * v)
                    dpoly = [lerp_quad(u0, v0), lerp_quad(u1, v0), lerp_quad(u1, v1), lerp_quad(u0, v1)]
                    draw.polygon(dpoly, fill=dcol)
                    if bordered:
                        for ei in range(4):
                            draw.line([dpoly[ei], dpoly[(ei + 1) % 4]], fill=INK, width=max(2, outline_w - 1))
            for ei in range(4):
                draw.line([pts_2d[ei], pts_2d[(ei + 1) % 4]], fill=INK, width=outline_w)
                draw.ellipse(
                    [pts_2d[ei][0] - outline_w * 0.42, pts_2d[ei][1] - outline_w * 0.42,
                     pts_2d[ei][0] + outline_w * 0.42, pts_2d[ei][1] + outline_w * 0.42],
                    fill=INK,
                )


# ==============================================================================
# SKIN PALETTES & CHARACTER BUILDERS
# ==============================================================================

SKINS: dict[str, dict] = {
    # Helldiver (Helldivers 2): matte charcoal armor, yellow cape/pauldrons/stripe, yellow visor
    "gijoe": {
        "head": (40, 42, 46),
        "torso": (44, 46, 52),
        "limb": (50, 52, 58),
        "boot": (30, 32, 36),
        "accent": (236, 194, 34), # Super Earth Helldiver Yellow
        "visor": (244, 206, 42),
        "cape": (32, 34, 38),
        "cape_trim": (236, 194, 34),
        "glove": (28, 30, 34),
        "kind": "helldiver",
    },
    # Doomslayer (DOOM): olive-green Praetor armor, dark grey chest, gold visor, crimson mark
    "swat": {
        "head": (68, 96, 52),
        "torso": (64, 92, 48),
        "limb": (76, 106, 58),
        "boot": (46, 50, 44),
        "accent": (196, 52, 40),
        "visor": (224, 174, 52),
        "armor_dark": (56, 60, 54),
        "glove": (52, 56, 50),
        "kind": "doom",
    },
    # John Wick: sleek charcoal-black suit, pale skin, white shirt + black tie, dark hair
    "bond": {
        "head": (214, 172, 140),
        "hair": (26, 24, 26),
        "torso": (32, 34, 38),
        "limb": (36, 38, 42),
        "boot": (22, 22, 24),
        "shirt": (236, 236, 238),
        "tie": (20, 20, 22),
        "glove": (214, 172, 140),
        "kind": "wick",
    },
    # T-800 (Terminator): biker leather jacket, dark shades, glowing red cyber-eye, metal forearm
    "bambo": {
        "head": (208, 166, 134),
        "hair": (46, 34, 24),
        "torso": (34, 34, 38),
        "limb": (38, 38, 42),
        "boot": (26, 26, 28),
        "shirt": (82, 84, 88),
        "accent": (236, 36, 36), # Glowing T-800 red eye
        "metal": (164, 172, 180),
        "glove": (208, 166, 134),
        "kind": "t800",
    },
    # HD Boxhead Zombie: grey-blue undead skin, torn white lab coat with bloodstains, dark hair
    "zombie": {
        "head": (152, 166, 178),
        "hair": (38, 40, 44),
        "torso": (228, 232, 236),
        "limb": (218, 222, 228),
        "boot": (68, 74, 80),
        "blood": (176, 28, 28),
        "glove": (146, 160, 172),
        "kind": "zombie",
    },
    # HD Boxhead Devil: bright crimson skin, twin black horns, glowing yellow eyes, dark hooves
    "devil": {
        "head": (212, 32, 28),
        "torso": (196, 28, 24),
        "limb": (184, 26, 22),
        "boot": (28, 24, 24),
        "horn": (26, 24, 24),
        "eye": (248, 220, 56),
        "glove": (160, 24, 20),
        "kind": "devil",
    },
    # Master Chief (Halo): sage-olive Mjolnir armor, metallic gold visor, dark undersuit
    "chief": {
        "head": (84, 108, 62),
        "torso": (76, 100, 56),
        "limb": (84, 108, 62),
        "boot": (42, 46, 42),
        "armor_dark": (44, 48, 46),
        "visor": (238, 182, 38),
        "accent": (218, 182, 74),
        "glove": (46, 50, 48),
        "kind": "chief",
    },
    # Gordon Freeman (Half-Life): bright orange HEV suit, charcoal plates, glasses & goatee
    "gordon": {
        "head": (216, 174, 142),
        "hair": (78, 52, 34),
        "torso": (232, 114, 24),
        "limb": (226, 108, 22),
        "boot": (48, 52, 58),
        "armor_dark": (46, 50, 56),
        "accent": (246, 186, 48),
        "glove": (52, 56, 62),
        "kind": "gordon",
    },
    # Mandalorian (Star Wars): brushed silver Beskar helmet + T-visor, brown flight suit, cape
    "mando": {
        "head": (186, 194, 204),
        "torso": (96, 68, 48),
        "limb": (106, 76, 54),
        "boot": (58, 42, 32),
        "beskar": (196, 204, 214),
        "visor": (20, 22, 26),
        "cape": (64, 62, 58),
        "glove": (74, 52, 38),
        "kind": "mando",
    },
    # Deadpool (Marvel): crimson tactical suit, black mask patches, white eyes, katana hilts
    "deadpool": {
        "head": (196, 28, 32),
        "torso": (196, 28, 32),
        "limb": (186, 26, 30),
        "boot": (34, 34, 38),
        "black": (26, 26, 30),
        "belt": (112, 68, 36),
        "eye": (246, 246, 248),
        "glove": (28, 28, 32),
        "kind": "deadpool",
    },
    # Rambo (First Blood): bare tanned torso, diagonal ammo bandolier, olive pants, red headband
    "rambo": {
        "head": (208, 162, 126),
        "hair": (30, 26, 24),
        "torso": (204, 158, 122),
        "limb": (204, 158, 122),
        "boot": (62, 74, 44),
        "bandana": (204, 28, 28),
        "belt": (58, 52, 40),
        "brass": (216, 178, 56),
        "glove": (36, 36, 38),
        "kind": "rambo",
    },
    # RoboCop: polished blue-silver titanium armor, full black visor, pale jaw, mechanical joints
    "robocop": {
        "head": (166, 176, 192),
        "skin": (214, 172, 146),
        "torso": (160, 172, 188),
        "limb": (148, 160, 178),
        "boot": (48, 52, 60),
        "visor": (20, 22, 26),
        "joint": (44, 48, 54),
        "glove": (48, 52, 58),
        "kind": "robocop",
    },
    # Kratos (God of War): ash-white skin, crimson Spartan tattoo, brown leather strap, dark beard
    "kratos": {
        "head": (226, 228, 226),
        "torso": (222, 224, 222),
        "limb": (218, 220, 218),
        "boot": (86, 56, 38),
        "tattoo": (188, 28, 28),
        "leather": (108, 68, 42),
        "beard": (36, 30, 28),
        "glove": (96, 62, 38),
        "kind": "kratos",
    },
    # Leon Kennedy (Resident Evil): dirty-blonde parted hair, shearling bomber jacket, tactical pants
    "leon": {
        "head": (218, 176, 144),
        "hair": (156, 118, 72),
        "torso": (96, 64, 42),
        "limb": (96, 64, 42),
        "boot": (44, 48, 54),
        "collar": (228, 214, 186),
        "shirt": (36, 38, 42),
        "glove": (38, 38, 42),
        "kind": "leon",
    },
}


def _build_weapon_cuboids(weapon: str, right_arm_center: tuple[float, float, float]) -> list[Cuboid]:
    ax, ay, az = right_arm_center
    res: list[Cuboid] = []
    if weapon == "handgun":
        res.append(Cuboid((ax, ay + 16.0, az + 2.0), (5.0, 18.0, 6.0), (54, 58, 62), bias=0.6))
        res.append(Cuboid((ax, ay + 10.0, az - 3.0), (4.5, 6.0, 7.0), (34, 34, 38), bias=0.5))
    elif weapon == "shotgun":
        res.append(Cuboid((ax - 3.0, ay + 15.0, az + 1.0), (5.5, 22.0, 6.0), (118, 72, 40), bias=0.6))
        res.append(Cuboid((ax - 3.0, ay + 28.0, az + 3.0), (5.0, 20.0, 4.5), (56, 60, 66), bias=0.7))
    elif weapon == "uzi":
        res.append(Cuboid((ax, ay + 15.0, az + 2.0), (5.5, 16.0, 6.5), (40, 42, 46), bias=0.6))
        res.append(Cuboid((ax, ay + 14.0, az - 5.0), (4.0, 5.0, 10.0), (30, 32, 36), bias=0.5))
        res.append(Cuboid((ax, ay + 24.0, az + 2.5), (3.5, 7.0, 3.5), (62, 66, 70), bias=0.7))
    elif weapon == "rocket":
        res.append(Cuboid((ax + 1.5, ay + 12.0, az + 8.0), (9.5, 38.0, 9.5), (78, 96, 52), bias=0.8))
        res.append(Cuboid((ax + 1.5, ay + 33.0, az + 8.0), (11.5, 7.0, 11.5), (176, 52, 42), bias=0.9))
    elif weapon == "railgun":
        res.append(Cuboid((ax - 2.0, ay + 18.0, az + 2.0), (8.0, 32.0, 8.5), (52, 62, 78), bias=0.7))
        res.append(Cuboid((ax - 2.0, ay + 24.0, az + 6.8), (5.0, 18.0, 2.5), (64, 212, 246), bias=0.85))
    return res


def _build_character_cuboids(
    skin_key: str,
    weapon: str,
    walk_phase: float,
    is_walking: bool,
    attack_t: float,
    is_devil: bool = False,
) -> list[Cuboid]:
    pal = SKINS[skin_key]
    kind = pal["kind"]
    sc = 1.16 if is_devil else 1.0

    # Walk swing angles (cos gives continuous +1 -> 0 -> -1 across ping-pong walk)
    leg_swing = math.cos(walk_phase) * 28.0 if is_walking else 0.0
    arm_swing = math.cos(walk_phase) * 24.0 if is_walking else 0.0
    bob_z = abs(math.sin(walk_phase)) * 2.5 if is_walking else 0.0

    cubs: list[Cuboid] = []

    # Boots / Legs (left lx=-8, right lx=+8)
    for side, lswing in ((-1.0, -leg_swing), (1.0, leg_swing)):
        lx = side * 8.0 * sc
        foot_y = math.sin(math.radians(lswing)) * 8.0
        cubs.append(Cuboid((lx, foot_y, (10.0 + bob_z) * sc), (11.0 * sc, 13.0 * sc, 20.0 * sc), pal["boot"], pitch=lswing))

    # Torso decals by skin
    torso_decals: dict[str, list] = {}
    if kind == "helldiver":
        torso_decals["front"] = [
            ((0.36, 0.08, 0.64, 0.92), (*pal["accent"], 255), True),
            ((0.16, 0.72, 0.84, 0.86), (176, 140, 26, 255), False),
        ]
        torso_decals["back"] = [
            ((0.38, 0.12, 0.62, 0.88), (*pal["accent"], 255), True),
        ]
    elif kind == "doom":
        torso_decals["front"] = [
            ((0.18, 0.18, 0.82, 0.68), (*pal["armor_dark"], 255), True),
            ((0.38, 0.28, 0.62, 0.50), (112, 194, 88, 255), False),
        ]
    elif kind == "wick":
        torso_decals["front"] = [
            ((0.30, 0.42, 0.70, 0.96), (*pal["shirt"], 255), True),
            ((0.43, 0.20, 0.57, 0.90), (*pal["tie"], 255), False),
        ]
    elif kind == "t800":
        torso_decals["front"] = [
            ((0.32, 0.16, 0.68, 0.96), (*pal["shirt"], 255), True),
            ((0.20, 0.30, 0.36, 0.88), (*pal["metal"], 255), False),
        ]
    elif kind == "zombie":
        torso_decals["front"] = [
            ((0.24, 0.28, 0.60, 0.78), (*pal["blood"], 255), False),
            ((0.36, 0.12, 0.64, 0.94), (178, 184, 192, 255), False),
        ]
    elif kind == "devil":
        torso_decals["front"] = [
            ((0.22, 0.24, 0.78, 0.72), (146, 22, 20, 255), False),
        ]
    elif kind == "chief":
        torso_decals["front"] = [
            ((0.12, 0.14, 0.88, 0.90), (*pal["armor_dark"], 255), True),
            ((0.18, 0.44, 0.82, 0.86), (*pal["torso"], 255), True),
            ((0.24, 0.68, 0.40, 0.78), (*pal["accent"], 255), False),
            ((0.06, 0.14, 0.94, 0.28), (*pal["armor_dark"], 255), True),
        ]
        torso_decals["back"] = [
            ((0.20, 0.34, 0.80, 0.86), (*pal["armor_dark"], 255), True),
        ]
    elif kind == "gordon":
        torso_decals["front"] = [
            ((0.10, 0.26, 0.90, 0.88), (*pal["armor_dark"], 255), True),
            ((0.22, 0.36, 0.78, 0.80), (*pal["torso"], 255), True),
            ((0.40, 0.48, 0.60, 0.70), (*pal["accent"], 255), True),
            ((0.06, 0.12, 0.94, 0.26), (*pal["armor_dark"], 255), True),
        ]
    elif kind == "mando":
        torso_decals["front"] = [
            ((0.14, 0.46, 0.86, 0.88), (*pal["beskar"], 255), True),
            ((0.44, 0.56, 0.56, 0.76), (138, 146, 158, 255), False),
            ((0.06, 0.16, 0.94, 0.30), (62, 40, 28, 255), True),
        ]
    elif kind == "deadpool":
        torso_decals["front"] = [
            ((0.06, 0.26, 0.24, 0.88), (*pal["black"], 255), True),
            ((0.76, 0.26, 0.94, 0.88), (*pal["black"], 255), True),
            ((0.04, 0.14, 0.96, 0.28), (*pal["belt"], 255), True),
            ((0.40, 0.12, 0.60, 0.30), (206, 46, 44, 255), True),
        ]
        torso_decals["back"] = [
            ((0.14, 0.28, 0.86, 0.86), (*pal["black"], 255), True),
        ]
    elif kind == "rambo":
        torso_decals["front"] = [
            ((0.0, 0.0, 1.0, 0.24), (*pal["boot"], 255), True),
            ((0.24, 0.24, 0.42, 0.94), (*pal["belt"], 255), True),
            ((0.26, 0.32, 0.40, 0.44), (*pal["brass"], 255), False),
            ((0.26, 0.54, 0.40, 0.66), (*pal["brass"], 255), False),
            ((0.26, 0.74, 0.40, 0.86), (*pal["brass"], 255), False),
        ]
    elif kind == "robocop":
        torso_decals["front"] = [
            ((0.14, 0.08, 0.86, 0.36), (*pal["joint"], 255), True),
            ((0.12, 0.42, 0.88, 0.88), (184, 196, 214, 255), True),
            ((0.47, 0.42, 0.53, 0.88), (*pal["joint"], 255), False),
        ]
    elif kind == "kratos":
        torso_decals["front"] = [
            ((0.16, 0.44, 0.42, 0.96), (*pal["tattoo"], 255), False),
            ((0.36, 0.24, 0.62, 0.64), (*pal["tattoo"], 255), False),
            ((0.62, 0.22, 0.84, 0.96), (*pal["leather"], 255), True),
            ((0.0, 0.0, 1.0, 0.24), (*pal["leather"], 255), True),
            ((0.40, 0.04, 0.60, 0.22), (206, 170, 64, 255), True),
        ]
        torso_decals["back"] = [
            ((0.20, 0.32, 0.44, 0.94), (*pal["tattoo"], 255), False),
            ((0.58, 0.24, 0.80, 0.96), (*pal["leather"], 255), True),
        ]
    elif kind == "leon":
        torso_decals["front"] = [
            ((0.18, 0.74, 0.82, 0.96), (*pal["collar"], 255), True),
            ((0.34, 0.32, 0.66, 0.80), (*pal["shirt"], 255), True),
            ((0.04, 0.10, 0.96, 0.24), (*pal["boot"], 255), True),
        ]

    # Torso
    torso_z = (41.0 + bob_z) * sc
    cubs.append(Cuboid((0.0, 0.0, torso_z), (27.0 * sc, 19.0 * sc, 42.0 * sc), pal["torso"], decals=torso_decals))

    # Capes & back props (-Y)
    if kind == "helldiver":
        cape_wave = (math.sin(walk_phase) * 5.0 if is_walking else 0.0) + 10.0
        cape_decals = {
            "back": [((0.15, 0.06, 0.85, 0.22), (*pal["cape_trim"], 255), True)]
        }
        cubs.append(Cuboid((0.0, -11.5, 36.0 + bob_z), (25.0, 4.0, 44.0), pal["cape"], pitch=-cape_wave, decals=cape_decals, bias=-0.35))
    elif kind == "mando":
        cape_wave = (math.sin(walk_phase) * 5.0 if is_walking else 0.0) + 10.0
        cubs.append(Cuboid((0.0, -11.5, 36.0 + bob_z), (24.0, 4.0, 42.0), pal["cape"], pitch=-cape_wave, bias=-0.35))
    elif kind == "deadpool":
        for side in (-1.0, 1.0):
            cubs.append(Cuboid((side * 6.5, -11.5, 52.0 + bob_z), (4.0, 4.0, 38.0), pal["black"], bias=-0.30))
            cubs.append(Cuboid((side * 6.5, -11.5, 73.0 + bob_z), (5.5, 5.5, 5.0), (176, 178, 184), bias=-0.28))

    # Head decals
    head_decals: dict[str, list] = {}
    if kind == "helldiver":
        head_decals["front"] = [
            ((0.12, 0.38, 0.88, 0.70), (*pal["visor"], 255), True),
        ]
        head_decals["top"] = [
            ((0.38, 0.12, 0.62, 0.88), (*pal["accent"], 255), False),
        ]
    elif kind == "doom":
        head_decals["front"] = [
            ((0.10, 0.34, 0.90, 0.72), (*pal["visor"], 255), True),
        ]
        head_decals["top"] = [
            ((0.32, 0.18, 0.68, 0.82), (*pal["armor_dark"], 255), False),
        ]
    elif kind == "wick":
        head_decals["top"] = [((0.0, 0.0, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["back"] = [((0.0, 0.25, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["left"] = [((0.0, 0.62, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["right"] = [((0.0, 0.62, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["front"] = [
            ((0.0, 0.68, 1.0, 1.0), (*pal["hair"], 255), False),
            ((0.20, 0.42, 0.36, 0.54), (24, 24, 26, 255), False),
            ((0.64, 0.42, 0.80, 0.54), (24, 24, 26, 255), False),
        ]
    elif kind == "t800":
        head_decals["top"] = [((0.0, 0.0, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["back"] = [((0.0, 0.35, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["left"] = [((0.0, 0.68, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["right"] = [((0.0, 0.68, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["front"] = [
            ((0.0, 0.72, 1.0, 1.0), (*pal["hair"], 255), False),
            # Dark shades + glowing red terminator eye on one lens
            ((0.12, 0.40, 0.46, 0.66), (18, 18, 22, 255), True),
            ((0.54, 0.40, 0.88, 0.66), (18, 18, 22, 255), True),
            ((0.64, 0.47, 0.78, 0.59), (*pal["accent"], 255), False),
        ]
    elif kind == "zombie":
        head_decals["top"] = [((0.0, 0.0, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["back"] = [((0.0, 0.35, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["left"] = [((0.0, 0.70, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["right"] = [((0.0, 0.70, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["front"] = [
            ((0.0, 0.74, 1.0, 1.0), (*pal["hair"], 255), False),
            ((0.20, 0.40, 0.36, 0.56), (26, 28, 32, 255), False),
            ((0.64, 0.40, 0.80, 0.56), (26, 28, 32, 255), False),
            ((0.36, 0.14, 0.64, 0.28), (64, 22, 24, 255), False),
        ]
    elif kind == "devil":
        head_decals["front"] = [
            ((0.18, 0.42, 0.38, 0.58), (*pal["eye"], 255), True),
            ((0.62, 0.42, 0.82, 0.58), (*pal["eye"], 255), True),
        ]
    elif kind == "chief":
        head_decals["front"] = [
            ((0.10, 0.36, 0.90, 0.70), (*pal["visor"], 255), True),
            ((0.24, 0.06, 0.76, 0.24), (*pal["armor_dark"], 255), True),
        ]
        head_decals["top"] = [
            ((0.30, 0.12, 0.70, 0.88), (*pal["armor_dark"], 255), False),
        ]
        head_decals["left"] = [((0.15, 0.36, 0.85, 0.54), (*pal["armor_dark"], 255), False)]
        head_decals["right"] = [((0.15, 0.36, 0.85, 0.54), (*pal["armor_dark"], 255), False)]
    elif kind == "gordon":
        head_decals["top"] = [((0.0, 0.0, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["back"] = [((0.0, 0.30, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["left"] = [((0.0, 0.66, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["right"] = [((0.0, 0.66, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["front"] = [
            ((0.0, 0.70, 1.0, 1.0), (*pal["hair"], 255), False),
            ((0.12, 0.44, 0.46, 0.62), (26, 26, 30, 255), True),
            ((0.54, 0.44, 0.88, 0.62), (26, 26, 30, 255), True),
            ((0.18, 0.48, 0.40, 0.58), (192, 224, 238, 255), False),
            ((0.60, 0.48, 0.82, 0.58), (192, 224, 238, 255), False),
            ((0.46, 0.51, 0.54, 0.56), (26, 26, 30, 255), False),
            ((0.30, 0.04, 0.70, 0.30), (*pal["hair"], 255), False),
        ]
    elif kind == "mando":
        head_decals["front"] = [
            ((0.12, 0.48, 0.88, 0.68), (*pal["visor"], 255), True),
            ((0.40, 0.12, 0.60, 0.66), (*pal["visor"], 255), False),
        ]
        head_decals["top"] = [
            ((0.40, 0.05, 0.60, 0.95), (146, 154, 164, 255), False),
        ]
        head_decals["left"] = [((0.20, 0.48, 0.95, 0.64), (*pal["visor"], 255), False)]
        head_decals["right"] = [((0.05, 0.48, 0.80, 0.64), (*pal["visor"], 255), False)]
    elif kind == "deadpool":
        head_decals["front"] = [
            ((0.12, 0.34, 0.44, 0.68), (*pal["black"], 255), True),
            ((0.56, 0.34, 0.88, 0.68), (*pal["black"], 255), True),
            ((0.18, 0.44, 0.38, 0.58), (*pal["eye"], 255), False),
            ((0.62, 0.44, 0.82, 0.58), (*pal["eye"], 255), False),
        ]
    elif kind == "rambo":
        head_decals["top"] = [((0.0, 0.0, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["back"] = [
            ((0.0, 0.25, 1.0, 1.0), (*pal["hair"], 255), False),
            ((0.0, 0.58, 1.0, 0.76), (*pal["bandana"], 255), True),
        ]
        head_decals["left"] = [
            ((0.0, 0.62, 1.0, 1.0), (*pal["hair"], 255), False),
            ((0.0, 0.58, 1.0, 0.76), (*pal["bandana"], 255), True),
        ]
        head_decals["right"] = [
            ((0.0, 0.62, 1.0, 1.0), (*pal["hair"], 255), False),
            ((0.0, 0.58, 1.0, 0.76), (*pal["bandana"], 255), True),
        ]
        head_decals["front"] = [
            ((0.0, 0.74, 1.0, 1.0), (*pal["hair"], 255), False),
            ((0.0, 0.58, 1.0, 0.76), (*pal["bandana"], 255), True),
            ((0.20, 0.40, 0.36, 0.52), (24, 24, 26, 255), False),
            ((0.64, 0.40, 0.80, 0.52), (24, 24, 26, 255), False),
        ]
    elif kind == "robocop":
        head_decals["front"] = [
            ((0.08, 0.0, 0.92, 0.38), (*pal["skin"], 255), False),
            ((0.04, 0.40, 0.96, 0.64), (*pal["visor"], 255), True),
            ((0.18, 0.49, 0.82, 0.55), (186, 42, 42, 255), False),
        ]
        head_decals["left"] = [((0.12, 0.40, 0.96, 0.64), (*pal["visor"], 255), True)]
        head_decals["right"] = [((0.04, 0.40, 0.88, 0.64), (*pal["visor"], 255), True)]
    elif kind == "kratos":
        head_decals["front"] = [
            ((0.14, 0.34, 0.38, 0.96), (*pal["tattoo"], 255), False),
            ((0.20, 0.42, 0.36, 0.54), (24, 24, 26, 255), False),
            ((0.64, 0.42, 0.80, 0.54), (24, 24, 26, 255), False),
            ((0.12, 0.0, 0.88, 0.34), (*pal["beard"], 255), False),
        ]
        head_decals["left"] = [((0.0, 0.0, 0.65, 0.30), (*pal["beard"], 255), False)]
        head_decals["right"] = [((0.35, 0.0, 1.0, 0.30), (*pal["beard"], 255), False)]
    elif kind == "leon":
        head_decals["top"] = [((0.0, 0.0, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["back"] = [((0.0, 0.28, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["left"] = [((0.0, 0.60, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["right"] = [((0.0, 0.60, 1.0, 1.0), (*pal["hair"], 255), False)]
        head_decals["front"] = [
            ((0.0, 0.64, 0.56, 1.0), (*pal["hair"], 255), False),
            ((0.56, 0.72, 1.0, 1.0), (*pal["hair"], 255), False),
            ((0.20, 0.40, 0.36, 0.52), (24, 24, 26, 255), False),
            ((0.64, 0.40, 0.80, 0.52), (24, 24, 26, 255), False),
        ]

    # Head cuboid (iconic tall Boxhead block)
    head_z = (79.0 + bob_z) * sc
    cubs.append(Cuboid((0.0, 0.0, head_z), (24.0 * sc, 22.0 * sc, 32.0 * sc), pal["head"], decals=head_decals, bias=0.15))

    # Devil twin horns
    if is_devil:
        cubs.append(Cuboid((-9.5, 0.0, 108.0 + bob_z), (7.5, 7.5, 22.0), pal["horn"], pitch=-12.0, bias=0.25))
        cubs.append(Cuboid((9.5, 0.0, 108.0 + bob_z), (7.5, 7.5, 22.0), pal["horn"], pitch=-12.0, bias=0.25))

    # Shoulder pauldrons
    if kind == "helldiver":
        cubs.append(Cuboid((-17.0, 0.0, 56.0 + bob_z), (10.0, 16.0, 12.0), pal["accent"], bias=0.2))
        cubs.append(Cuboid((17.0, 0.0, 56.0 + bob_z), (10.0, 16.0, 12.0), pal["accent"], bias=0.2))
    elif kind == "doom":
        cubs.append(Cuboid((-17.0, 0.0, 56.0 + bob_z), (10.5, 16.5, 13.0), pal["torso"], bias=0.2))
        cubs.append(Cuboid((17.0, 0.0, 56.0 + bob_z), (10.5, 16.5, 13.0), pal["accent"], bias=0.2))
    elif kind == "chief":
        cubs.append(Cuboid((-17.0, 0.0, 56.0 + bob_z), (10.5, 16.5, 13.0), pal["torso"], bias=0.2))
        cubs.append(Cuboid((17.0, 0.0, 56.0 + bob_z), (10.5, 16.5, 13.0), pal["torso"], bias=0.2))
    elif kind == "gordon":
        cubs.append(Cuboid((-17.0, 0.0, 56.0 + bob_z), (10.0, 16.0, 12.0), pal["armor_dark"], bias=0.2))
        cubs.append(Cuboid((17.0, 0.0, 56.0 + bob_z), (10.0, 16.0, 12.0), pal["armor_dark"], bias=0.2))
    elif kind == "mando":
        cubs.append(Cuboid((-17.0, 0.0, 56.0 + bob_z), (10.0, 16.0, 12.0), pal["beskar"], bias=0.2))
        cubs.append(Cuboid((17.0, 0.0, 56.0 + bob_z), (10.0, 16.0, 12.0), pal["beskar"], bias=0.2))
    elif kind == "robocop":
        cubs.append(Cuboid((-17.0, 0.0, 56.0 + bob_z), (10.0, 16.0, 12.0), pal["torso"], bias=0.2))
        cubs.append(Cuboid((17.0, 0.0, 56.0 + bob_z), (10.0, 16.0, 12.0), pal["torso"], bias=0.2))

    # Arms + Weapon Pose
    shoulder_z = (48.0 + bob_z) * sc
    if kind in ("zombie", "devil"):
        # Outstretched Boxhead zombie / devil arms
        lunge = math.sin(attack_t * math.pi) * 28.0 if attack_t > 0.0 else 0.0
        for side in (-1.0, 1.0):
            ax = side * 17.0 * sc
            arm_pitch = 88.0 - lunge * 0.4
            cubs.append(Cuboid((ax, 12.0 * sc, shoulder_z + 2.0 * sc), (9.5 * sc, 24.0 * sc, 9.5 * sc), pal["limb"], pitch=arm_pitch * 0.05, bias=0.25))
            cubs.append(Cuboid((ax, 25.0 * sc, shoulder_z + 2.0 * sc), (8.5 * sc, 7.0 * sc, 8.5 * sc), pal["glove"], bias=0.35))
    elif weapon in ("handgun", "uzi"):
        # Right arm aiming forward, left arm swinging
        cubs.append(Cuboid((-17.5, math.sin(math.radians(-arm_swing)) * 5.0, shoulder_z - 7.0), (8.5, 10.0, 24.0), pal["limb"], pitch=-arm_swing, bias=0.25))
        right_hand = (16.5, 13.0, shoulder_z + 1.0)
        cubs.append(Cuboid(right_hand, (8.5, 22.0, 8.5), pal["limb"], bias=0.3))
        cubs.append(Cuboid((16.5, 25.0, shoulder_z + 1.0), (7.5, 6.5, 7.5), pal["glove"], bias=0.4))
        cubs.extend(_build_weapon_cuboids(weapon, (16.5, 12.0, shoulder_z + 1.0)))
    elif weapon in ("shotgun", "rocket", "railgun"):
        # Both arms forward holding heavy weapon
        z_off = 5.0 if weapon == "rocket" else 1.0
        cubs.append(Cuboid((-15.0, 14.0, shoulder_z + z_off), (8.5, 22.0, 8.5), pal["limb"], bias=0.3))
        cubs.append(Cuboid((15.0, 14.0, shoulder_z + z_off), (8.5, 22.0, 8.5), pal["limb"], bias=0.3))
        cubs.extend(_build_weapon_cuboids(weapon, (10.0, 14.0, shoulder_z + z_off)))
    else:
        # Unarmed (grenade/barrel/mine/wall): both arms swinging cleanly
        for side, aswing in ((-1.0, arm_swing), (1.0, -arm_swing)):
            ax = side * 17.5
            cubs.append(Cuboid((ax, math.sin(math.radians(aswing)) * 5.0, shoulder_z - 7.0), (8.5, 10.0, 24.0), pal["limb"], pitch=aswing, bias=0.25))
            arm_c = pal["metal"] if (kind == "t800" and side > 0) else pal["glove"]
            cubs.append(Cuboid((ax, math.sin(math.radians(aswing)) * 7.0, shoulder_z - 19.0), (7.5, 8.5, 7.0), arm_c, pitch=aswing, bias=0.3))

    return cubs


def _render_cell(
    skin_key: str,
    anim_name: str,
    frame_idx: int,
    total_unique: int,
    cell_w: int,
    cell_h: int,
) -> Image.Image:
    ss = 2
    img = Image.new("RGBA", (cell_w * ss, cell_h * ss), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    is_devil = (skin_key == "devil")
    cx = (96.0 if is_devil else 88.0) * ss
    cy = (146.0 if is_devil else 120.0) * ss
    scale = 1.14 * ss

    parts = anim_name.split("_")
    dir_idx = int(parts[-1])
    mode = parts[-2]
    weapon = "_".join(parts[:-2]) if len(parts) >= 3 else ""

    if mode in ("dying", "dead"):
        # dir4: 0=E(0), 1=S(90), 2=W(180), 3=N(270)
        yaw_deg = dir_idx * 90.0
        if mode == "dead":
            body_pitch = -86.0
        else:
            t = frame_idx / float(max(total_unique - 1, 1))
            body_pitch = -t * 86.0
        walk_phase = 0.0
        attack_t = 0.0
        # Recenter falling body inside cell bounds so head/feet never clip
        fall_frac = abs(body_pitch) / 86.0
        ry = math.radians(yaw_deg)
        shift = fall_frac * (48.0 if is_devil else 49.0) * scale
        cx -= math.cos(ry) * shift
        cy -= math.sin(ry) * 0.55 * shift
        cy -= fall_frac * 12.0 * ss
    else:
        # dir8: 0=E, 1=SE, 2=S, 3=SW, 4=W, 5=NW, 6=N, 7=NE
        yaw_deg = dir_idx * 45.0
        body_pitch = 0.0
        is_walking = (mode == "walk")
        walk_phase = ((frame_idx / float(max(total_unique - 1, 1))) * math.pi) if is_walking else 0.0
        attack_t = (frame_idx / float(max(total_unique - 1, 1))) if mode == "attack" else 0.0

    cubs = _build_character_cuboids(skin_key, weapon, walk_phase, (mode == "walk" and body_pitch == 0.0), attack_t, is_devil=is_devil)
    _draw_cuboids(draw, cubs, body_pitch=body_pitch, yaw_deg=yaw_deg, cx=cx, cy=cy, scale=scale, outline_w=4)

    return img.resize((cell_w, cell_h), Image.Resampling.LANCZOS)


def _parse_tres_cells(tres_path: Path) -> list[tuple[tuple[int, int, int, int], str, int, int]]:
    txt = tres_path.read_text(encoding="utf-8")
    atlas: dict[str, tuple[int, int, int, int]] = {}
    for m in re.finditer(
        r'\[sub_resource type="AtlasTexture" id="([^"]+)"\]\s+atlas = [^\n]+\s+region = Rect2\((\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)',
        txt,
    ):
        atlas[m.group(1)] = tuple(int(m.group(i)) for i in range(2, 6))

    # Map each unique Rect2 cell to its best (anim_name, unique_frame_idx, unique_count)
    cell_map: dict[tuple[int, int, int, int], tuple[str, int, int]] = {}
    for m in re.finditer(r'"frames": \[(.*?)\],\s*"loop": \d+,\s*"name": &"([^"]+)"', txt, re.S):
        anim_name = m.group(2)
        tex_ids = re.findall(r'AtlasTexture_[^"]+', m.group(1))
        unique_regs: list[tuple[int, int, int, int]] = []
        for tid in tex_ids:
            reg = atlas.get(tid)
            if reg and reg not in unique_regs:
                unique_regs.append(reg)
        tot = len(unique_regs)
        for idx, reg in enumerate(unique_regs):
            if reg not in cell_map:
                cell_map[reg] = (anim_name, idx, tot)

    return [(reg, info[0], info[1], info[2]) for reg, info in cell_map.items()]


def _ensure_player_tres(skin_key: str) -> None:
    """Create or refresh {skin_key}_frames.tres from gijoe_frames.tres if needed."""
    tres_path = CHAR_DIR / f"{skin_key}_frames.tres"
    if skin_key == "gijoe" or tres_path.exists():
        return
    base_txt = (CHAR_DIR / "gijoe_frames.tres").read_text(encoding="utf-8")
    new_txt = base_txt.replace("gijoe_sheet.png", f"{skin_key}_sheet.png")
    # Strip existing UIDs so Godot assigns unique UIDs during import
    new_txt = re.sub(r'\s+uid="uid://[^"]+"', "", new_txt)
    tres_path.write_text(new_txt, encoding="utf-8")
    print(f"[HD NATIVE] Created {tres_path.name}")


def render_sheet(skin_key: str, png_name: str, tres_name: str) -> None:
    if skin_key not in ("gijoe", "swat", "bond", "bambo", "zombie", "devil"):
        _ensure_player_tres(skin_key)
    png_path = CHAR_DIR / png_name
    tres_path = CHAR_DIR / tres_name
    size_ref = png_path if png_path.exists() else (CHAR_DIR / "gijoe_sheet.png")
    with Image.open(size_ref) as existing:
        sheet_size = existing.size

    sheet = Image.new("RGBA", sheet_size, (0, 0, 0, 0))
    cells = _parse_tres_cells(tres_path)
    for (x, y, w, h), anim_name, idx, tot in cells:
        cell_img = _render_cell(skin_key, anim_name, idx, tot, w, h)
        sheet.paste(cell_img, (x, y))

    sheet.save(png_path)
    print(f"[HD NATIVE] {png_name} ({sheet_size[0]}x{sheet_size[1]}): rendered {len(cells)} cells")


def main() -> None:
    jobs = [
        ("gijoe", "gijoe_sheet.png", "gijoe_frames.tres"),
        ("swat", "swat_sheet.png", "swat_frames.tres"),
        ("bond", "bond_sheet.png", "bond_frames.tres"),
        ("bambo", "bambo_sheet.png", "bambo_frames.tres"),
        ("zombie", "zombie_sheet.png", "zombie_frames.tres"),
        ("devil", "devil_sheet.png", "devil_frames.tres"),
        ("chief", "chief_sheet.png", "chief_frames.tres"),
        ("gordon", "gordon_sheet.png", "gordon_frames.tres"),
        ("mando", "mando_sheet.png", "mando_frames.tres"),
        ("deadpool", "deadpool_sheet.png", "deadpool_frames.tres"),
        ("rambo", "rambo_sheet.png", "rambo_frames.tres"),
        ("robocop", "robocop_sheet.png", "robocop_frames.tres"),
        ("kratos", "kratos_sheet.png", "kratos_frames.tres"),
        ("leon", "leon_sheet.png", "leon_frames.tres"),
    ]
    filter_keys = set(sys.argv[1:])
    for skin_key, png_name, tres_name in jobs:
        if filter_keys and skin_key not in filter_keys:
            continue
        render_sheet(skin_key, png_name, tres_name)


if __name__ == "__main__":
    main()
