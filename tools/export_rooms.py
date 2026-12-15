"""
Boxhead 2Play SWF Room & Piece Exporter
Reads decompiled/boxhead2play_uncompressed.swf and decompiled/shapes/*.svg.
Exports:
  1. Clean SVG & metadata JSON for all 18 rooms (ROOM_Single_0001..0018)
     containing ONLY floor + floor decals (no editor markers, no _Size red X).
  2. Clean SVG for the 9 Piece.* types split into:
     - solid (walls, towers, columns, slabs without shadows)
     - shadow (drop shadows only, for floor z-layer)
  3. rooms_data.json with exact room sizes, Piece placements, collision boxes,
     and World_Init_* spawn points.
"""

import json
import math
import os
import re
import struct
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DECOMPILED = os.path.abspath(os.path.join(ROOT, "..", "boxhead2play_202011", "decompiled"))
SWF_PATH = os.path.join(DECOMPILED, "boxhead2play_uncompressed.swf")
SHAPES_DIR = os.path.join(DECOMPILED, "shapes")
OUT_ROOMS_DIR = os.path.join(ROOT, "assets", "rooms")
OUT_PIECES_DIR = os.path.join(OUT_ROOMS_DIR, "pieces")
OUT_SVG_DIR = os.path.join(ROOT, "scratch", "room_svgs")


class BitReader:
    def __init__(self, data: bytes, pos: int = 0):
        self.data = data
        self.byte_pos = pos
        self.bit_pos = 0

    def align(self) -> None:
        if self.bit_pos != 0:
            self.byte_pos += 1
            self.bit_pos = 0

    def read_ub(self, n: int) -> int:
        val = 0
        for _ in range(n):
            if self.byte_pos >= len(self.data):
                return val
            b = (self.data[self.byte_pos] >> (7 - self.bit_pos)) & 1
            val = (val << 1) | b
            self.bit_pos += 1
            if self.bit_pos == 8:
                self.bit_pos = 0
                self.byte_pos += 1
        return val

    def read_sb(self, n: int) -> int:
        if n == 0:
            return 0
        val = self.read_ub(n)
        if val & (1 << (n - 1)):
            val -= (1 << n)
        return val

    def read_fb(self, n: int) -> float:
        return self.read_sb(n) / 65536.0


def read_rect(br: BitReader):
    br.align()
    nb = br.read_ub(5)
    xmin = br.read_sb(nb) / 20.0
    xmax = br.read_sb(nb) / 20.0
    ymin = br.read_sb(nb) / 20.0
    ymax = br.read_sb(nb) / 20.0
    br.align()
    return (xmin, ymin, xmax, ymax)


def read_matrix(br: BitReader):
    br.align()
    sx, sy, r0, r1 = 1.0, 1.0, 0.0, 0.0
    if br.read_ub(1):
        nb = br.read_ub(5)
        sx = br.read_fb(nb)
        sy = br.read_fb(nb)
    if br.read_ub(1):
        nb = br.read_ub(5)
        r0 = br.read_fb(nb)
        r1 = br.read_fb(nb)
    nb = br.read_ub(5)
    tx = br.read_sb(nb) / 20.0
    ty = br.read_sb(nb) / 20.0
    br.align()
    # SWF matrix: [a=sx, b=r0, c=r1, d=sy, tx, ty]
    # SVG matrix(a, b, c, d, e, f) uses: x' = a*x + c*y + e, y' = b*x + d*y + f
    # Wait: in SWF, x' = sx*x + r1*y + tx, y' = r0*x + sy*y + ty!
    # So SWF (sx, r0, r1, sy, tx, ty) -> SVG matrix(sx, r0, r1, sy, tx, ty)!
    return (sx, r0, r1, sy, tx, ty)


def read_string(data: bytes, pos: int):
    end = data.index(0, pos)
    return data[pos:end].decode("utf-8", errors="replace"), end + 1


def parse_tags(data: bytes, pos: int, end: int):
    tags = []
    while pos < end:
        tcl = struct.unpack_from("<H", data, pos)[0]
        pos += 2
        tt, tl = tcl >> 6, tcl & 0x3F
        if tl == 0x3F:
            tl = struct.unpack_from("<I", data, pos)[0]
            pos += 4
        tags.append((tt, data[pos:pos + tl]))
        pos += tl
        if tt == 0:
            break
    return tags


