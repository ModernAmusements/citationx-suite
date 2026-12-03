#!/usr/bin/env python3
"""Install the physical Head-Up Display combiner in the Citation X cockpit.

The suite's HUD symbology is drawn by CitationX_03_HUD.lua, but the glass it is
clipped to should be real geometry, not a painted rectangle. This tool adds one
transparent pane to the aircraft:

  objects/HUD/hud_glass.obj   one quad, BLEND_GLASS, own texture
  objects/HUD/hud_glass.png   512x512 RGBA: metal bezel + faint green tint

and attaches it to the ACF as a new `_obja` object. The pane position, size and
tilt are the same numbers as CHUD_CONFIG.mount_* in CitationX_03_HUD.lua - the
Lua HUD projects its four corners and clips the symbology to them, so the two
must stay in sync.

The ACF is backed up once as `Cessna_CitationX.acf.bak-hudglass`. Re-running the
tool is idempotent: it refuses to add a second copy.

  python3 tools/hud_glass.py            # build + install + attach
  python3 tools/hud_glass.py --remove   # detach (leaves the files on disk)
"""
import argparse
import os
import re
import shutil
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_AIRCRAFT = os.path.expanduser(
    "~/X-Plane 12/Aircraft/Cessna Citation X_mods")
ACF_NAME = "Cessna_CitationX.acf"

# --- must match CHUD_CONFIG.mount_* in Scripts/CitationX_03_HUD.lua ----------
MX, MY, MZ = -0.35, 1.155, 2.62     # captain's eye line, just over the glare shield
MW, MH = 0.170, 0.185               # metres
MTILT = 14.0                        # degrees, top tilted aft

OBJ_REL = "HUD/hud_glass.obj"
OBJ_DIR = "objects/HUD"


def png_rgba(path, w, h, pixels):
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(pixels[y * w * 4:(y + 1) * w * 4])

    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data
                + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff))

    out = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
           + chunk(b"IEND", b""))
    open(path, "wb").write(out)


def make_texture(path, size=512):
    px = bytearray(size * size * 4)
    frame = 30
    inner = 4
    for y in range(size):
        for x in range(size):
            i = (y * size + x) * 4
            dx = min(x, size - 1 - x)
            dy = min(y, size - 1 - y)
            d = min(dx, dy)
            if d < frame:
                # metal bezel: dark, with a lit inner lip
                if d < 3:
                    r, g, b, a = 12, 13, 15, 235
                elif d < frame - 3:
                    r, g, b, a = 42, 46, 50, 245
                else:
                    r, g, b, a = 92, 99, 104, 250
            elif d < frame + inner:
                r, g, b, a = 70, 96, 80, 120
            else:
                # combiner glass: faint green, transparent
                v = (y / size) * 10 + (x / size) * 4
                r, g, b, a = int(34 + v), int(58 + v * 1.6), int(44 + v), 10
            px[i:i + 4] = bytes((r, g, b, a))
    # a soft diagonal reflection streak
    for y in range(frame + inner, size - frame - inner):
        for x in range(frame + inner, size - frame - inner):
            if ((x + y) % size) < 60:
                i = (y * size + x) * 4
                a = px[i + 3]
                px[i + 3] = min(30, a + 7)
    png_rgba(path, size, size, px)


def make_obj(path):
    import math
    t = math.radians(MTILT)
    upy, upz = math.cos(t), math.sin(t)
    hw, hh = MW * 0.5, MH * 0.5
    bl = (MX - hw, MY - hh * upy, MZ - hh * upz)
    br = (MX + hw, MY - hh * upy, MZ - hh * upz)
    tr = (MX + hw, MY + hh * upy, MZ + hh * upz)
    tl = (MX - hw, MY + hh * upy, MZ + hh * upz)
    # faces the pilot (aft/up), both sides drawn
    nx, ny, nz = 0.0, -math.sin(t), math.cos(t)
    verts = [bl, br, tr, bl, tr, tl]
    uvs = [(0, 1), (1, 1), (1, 0), (0, 1), (1, 0), (0, 0)]
    lines = ["A", "800", "OBJ", "",
             "GLOBAL_cockpit_lit",
             "TEXTURE hud_glass.png",
             "GLOBAL_specular 1",
             "BLEND_GLASS",
             "POINT_COUNTS 6 0 0 6", ""]
    for v, uv in zip(verts, uvs):
        lines.append("VT %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f"
                     % (v[0], v[1], v[2], nx, ny, nz, uv[0], uv[1]))
    lines += ["", "ATTR_no_cull", "TRIS 0 6", ""]
    open(path, "w", encoding="utf-8").write("\n".join(lines))


def patch_acf(acf, remove=False):
    text = open(acf, encoding="utf-8", errors="surrogateescape").read()
    if remove:
        text = re.sub(r"^P _obja/28/_obj_flags 8195\n"
                      r"(?:P _obja/28/.*\n)*", "", text, flags=re.M)
        open(acf, "w", encoding="utf-8", errors="surrogateescape").write(text)
        print("  detached _obja/28")
        return
    if "_obja/28/" in text:
        print("  ACF already has _obja/28 - left alone")
        return
    bak = acf + ".bak-hudglass"
    if not os.path.exists(bak):
        shutil.copy2(acf, bak)
        print("  backed up", os.path.basename(bak))
    block = (
        "P _obja/28/_obj_flags 8195\n"
        "P _obja/28/_v10_att_body -1\n"
        "P _obja/28/_v10_att_file_stl %s\n"
        "P _obja/28/_v10_att_gear -1\n"
        "P _obja/28/_v10_att_phi_ref 0.000000000\n"
        "P _obja/28/_v10_att_psi_ref 0.000000000\n"
        "P _obja/28/_v10_att_the_ref 0.000000000\n"
        "P _obja/28/_v10_att_wing -1\n"
        "P _obja/28/_v10_att_x_acf_prt_ref 0.000000000\n"
        "P _obja/28/_v10_att_y_acf_prt_ref 0.000000000\n"
        "P _obja/28/_v10_att_z_acf_prt_ref 0.000000000\n"
        "P _obja/28/_v10_is_internal 0\n"
        "P _obja/28/_v10_steers_with_gear 0\n" % OBJ_REL)
    anchor = "P _obja/27/_v10_steers_with_gear 0\n"
    if anchor in text:
        text = text.replace(anchor, anchor + block, 1)
    else:
        text = text.rstrip("\n") + "\n" + block
    open(acf, "w", encoding="utf-8", errors="surrogateescape").write(text)
    print("  attached", OBJ_REL, "as _obja/28")


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--aircraft", default=DEFAULT_AIRCRAFT)
    ap.add_argument("--remove", action="store_true",
                    help="detach the object from the ACF")
    args = ap.parse_args()
    acf = os.path.join(args.aircraft, ACF_NAME)
    if args.remove:
        patch_acf(acf, remove=True)
        return
    d = os.path.join(args.aircraft, OBJ_DIR)
    os.makedirs(d, exist_ok=True)
    make_texture(os.path.join(d, "hud_glass.png"))
    make_obj(os.path.join(d, "hud_glass.obj"))
    print("  wrote", os.path.join(OBJ_DIR, "hud_glass.png"), "+ .obj")
    patch_acf(acf)
    print("done: reload the aircraft for the combiner to appear")


if __name__ == "__main__":
    main()
