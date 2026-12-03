#!/usr/bin/env python3
"""Build the Luftwaffe livery for the Citation X from the supplied paint-kit SVG.

The aircraft's textures are a projection-painted atlas, so this tool never draws
into the atlas directly. It:

  1. takes the genuine 8K *plain white* Laminar albedos (unmarked: every panel
     line, rivet, window and door intact) and greys them down,
  2. lifts the markings out of the paint-kit SVG as standalone vector decals,
  3. composes design layers in *model space* - metres, not texture pixels - for
     each view the bake needs (both fuselage sides, both wings top and bottom,
     both nacelle sides),
  4. bakes those through tools/livery_bake.py and composites the result onto the
     grey plate, and
  5. renders a real 3D icon from the finished textures.

Layout produced (all 8192 square except the icon and the normal maps):

  <livery>/objects/fuselage_wing/fuselage.png     8K   fuselage + wings
  <livery>/objects/fuselage_wing/fuselage_LIT.png 8K   copied from plain white
  <livery>/objects/fuselage_wing/fuselage_NRM.png 4K   matte finish override
  <livery>/objects/engine/engine.png              8K   nacelles
  <livery>/objects/engine/engine_NRM.png          2K   matte finish override
  <livery>/Cessna_CitationX_icon11.png            800x450
  <livery>/Cessna_CitationX_icon11_thumb.png      174x107

Usage
-----
  ./tools/livery_luftwaffe.py                 # full rebuild into the livery
  ./tools/livery_luftwaffe.py --stage design   # only re-render design layers
  ./tools/livery_luftwaffe.py --stage materials # only the matte normal maps
  ./tools/livery_luftwaffe.py --work /tmp/lw   # keep intermediates visible

Design notes (change these and re-run to restyle):

  * RIBBON_TOP is the black/red/gold cheatline centreline in metres: z is
    measured aft from the nose tip, y above the model datum.
  * Decal anchors are given as (z, y) in metres and are converted to view pixels
    with the same frame livery_bake.py uses, so the drawing lands where you say.
  * Wings are anchored by span station (|x|) and chord position, not by atlas uv.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from livery_bake import load_obj, frame, bake                 # noqa: E402

DEFAULT_AIRCRAFT = os.path.expanduser(
    "~/X-Plane 12/Aircraft/Cessna Citation X_mods")
DEFAULT_SVG = os.path.join(ROOT, "LUFTWAFFE", "fusuale-svg.svg")
LIVERY = "Luftwaffe"
PLATE_LIVERY = "plain white"

# --- palette (taken from the paint-kit SVG) ----------------------------------
BLACK = "#111111"
RED = "#BE0803"
GOLD = "#E4A216"
STENCIL = "#23262a"
INTERIOR_TINT = "#6b727a"
INTERIOR_TINT_PCT = "12%"
INTERIOR_DARKEN = "1.02"
TITLE_TEXT = "FLUGEREITSCHAFT"
GREY_LEVEL = "0.50"        # 214-ish white base * 0.50 ~ KC-130J gunship grey
MATTE_GLOSS = "0.22"       # normal-map alpha: 1.0 mirror, 0.0 chalk (military paint)
CROSS_SIZE = 0.95          # wing cross, metres
CROSS_SPAN = 6.90          # |x| station of the wing cross
CROSS_CHORD = 13.55        # z of the wing cross (local mid chord)

# cheatline: top edge in metres, keyed on z (aft from the nose)
RIBBON_TOP = [(0.15, 1.06), (1.10, 0.955), (2.40, 0.912), (5.0, 0.900),
              (9.0, 0.900), (12.0, 0.905), (14.2, 0.930), (15.5, 0.960),
              (16.0, 0.960), (16.35, 1.020)]
RIBBON_H = 0.086           # per stripe; three stripes = 0.258 m
BAND_GAP = (9.95, 12.15)   # break in the stripe for the fuselage cross

# --- decals lifted from the SVG (rect in the 1024 x 1024 paint kit) ----------
STAMPS = {
    # name        x0      y0      x1      y1     keep
    "title":     (295.0,  19.5,  450.0,  42.5,  "dark"),
    "gaf":       (696.0, 300.0,  766.0, 334.0,  "dark"),
    "gafcross":  (764.0, 289.0,  818.0, 344.0,  "dark"),
    "num01":     (816.0, 298.0,  852.0, 336.0,  "dark"),
    "cross":     (76.0,  831.0,  133.0,  888.0,  "any"),
    "flag":      (960.0, 565.0, 1000.0,  590.0,  "any"),
    "nacelle":   (440.0, 414.0,   528.0, 454.0,  "any"),
}

NUM = re.compile(r'-?\d*\.?\d+(?:[eE][-+]?\d+)?')


# ---------------------------------------------------------------- svg parsing
def parse_paths(svg_text):
    """Flatten the paint kit into [(fill, bbox, d)]; it uses absolute paths only."""
    out = []
    for m in re.finditer(r'<path\b([^>]*)>', svg_text):
        attrs = m.group(1)
        d = re.search(r'd="([^"]*)"', attrs)
        fill = re.search(r'fill="([^"]*)"', attrs)
        if not d:
            continue
        d = d.group(1)
        xs, ys, i, nums = [], [], 0, []
        while i < len(d):
            c = d[i]
            if c in 'MLC':
                i += 1
                while i < len(d) and d[i] not in 'MLCZ':
                    mm = NUM.match(d, i)
                    if not mm:
                        break
                    nums.append(float(mm.group()))
                    i = mm.end()
                    while i < len(d) and d[i] in ' ,\n\r\t':
                        i += 1
                for k in range(0, len(nums) - 1, 2):
                    xs.append(nums[k])
                    ys.append(nums[k + 1])
                nums = []
            elif c == 'Z':
                i += 1
            else:
                i += 1
        if xs:
            out.append((fill.group(1) if fill else '#000000',
                        (min(xs), min(ys), max(xs), max(ys)), d))
    return out


def _dark(fill):
    if not re.fullmatch(r'#[0-9a-fA-F]{6}', fill):
        return False
    return max(int(fill[1:3], 16), int(fill[3:5], 16), int(fill[5:7], 16)) < 70


# ------------------------------------------------------------------- the work
class Builder:
    def __init__(self, args):
        self.aircraft = os.path.abspath(args.aircraft)
        self.svg = os.path.abspath(args.svg)
        self.work = os.path.abspath(args.work)
        self.livery = os.path.join(self.aircraft, "liveries", args.livery)
        self.design = os.path.join(self.work, "design")
        self.img = os.path.join(self.design, "img")
        self.stamps = os.path.join(self.work, "stamps")
        self.plate = os.path.join(self.work, "plate")
        self.res = args.res
        for p in (self.work, self.design, self.img, self.stamps, self.plate):
            os.makedirs(p, exist_ok=True)

    # -- helpers -------------------------------------------------------------
    def run(self, *cmd):
        subprocess.run(list(cmd), check=True)

    def magick(self, *args):
        self.run("magick", *args)

    def obj(self, rel):
        return os.path.join(self.aircraft, "objects", rel)

    def plain(self, rel):
        return os.path.join(self.aircraft, "liveries", PLATE_LIVERY, "objects", rel)

    # -- 1. stamps -----------------------------------------------------------
    def build_stamps(self):
        text = open(self.svg, encoding='utf-8').read()
        paths = parse_paths(text)
        defs = re.search(r'<defs>.*?</defs>', text, re.S)
        defs = defs.group(0) if defs else ''
        for name, (x0, y0, x1, y1, keep) in STAMPS.items():
            chosen = []
            for fill, (bx0, by0, bx1, by1), d in paths:
                if fill.startswith('url'):
                    continue
                if bx0 < x0 - 0.4 or by0 < y0 - 0.4 or bx1 > x1 + 0.4 or by1 > y1 + 0.4:
                    continue
                if keep == "dark" and not _dark(fill):
                    continue
                if (bx1 - bx0) * (by1 - by0) < 6.0:      # stipple / specks
                    continue
                chosen.append((fill, d))
            w, h, scale = x1 - x0, y1 - y0, 16
            body = ''.join('<path fill="%s" d="%s"/>' % (f, d) for f, d in chosen)
            svg = ('<?xml version="1.0" encoding="utf-8"?>'
                   '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" '
                   'viewBox="%f %f %f %f">%s%s</svg>'
                   % (round(w * scale), round(h * scale), x0, y0, w, h, defs, body))
            dst = os.path.join(self.stamps, name)
            open(dst + ".svg", "w", encoding="utf-8").write(svg)
            self.run("rsvg-convert", "-w", str(round(w * scale)), "-h",
                     str(round(h * scale)), dst + ".svg", "-o", dst + ".png")
            print("  stamp %-9s %2d paths  %.1f x %.1f paint-kit units"
                  % (name, len(chosen), w, h))

    # -- 2. plates -----------------------------------------------------------
    def build_plates(self):
        # neutral grey: kill the stock red walkway/fold lines, cool it a touch,
        # then scale the white base down to a light military grey
        for rel, out in (("fuselage_wing/fuselage.dds", "fus_grey.png"),
                         ("engine/engine.dds", "eng_grey.png")):
            src = self.plain(rel)
            if not os.path.exists(src):
                raise SystemExit("missing clean plate: %s" % src)
            # -alpha off first: the stock DXT5 plates carry an alpha channel and
            # -evaluate multiply hits *every* channel, including alpha. Leaving it
            # on ships a 78 %-opaque texture, which X-Plane blends against the
            # cabin - the aircraft reads white and see-through.
            self.magick(src, "-alpha", "off", "-modulate", "100,0,100",
                        "-fill", "#c3c8cc", "-colorize", "6%",
                        "-evaluate", "multiply", GREY_LEVEL, "-depth", "8",
                        "-define", "png:color-type=2", os.path.join(self.plate, out))
            print("  plate", out)

    # -- 3. design layers ----------------------------------------------------
    def view(self, obj, mode, w, h):
        return DesignView(obj, mode, w, h)

    def _render(self, parts, out):
        svg = out[:-4] + ".svg"
        open(svg, "w", encoding="utf-8").write("\n".join(parts + ["</svg>"]))
        self.run("rsvg-convert", svg, "-o", out)

    def stamp(self, name, cx, cy, height_px):
        sw, sh = map(int, subprocess.run(
            ["magick", "identify", "-format", "%w %h",
             os.path.join(self.stamps, name + ".png")],
            capture_output=True, text=True, check=True).stdout.split())
        w = height_px * sw / sh
        return ('<g transform="translate(%.2f %.2f)"><image x="%.2f" y="%.2f" '
                'width="%.2f" height="%.2f" xlink:href="img/%s.png"/></g>'
                % (cx, cy, -w / 2, -height_px / 2, w, height_px, name))

    def text(self, body, cx, cy, size_px, fill="#111111", tracking=0.0):
        ls = ' letter-spacing="%.2f"' % tracking if tracking else ''
        return ('<g transform="translate(%.2f %.2f)"><text x="0" y="0" fill="%s" '
                'font-family="Arial Narrow" font-weight="bold" font-size="%.2f" '
                'text-anchor="middle" dominant-baseline="central"%s>%s</text></g>'
                % (cx, cy, fill, size_px, ls, body))

    def build_designs(self):
        for f in os.listdir(self.stamps):
            if f.endswith(".png"):
                shutil.copy(os.path.join(self.stamps, f), os.path.join(self.img, f))
        self.fuselage_sides()
        self.wings()
        self.nacelles()

    def fuselage_sides(self):
        obj = self.obj("fuselage_wing/fuselage.obj")
        for mode in ("left", "right"):
            v = self.view(obj, mode, 8192, 3040)
            px = lambda m: m * v.scale
            parts = svg_open(v.w, v.h)
            for z0, z1 in ((0.15, BAND_GAP[0]), (BAND_GAP[1], RIBBON_TOP[-1][0])):
                for i, colour in enumerate((BLACK, RED, GOLD)):
                    top = [(z, y - i * RIBBON_H) for z, y in RIBBON_TOP]
                    parts.append(ribbon(v, z0, z1, top, RIBBON_H, colour,
                                        taper_in=1.45 if z0 < 1 else 0.0,
                                        taper_out=0.85 if z1 > 16 else 0.0))
            x, y = v.mv(0.0, 0.190, 1.95)          # GAF 01 on the nose
            hh = px(0.225)
            parts += [self.stamp("gaf", x - px(0.50), y, hh),
                      self.stamp("gafcross", x + px(0.02), y, hh),
                      self.stamp("num01", x + px(0.52), y, hh)]
            # title wording comes from the pilot's paint kit (FLUGEREITSCHAFT,
            # not LUFTWAFFE); typeset so it stays vector-crisp at 8K
            x, y = v.mv(0.0, 0.300, 6.25)
            parts.append(self.text(TITLE_TEXT, x, y, px(0.300),
                                   tracking=px(0.010)))
            x, y = v.mv(0.0, 0.760, 11.05)         # fuselage cross
            parts.append(self.stamp("cross", x, y, px(0.88)))
            x, y = v.mv(0.0, 3.250, 19.10)         # fin flash
            parts.append(self.stamp("flag", x, y, px(0.48)))
            x, y = v.mv(0.0, 2.600, 17.60)         # fin cross
            parts.append(self.stamp("cross", x, y, px(0.62)))
            self._render(parts, os.path.join(self.design, "side_%s.png" % mode))
            print("  design side_%s  %dx%d" % (mode, v.w, v.h))

    def wings(self):
        for tag, rel in (("wl", "fuselage_wing/wing_L.obj"),
                         ("wr", "fuselage_wing/wing_R.obj")):
            obj = self.obj(rel)
            for mode in ("top", "bottom"):
                v = self.view(obj, mode, 6144, 6144)
                px = lambda m: m * v.scale
                x = -CROSS_SPAN if "_L" in rel else CROSS_SPAN
                cx, cy = v.mv(x, 0.15, CROSS_CHORD)
                parts = svg_open(v.w, v.h)
                parts.append(self.stamp("cross", cx, cy, px(CROSS_SIZE)))
                self._render(parts, os.path.join(self.design, "%s_%s.png" % (tag, mode)))
                print("  design %s_%s" % (tag, mode))

    def nacelles(self):
        obj = self.obj("engine/engine.obj")
        for mode in ("left", "right"):
            v = self.view(obj, mode, 6144, 6144)
            px = lambda m: m * v.scale
            cx, cy = v.mv(0.0, 1.30, 13.90)
            parts = svg_open(v.w, v.h)
            parts.append(self.stamp("nacelle", cx, cy, px(0.46)))
            self._render(parts, os.path.join(self.design, "eng_%s.png" % mode))
            print("  design eng_%s" % mode)

    # -- 4. bake -------------------------------------------------------------
    def composite(self):
        tmp = self.plate
        self.magick(os.path.join(tmp, "fus_grey.png"),
                    os.path.join(tmp, "bake_sides.png"), "-compose", "over", "-composite",
                    os.path.join(tmp, "bake_wings.png"), "-compose", "over", "-composite",
                    "-alpha", "off", "-define", "png:color-type=2",
                    os.path.join(tmp, "fuselage.png"))
        self.magick(os.path.join(tmp, "eng_grey.png"),
                    os.path.join(tmp, "bake_eng.png"), "-compose", "over", "-composite",
                    "-alpha", "off", "-define", "png:color-type=2",
                    os.path.join(tmp, "engine.png"))
        print("  composited fuselage.png + engine.png")

    def bake_all(self):
        tmp = self.plate
        fus = os.path.join(tmp, "bake_sides.png")
        bake([(self.obj("fuselage_wing/fuselage.obj"), "left",
               os.path.join(self.design, "side_left.png"), 8192, 3040),
              (self.obj("fuselage_wing/fuselage.obj"), "right",
               os.path.join(self.design, "side_right.png"), 8192, 3040)],
             fus, self.res, 5)
        wings = os.path.join(tmp, "bake_wings.png")
        bake([(self.obj(rel), mode, os.path.join(self.design, "%s_%s.png" % (tag, mode)),
               6144, 6144)
              for tag, rel in (("wl", "fuselage_wing/wing_L.obj"),
                               ("wr", "fuselage_wing/wing_R.obj"))
              for mode in ("top", "bottom")],
             wings, self.res, 9)
        eng = os.path.join(tmp, "bake_eng.png")
        bake([(self.obj("engine/engine.obj"), mode,
               os.path.join(self.design, "eng_%s.png" % mode), 6144, 6144)
              for mode in ("left", "right")],
             eng, self.res, 5)

        self.composite()

    # -- 5. install ----------------------------------------------------------
    def install(self):
        fus_dir = os.path.join(self.livery, "objects", "fuselage_wing")
        eng_dir = os.path.join(self.livery, "objects", "engine")
        os.makedirs(fus_dir, exist_ok=True)
        os.makedirs(eng_dir, exist_ok=True)
        shutil.copy(os.path.join(self.plate, "fuselage.png"),
                    os.path.join(fus_dir, "fuselage.png"))
        shutil.copy(os.path.join(self.plate, "engine.png"),
                    os.path.join(eng_dir, "engine.png"))
        lit = self.plain("fuselage_wing/fuselage_LIT.dds")
        if os.path.exists(lit):
            self.magick(lit, "-depth", "8", os.path.join(fus_dir, "fuselage_LIT.png"))
        self.build_materials()

    # -- 6. materials --------------------------------------------------------
    def build_materials(self):
        """Matte military finish.

        X-Plane's per-pixel gloss lives in the alpha channel of the normal map
        (1.0 = mirror, 0.0 = fully matte); the render is energy-conserving, so
        dropping alpha is exactly what turns a glossy executive paint job into
        chalky gunship paint. The stock Citation X plate is ~0.98 gloss, which
        is why the grey scheme still showed a hard white sun spot. Only alpha is
        rewritten: RGB carries the normals and base reflectance, so panel lines,
        rivets and the windows keep catching the light. Wings share
        `fuselage_NRM.png`, so this one override covers them too.
        """
        for objdir, base in (("fuselage_wing", "fuselage"), ("engine", "engine")):
            src = os.path.join(self.aircraft, "objects", objdir, base + "_NRM.png")
            if not os.path.exists(src):
                print("  skip material (missing)", src)
                continue
            dst_dir = os.path.join(self.livery, "objects", objdir)
            os.makedirs(dst_dir, exist_ok=True)
            dst = os.path.join(dst_dir, base + "_NRM.png")
            self.magick(src,
                        "(", "+clone", "-alpha", "extract",
                        "-evaluate", "multiply", MATTE_GLOSS, ")",
                        "-compose", "copy-opacity", "-composite",
                        "-depth", "8", "-define", "png:color-type=6", dst)
            print("  material", os.path.relpath(dst, self.livery))

    # -- 7. interior ---------------------------------------------------------
    def build_interior(self):
        """Grey military cabin: the airframe's current interior, desaturated to
        slate, darkened and given a low-frequency grime pass so it reads used."""
        parts = (("cabin/cabin", "cabin/cabin.dds"),
                 ("cockpit_overall/cockpit", "cockpit_overall/cockpit.dds"),
                 ("cockpit_seat/cockpit_seat", "cockpit_seat/cockpit_seat.dds"))
        dst_root = os.path.join(self.livery, "objects")
        for src_rel, dst_rel in parts:
            src = os.path.join(self.aircraft, "objects", src_rel + ".dds")
            if not os.path.exists(src):
                src = os.path.join(self.aircraft, "objects", src_rel + ".png")
            if not os.path.exists(src):
                print("  skip interior (missing)", src_rel)
                continue
            dst = os.path.join(dst_root, dst_rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            self.magick(src, "-alpha", "off", "-modulate", "100,0,100",
                        "-fill", INTERIOR_TINT, "-colorize", INTERIOR_TINT_PCT,
                        "-evaluate", "multiply", INTERIOR_DARKEN,
                        "(", "+clone", "-attenuate", "1.1", "+noise", "Gaussian",
                        "-blur", "0x1.6", "-auto-level", "+level", "84%,100%", ")",
                        "-compose", "multiply", "-composite",
                        "-depth", "8", "-define", "dds:compression=dxt5", dst)
            # a stale .png next to it would be shadowed by the .dds anyway
            stale = os.path.splitext(dst)[0] + ".png"
            if os.path.exists(stale):
                os.remove(stale)
            print("  interior", dst_rel)

    def icon(self):
        a, l = self.aircraft, self.livery
        self.run("python3", os.path.join(HERE, "livery_render.py"),
                 "--aircraft", a, "--livery", l,
                 "-o", os.path.join(l, "Cessna_CitationX_icon11.png"),
                 "--size", "800x450", "--yaw", "-42", "--pitch", "16",
                 "--texsize", "4096")
        self.run("magick",
                 os.path.join(l, "Cessna_CitationX_icon11.png"),
                 "-resize", "174x107", "-depth", "8",
                 os.path.join(l, "Cessna_CitationX_icon11_thumb.png"))


# --------------------------------------------------------------- design views
class DesignView:
    """Model point -> view pixel, using exactly livery_bake's frame."""

    def __init__(self, obj, mode, w, h):
        self.obj, self.mode, self.w, self.h = obj, mode, w, h
        self.verts, self.tris = load_obj(obj)
        self.scale, self.ox, self.oy = frame(self.verts, mode, w, h)

    def mv(self, x, y, z):
        if self.mode == "right":
            u, v = -z, y
        elif self.mode == "left":
            u, v = z, y
        elif self.mode == "top":
            u, v = z, -x
        else:
            u, v = z, x
        return (self.ox + u * self.scale, self.h - (self.oy + v * self.scale))


