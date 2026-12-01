#!/usr/bin/env python3
"""Project-paint artwork onto a Citation X texture atlas.

Livery artwork is drawn in *view space* - an ordinary 2D image of the aircraft
from one side, from above or from below - and this tool bakes it into the UV
atlas by rasterising the model, reading the texture coordinate behind every
covered view pixel, and splatting the artwork there.

That matters because this airframe's UV islands are wildly inconsistent: the
wing surfaces run 0.046 to 0.203 uv per metre across the span, one fuselage side
is authored mirrored, and the fuselage bands do not line up with the obvious
layout. Drawing straight into the atlas at guessed coordinates is what produced
the broken 2026-11-30 livery.

Layout for a Citation X:

  fuselage, both sides    objects/fuselage_wing/fuselage.obj   modes left, right
  wings, planform         objects/fuselage_wing/wing_L.obj     modes top, bottom
                          objects/fuselage_wing/wing_R.obj     modes top, bottom
  nacelles                objects/engine/engine.obj            modes left, right

Design layers for one bake run must all be the same pixel size (the --view-size,
default 2048x760). Draw in that frame and the artwork lands where you drew it.

Examples
--------
  # bake a design drawn for the side views into the fuselage atlas
  ./livery_bake.py --out /tmp/side.png --res 4096 --splat 3 \
      --view left:fuselage.obj:/tmp/design_left.png \
      --view right:fuselage.obj:/tmp/design_right.png

  # wing crosses: the wings are oversampled ~8x, so use a wide splat
  ./livery_bake.py --out /tmp/wings.png --res 4096 --splat 11 \
      --view top:wing_L.obj:/tmp/wl_u.png  --view bottom:wing_L.obj:/tmp/wl_l.png \
      --view top:wing_R.obj:/tmp/wr_u.png  --view bottom:wing_R.obj:/tmp/wr_l.png

  # where does a 3D point land in a view? (drawing helper)
  ./livery_bake.py --frame top:wing_L.obj --at -7.26,0.07,14.0

The output is a PNG at --res with the artwork and its alpha mask; composite it
over a clean 8K plate with `magick plate.png bake.png -compose over -composite`.

Depth-test conventions are the corrected ones - right uses +x, left -x, top +y,
bottom -y. See CONTEXT.md "Two rasteriser bugs" before changing them: an inverted
sign silently bakes a mirrored design or covers zero pixels.
"""
import argparse
import math
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from livery_render import load_obj          # noqa: E402  (same OBJ 800 parser)


def project(verts, mode):
    """Return (screen axis pair, depth axis) callables for a camera mode."""
    if mode in ("right", "left"):
        sign = -1.0 if mode == "right" else 1.0
        axis = lambda i: (sign * verts[i][2], verts[i][1])
        depth = lambda i: (verts[i][0] if mode == "right" else -verts[i][0])
    elif mode == "top":
        axis = lambda i: (verts[i][2], -verts[i][0])
        depth = lambda i: verts[i][1]
    elif mode == "bottom":
        axis = lambda i: (verts[i][2], verts[i][0])
        depth = lambda i: -verts[i][1]
    else:
        raise SystemExit("unknown mode %r (left right top bottom)" % mode)
    return axis, depth


def frame(verts, mode, width, height, pad=10):
    """Fit the model into the view. Returns (scale, ox, oy) in pixels per metre."""
    axis, _ = project(verts, mode)
    us = [axis(i)[0] for i in range(len(verts))]
    vs = [axis(i)[1] for i in range(len(verts))]
    scale = min((width - 2 * pad) / (max(us) - min(us)),
                (height - 2 * pad) / (max(vs) - min(vs)))
    return scale, pad - min(us) * scale, pad - min(vs) * scale


def to_pixels(point, mode, scale, ox, oy, height):
    """3D model point -> view pixel, for drawing a design layer by coordinates."""
    x, y, z = point
    if mode == "right":
        u, v = -z, y
    elif mode == "left":
        u, v = z, y
    elif mode == "top":
        u, v = z, -x
    else:
        u, v = z, x
    return ox + u * scale, height - (oy + v * scale)


def view_uv(verts, tris, mode, width, height):
    """Rasterise the model in a view; return the texture coordinate per pixel."""
    axis, depth = project(verts, mode)
    scale, ox, oy = frame(verts, mode, width, height)

    U = [None] * (width * height)
    V = [None] * (width * height)
    Z = [-1e9] * (width * height)

    for a, b, c in tris:
        pa, pb, pc = axis(a), axis(b), axis(c)
        x0, y0 = ox + pa[0] * scale, height - (oy + pa[1] * scale)
        x1, y1 = ox + pb[0] * scale, height - (oy + pb[1] * scale)
        x2, y2 = ox + pc[0] * scale, height - (oy + pc[1] * scale)
        minx = max(0, int(math.floor(min(x0, x1, x2))))
        maxx = min(width - 1, int(math.ceil(max(x0, x1, x2))))
        miny = max(0, int(math.floor(min(y0, y1, y2))))
        maxy = min(height - 1, int(math.ceil(max(y0, y1, y2))))
        den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(den) < 1e-9:
            continue
        idn = 1.0 / den
        da, db, dc = depth(a), depth(b), depth(c)
        (ua, va), (ub, vb), (uc, vc) = (verts[a][3], verts[a][4]), \
                                       (verts[b][3], verts[b][4]), \
                                       (verts[c][3], verts[c][4])
        for py in range(miny, maxy + 1):
            row = py * width
            dy = py + 0.5 - y2
            for px in range(minx, maxx + 1):
                dx = px + 0.5 - x2
                l0 = ((y1 - y2) * dx + (x2 - x1) * dy) * idn
                if l0 < -0.002:
                    continue
                l1 = ((y2 - y0) * dx + (x0 - x2) * dy) * idn
                if l1 < -0.002:
                    continue
                l2 = 1.0 - l0 - l1
                if l2 < -0.002:
                    continue
                d = l0 * da + l1 * db + l2 * dc
                k = row + px
                if d <= Z[k]:
                    continue
                Z[k] = d
                U[k] = l0 * ua + l1 * ub + l2 * uc
                V[k] = l0 * va + l1 * vb + l2 * vc
    return U, V, scale, ox, oy


