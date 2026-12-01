#!/usr/bin/env python3
"""Render a Citation X livery to an image, straight from the OBJ/PNG pair.

Used to check a livery without launching X-Plane, and to generate the 800x450
aircraft-selection icon (which must be a real render, not a crop of the atlas).

The renderer is a small orthographic z-buffer rasteriser. It understands X-Plane
OBJ 800 (VT position/normal/uv blocks referenced through IDX10 batches and TRIS
draw calls), resolves each object's texture with the livery folder taking
priority over the aircraft folder, and composites every requested part into one
buffer so the wings, nacelles and fuselage interleave correctly.

Examples
--------
  # 3/4 view, the icon angle
  ./livery_render.py --aircraft "/path/Cessna Citation X_mods" \
      --livery "/path/Cessna Citation X_mods/liveries/Luftwaffe" \
      -o /tmp/icon.png --size 800x450 --yaw -44 --pitch 13

  # dead side views, nose-right and nose-left
  ./livery_render.py ... -o /tmp/right.png --size 1400x520 --yaw 88 --pitch 4
  ./livery_render.py ... -o /tmp/left.png  --size 1400x520 --yaw -88 --pitch 4

Angles are degrees. yaw 0 looks at the aircraft from behind, yaw +88 shows the
right-hand side with the nose on the right, yaw -88 the left-hand side with the
nose on the left. pitch > 0 looks down on the aircraft.

The depth-test conventions here are the corrected ones; see CONTEXT.md
"Two rasteriser bugs" before changing any of them.
"""
import argparse
import math
import os
import subprocess
import sys
import tempfile

DEFAULT_PARTS = ["fuselage_wing/fuselage.obj",
                 "fuselage_wing/wing_L.obj",
                 "fuselage_wing/wing_R.obj",
                 "engine/engine.obj",
                 "gear/gear.obj"]


# --------------------------------------------------------------------------- obj
def obj_texture(path):
    """Return the TEXTURE name declared by an OBJ 800 file, or None."""
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            parts = line.split()
            if not parts:
                continue
            if parts[0] == "TEXTURE":
                return parts[1] if len(parts) > 1 else None
            if parts[0] == "TRIS":       # TEXTURE always precedes geometry
                break
    return None


def load_obj(path):
    """Parse an OBJ 800: returns vertices [(x,y,z,u,v)] and triangles [(a,b,c)]."""
    verts, idx, tris = [], [], []
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            if line.startswith("VT "):
                p = line.split()
                verts.append((float(p[1]), float(p[2]), float(p[3]),
                              float(p[7]), float(p[8])))
            elif line.startswith("IDX"):
                idx.extend(int(v) for v in line.split()[1:])
            elif line.startswith("TRIS "):
                p = line.split()
                start, count = int(p[1]), int(p[2])
                for i in range(0, count, 3):
                    tris.append((idx[start + i], idx[start + i + 1], idx[start + i + 2]))
    return verts, tris


# ------------------------------------------------------------------------ texture
_texcache = {}


def load_texture(png, size):
    key = (png, size)
    if key in _texcache:
        return _texcache[key]
    raw = os.path.join(tempfile.gettempdir(), "_livery_tex_%d.rgb" % os.getpid())
    subprocess.run(["magick", png, "-resize", "%dx%d!" % (size, size),
                    "-depth", "8", "rgb:" + raw], check=True)
    with open(raw, "rb") as fh:
        data = fh.read()
    os.remove(raw)
    if len(data) != size * size * 3:
        raise SystemExit("texture %s is not %dx%d" % (png, size, size))
    _texcache[key] = (data, size)
    return _texcache[key]


def _texture_candidates(folder, name):
    """Same basename, but X-Plane ships PNG *or* DDS - accept either."""
    stem = os.path.splitext(name)[0]
    return [os.path.join(folder, name),
            os.path.join(folder, stem + ".png"),
            os.path.join(folder, stem + ".dds")]


def resolve_texture(obj_path, aircraft, livery):
    """Livery folder wins, then the aircraft folder, resolved by relative path."""
    name = obj_texture(obj_path)
    if not name:
        return None
    rel = os.path.relpath(os.path.dirname(obj_path), aircraft)
    search = []
    if livery:
        search.append(os.path.join(livery, rel))
    search.append(os.path.join(aircraft, rel))
    for folder in search:
        for cand in _texture_candidates(folder, name):
            if os.path.exists(cand):
                return os.path.normpath(cand)
    return None