def parse_po(st: int, sd: bytes):
    if st == 26:  # PlaceObject2
        fl = sd[0]
        p = 1
        depth = struct.unpack_from("<H", sd, p)[0]
        p += 2
        cid = None
        if fl & 2:
            cid = struct.unpack_from("<H", sd, p)[0]
            p += 2
        mat = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
        if fl & 4:
            mbr = BitReader(sd, p)
            mat = read_matrix(mbr)
            p = mbr.byte_pos
        if fl & 8:
            cbr = BitReader(sd, p)
            cbr.align()
            ha, hm = cbr.read_ub(1), cbr.read_ub(1)
            nb = cbr.read_ub(4)
            if hm:
                for _ in range(4):
                    cbr.read_sb(nb)
            if ha:
                for _ in range(4):
                    cbr.read_sb(nb)
            cbr.align()
            p = cbr.byte_pos
        if fl & 0x10:
            p += 2
        name = None
        if fl & 0x20:
            name, p = read_string(sd, p)
        return {"cid": cid, "depth": depth, "matrix": mat, "name": name}
    elif st == 70:  # PlaceObject3
        fl1, fl2 = sd[0], sd[1]
        p = 2
        depth = struct.unpack_from("<H", sd, p)[0]
        p += 2
        if fl2 & 0x10:
            _, p = read_string(sd, p)
        cid = None
        if fl1 & 2:
            cid = struct.unpack_from("<H", sd, p)[0]
            p += 2
        mat = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
        if fl1 & 4:
            mbr = BitReader(sd, p)
            mat = read_matrix(mbr)
            p = mbr.byte_pos
        return {"cid": cid, "depth": depth, "matrix": mat, "name": None}
    return None


def extract_shape_paths(shape_id: int):
    svg_path = os.path.join(SHAPES_DIR, f"{shape_id}.svg")
    with open(svg_path, "r", encoding="utf-8") as f:
        txt = f.read()
    # Extract inner content of <g transform="matrix(...)"> ... </g>
    # Note: JPEXS SVG has <g transform="matrix(1.0, 0.0, 0.0, 1.0, ox, oy)">
    # where path coordinates are already in SWF shape local space (origin = (0,0))!
    m = re.search(r'<g transform="matrix\([^)]+\)">(.*?)</g>', txt, re.DOTALL)
    if not m:
        return []
    inner = m.group(1).strip()
    paths = re.findall(r'<path\b[^>]*/>', inner)
    return paths


def get_shape_bounds(shape_id: int):
    svg_path = os.path.join(SHAPES_DIR, f"{shape_id}.svg")
    with open(svg_path, "r", encoding="utf-8") as f:
        txt = f.read()
    wm = re.search(r'width="([0-9.]+)px"', txt)
    hm = re.search(r'height="([0-9.]+)px"', txt)
    gm = re.search(r'<g transform="matrix\([^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*([^,]+),\s*([^)]+)\)"', txt)
    w = float(wm.group(1)) if wm else 0.0
    h = float(hm.group(1)) if hm else 0.0
    ox = float(gm.group(1)) if gm else 0.0
    oy = float(gm.group(2)) if gm else 0.0
    # Top-left in local SWF coords is (-ox, -oy), size is (w, h)
    return (-ox, -oy, w, h)


def piece_slug(piece_name: str) -> str:
    # Piece.WallPost -> wall_post, Piece.Slab_Large -> slab_large, etc.
    raw = piece_name.replace("Piece.", "")
    s = re.sub(r'([a-z0-9])([A-Z])', r'\1_\2', raw)
    s = re.sub(r'([A-Za-z])([0-9])', r'\1_\2', s)
    return s.lower().replace("__", "_")