def svg_open(w, h):
    return ['<svg xmlns="http://www.w3.org/2000/svg" '
            'xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" '
            'viewBox="0 0 %d %d">' % (w, h, w, h)]


def _interp(pts, z):
    if z <= pts[0][0]:
        return pts[0][1]
    for (z0, y0), (z1, y1) in zip(pts, pts[1:]):
        if z0 <= z <= z1:
            return y0 + (y1 - y0) * (z - z0) / (z1 - z0)
    return pts[-1][1]


def _smooth(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3.0 - 2.0 * t)


def ribbon(v, z0, z1, top, thickness, colour, samples=240,
           taper_in=0.0, taper_out=0.0):
    up, dn = [], []
    for i in range(samples + 1):
        z = z0 + (z1 - z0) * i / samples
        th = thickness
        if taper_in:
            th *= _smooth((z - z0) / taper_in)
        if taper_out:
            th *= _smooth((z1 - z) / taper_out)
        up.append(v.mv(0.0, _interp(top, z), z))
        dn.append(v.mv(0.0, _interp(top, z) - th, z))
    pts = up + dn[::-1]
    return ('<path fill="%s" d="M %s Z"/>'
            % (colour, " L ".join("%.2f %.2f" % p for p in pts)))


# ---------------------------------------------------------------- bake shim
def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--aircraft", default=DEFAULT_AIRCRAFT)
    ap.add_argument("--svg", default=DEFAULT_SVG, help="paint-kit SVG")
    ap.add_argument("--livery", default=LIVERY, help="livery folder name")
    ap.add_argument("--work", default=os.path.join(HERE, "_luftwaffe_work"),
                    help="intermediate files (design layers, stamps, bakes)")
    ap.add_argument("--res", type=int, default=8192, help="atlas resolution")
    ap.add_argument("--stage", default="all",
                    choices=["all", "stamps", "plate", "design", "bake", "composite",
                             "install", "materials", "interior", "icon"])
    args = ap.parse_args(argv)

    b = Builder(args)
    if args.stage in ("all", "stamps"):
        b.build_stamps()
    if args.stage in ("all", "plate"):
        b.build_plates()
    if args.stage in ("all", "design"):
        b.build_designs()
    if args.stage in ("all", "bake"):
        b.bake_all()
    if args.stage == "composite":
        b.composite()
    if args.stage in ("all", "install"):
        b.install()
    if args.stage == "materials":
        b.build_materials()
    if args.stage in ("all", "interior"):
        b.build_interior()
    if args.stage in ("all", "icon"):
        b.icon()
    print("done:", b.livery)


if __name__ == "__main__":
    main()