def load_design(path, width, height):
    raw = path + ".rgba"
    subprocess.run(["magick", path, "-background", "none", "-alpha", "set",
                    "-depth", "8", "rgba:" + raw], check=True)
    with open(raw, "rb") as fh:
        data = fh.read()
    os.remove(raw)
    if len(data) != width * height * 4:
        raise SystemExit("%s is not %dx%d - design layers must match --view-size"
                         % (path, width, height))
    return data


def bake(views, out, res, splat):
    rgb = bytearray(b"\x00" * (res * res * 3))
    covered = bytearray(res * res)
    half = splat // 2

    for (obj_path, mode, design_path, width, height) in views:
        verts, tris = load_obj(obj_path)
        design = load_design(design_path, width, height)
        U, V, scale, ox, oy = view_uv(verts, tris, mode, width, height)
        hits = 0
        for py in range(height):
            row = py * width
            for px in range(width):
                k = row + px
                u = U[k]
                if u is None:
                    continue
                alpha = design[k * 4 + 3]
                if alpha == 0:
                    continue
                hits += 1
                tx = int(u * res) % res
                ty = int((1.0 - V[k]) * res) % res
                r, g, b = design[k * 4], design[k * 4 + 1], design[k * 4 + 2]
                for dy in range(-half, half + 1):
                    base = ((ty + dy) % res) * res
                    for dx in range(-half, half + 1):
                        t = base + (tx + dx) % res
                        if alpha >= covered[t]:
                            covered[t] = alpha
                            o = t * 3
                            rgb[o], rgb[o + 1], rgb[o + 2] = r, g, b
        print("  %-7s %-22s %7d px covered" % (mode, os.path.basename(obj_path), hits))
        if hits == 0:
            print("    WARNING: nothing baked for this view - usually a depth-sign "
                  "or design-layer mismatch", file=sys.stderr)

    tmp_rgb = out + ".rgb"
    tmp_cov = out + ".cov"
    with open(tmp_rgb, "wb") as fh:
        fh.write(bytes(rgb))
    with open(tmp_cov, "wb") as fh:
        fh.write(bytes(covered))
    subprocess.run(["magick", "-size", "%dx%d" % (res, res), "-depth", "8",
                    "rgb:" + tmp_rgb, out + "_rgb.png"], check=True)
    subprocess.run(["magick", "-size", "%dx%d" % (res, res), "-depth", "8",
                    "gray:" + tmp_cov, out + "_cov.png"], check=True)
    subprocess.run(["magick", out + "_rgb.png", out + "_cov.png",
                    "-alpha", "off", "-compose", "CopyOpacity", "-composite",
                    "png32:" + out], check=True)
    os.remove(tmp_rgb)
    os.remove(tmp_cov)
    os.remove(out + "_rgb.png")
    os.remove(out + "_cov.png")
    print("baked ->", out)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", "-o", help="output PNG (baked layer, with alpha)")
    ap.add_argument("--view", action="append", default=[],
                    metavar="MODE:OBJ:DESIGN",
                    help="bake DESIGN drawn for MODE of OBJ; repeatable")
    ap.add_argument("--res", type=int, default=4096, help="atlas resolution")
    ap.add_argument("--splat", type=int, default=3,
                    help="texels painted per view pixel (raise it when the object "
                         "is oversampled in the atlas, e.g. 11 for the wings)")
    ap.add_argument("--view-size", default="2048x760", help="design layer size")
    ap.add_argument("--frame", metavar="MODE:OBJ",
                    help="print the view transform for MODE:OBJ and exit")
    ap.add_argument("--at", help="with --frame: x,y,z model point to map to pixels")
    args = ap.parse_args(argv)

    width, height = (int(v) for v in args.view_size.lower().split("x"))

    if args.frame:
        mode, obj = args.frame.split(":", 1)
        verts, _ = load_obj(obj)
        scale, ox, oy = frame(verts, mode, width, height)
        print("mode=%s  scale=%.3f px/m  ox=%.1f  oy=%.1f  view=%dx%d"
              % (mode, scale, ox, oy, width, height))
        if args.at:
            point = tuple(float(v) for v in args.at.split(","))
            px, py = to_pixels(point, mode, scale, ox, oy, height)
            print("model %s -> pixel (%.1f, %.1f)" % (args.at, px, py))
            print("a 1.00 m feature spans %.1f px" % scale)
        return

    if not args.out or not args.view:
        ap.error("--out and at least one --view are required")

    views = []
    for spec in args.view:
        try:
            mode, obj, design = spec.split(":")
        except ValueError:
            ap.error("--view needs MODE:OBJ:DESIGN, got %r" % spec)
        views.append((obj, mode, design, width, height))
    bake(views, args.out, args.res, args.splat)


if __name__ == "__main__":
    main()