def main():
    os.makedirs(OUT_ROOMS_DIR, exist_ok=True)
    os.makedirs(OUT_PIECES_DIR, exist_ok=True)
    os.makedirs(OUT_SVG_DIR, exist_ok=True)

    with open(SWF_PATH, "rb") as f:
        raw = f.read()
    br = BitReader(raw, 8)
    read_rect(br)
    main_tags = parse_tags(raw, br.byte_pos + 4, len(raw))

    exports = {}
    sprites = {}
    shapes = {}
    for tt, td in main_tags:
        if tt == 56:
            c = struct.unpack_from("<H", td, 0)[0]
            p = 2
            for _ in range(c):
                cid = struct.unpack_from("<H", td, p)[0]
                p += 2
                n, p = read_string(td, p)
                exports[cid] = n
        elif tt in (2, 22, 32, 83):
            cid = struct.unpack_from("<H", td, 0)[0]
            shapes[cid] = read_rect(BitReader(td, 2))
        elif tt == 39:
            cid = struct.unpack_from("<H", td, 0)[0]
            sprites[cid] = parse_tags(td, 4, len(td))

    # 1. Export Piece.* SVGs (solid + shadow) and collision metadata
    pieces_meta = {}
    for cid, name in sorted(exports.items()):
        if not name.startswith("Piece."):
            continue
        slug = piece_slug(name)
        base_shape_cid = None
        col_rect = None
        for st, sd in sprites[cid]:
            po = parse_po(st, sd)
            if not po or not po["cid"]:
                continue
            cname = exports.get(po["cid"], "")
            if cname == "World_Init_CollisionSolid":
                sx, _, _, sy, tx, ty = po["matrix"]
                col_x = round(tx / 32.0) * 32
                col_y = round(ty / 32.0) * 32
                col_w = round(sx) * 32
                col_h = round(sy) * 32
                col_rect = [col_x, col_y, col_w, col_h]
            elif po["name"] != "_Cover" and po["cid"] in shapes:
                base_shape_cid = po["cid"]

        if base_shape_cid is None:
            raise RuntimeError(f"Missing base shape for {name}")

        ox_neg, oy_neg, bw, bh = get_shape_bounds(base_shape_cid)
        # Pad 2px for stroke caps
        pad = 2
        svg_x = math.floor(ox_neg) - pad
        svg_y = math.floor(oy_neg) - pad
        svg_w = math.ceil(bw) + pad * 2
        svg_h = math.ceil(bh) + pad * 2

        paths = extract_shape_paths(base_shape_cid)
        shadow_paths = []
        solid_paths = []
        for idx, p_tag in enumerate(paths):
            # In FallenColumn1 (135.svg), path 0 is the floor shadow; path 2 is self-shading on the cylinder.
            if 'fill-opacity="0.2509804"' in p_tag and idx == 0:
                shadow_paths.append(p_tag)
            else:
                solid_paths.append(p_tag)

        # Anchor: SVG pixel (0,0) is at local SWF (-svg_x, -svg_y).
        # We store pivot_x = -svg_x, pivot_y = -svg_y so Godot Sprite2D offset places (0,0) at piece origin.
        for suffix, plist in [("solid", solid_paths), ("shadow", shadow_paths)]:
            svg_content = (
                f'<?xml version="1.0" encoding="UTF-8" standalone="no"?>\n'
                f'<svg xmlns="http://www.w3.org/2000/svg" width="{svg_w}" height="{svg_h}" viewBox="0 0 {svg_w} {svg_h}">\n'
                f'  <g transform="translate({-svg_x}, {-svg_y})">\n'
                + "\n".join(f"    {p}" for p in plist)
                + "\n  </g>\n</svg>\n"
            )
            with open(os.path.join(OUT_SVG_DIR, f"piece_{slug}_{suffix}.svg"), "w", encoding="utf-8") as f:
                f.write(svg_content)

        pieces_meta[name] = {
            "slug": slug,
            "svg_origin": [-svg_x, -svg_y],  # SWF (0,0) inside PNG
            "size": [svg_w, svg_h],
            "collision_rect": col_rect,  # [x, y, w, h] relative to SWF (0,0)
            "sort_y_offset": col_rect[1] + col_rect[3],  # bottom edge of collision footprint
            "has_shadow": len(shadow_paths) > 0,
        }
        print(f"Piece {name} -> {slug}: size={svg_w}x{svg_h}, pivot={[-svg_x, -svg_y]}, col={col_rect}")

    # 2. Export all 18 rooms
    rooms_data = {"pieces_meta": pieces_meta, "rooms": {}}
    room_entries = sorted(
        [(cid, name) for cid, name in exports.items() if name.startswith("ROOM_Single_")],
        key=lambda kv: kv[1],
    )

    for rcid, rname in room_entries:
        room_num = rname.replace("ROOM_Single_", "")  # "0001".."0018"
        room_w, room_h = 0, 0
        floor_layers = []  # (depth, svg_elements_str)
        pieces_list = []
        spawns = {
            "player1": [],
            "player2": [],
            "zombie": [],
            "devil": [],
            "barrel": [],
            "pickup": [],
            "wall": [],
        }

        for st, sd in sprites[rcid]:
            po = parse_po(st, sd)
            if not po or not po["cid"]:
                continue
            cid = po["cid"]
            cname = exports.get(cid, "")
            mat = po["matrix"]

            if po["name"] == "_Size":
                sub = [parse_po(sst, ssd) for sst, ssd in sprites.get(cid, [])]
                sub = [x for x in sub if x and x["cid"]]
                if sub:
                    b = shapes[sub[0]["cid"]]
                    room_w = int(round(b[2] * mat[0]))
                    room_h = int(round(b[3] * mat[3]))
            elif cname in pieces_meta:
                pm = pieces_meta[cname]
                px = mat[4]
                py = mat[5]
                pieces_list.append({
                    "type": cname,
                    "slug": pm["slug"],
                    "x": px,
                    "y": py,
                    "sort_y": py + pm["sort_y_offset"],
                    "collision_rect": [
                        px + pm["collision_rect"][0],
                        py + pm["collision_rect"][1],
                        pm["collision_rect"][2],
                        pm["collision_rect"][3],
                    ],
                })
            elif cname.startswith("World_Init_"):
                # Match CWorld.as: ConvertScreenToCell().CellCentre() except Pickup
                cx = math.floor(mat[4] / 32.0) * 32.0 + 16.0
                cy = math.floor(mat[5] / 32.0) * 32.0 + 16.0
                if cname == "World_Init_Player1":
                    spawns["player1"].append([cx, cy])
                elif cname == "World_Init_Player2":
                    spawns["player2"].append([cx, cy])
                elif cname == "World_Init_Zombie":
                    spawns["zombie"].append([cx, cy])
                elif cname == "World_Init_Devil":
                    spawns["devil"].append([cx, cy])
                elif cname == "World_Init_Barrel":
                    spawns["barrel"].append([cx, cy])
                elif cname == "World_Init_Pickup":
                    spawns["pickup"].append([round(mat[4], 2), round(mat[5], 2)])
                elif cname == "World_Init_Wall":
                    spawns["wall"].append([cx, cy])
            else:
                # Floor color, floor stain, or room outline
                a, b, c, d, tx, ty = mat
                if cid in shapes:
                    paths = extract_shape_paths(cid)
                    if paths:
                        g_str = (
                            f'<g transform="matrix({a}, {b}, {c}, {d}, {tx}, {ty})">\n'
                            + "\n".join(f"      {p}" for p in paths)
                            + "\n    </g>"
                        )
                        floor_layers.append((po["depth"], g_str))
                elif cid in sprites:
                    sub_parts = []
                    for sst, ssd in sprites[cid]:
                        spo = parse_po(sst, ssd)
                        if spo and spo["cid"] in shapes:
                            sa, sb, sc, sd2, stx, sty = spo["matrix"]
                            paths = extract_shape_paths(spo["cid"])
                            if paths:
                                sub_parts.append(
                                    f'<g transform="matrix({sa}, {sb}, {sc}, {sd2}, {stx}, {sty})">\n'
                                    + "\n".join(f"        {p}" for p in paths)
                                    + "\n      </g>"
                                )
                    if sub_parts:
                        g_str = (
                            f'<g transform="matrix({a}, {b}, {c}, {d}, {tx}, {ty})">\n'
                            + "\n".join(f"      {sp}" for sp in sub_parts)
                            + "\n    </g>"
                        )
                        floor_layers.append((po["depth"], g_str))

        # Sort floor layers by depth
        floor_layers.sort(key=lambda x: x[0])

        # Clean out-of-bounds spawns (e.g. room 0013 bottom edge y=1104 -> clamp inside 16..h-16)
        # and remove player2 spawns inside a Piece collision rect (e.g. room 0011)
        def point_in_col(x, y):
            for pc in pieces_list:
                rx, ry, rw, rh = pc["collision_rect"]
                if rx <= x <= rx + rw and ry <= y <= ry + rh:
                    return True
            return False

        for key in ["zombie", "devil"]:
            for pt in spawns[key]:
                pt[0] = max(16.0, min(float(room_w) - 16.0, pt[0]))
                pt[1] = max(16.0, min(float(room_h) - 16.0, pt[1]))

        spawns["player2"] = [pt for pt in spawns["player2"] if not point_in_col(pt[0], pt[1])]

        # Write clean floor SVG (clipped to 0 0 room_w room_h)
        floor_svg = (
            f'<?xml version="1.0" encoding="UTF-8" standalone="no"?>\n'
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{room_w}" height="{room_h}" viewBox="0 0 {room_w} {room_h}">\n'
            f'  <rect x="0" y="0" width="{room_w}" height="{room_h}" fill="#ebdcc7"/>\n'
            + "\n".join(f"  {g}" for _, g in floor_layers)
            + f'\n  <rect x="0.5" y="0.5" width="{room_w - 1}" height="{room_h - 1}" fill="none" stroke="#000000" stroke-width="1"/>\n'
            + "</svg>\n"
        )
        with open(os.path.join(OUT_SVG_DIR, f"room_{room_num}_floor.svg"), "w", encoding="utf-8") as f:
            f.write(floor_svg)

        rooms_data["rooms"][f"room_{room_num}"] = {
            "id": f"room_{room_num}",
            "number": int(room_num),
            "width": room_w,
            "height": room_h,
            "pieces": pieces_list,
            "spawns": spawns,
        }
        print(f"Room {room_num}: {room_w}x{room_h}, pieces={len(pieces_list)}, "
              f"p1={len(spawns['player1'])}, p2={len(spawns['player2'])}, "
              f"z={len(spawns['zombie'])}, d={len(spawns['devil'])}, "
              f"b={len(spawns['barrel'])}, pk={len(spawns['pickup'])}, w={len(spawns['wall'])}")

    json_path = os.path.join(OUT_ROOMS_DIR, "rooms_data.json")
    with open(json_path, "w", encoding="utf-8") as f:
        json.dump(rooms_data, f, indent=2)
    print(f"\nWrote {json_path}")


if __name__ == "__main__":
    main()