# ------------------------------------------------------------------------- render
def render(parts, out, width, height, yaw, pitch, background, fill, texsize):
    cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))

    scene, xs, ys = [], [], []
    for obj_path, png_path in parts:
        verts, tris = load_obj(obj_path)
        tex, tw = load_texture(png_path, texsize)
        pts = []
        for (x, y, z, u, v) in verts:
            X = x * cy - z * sy
            Z = x * sy + z * cy
            Y = y * cp + Z * sp
            Z2 = -y * sp + Z * cp
            pts.append((X, Y, Z2, u, v))
            xs.append(X)
            ys.append(Y)
        scene.append((pts, tris, tex, tw))
    if not scene:
        raise SystemExit("nothing to render")

    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    scale = min((width * fill) / (x1 - x0), (height * fill) / (y1 - y0))
    ox = width / 2 - (x0 + x1) / 2 * scale
    oy = height / 2 + (y0 + y1) / 2 * scale

    img = bytearray(bytes(background) * (width * height))
    zbuf = [-1e9] * (width * height)

    for pts, tris, tex, tw in scene:
        n = len(pts)
        for tri in tris:
            a, b, c = tri
            if a >= n or b >= n or c >= n:
                continue
            pa, pb, pc = pts[a], pts[b], pts[c]
            xA, yA = ox + pa[0] * scale, oy - pa[1] * scale
            xB, yB = ox + pb[0] * scale, oy - pb[1] * scale
            xC, yC = ox + pc[0] * scale, oy - pc[1] * scale
            minx = max(0, int(min(xA, xB, xC)))
            maxx = min(width - 1, int(max(xA, xB, xC)) + 1)
            miny = max(0, int(min(yA, yB, yC)))
            maxy = min(height - 1, int(max(yA, yB, yC)) + 1)
            den = (yB - yC) * (xA - xC) + (xC - xB) * (yA - yC)
            if abs(den) < 1e-9:
                continue
            idn = 1.0 / den
            for py in range(miny, maxy + 1):
                base = py * width
                dy = py + 0.5 - yC
                for px in range(minx, maxx + 1):
                    dx = px + 0.5 - xC
                    l0 = ((yB - yC) * dx + (xC - xB) * dy) * idn
                    if l0 < 0:
                        continue
                    l1 = ((yC - yA) * dx + (xA - xC) * dy) * idn
                    if l1 < 0:
                        continue
                    l2 = 1.0 - l0 - l1
                    if l2 < 0:
                        continue
                    d = l0 * pa[2] + l1 * pb[2] + l2 * pc[2]
                    k = base + px
                    if d <= zbuf[k]:
                        continue
                    zbuf[k] = d
                    u = l0 * pa[3] + l1 * pb[3] + l2 * pc[3]
                    v = l0 * pa[4] + l1 * pb[4] + l2 * pc[4]
                    ti = ((int((1.0 - v) * tw) % tw) * tw + (int(u * tw) % tw)) * 3
                    o = k * 3
                    img[o] = tex[ti]
                    img[o + 1] = tex[ti + 1]
                    img[o + 2] = tex[ti + 2]

    ppm = out + ".ppm"
    with open(ppm, "wb") as fh:
        fh.write(b"P6\n%d %d\n255\n" % (width, height))
        fh.write(bytes(img))
    subprocess.run(["magick", ppm, out], check=True)
    os.remove(ppm)
    print("wrote", out)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--aircraft", required=True, help="aircraft folder (contains objects/)")
    ap.add_argument("--livery", help="livery folder (contains objects/); optional")
    ap.add_argument("-o", "--out", required=True)
    ap.add_argument("--size", default="800x450", help="WxH, default 800x450")
    ap.add_argument("--yaw", type=float, default=-44.0)
    ap.add_argument("--pitch", type=float, default=13.0)
    ap.add_argument("--bg", default="808080", help="background hex, no #")
    ap.add_argument("--fill", type=float, default=0.74, help="fraction of the frame used")
    ap.add_argument("--parts", nargs="*", default=DEFAULT_PARTS,
                    help="object paths relative to the aircraft folder")
    ap.add_argument("--texsize", type=int, default=2048, help="texture sampling size")
    args = ap.parse_args(argv)

    width, height = (int(v) for v in args.size.lower().split("x"))
    bg = tuple(int(args.bg[i:i + 2], 16) for i in (0, 2, 4))

    parts = []
    for rel in args.parts:
        obj = os.path.join(args.aircraft, "objects", rel)
        if not os.path.exists(obj):
            print("skip (missing):", obj, file=sys.stderr)
            continue
        png = resolve_texture(obj, args.aircraft, args.livery)
        if not png:
            print("skip (no texture):", obj, file=sys.stderr)
            continue
        parts.append((obj, png))
    render(parts, args.out, width, height, args.yaw, args.pitch, bg, args.fill, args.texsize)


if __name__ == "__main__":
    main()
