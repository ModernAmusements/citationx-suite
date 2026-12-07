# FlyWithLua / Citation X Suite — session context

Last updated: 2026-12-07

## 2026-12-07 — root fuselage v2 (pilot art, 8K)

The pilot supplied `citation-x-fusulage-2.png` (4096², atlas-aligned, fully
opaque) and asked for it at the **root** texture, upscaled, labelled **v2**.
Installed:

- `objects/fuselage_wing/fuselage.png` — 4096 → **8192** Lanczos, RGBA;
- `objects/fuselage_wing/fuselage.dds` — 8192 DXT5, matching the PNG (decode
  RMSE 0.003 against the PNG). The previous pair is kept as
  `fuselage.png.bak-v1-20261207` / `fuselage.dds.bak-v1-20261207`.
- The aircraft-selection icon and thumb were regenerated from the new art;
  the 2022 pair is kept as `Cessna_CitationX_icon11.png.bak-v1-20261207` /
  `Cessna_CitationX_icon11_thumb.png.bak-v1-20261207`.
- The right-hand fuselage island is authored mirrored, so the 2026-12-04 text
  fix was reapplied before the upscale: the lower island's `LUFTWAFFE`,
  `GAF ✠ 012` and the fin `012` are flipped in place. Side renders read
  correctly; the horizontal-stabiliser underside `GAF` is still mirrored
  (known nit, only visible from below).
- **`Luftwaffe` is still the selected livery**, and its
  `liveries/Luftwaffe/objects/fuselage_wing/*` overrides the root textures.
  The new root art is only visible with a livery that has no fuselage
  override; porting v2 into Luftwaffe is a separate step.
- No Lua change; reload art with `CitationXSuite/reload_art` or
  Developer → Reload Aircraft.

## 2026-12-07 — panel round: instructor off, sim time, ground ops, click zones, lag

The pilot's list was "first the panel": disable the Flight Instructor, add time
speed-up to the main panel, fix the click zones, add more ground ops, and
reduce panel lag. All five landed; the root fuselage v2 install is the section
above.

- **Instructor off.** `FI_CONFIG.enabled = false` is the single master switch
  (`CitationX_FlightInstructor.lua`); `fi_frame()`, `fi_on_build()` and
  `fi_toggle_panel()` return early, the Control Center row is hidden, and the
  `do_every_frame("fi_frame()")` registration is skipped. Files, commands and
  the lesson code stay loaded, so re-enabling is one line. `fi_is_disabled()`
  is the read-side test. `WATCH_CONFIG.enabled = false` in
  `CitationX_InstructorWatch.lua`; `watch_start()` is global so the smoke test
  can restart it.
- **Sim time.** `CitationX_MasterSuite.lua` is the only owner of
  `sim/time/sim_speed`: `citationx_sim_speed_get/set/actual/step`, the
  `SIM_SPEED_STEPS = {0,1,2,4,8}` list, and
  `CitationXSuite/sim_speed_up|down|reset|pause` + four macros. The Control
  Center's SIM TIME block only calls those functions; it shows
  PAUSE/1X/2X/4X/8X plus the actual rate. **Never bind `sim/time/sim_speed` in
  a second script** — the third-party `Scripts/Sim_Rate.lua` uses
  `sim/time/ground_speed_flt` and must not be touched.
- **Click zones.** `cxui_row` now treats its `w` argument as authoritative:
  label width = `w - state pill - 8` (`ROW_GAP`), so label + gap + pill fill the
  row. `cxui_avail_w(fallback)` returns the real
  `imgui.GetContentRegionAvail()`; the Control Center grew to 360×620 and uses
  it per frame so rows never run under the scrollbar. This was the "click zones
  of the buttons are buggy" report: the old fixed 210 px label left a dead strip
  of window that looked clickable.
- **Ground ops.** `CitationX_CabinOps.lua` gained `cab_gs`
  (`sim/flightmodel/position/groundspeed`), `cab_ground_gate(max_kts)` (wheels
  down and below `ground_max_kts = 25`; pushback below
  `pushback_max_kts = 3`), and `JETWAY / STAIRS`, `REMOVE CHOCKS`,
  `GROUND HANDLING WINDOW`, `STOP PUSHBACK` rows. Pushback has three headings
  (`sim/ground_ops/pushback_left|straight|right`) plus stop. Jetway state is
  remembered in Lua because no airport reliably exposes a readable
  "jetway attached" dataref. The GPU request now has a 20 s handshake: it is
  cleared when the Citation X shows external power, or cancelled with a toast.
  Window is 430×640. Commands: `CabinOps/toggle_jetway`,
  `CabinOps/remove_chocks`, `CabinOps/ground_window`,
  `CabinOps/pushback_left|straight|right|stop`, plus macros.
- **Lag.** `CitationX_00_ImGuiKit.lua` caches module state strings for 0.25 s
  (`cxui_state_cached`, `cxui_value_cached`, `cxui_state_invalidate`; disabled
  when no sim clock, so tests still update instantly). The Control Center and
  the hub invalidate on every click. Flow progress is one pass (`flow_marks`)
  instead of `flow_all_done` + a second loop, cached the same way. The HUD
  memoises `measure_string` (512 entries). Opt-in `CONFIG.perf_log` /
  `CitationXSuite/perf_log_toggle` writes one 1 Hz
  `Citation X perf: ... fps ... open: ...` line to Log.txt; `perf_log` is off
  by default.

Tests: `smoke_control_center.lua` 87 checks (620, SIM TIME forwarding, row
width), `smoke_instructor.lua` master-switch defaults + re-enable path,
`smoke_panel_geometry.lua` 379 checks with FI enabled for the drawings.
`probe_load_order.lua`: 204 bindings, 0 load failures, 0 binding problems.

## 2026-12-05 — window-lifecycle crash, load view, PS4 yoke/rudder feel

The pilot reported (1) X-Plane crashing when a suite panel was closed or dragged
and (2) every panel appearing on load, plus (3) the DualShock stick and rudder
feeling nothing like a yoke/pedals.

**Crash.** Two macOS reports both ended in `ImGui::ButtonEx` /
`impl_Button` with a null `g.CurrentWindow` (`0xce`), called from
`FlyWithLuaWindow::buildInterface` -> `ImgWindow::updateImgui`. The old kit
called `float_wnd_destroy()` from the close button and moved windows with
`float_wnd_set_position()` while a builder was still active. `float_wnd_destroy`
only *schedules* destruction (`setIsCmdVisible(1); setVisible(false)`) for the
flight loop and leaves the Lua lightuserdata dangling, so the next
`float_wnd_set_visible`/`set_position` on it is a use-after-free; touching a
window from inside any builder invalidates ImGui's current window mid-button.
The current kit therefore has a **permanent handle** contract:

- every panel window is created once and only hidden/shown (`cxui_show`);
- `float_wnd_destroy()` is never called — a close is `cxui_hide()`, which hides
  and then runs the panel's `*_on_close` so its enabled flag follows;
- drag uses `float_wnd_set_geometry` with the geometry captured at drag start
  (y-up global boxels, clamped to `XPLMGetScreenBoundsGlobal`), never
  `set_position` with top-left maths;
- every native call (move/hide) is queued and flushed from
  `cxui_flush_native()` in `do_every_frame`, only when no builder is active;
- `cxui_header` pops its font/style pushes even if a draw primitive throws.

The panel `*_on_close` functions no longer nil their window handle, and
`*_create_window` returns the existing handle, so reopening is a plain show.
`FailureTrainer` and `FlightInstructor` no longer create a second window at the
bottom of the file (they call `qrh_create_window()` / `fi_create_window()`).

**Load view.** Only `CitationX_01_ControlCenter.lua` opens at load. The hub and
EFB used to call their toggle on load; those blocks are gone, so
`CONFIG.status_enabled` / `EFB_CONFIG.panel_enabled` stay false until the pilot
uses the Control Center rows or the commands. The HUD is unchanged.

**PS4 feel.** `CitationX_MasterSuite.lua` now reads the mapped yaw axis
(`joy_mapped_axis_value` index 3, `joy_mapped_axis_avail` index 3), binds
`sim/joystick/yoke_heading_ratio` and
`sim/operation/override/override_joystick_heading`, and shapes all three axes:
deadzone -> expo -> frame-rate-independent lag (`ease_axis`, tau in seconds,
release 60 % of the time constant). Pitch/roll use `CONFIG.smoothing_tau` and
stop at the full stop; yaw has its own gentler curve and `yaw_gain = 0.90`, so
full stick stops short of the rudder stop like real pedal travel. The yaw
override is only taken when X-Plane reports a real yaw axis (otherwise the
sim's auto-coordination stays on). A one-second hold covers the DS4
re-enumerating between USB and Bluetooth instead of releasing every second.
The AXIS MONITOR now prints the commanded yoke values.

Tests updated: `tests/smoke_control_center.lua` asserts hide-not-destroy and
handle reuse, `tests/smoke_hud_toggles.lua` asserts the hub stays closed at
load, `tests/smoke_mastersuite.lua` covers the rudder curve and the hardware
hold, and the geometry mock records y-up `set_geometry`.

### 2026-12-04 — new pilot-painted fuselage installed

The pilot supplied `new-fusulage.png` (4983x5165 with a 4096x4097 atlas inset at
+744+697, already grey). Installed as:

- crop the inset, upscale 4096 -> **8192** Lanczos, RGB PNG;
- the right-hand fuselage island's text was upright in the file but mirrored in
  3D, so the three text blocks (nose GAF, LUFTWAFFE, rear GAF) are flipped in
  place; the fin "012" digits are mirrored in place with a small in-place
  digit-block flip (a full patch flip left a visible gradient seam on the fin);
- engine rebuilt at **GREY_LEVEL 0.63** to match the new #A1A2A1 paint;
- icon/thumb regenerated; matte NRM overrides (alpha 0.08, blue ~0) unchanged.

Known nit: the horizontal-stabiliser underside "GAF" is mirrored on both sides
in the supplied art (it was authored for the top side). Only visible from below;
fix by mirroring those two text blocks in the source if it matters.

In-sim reload: `CitationXSuite/reload_art` or Developer -> Reload Aircraft.

## 2026-12-04 — HUD symbology upgrade (all-in pass)

The pilot asked to improve the HUD after the 3D combiner worked. Changes in
`CitationX_03_HUD.lua`:

- **Bigger/bolder:** ladder span 4.9° -> 5.8°, tapes at ±8.2°, tape length 3.8°,
  bank scale radius 6.0°, 2 px thin / 3 px major lines, and a black offset
  shadow behind every glyph (bitmap fonts cannot scale past 18 px, the shadow
  is what makes them readable against the sky).
- **New symbology:** selected-heading bug (diamond under the heading tape),
  selected-altitude bug (diamond on the altitude tape), AoA/on-speed bracket
  (`aoa_ref_deg`, turns amber when off-speed), AP/AT mode annunciators
  (`autopilot_on`, `heading_mode`, `nav/approach/glideslope/alt-hold` status,
  `autothrottle_on`), wind direction/speed, and blinking master caution/warning.
- **Declutter:** 1 FULL, 0 MIN, 2 APPROACH. MIN = horizon, FPM, speed/alt,
  heading, bank. APPROACH = full approach set with a larger, brighter ILS and
  LOC/GS labels; no Mach/G/wind.
- **Brightness:** `auto_brightness` scales the manual base by sun pitch
  (0.55 at night -> 1.0 in daylight).
- **HUD TEST:** `CHUD_CONFIG.test` forces FULL and a zeroed ILS page with a
  `HUD TEST` caption, for alignment in-sim (`CitationXSuite/hud_test`).
- Hub: the MODE row now shows FULL/MIN/APP (or TEST) and has a TEST button.

New datarefs are all stock: heading/altitude dials, AP modes/status,
autothrottle, wind, master caution/warning, sun pitch and sim time. 15 new
bindings, 196 total. `smoke_hud.lua` now checks all three declutter modes and
the TEST state; all other tests and `probe_load_order` pass.

## 2026-12-04 — suite windows lose X-Plane's native chrome

The pilot reported that the hub/EFB/Control Center still had "default X-Plane styling".
That was FlyWithLua decoration **1** on every `float_wnd_create` — X-Plane's native title bar,
border and close button. Changed to decoration **2** (no decoration, but clicks are still
captured) and the kit now draws its own header inside the ImGui content:

- a flat dark title/drag button (left-aligned, `CCSmall`, muted ink) and a small `X` close
  button, on `CXUI.color.surface` with the usual hover/pressed states and square corners;
- dragging the header queues `float_wnd_set_position` by the mouse delta; the queue is flushed
  by `cxui_flush_native()` from `do_every_frame`, never inside a builder (the 2026-12-01 crash
  rule). Coordinates come from `float_wnd_get_geometry()` + `imgui.GetMousePos()`; a 2x/0.5x
  unit mismatch is detected from the native vs ImGui window width and compensated;
- the `X` queues `cxui_dispatch_close()` + `float_wnd_destroy()`, so the native window is
  destroyed exactly like the old decorated close button and the panel recreates a fresh window
  on the next open. Stale handles are dropped from the visibility/move/close queues;
- `cxui_create_window()` stores the title in `CXUI.titles[wnd]`; the native
  `float_wnd_set_title()` call is kept but no longer visible.

Tests: `smoke_control_center.lua` now asserts decoration 2 and covers the header, the queued
close and the deferred destroy (78 checks). Harnesses gained `IsItemActive`, `GetMousePos`,
`GetContentSize`/`GetWindowSize`, `GetContentRegionAvail` stubs. All other smoke tests and
`probe_load_order` still pass. Needs Reload all Lua scripts.

## Session handoff — 2026-12-04 (FUSULAGE V2: deep grey + matte)

**Status: installed and validated offline; not yet seen in-sim. Needs Developer → Reload
Aircraft.**

The pilot painted a new atlas, `fusulage-2.png` (4096×4227 + a 129 px black bar at the top), and
asked for it simply "deep grey and matte". The file **is atlas-aligned**: after cropping the
black bar (`4096x4096+0+129`) its panel lines and windows match the stock
`objects/fuselage_wing/fuselage.png` at RMSE 0.03, so it can be used directly — no projection
bake needed for the airframe art.

What was done:

- **Grey level 0.33** (in-sim the 0.26 pass read too dark; 0.33 is just deeper than the first
  0.35 attempt). Pixels with saturation > 45 % (the German flags, the red shield) are composited back at full colour, so
  the markings stay coloured. Output is 4096² RGB PNG (`png:color-type=2`, no alpha), installed
  as `liveries/Luftwaffe/objects/fuselage_wing/fuselage.png`. The atlas is now 4096 instead of
  8192 because that is the source resolution.
- **Matte, second pass.** The pilot reported the *top* fuselage still looked shiny. Two causes:
  the paint-kit preview carries **baked white specular highlights** along the roof, and the old
  saturation mask (12 %) preserved those tinted highlights at full brightness. The mask threshold is
  now 45 %, so only the flags/shield survive, and the whole airframe is multiplied. The normal-map
  overrides were also strengthened: gloss alpha × 0.08 (was 0.22) and the blue (base-reflectance /
  metalness) channel × 0.05.
- **Engine.** Rebuilt from the plain-white plate at the same 0.26 level (`GREY_LEVEL 0.26`) and
  the existing `✠ GAF` nacelle design, so the nacelles no longer look lighter than the fuselage.
- **Right-side text was mirrored.** The right-hand atlas island is authored mirrored; V2 had the
  text upright on it, so in 3D the right side read `LUFTWAFFE` / `GAF ✠ 012` / `012` backwards.
  Fixed by horizontally flipping the text bounding boxes in place on that island (nose GAF,
  LUFTWAFFE, rear GAF, fin `✠ 012`); both sides now read correctly. If V2 is repainted, mirror
  the text on the right-side island or it will come back.
- **White cross rims grey out.** The deep-grey pass treats the white outline as base paint, so
  the Balkenkreuz is plain black on grey. The flags and shield keep their colour. If the rims
  are wanted, paint them in the grey tone you want in V2 itself; a threshold mask cannot
  separate a pure-white rim from the pure-white highlights in the paint kit.
- Icon and thumb regenerated from the installed textures.

Validation: side renders (both sides), top and bottom renders, icon. Still to confirm in-sim:
the grey tone on the real fuselage, and that `fuselage.png` at 4096 is sharp enough.

## Session handoff — 2026-12-03 (matte military livery + fighter HUD)

**Status: both changes are installed and validated offline; neither has been seen in-sim yet.
The HUD combiner is now real 3D geometry in the aircraft (2026-12-04), so it needs a Developer →
Reload Aircraft, not just a Lua reload.**

Two requests:

1. *"military plane livery are matte not shiny"*
2. *"when i talk about a hud i mean the headup display from a fighterjet. the ziboplane has one
   add that"* — so "HUD" in this project means a fighter combiner, not a panel and not the
   realism window.

### 1. Matte livery — the normal map's alpha, not the paint

X-Plane's per-pixel gloss is the **alpha channel of the normal map** (the XP11 material model
doc: 1.0 = most glossy, 0.0 = roughest; `NORMAL_METALNESS` only reinterprets the blue channel
as base reflectance). Confirmed against the default C172: `glass_out_NRM.png` alpha ≈ 0.93 for
the glass, `cockpit_NRM.png` ≈ 0.20 for the matte interior. The Citation X's own
`objects/fuselage_wing/fuselage_NRM.png` averages **0.84 with most pixels at 0.98** — the
executive paint is authored glossy, which is exactly why the grey military scheme still threw a
hard white sun spot.

`tools/livery_luftwaffe.py` grew `build_materials()` and `--stage materials`. It copies the
stock RGB **bit for bit** (verified: `compare -metric AE` on the RGB-only images = 0) and
multiplies only alpha by `MATTE_GLOSS = 0.22`. Installed:

```
liveries/Luftwaffe/objects/fuselage_wing/fuselage_NRM.png   4096²
liveries/Luftwaffe/objects/engine/engine_NRM.png            2048²
```

Both are PNG RGBA (`png:color-type=6`, 8-bit). The wings share `fuselage_NRM.png`, so one
override covers fuselage + both wings. `install()` no longer deletes stale NRMs; it calls
`build_materials()`. **Needs Developer → Reload Aircraft** (a Lua reload never re-reads
textures).

Do not "fix" the shine by darkening the albedo: `GREY_LEVEL` stays 0.50. Matte is a material
property.

### 2. Fighter HUD — `Scripts/CitationX_03_HUD.lua`

A green collimated combiner over the windshield, drawn in screen space and **conformal to the
world**. It is a flight instrument, not a panel; it binds only read-only stock sim datarefs.

- Prefix `CHUD` / `chud_*`. Loads third (after the ImGui kit / Control Center / EFB) and before
  MasterSuite, so the hub can call it at build time.
- `chud_project(elev, az)` turns a world direction into screen pixels: rotate by the camera's
  own attitude (`sim/graphics/view/view_pitch|view_roll|view_heading`), then
  `focal = (W/2)/tan(fov_h/2)` from `sim/graphics/view/field_of_view_deg`. The horizon is
  therefore exact — `tests/smoke_hud.lua` asserts it lands on the screen centre line when
  level and tilts at 30° bank.
- Symbology: horizon + −80…+80° pitch ladder (5°/10°), flight-path marker at
  `theta − alpha` / `psi − beta`, airspeed and altitude tapes + digital boxes, magnetic
  heading tape + digital box, bank scale + pointer, G/Mach/radio-alt/VVI, ILS localizer and
  glideslope deviations.
- `CHUD_CONFIG` (combiner size, mount angle, ladder span, tape scale, brightness, declutter)
  and `CHUD_STYLE` (green palette) hold every tunable.
- **The combiner is a real 3D pane in the cockpit** (2026-12-04). `tools/hud_glass.py` writes
  `objects/HUD/hud_glass.obj` (one `BLEND_GLASS` quad, 170 × 185 mm, tilted 14° back) plus a
  512² RGBA bezel texture, and attaches it to the ACF as `_obja/28` (`_obj_flags 8195`, the
  same flag the F-14 and Zibo use for their HUD glass). The ACF is backed up once as
  `Cessna_CitationX.acf.bak-hudglass`; `--remove` detaches it. Mount constants
  (`mount_x/y/z/w/h/tilt`, aircraft model frame: x right, y up, z aft, origin at the nose)
  **must match between the tool and `CHUD_CONFIG`**. The housing sits at x −0.35, y 1.155,
  z 2.62 — on the captain's eye line, just over the glareshield (panel top y ≈ 1.04, eye
  y ≈ 1.17, z ≈ 3.10, from the seat and pilot model).
- **Parallax.** `chud_mount_quad()` transforms the four pane corners from the aircraft body
  frame to the world using `local_x/y/z` + theta/phi/psi, subtracts the camera position
  (`view_x/y/z`), and projects them through the same camera attitude. Leaning out of the seat
  therefore slides the combiner across the symbology like real glass, while the symbology
  itself stays fixed in the world (it is at infinity). `CHUD_CONFIG.parallax` turns it off.
- **Clipping matters.** Conformal segments are clipped to the projected quad with Cyrus-Beck
  (`chud_clip_quad`), or to the old screen rect with Liang-Barsky when parallax is off. Without
  it the ladder draws straight across the glareshield and canopy. Layout was checked by
  replaying the draw calls into an SVG/PNG offline; that preview is what caught the tape-label
  collisions, the FPM falling outside the glass and the bank scale reading as a second horizon.
- The Lua overlay keeps only a 1 px hairline on the pane (`CHUD_CONFIG.physical = true`); the
  bezel, tint and reflections are the 3D object. If the object ever fails to load the hairline
  still shows where the combiner is.
- Visibility gate: enabled (default **true**), `PLANE_ICAO == "C750"`, `view_is_external == 0`,
  and the camera within 30° of the nose in both heading and pitch.
- Hub CONTROL tab: HEAD-UP DISPLAY drives this HUD — SHOW/HIDE, BRIGHT −/+, declutter FULL/MIN
  — and X-Plane's own overlay keeps its own `SIM HUD` row.
- Commands/macros: `CitationXSuite/hud_toggle|hud_on|hud_off|hud_brighter|hud_dimmer|hud_declutter`,
  plus `CitationXSuite/sim_hud_toggle` for the sim overlay.
- **The sim's built-in 3D HUD** is a separate mechanism: an object with `ATTR_hud_glass` plus
  `acf/_hud_fov_*` (the F-14 Tomcat ships exactly that). The C750 has no such pane; the suite
  deliberately uses `BLEND_GLASS` without `ATTR_hud_glass` so the physical combiner always
  renders. If the pilot wants X-Plane's own symbology on the glass later, add `ATTR_hud_glass`
  to the pane and set `_hud_fov_left/right/top/bottom_rat` — but that is a second HUD, not a
  replacement for this one.
- `citationx_hud_toggle()` in MasterSuite is now a shim over `chud_toggle()`. MasterSuite no
  longer creates `CitationXSuite/hud_toggle`; the HUD script owns it, because two
  `create_command` calls with the same name are an error.

**Validation (2026-12-03):** `luac -p`; `check_datarefs` on every CitationX script;
`check_kpcrew_modules C750`; `probe_load_order` → **174 bindings, 0 load failures, 0 binding
problems**; `smoke_mastersuite`, `smoke_hud_toggles`, `smoke_realism`, `smoke_instructor`,
`smoke_hud` (new) and `smoke_panel_geometry` (379 checks) all pass.

**First things to check in-sim:**

1. Luftwaffe: the fuselage is flat/chalky grey with no hard white highlight, and the cabin is
   still grey — the matte maps must not have disturbed the interior overrides.
2. HUD: it appears over the windshield on load; the horizon stays on the real horizon in turns
   and climbs; the flight-path marker sits near the nose; nothing draws on the panel.
3. **The combiner pane** should be a physical bezel floating just over the glareshield, with the
   green symbology inside it. Lean left/right: the pane slides across the symbols. If the pane
   is too high, low, forward or wide, change `mount_*` in **both** `CHUD_CONFIG` and
   `tools/hud_glass.py`, re-run the tool, then *Developer → Reload Aircraft*.
4. `CHUD_CONFIG.physical = false` restores the painted tint/brackets if the object is missing.
5. If the symbology is too big or small inside the pane, tune `CHUD_CONFIG.fov_w_deg` /
   `fov_h_deg` (rect fallback) or the tape/ladder spacing; then reload Lua.

## Session handoff — 2026-12-01 (Luftwaffe livery: grey, interior, HUD/EFB on load)

**Status: exterior accepted in-sim ("outside is good"). The interior was rebuilt as DDS at the
very end of the session and has not been seen in-sim yet. HUD and EFB now open on load.**

What to look at on the next load:

1. **Cabin** — the interior overrides are `liveries/Luftwaffe/objects/{cabin/cabin.dds,
   cockpit_overall/cockpit.dds, cockpit_seat/cockpit_seat.dds}`, 8192² DXT5. They are DDS on
   purpose: the first pass shipped PNGs and X-Plane ignored them (see "Interior overrides must
   be DDS" below). Expect grey leather, slate walls, dark panels, a faint worn grain. If the
   cabin still looks cream/red-wood, the sim did not re-resolve the texture — a Developer →
   *Reload Aircraft* is required, a Lua reload is not enough.
2. **Hub** opens by itself on load now, and so does the **EFB tablet**. Both are gated on
   `PLANE_ICAO == "C750"` and on the ImGui kit being present.
3. **HEAD-UP DISPLAY** block at the bottom of the hub's CONTROL tab: `HUD: ON/OFF` plus a
   SHOW/HIDE button. It drives X-Plane's own HUD (`sim/HUD/power_toggle`), because **I-HUD2 is
   not installed** on this machine. If the pilot installs it, its command name has to be added
   to `citationx_hud_toggle()`.
4. **Screens (PFD/MFD)** — the pilot still cannot read the numbers. This is not a texture we
   can fix: those are `ATTR_cockpit_device Primus_*` surfaces that X-Plane draws itself at its
   own panel-texture resolution. Everything the suite owns is already 8192². The remaining
   lever is the sim's MSAA (currently `renopt_MSAA 2` in `X-Plane.prf`).

Open items: I-HUD2 command wiring (needs the plugin), and the pilot's own
`Desktop/LUFTWAFFE/turboprops.jpg` (1024²) if the nacelle art should come from it — it must go
through the projection bake like every other marking, not pasted into the atlas.

Everything below is the reasoning and the gotchas from the session itself.

## 2026-12-01 — Luftwaffe livery rebuilt as a grey military scheme from the paint kit

Requested: "create a new livery … use the decals from the SVG … so it looks like a military
plane, colour the plane light grey instead of white". This replaces `liveries/Luftwaffe/`
again. The difference from the attempts below is that the artwork is composed in **model
space**: every marking is placed at a (z, y) in metres and converted to view pixels with
`livery_bake.py`'s own frame, so nothing depends on guessing atlas coordinates or on the paint
kit's own (different) layout.

### What the livery is

- **Grey plate.** `liveries/plain white/objects/…/fuselage.dds` and `engine.dds` (genuine 8K
  unmarked Laminar albedos — every panel line, rivet, window and door intact) desaturated,
  cooled 6 % and multiplied by `GREY_LEVEL = 0.56` → about #6C7176 (a lit panel reads ~108 on
  the 0–255 scale; the first delivery was 0.66 / ~128, the pilot asked for greyer). Desaturating
  first also removes the stock red walkway/fold lines, which would look wrong on a military
  scheme. **The stock plates are DXT5 and every ImageMagick operator that touches channels
  hits alpha too** — the first delivery shipped a 78 %-opaque texture, so in-sim the fuselage
  was see-through and washed out to near-white. The plate build now starts with `-alpha off`
  and both installed PNGs are written as `png:color-type=2` (RGB, no alpha).
- **Cheatline.** Black/red/gold (paint-kit colours `#111111` / `#BE0803` / `#E4A216`), 0.258 m
  total, just under the cabin window line nose→tail, tapering to a point at the nose and fading
  out where the tail cone rises. Broken 2.2 m around the fuselage cross.
- **Markings, all lifted from `LUFTWAFFE/fusuale-svg.svg` as vector stamps:** `LUFTWAFFE`
  0.405 m under the forward windows; `GAF ✠ 01` 0.225 m on the nose; a 0.88 m Balkenkreuz aft
  of the windows; a 0.48 m fin flash high on the fin with a 0.62 m cross below it; a 0.95 m
  cross on all four wing surfaces at |x| 6.9 m; `✠ GAF` 0.46 m on both nacelle outboard faces.

### Files

```
liveries/Luftwaffe/objects/fuselage_wing/fuselage.png      8192²   22.8 MB
liveries/Luftwaffe/objects/fuselage_wing/fuselage_LIT.png  8192²   (plain-white lights map)
liveries/Luftwaffe/objects/engine/engine.png               8192²   19.9 MB
liveries/Luftwaffe/Cessna_CitationX_icon11.png             800x450
liveries/Luftwaffe/Cessna_CitationX_icon11_thumb.png       174x107
```

No normal maps were shipped in the first build, so X-Plane used the aircraft's genuine 8K
`*_NRM` files. **Superseded 2026-12-03:** the livery now ships matte `fuselage_NRM.png` and
`engine_NRM.png` (see the session handoff at the top). The previous (14:19) textures are in
`_texture_backups/2026-12-01_luftwaffe_rebuild/`.

### Rebuilding

`tools/livery_luftwaffe.py` does the whole chain — plate → decal extraction → design layers →
projection bake → composite → 3D icon — in one command (~7 min on this machine):

```sh
./tools/livery_luftwaffe.py --work /tmp/lwnew      # full rebuild + install
./tools/livery_luftwaffe.py --stage design         # just re-render the design layers
```

All the styling lives in that file: `RIBBON_TOP` (cheatline centreline in metres), `CROSS_SIZE`
/ `CROSS_SPAN` / `CROSS_CHORD`, and the per-surface anchors in `fuselage_sides`, `wings` and
`nacelles`. Change a number and re-run; no atlas editing.

### Gotchas found doing this

1. **rsvg-convert only loads `<image href>` resources that live inside the SVG's own directory
   tree.** A design SVG in `/tmp/work/design/` referencing `/tmp/work/stamps/x.png` renders
   every path and silently drops *every* image — no error, no warning. The tool therefore
   copies the stamps into `design/img/` and references them relatively. Anything after the
   first unloadable image in the document is also dropped, which makes it look like a broken
   path or a bad transform.
2. **The Citation X fin is not a flat slab.** The side view's fin area is the swept tail cone;
   the horizontal stabiliser crosses it near y 3.7 m, and the fin skin below that only exists
   inside a narrow band (roughly z 16.5–21 m, y 2.3–3.6 m). The fin flash and cross both fit in
   that band; anything higher lands on the stabiliser instead.
3. **`GAF ✠ 01` wants z ≈ 1.95 m, y ≈ 0.19 m** — further forward and the paint wraps around the
   radome, further aft it collides with the windshield base.
4. **The wing cross wants |x| ≈ 6.9 m.** At 7.3 m the local chord is only 1.34 m, so a 0.95 m
   cross starts clipping the leading edge.

**Needs Developer → Reload Aircraft** (a Lua reload does not re-read textures). In-sim checks:
both sides read upright, the stripe hugs the window line, crosses square on all four wing
surfaces, `✠ GAF` on the nacelle outboard faces.

### Two things the pilot reported in-sim, and what they were

1. **"The cabin is transparent and the plane is still white."** The alpha bug above. Fixed;
   the texture is now opaque RGB and the grey actually reads as grey.
2. **"The HUD is missing."** `Log.txt` showed every script loading cleanly (`All script files
   loaded successfully`, 0 quarantined) — the hub is simply created hidden and only opened by
   the Control Center's SUITE HUB row. A *Developer → Reload Aircraft* destroys every floating
   window, so after a reload the suite had no visible surface at all. `CitationX_MasterSuite.lua`
   now calls `citationx_set_status(true)` at the bottom of the file when the C750 is loaded, and
   `tests/smoke_hud_toggles.lua` was updated to pin the new contract (`the hub opens on load for
   the C750`; the `status` and `wheel` rows are ON at load).

### Second pass — KC-130J tone, military interior, FLUGEREITSCHAFT wording

The pilot's follow-up: "make it grey like the Lockheed Martin KC-130J", "make the inside
military" (tactical and used), and "the zibo avitab is also still missing".

- `GREY_LEVEL` is now **0.50** (lit panel 97/255) — the KC-130J gunship grey, roughly FS 36118.
- New `--stage interior` writes 8K overrides for `objects/cabin/cabin.png`,
  `cockpit_overall/cockpit.png` and `cockpit_seat/cockpit_seat.png`: desaturate, 12 % slate
  tint (`#6b727a`), then a low-frequency Gaussian grime pass at `+level 84%,100%` multiplied
  back in. That keeps the VIP layout but reads grey leather / grey walls / used.
- `CitationX_02_EFB.lua` now calls `efb_toggle_panel(true)` at load for the C750, same reason
  as the hub: a reload destroys the floating window and the tablet stayed hidden.
- Wording follows the pilot's paint kit: the fuselage title is `FLUGEREITSCHAFT`, not
  `LUFTWAFFE`. It is **typeset** (`TITLE_TEXT`, Arial Narrow Bold at 0.30 m) rather than
  stamped, because the paint kit only has the vector art for `LUFTWAFFE`. Sizing matters:
  16 characters at 0.375 m overflowed past the door; 0.30 m at z 6.25 m sits between the door
  and the wing root.
- `Desktop/LUFTWAFFE/turboprops.jpg` (1024²) and `fusulage-new.png` (4096²) are paint-kit
  previews, not atlas-correct art — the pilot chose to keep projection-baking the markings in
  model space rather than pasting the previews 1:1 (which is what broke the 11-30 livery). The
  8× Lanczos upscale of the turboprops is at `Desktop/LUFTWAFFE/turboprops_8k.png`; it is soft
  at 1:1 because the source is 1K JPEG and upscaling cannot add detail.

### HUD control in the main panel — Head-Up Display, not the realism window

"With HUD I mean Head-Up Display (I-HUD2)", so the hub's CONTROL tab ends with a
`HEAD-UP DISPLAY` block: live `HUD: ON/OFF` from `sim/cockpit/electrical/HUD_on` and a
SHOW/HIDE button that fires `sim/HUD/power_toggle` — both stock X-Plane, so the binding can
never be bad (`CitationXSuite/hud_toggle` + macro `CitationX Suite: Head-Up Display`).
I-HUD2 is **not installed** on this machine (no plugin folder, no `ihud` line in
`Resources/plugins/Commands.txt`), so the suite drives the sim's own HUD; when I-HUD2 is
installed, its command name has to be added to `citationx_hud_toggle()` — the suite can only
send commands that exist.

Colour gotcha, again: `SUITE_STYLE.*` (and `CX.*`) are legacy GL `{r,g,b,a}` tables, while
ImGui wants packed `CXUI.color.*` integers. Passing a style table to `cxui_text` throws
`attempt to perform arithmetic on a local 'v' (a table value)` in `smoke_panel_geometry`.

### Interior overrides must be DDS, not PNG

The first interior pass shipped `objects/cabin/cabin.png`, `cockpit_overall/cockpit.png` and
`cockpit_seat/cockpit_seat.png`. In-sim nothing changed. Those objects' aircraft folders hold
only a `.dds` for that basename — the exterior works as PNG only because the aircraft folder
also carries a `fuselage.png`. Ship the interior overrides as **`.dds` (DXT5, 8192²)** and the
sim picks them up. `--stage interior` now writes DXT5 and deletes any stale `.png` beside it.
The livery is ~325 MB with the interior overrides, the same texture sizes the airframe already
ships.

### PFD/MFD numbers are not a texture
The pilot also asked for sharper cockpit display text. `objects/cockpit_panel/cockpit_primus_screens.obj`
binds its displays with `ATTR_cockpit_device Primus_PFD_1 …` — X-Plane draws those itself into the
sim's panel texture at a fixed resolution. The PNG that object uses (`cockpit_primus_screens.png`,
512²) is only the dark glass surface, so no livery or texture edit can sharpen the numbers. The
only levers are the sim's own rendering settings (MSAA/FXAA and texture quality); `X-Plane.prf`
currently has `_tex_res 5` and `renopt_MSAA 2`.

## 2026-12-01 — SVG decal rebake, window crash fix, EFB return

The user rejected both previous livery attempts: the projection-baked manual decals were
"wrong and/or missing", and a direct 8192² render of `~/Desktop/LUFTWACHE/image.svg` was not
the aircraft atlas (it is a 1024² vector preview, not the monitor/engine/wing parts). The SVG
was therefore used only as a *decal source*: saturated flag/stripe paths and the dark lettering
bands were filtered out of `image.svg`, rendered transparent, placed into the 2048×760 side
view frame (offset y=290, 2× horizontal / 1.128× vertical), then projection-baked with
`tools/livery_bake.py` onto the genuine 8K plain-white plate. Both fuselage sides use mirrored
design layers; the same layers were baked to `wing_L/R` `top` and `bottom` with splat 11 so the
wings are no longer left on the stock texture. `engine.png` was restored from the 8K backup —
the SVG is not an engine atlas. Final `fuselage.png` is 8192² and includes fuselage + wing
decals; `engine.png` is the untouched genuine 8K nacelle plate. Previous files are in
`_texture_backups/2026-12-01_svg_base/`. In-sim confirmation still needs Developer → Reload
Aircraft.

Two macOS crash reports (`X-Plane-2026-12-01-132252.ips`, `132418.ips`) showed `EXC_BAD_ACCESS`
in `ImGui::ButtonEx` from a FlyWithLua builder. The cause was native visibility changes made
from inside an ImGui builder (the `HIDE PANEL` rows). `CitationX_00_ImGuiKit.lua` now routes all
suite windows through `cxui_dispatch_build` / `cxui_dispatch_close`, queues any `cxui_show()`
called while a builder is active, and flushes it from `do_every_frame` after the builder has
returned. Native close cleanup drops stale handles, and every suite panel now recreates a
fresh window on the next open instead of reusing the destroyed handle.

A Zibo-style native EFB is back as `Scripts/CitationX_02_EFB.lua`. It is an advisory tablet
launcher (PERFORMANCE, CHECKLIST, ROUTE, FUEL, NOTES, AVITAB) with no telemetry HUD and no
aircraft-systems readback. The AVITAB app forwards to the same `citationx_avitab_*` commands the
hub already uses; it does not invent commands or datarefs. It is registered in the hub, the
Control Center, and via `CitationXSuite/efb_*` commands and macros.

Validation after these changes: `luac -p`, all `check_datarefs.lua` runs, the C750 module check,
`probe_load_order.lua` (0 failures / 0 binding problems), all smoke tests and panel geometry
pass. No commit or push has been made yet for this work.

## Session handoff — 2026-12-01 (Luftwaffe livery, end of session)

**Status: rebuilt and installed; in-sim confirmation still pending.** The user was about to
run *Developer → Reload Aircraft* when the session ended. Nothing about the livery has been
seen in X-Plane yet — every check so far is an offline rasterisation of the model.

First four things to look at on load (these are what the offline renders can only approximate):

1. Both sides read correctly — `LUFTWAFFE` under the forward cheatline, `GAF 01` by the nose.
   One side reading backwards means a per-island mirroring problem; the fix is regenerating
   that side's design layer, not editing the texture.
2. The cheatline sits just under the cabin windows and runs nose to tail — not across the
   windows, not over the roof.
3. Wing crosses are square on both the upper and lower surfaces, ~70 % span, about a third
   of the local chord.
4. `✠ GAF` upright on the outboard face of both nacelles (visible from a 3/4 view, not a
   pure side view — the fuselage hides it there, which is correct).

**Night lighting:** `fuselage_LIT.png` is the plain-white livery's 8K lights map. Nav and
logo lights work; cabin windows stay dark, exactly like the stock aircraft's own LIT texture
(the stock LIT has no window glow either — checked).

**Nothing in `Scripts/` changed.** The only repo edit this session is this file. A sanity run
of `luac -p Scripts/*.lua` and `probe_load_order.lua` still reports 152 dataref bindings,
0 load failures, 0 binding problems.

**Tooling is now in the repo.** The ad-hoc scripts that built this livery were cleaned up and
committed as two standalone tools, verified to reproduce the installed textures bit for bit
(RMSE 0 against the ad-hoc bakes):

```
tools/livery_bake.py     project-paint a design layer into the atlas
tools/livery_render.py   render the aircraft (or the 800x450 icon) from OBJ + textures
```

Re-baking the wings is now one command:

```sh
./tools/livery_bake.py -o /tmp/wings.png --res 4096 --splat 11 \
  --view "top:$A/objects/fuselage_wing/wing_L.obj:/tmp/wl_u.png" \
  --view "bottom:$A/objects/fuselage_wing/wing_L.obj:/tmp/wl_l.png" \
  --view "top:$A/objects/fuselage_wing/wing_R.obj:/tmp/wr_u.png" \
  --view "bottom:$A/objects/fuselage_wing/wing_R.obj:/tmp/wr_l.png"
magick plate.png /tmp/wings.png -compose over -composite fuselage.png
```

and `--frame MODE:OBJ --at x,y,z` answers "where does this point on the model land in the
view?", which is how every decal position was derived. Both tools document the depth-test
conventions at the top of the file; `livery_render.py` resolves textures livery-first with
PNG/DDS fallback and renders gear, wings and nacelles into one z-buffer.

Commits: `d061408` (rebuild + method), `a97889b` (wing/nacelle decals + rasteriser bugs).
Both pushed to `origin main`.

## 2026-12-01 — Luftwaffe livery rebuilt from scratch (the 2026-11-30 one was broken)

The livery shipped on 2026-11-30 was wrong in-sim: **upside down, decals missing, and
not actually 8K**. All three complaints were real and had one root cause.

### What went wrong

`~/Desktop/LUFTWACHE/image.png` (8192², 15.9 MB) is **not** a Citation X texture atlas.
It is a paint-kit *preview*: a 1024² render (`image.svg` is 1024²) upscaled 8x. The
previous session pasted it 1:1 into `objects/fuselage_wing/fuselage.png`. Consequences:

- **Upside down / mirrored.** The Citation X atlas authors one fuselage side mirrored, and
  the preview's fuselage bands sit at a different vertical offset than this airframe's
  islands. Pasted raw, the cheatline landed *on* the window line, `LUFTWAFFE` fell below
  the windows and read backwards on one side, and the flag rode over the roof.
- **Decals missing.** Text and crosses were drawn for the preview's own layout, so they
  landed on UV areas the model never samples (or were cut by window/door islands).
- **Not 8K.** The delivered PNG was a heavily smoothed upscale of a 1024² image — visibly
  mushy at 1:1 next to the stock texture, and its 8K "normal maps" were invented.

Confirmed by rasterising `objects/fuselage_wing/fuselage.obj` offline against both textures
and comparing the projected side views; the stock livery renders correctly, the 11-30
Luftwaffe does not.

### How it was rebuilt

1. **Clean plate = real 8K.** `liveries/plain white/objects/fuselage_wing/fuselage.dds` and
   `.../engine/engine.dds` are genuine 8192² unmarked Laminar textures (same UV layout, all
   panel lines, rivets, windows and door intact). They are the base — not the preview art.
2. **Projection painting.** The design is drawn in *view space* (2D side views at 2048x760),
   then baked into the atlas by rasterising the model, reading each view pixel's `(u,v)` and
   splatting the design there. This makes mirroring, band offsets and island quirks
   irrelevant — whatever is drawn on the side view lands exactly there on the model.
3. **Right-side island is authored mirrored**, so its artwork is generated mirrored (polygons
   `x -> 2048-x`) while the lettering is re-drawn upright at the mirrored anchor.
4. **Scheme:** black/red/gold cheatline nose to tail just under the window line; `LUFTWAFFE`
   under the forward cheatline (the rear fuselage is unusable — the engine nacelle and wing
   root occlude it in 3D); `GAF 01` on the nose; German flag fin flash; Balkenkreuz on both
   fin sides.
5. **Icon is a real 3D render** (800x450 + 174x107 thumb) from the model and textures, not a
   crop of the atlas — the old icon showed a random piece of fuselage.
6. **Normals are not shipped.** `fuselage_NRM.png` / `engine_NRM.png` were deleted from the
   livery folder so X-Plane falls back to the aircraft's genuine 8K normal maps. Shipping
   `fuselage_LIT.png` (the plain-white 8K lights map) keeps the nav/logo lights.

### Files

```
liveries/Luftwaffe/objects/fuselage_wing/fuselage.png      8192²  (clean 8K plate + design)
liveries/Luftwaffe/objects/fuselage_wing/fuselage_LIT.png  8192²
liveries/Luftwaffe/objects/engine/engine.png               8192²
liveries/Luftwaffe/Cessna_CitationX_icon11.png             800x450
liveries/Luftwaffe/Cessna_CitationX_icon11_thumb.png       174x107
```

Folder name is unchanged, so `Luftwaffe` still sorts to index 7 and the `LIVERY_NAMES` map
in `CitationX_MasterSuite.lua` needs no edit. Nothing in the Lua suite changed.

**Needs Developer → Reload Aircraft** (or an X-Plane restart); a Lua reload alone does not
re-read textures.

### Wing and nacelle decals — projection bake per object

The wing islands scale between 0.046 and 0.203 uv per metre across the span, so drawing a
cross straight into the atlas came out squashed. Instead the same projection painter is run
**per object**: `wing_L.obj` / `wing_R.obj` are rasterised from `top` and `bottom`, and
`engine.obj` from `left` and `right`, so each surface gets its own design layer.

- **Wing crosses** sit at 69 % span (|x| 7.26 m, z 14.0 m), 0.80 m across, on both the upper
  and lower surfaces of both wings. The anchor is found by picking the median-chord triangle
  whose centroid is nearest the target span, then converting that 3D point to view pixels with
  the same frame the bake uses — so no guessed texture coordinates.
- **`✠ GAF`** on the outboard face of both nacelles at x ±1.47 m, z 14.86 m, y 1.33 m,
  0.30 m cross and 0.24 m letters, mirrored per side by drawing in each side view.
- Splat radius matters here: the wings are oversampled ~8x in texture space, so the fuselage
  bake's `SPLAT=3` leaves holes. Wing and nacelle bakes use `SPLAT=11`.

### Two rasteriser bugs found while doing this (both would silently mirror a bake)

1. **Side-view depth sign was inverted.** `right` used `-x` and `left` used `+x` as depth, so
   each "side" view actually showed the *opposite* side — a mirrored image with the nose in
   the right place. This is what made the first rebuild's titles read backwards on the model
   even though the flat views looked perfect. Correct: `right` → `+x`, `left` → `-x`.
2. **Top/bottom depth sign was inverted and `view_uv` dropped the mode.** `top` used `-y`,
   which shows the *underside*, and `view_uv` called `project(V)` with the default mode, so
   every `bottom` bake covered exactly zero pixels. Correct: `top` → `+y`, `bottom` → `-y`,
   and always pass the mode through.

If a bake ever produces nothing, check the depth sign before anything else.

### Still not done

- No decals on the horizontal stabiliser or the winglets.
- The livery ships PNG textures; the aircraft's own objects use 8K DDS. Loading time is
  slightly longer than a DDS livery, which is the trade for editable sources.

## 2026-11-30 — session start: minimalist restyle + Luftwaffe livery

Requested, in this order:

1. **Context update first** (this note).
2. **Restyle every suite panel** to a minimal black-and-white look with **neon orange as
   the primary accent**. Other colours remain in use only to indicate state (on/off,
   active, caution, failure) — they are not decoration.
3. **Add a new Citation X livery called "Luftwaffe"** to the edited aircraft.

Status: complete — see the outcome note immediately below. The 2026-11-22 "no orange"
decision recorded in the next section is **superseded** by item 2 above; its square-corner
and regular-font rules are retained.

## 2026-11-30 — outcome: minimal orange-accent panels + Luftwaffe livery

- `Scripts/CitationX_00_ImGuiKit.lua` now owns a minimal black/white/grey palette with neon
  orange `#FF6A00` (`CXUI.color.accent`) as the **primary** decorative colour. Green is
  ON/DONE, amber is CAUTION/PENDING, red is FAIL/TRIGGERED and grey is OFF/ABSENT. Section
  headings, the selected tab/item and primary action buttons use orange; `cxui_status_color()`
  maps live row states to the new language. `cxui_progress()` accepts a state colour, and
  `PlotHistogram` was added to the style-colour maps.
- Every panel builder follows that scheme: hub, realness, cabin, QRH, flight instructor and
  Control Center. No new telemetry surface or aircraft-system readback was added.
- The style tests now enforce this palette instead of the old green/blue/no-orange rules:
  `tests/fwl_imgui_mock.lua`, `tests/smoke_control_center.lua` and the capture harness.
  Square corners and regular-only font aliases are still asserted.
- New livery: `Aircraft/Cessna Citation X_mods/liveries/Luftwaffe/`, built from the art in
  `~/Desktop/LUFTWACHE` (`image.png`, `fusulage.jpg`, `image.svg`). It has 8192² PNG
  `fuselage.png`, `fuselage_LIT.png`, `engine.png` and 8K normal maps, plus 800×450 selector
  art and thumbnail. No ACF edit is needed — X-Plane enumerates `liveries/` subfolders.
  `Luftwaffe` sorts to index 7, so `CitationX_MasterSuite.lua` now mirrors the edited
  aircraft's folder order in `LIVERY_NAMES` to show the real name in the hub/toast.
- Validation: `luac -p`, dataref and KPCrew module checks, `probe_load_order.lua`, all
  ImGui smoke tests and `smoke_panel_geometry.lua` pass. A Developer → Reload Aircraft (or
  X-Plane restart) is required to load the new textures; Lua reload alone is not enough.

## 2026-11-22 (later) — every panel converted to ImGui, square corners, no orange

The user followed up: "style all panel like the main panel but dont use border raduis or bold
fonts", then reported an "offset orange background" in the Suite Hub and a "white shape" in the
AXIS MONITOR. All legacy GL panels were therefore converted to ImGui floating windows built from
one shared kit, `Scripts/CitationX_00_ImGuiKit.lua` (`CXUI` / `cxui_*`).

- **Shared kit:** `Scripts/CitationX_00_ImGuiKit.lua` loads after Core and before every panel.
  It owns the neutral dark palette (`CXUI.color`: green `on`, blue `active`, grey for off), the
  regular-only font aliases (`CCBody`, `CCSmall`), `cxui_begin_style()`/`cxui_end_style()` which
  push **all rounding style variables to 0**, and the window helpers. There is no orange anywhere
  in the palette; the hub's old `CX.accent` `#ff6600` orange tab marker and NEXT button are gone.
- **Converted panels:** hub (`CitationX_MasterSuite.lua`), realism (`CitationX_Realism.lua`),
  cabin (`CitationX_CabinOps.lua`), QRH (`CitationX_FailureTrainer.lua`) and flight instructor
  (`CitationX_FlightInstructor.lua`). Each now exposes a `*_on_build(wnd, x, y)` builder, a
  `*_aircraft_guard()`, `*_on_close()` and a `cxui_create_window()` call at the bottom. The old
  `*_draw()` / `*_mouse_click()` globals remain as no-ops for compatibility; ImGui owns dragging
  and click hit-testing. All non-UI state, datarefs, commands, macros and functions are unchanged.
- **AXIS MONITOR white shape:** the old `draw_axis_monitor()` GL box with its near-white
  `CX.border` outline was deleted entirely. The diagnostic is now a dark `cxui_section("AXIS
  MONITOR")` in the hub window with green `cxui_progress` bars and grey labels — no filled
  rectangle, no border, no GL call.
- **Fonts:** `fwl_prefs.ini` no longer declares `CCTitle` or `CCHeading` (no bold aliases).
  `UseCustomFonts = 1` plus `ImguiCustomFont1 = Neo_Grotesque.ttf` makes the default ImGui face
  regular Neo Grotesque too, so the untracked standalone `Scripts/LandingPerformance.lua` window
  matches the suite. These paths are machine-local runtime state and remain untracked.
- **Tests:** added `tests/fwl_imgui_mock.lua` (full shared builder harness) and
  `tests/fwl_imgui_capture.lua` (compact recorder for the existing behaviour harnesses).
  `smoke_control_center.lua` now checks the square-corner vars, regular-only fonts and neutral
  palette. `smoke_panel_geometry.lua` was rewritten around the ImGui builders. The master, hub,
  realism, instructor and control-panel harnesses were updated to drive builders instead of GL
  draw callbacks. Final: `smoke_control_center.lua` 62 checks, `smoke_panel_geometry.lua` 216
  checks; all other smoke tests pass.

**Confirmed in-sim 2026-11-22:** the user reloaded Lua and reported "LOOK GOOD" — square corners,
regular Neo Grotesque, no orange on any panel (including the hub) and no white shape in the AXIS
MONITOR.

## 2026-11-22 — one ImGui Control Center, Neo Grotesque, quarantine cleared

The user asked for three small UI/housekeeping changes: clear the remaining quarantined script,
make **one main panel** that toggles every other panel, and replace the hard-to-read Helvetica
with the Desktop's Neo Grotesque in an Apple-like surface.

- **Quarantine:** `Scripts (Quarantine)/CitationX_InstructorWatch.lua` was the stale 2026-11-15
  copy (it still called the invalid `do_every_second`). It was moved to
  `~/.Trash/CitationX_InstructorWatch.lua.quarantine-2026-11-22`; the live, fixed copy in
  `Scripts/` is untouched. `PlaceHolder.txt` remains, so the folder is still non-empty but has
  no `.lua` for FlyWithLua to quarantine.
- **New surface:** `Scripts/CitationX_01_ControlCenter.lua` creates one native-decoration ImGui
  floating window. It is the only suite surface at load; PANELS rows drive the legacy hub,
  realism panel, cabin, QRH, instructor and landing report through `SUITE_MODULES`, with SHOW
  ALL / HIDE ALL, AXIS MONITOR and two shortcuts underneath. It binds no datarefs and returns
  early off the C750; `cc_aircraft_guard()` hides the window off-type and restores it on return.
- **Font:** FlyWithLua 2.8.20 can load custom TTFs **only into ImGui**, not into the existing
  `draw_string_Helvetica_*` panels (confirmed against the plugin strings and font guide). The
  Desktop regular and bold faces were copied to `Custom_Fonts/Neo_Grotesque.ttf` and
  `Custom_Fonts/Neo_Grotesque-Bold.ttf`; `fwl_prefs.ini` declares `CCTitle`, `CCHeading`,
  `CCBody` and `CCSmall` aliases. These two paths are **machine-local runtime state** and are
  intentionally untracked. The legacy panels keep Helvetica by design; the Control Center is
  the smooth, readable surface.
- **Defaults:** `CONFIG.status_enabled`, `REAL_CONFIG.hud_enabled` and `FI_CONFIG.panel_enabled`
  now start false. Cabin and QRH were already hidden. The realism **pack** stays armed — only
  its panel is hidden — and the `realism` hub row now calls `real_set_hud()` rather than
  `real_set_enabled()`.
- **Tests:** added `tests/smoke_control_center.lua` (45 checks: rows, state pills, click-through,
  SHOW/HIDE ALL, font and style stack balance, C750 guard, close/reopen). Updated the master,
  hub, realism, instructor and geometry harnesses for the new load state.

Validated: `luac -p`, `probe_load_order.lua` (152 bindings, 0 load failures, 0 binding problems),
all smoke tests and `smoke_panel_geometry.lua` (226 checks). In-sim UI confirmed 2026-11-22
("LOOK GOOD"): the Control Center opens in Neo Grotesque as the only visible suite window. The
quarantine folder had no `.lua` files, so no popup can be raised.

**2026-11-17 — the suite is C750-only at runtime, not just at load.** FlyWithLua keeps every
script loaded when the aircraft changes, so the instructor panel (visible at load) and the
hub were appearing on every aeroplane. Every suite surface and per-frame path now checks
`PLANE_ICAO == "C750"` before drawing, grading, injecting a failure or reading input:
`citationx_overlay`/`citationx_frame`/click/wheel in the hub, `fi_draw`/`fi_frame`/click in
the instructor, `qrh_*`, `cab_*` and `real_*`. Switching away clears any injected QRH failure,
abandons a running lesson, returns cabin ops to STANDBY and releases the axis/handling
overrides; switching back restores the panels with their previous on/off state. The
InstructorWatch CSV stops on other aircraft too. The realism smoke test now sets
`PLANE_ICAO = "C750"` like the other harnesses, and the hub/instructor/realism tests assert
that nothing draws or grades on a non-C750.

Validated: `luac -p`, `tests/check_datarefs.lua`, `tests/check_kpcrew_modules.lua C750`,
`tests/probe_load_order.lua` (152 bindings, 0 load failures, 0 binding problems),
`smoke_mastersuite`, `smoke_hud_toggles`, `smoke_realism`, `smoke_instructor` and
`smoke_panel_geometry` (221 checks). Commit `9f0635f`, pushed to `origin main`.
**Not yet confirmed in-sim:** reload Lua in X-Plane, load a non-C750 aircraft and verify no
Citation X panel is drawn, then switch back and verify the hub, realism panel and instructor
panel return with their previous on/off state.

## Session handoff — read this first

**2026-11-15 — SET ME UP is in-sim but unverified; weight and watcher added.** The first
in-sim test reported that the setup "does not work … the airplane is overloaded or
something else". `Log.txt` shows the aeroplane at **35,733 lb** (MTOW 36,100, MLW 31,800)
and the realism pack calling `OVERWEIGHT`, so the setup now trims fuel/payload to a lesson
weight (24,000 lb departure, 26,000 lb landing, 28,000 lb cruise) and the panel uses that
weight for Vref/VR/V2 immediately. `CitationX_InstructorWatch.lua` was added to record what
actually happens: while the instructor panel is open it writes
`Scripts/CitationX_InstructorWatch.csv` at 1 Hz (position, local x/y/z, config, weight,
`SETUP:` result/target, jump markers). Its first version was **quarantined by FlyWithLua**
because it called `XPLMGetDatad` at load; it now reads only the instructor's existing
dataref globals and uses read-only bindings. Commit `95fd313`, pushed. **Nothing in the
SET ME UP placement itself has been confirmed on screen yet** — that is the first task next
session. See §42.

**2026-11-15, later — SET ME UP put the aeroplane upside down and nose down.** The user
tried `SET ME UP` on `VISUAL PATTERN & LANDING` (Log: `Citation X Instructor: started
pattern`) and the model ended inverted and nose-down. The placement path was still using
`XPLMGetDatad`/`XPLMSetDatad`/`XPLMSetDataf` and wrote position, attitude and velocity in
one frame with the sim running, without zeroing angular rates. It now uses FlyWithLua's
`get()`/`set()`/`set_array()` instead (no XPLM handles), pauses the sim for the write,
zeroes `P/Q/R`, forces the gear legs down when the setup wants gear, and leaves the flight
unpaused. Runway starts also hard-coded the threshold elevation, which put the jet about
10 ft above the KLAX runway and dropped it onto the gear; they now start 100 ft up and snap
to the real `y_agl` on the next frame, so it begins on the wheels. The watcher was fixed:
`do_every_second` is not a documented FlyWithLua function (the manual has `do_sometimes`,
`do_often`, `do_every_frame`), which is why it was quarantined twice; it uses `do_often` and
also logs theta/phi/local velocity/on-ground. **Not yet retested in-sim.** The current flight may still be a wreck — reset
the flight (or reload the aircraft) before pressing SET ME UP again.

**2026-11-14 — Flight instructor added; 12 graded lessons.** `CitationX_FlightInstructor.lua`
is the fifth panel: menu → brief → flying → debrief, 12 lessons in four sections, every item
self-checked against the sim and held for 0.6 s (2 s for the ones that matter), Vref/VR/V2
computed from actual weight, best score in `CitationX_TrainingProgress.txt`. Three lessons
inject their own failure through the QRH trainer and grade its real checklist state, so the
two panels share one failure lifecycle. The written syllabus is `docs/FLIGHT_TRAINING.md`.
The hub went from 12 to 13 rows and the tree from 104 to 152 dataref bindings. Two
pre-existing load-time bugs surfaced while testing and were fixed: `is_c750` (QRH) and
`inst_is_c750` (instructor) started `false` and were only refreshed in their frame loops, so
an action taken before the first frame got a spurious "C750 ONLY" refusal. Both now
initialise from `PLANE_ICAO` at load. See §42.

**2026-11-14 — Failure Trainer expanded to 14 scenarios; docs de-drifted.** The QRH trainer
gained seven procedures: flap actuator, landing-gear indication, hydraulic B pump, APU
fail-to-start, pitot/static blockage, elevator trim runaway and slow cabin decompression.
`rel_flap_act` is written through XPLM (Realism already owns that writable binding for
overspeed damage). Validation is now 104 dataref bindings and the geometry harness sweeps
every scenario (117 checks). The drift audit fixed stale input claims in `CONTROLLER.md`,
the KPCrew/quarantine status and the binding counts. See §40.

An MD-80 adaptation was explored the same day but **deferred at the user's request**; the
reconnaissance and the two open decisions are recorded in §41. No MD-80 code exists yet.

**2026-11-12 — MA dark theme, EFB removed, four panels left.** The suite's on-screen
language is now the Modern Amusement dark field (`MA_WEBSITE/src/styles/globals.scss`,
`[data-theme='dark']`): `#0a0a0a` body, `#171717` header, white ink, `#ff6600` accent,
`#2ecc71` / `#e67e22` / `#e74c3c` status colours, hairline rules. The one deviation is the
bottom bar: every panel's HIDE strip is brand green with dark text. See §37.

The EFB was **deleted** on 2026-11-12 at the user's request (script, hub row, 21 commands,
6 macros, airport CSV, `smoke_efb.lua`, `smoke_checklist.lua`, `efb.png`). The suite is now
five panel scripts plus the shared core: hub, QRH, cabin, instructor (added 2026-11-14),
realism. Do not resurrect the EFB without being asked.

Current suite: `CitationX_MasterSuite.lua` (hub + wheel/recorder/optimizer), `CitationX_Realism.lua`,
`CitationX_FailureTrainer.lua`, `CitationX_FlightInstructor.lua`, `CitationX_CabinOps.lua`, loaded
after `CitationX_00_Core.lua`. The hub shows 13 rows; the only pilot input the suite reads is the
mouse wheel (thumbwheel → heading bug, wheel 2 → ALT SEL). The QRH trainer has 14 scenarios and
the instructor has 12 lessons. 152 dataref bindings, 0 load failures, 0 binding problems.

## Older handoff notes (2026-10-30)

**2026-10-30 — bindings fully native.** The pilot wants X-Plane's own keyboard/mouse mapping
back. The last Lua keystroke layer (`CONFIG.alt_keys_enabled`, which turned the mouse thumb
buttons `Ctrl+Shift+9` / `Ctrl+Shift+0` into ALT SEL steps) is **removed**: while the input
mapper is OFF the suite consumes no key at all, so every key binding belongs to X-Plane. The
only input the suite still reads is the heading bug on the DS4 **Axis 3** (right stick up/down,
raw axes 3/28, USB + Bluetooth). Realism pack, panels and the heading knob are untouched.

All X-Plane and Logi files touched on 2026-10-30 were reverted: the global
`X-Plane Joystick Settings.prf` and the active `PS4-CitationX - Joysticks.prf` match their
pre-session backups, the Logi X-Plane profile is back to gesture `Do Nothing` / thumb wheel
unchanged, and `citX - Joysticks.prf` (used by the stock Citation X) was restored from
`…bak2-2026-10-27`, undoing the two button edits made today. The active aircraft
(`Cessna Citation X AviTab_mods`) uses `PS4-CitationX`, so the pilot's own pad mapping is
unchanged. Pushed as `876a219`, on top of the earlier `64c1412` revert.

Historical note: the 2026-10-24 session turned the realism pack into the suite's only active
script (callouts, monitors, one black panel). See §21.

### What changed 2026-10-24

| Area | Change |
| --- | --- |
| Realism audio | `play_sound` (OpenAL, silent in XP12) → `load_fmod_sound` + `play_sound_on_master_bus`; legacy kept as fallback |
| Realism UX | generator loss / load shed / hot brakes / overspeed / icing raise a 2 s toast via the new `citationx_toast()` |
| Realism logic | GEAR UP no longer fires while the gear is still fully down |
| Panels | all four suite panels default to hidden — the only thing drawn is the realism pack's own black panel |
| Modules | every MasterSuite input layer defaults OFF; only the DS4 Axis-3 heading knob and the REALISM PACK stay active at init |
| Stick HDG | right stick re-enabled, and its learned rest no longer latches X-Plane's `-0.01` pre-enumeration value (it never locked before) |
| Controller | `JOY_BINDINGS` built at runtime from `sim/joystick/joystick_button_assignments`; only buttons X-Plane reports as unassigned are used |
| Handling | pilot-input curve (deadzone/expo/smoothing) + flight-controls check, part of the realism pack |
| Realism panel | one black, Helvetica realism panel with every control and live state (default on) |

### What changed 2026-10-23

| Area | Change |
| --- | --- |
| HUD | Telemetry body, alert pills and the C750 systems readback **deleted**; one 13-row control panel left |
| Realism | New `CitationX_Realism.lua`: audio callouts, load-shed manager, brake fan, overspeed/icing advisories. Now also draws the one black realism panel |
| Input | DS4 button scan widened to both device slots (`0–127`), so Bluetooth works |
| Textures | Cockpit panel: 8K dark Cascade 3 PNG + 8K DDS; cockpit overall/cabin 8K, seat 4K; `plain white` fuselage sharpened |
| Tests | `smoke_realism.lua` added; control-panel and geometry harnesses updated |

### Verification status (last run 2026-10-30)

```
syntax ........................ ok
runtime load (LuaJIT, shared) .. 104 bindings, 0 failures, 0 problems
dataref bindings .............. ok (5 suite scripts)
kpcrew require graph (C750) ... 0 missing
mastersuite smoke ............. PASSED (Axis 3/28, triggers/yaw rejected, watchdog, R3 hand-off)
control panel smoke ........... PASSED (14 rows; every key passes through with the mapper off)
realism smoke ................. PASSED (handling OFF at load, curve on demand)
efb smoke ..................... PASSED
panel geometry ................ PASSED (65 checks, incl. drag and active QRH)
```

### Open item — verify the native input map in-sim

**No in-sim run has happened since the 2026-10-30 binding revert.** Reload Lua in X-Plane
(*FlyWithLua → Reload all Lua script files*), then:

1. `Log.txt`: no `FlyWithLua Error:`, no `Moved Bad Script`, and **no**
   `Citation X Suite: axis optimizer engaged/released` lines.
2. A key bound in X-Plane's own keyboard settings must work; the suite must not swallow it.
   `Ctrl+Shift+9` / `Ctrl+Shift+0` (the mouse thumb buttons) are no longer read by the suite.
3. Push the DS4 right stick **up/down** → HDG SEL turns. If the direction is backwards, set
   `CONFIG.stick_hdg_invert = true`; if it is too fast/slow, `CONFIG.stick_hdg_rate_dps` (30).
4. Roll the **mouse wheel** → the view must still zoom (the suite must not consume it).
5. Confirm yaw, triggers, pitch/roll, the D-pad and the arrow keys are handled only by X-Plane.

Textures still need *Developer → Reload Aircraft* (or a restart), not a Lua reload.

## Current runtime state (2026-11-14)
- **Suite scripts (tracked):** `CitationX_00_Core.lua` (palette + draw primitives),
  `CitationX_MasterSuite.lua`, `CitationX_FailureTrainer.lua`, `CitationX_CabinOps.lua`,
  `CitationX_Realism.lua` plus `CitationX_Callouts/*.wav` (22 files). All load clean; no
  `FlyWithLua Error:` lines.
- **The suite reads exactly one pilot input: the mouse wheel** — thumbwheel (wheel 1) moves the
  heading bug, wheel 2 moves ALT SEL; the main wheel stays with X-Plane's view zoom. No keyboard
  map, no joystick-button map, no axis-to-heading knob. The axis optimizer is ON by default and
  reshapes pitch/roll only (deadzone + expo + smoothing). X-Plane's own profile is the single
  source of truth for the pad and the keyboard. Toggle anything from the control panel, the
  macro menu (`CitationX Suite: <row>`) or `CitationXSuite/toggle_<key>`.
- **Panels:** the ImGui Control Center is the only surface drawn at load; the MasterSuite hub,
  realism panel, instructor, CabinOps, QRH and LandingPerformance all start hidden and are opened
  from its rows. Every first-party panel is now an ImGui window in regular Neo Grotesque with
  square corners and the neutral `CXUI` palette — green = ON, blue = ACTIVE, grey = off, no
  orange (see the 2026-11-22 "later" section at the top). §37's MA dark palette and green bottom
  bar describe the superseded GL panels and are kept only as history.
- **QRH trainer:** 14 scenarios — engine fire L, generator L trip, bleed air L, boost pump L,
  flameout L, APU fire, hydraulic A, hydraulic B, flap actuator, gear indication, APU
  fail-to-start, pitot/static blockage, elevator trim runaway and slow cabin decompression —
  plus RANDOM. Steps self-check against `sim/...` and `laminar/CitX/...` state; `rel_flap_act`
  is written through XPLM because Realism owns that writable binding (§40).
- **Mission Generator: deleted 2026-10-21** at the user's request, together with
  `tests/smoke_mission.lua`. The `MissionGen/*` commands, the briefing panel and the cruise
  time warp no longer exist. Do not resurrect it without being asked.
- **EFB: deleted 2026-11-12** at the user's request, together with `CitationX_Airports.csv`,
  `tests/smoke_efb.lua` and `tests/smoke_checklist.lua`. No `CitationXSuite/efb_*` command and
  no `efb` hub row exist any more. Do not resurrect it without being asked.
- **Third-party add-ons (untracked):** `LandingPerformance.lua` (landing scoring),
  `Sim_Rate.lua` (ground-speed compression), `kpredline.lua` / `kpsoundmute.lua`. KPCrew 2.3's
  core scripts sit in `Scripts (disabled)/` — they are not running, and `Scripts (Quarantine)/`
  holds only `PlaceHolder.txt`.
- **Panel spacing** was widened on 2026-10-21 (`row_h` 17 → 22, `status_row_h` 15 → 20,
  `sys_row_h` 15 → 19) because the text was too cramped. `sys_row_h` is gone with the C750 panel.
- **Not installed:** karlvr Citation X patches, Saitek panel config (Xsaitekpanels absent),
  Long Flights Compression and Smart Time Accelerator (both login-gated).

## Environment
- X-Plane 12: `/Users/modernamusmenet/X-Plane 12` (macOS, arm64)
- FlyWithLua NG+ 2.8.20 (mac_x64, universal x86_64/arm64)
- Active scripts in `Scripts/`: `CitationX_00_Core.lua`, `CitationX_MasterSuite.lua`,
  `CitationX_FailureTrainer.lua`, `CitationX_CabinOps.lua`, `CitationX_Realism.lua`,
  `LandingPerformance.lua`, `Sim_Rate.lua`, `kpredline.lua`, `kpsoundmute.lua`.
  KPCrew's own `kpcrew23.lua` / `kppanels.lua` / `kpxbrief.lua` sit in
  `Scripts (disabled)/` — they are not active. `Scripts (Quarantine)/` is empty apart from
  FlyWithLua's `PlaceHolder.txt`, so the load popup is gone.
- Controller: Sony DUALSHOCK 4 (VID 054c:09cc), enumerated twice — USB and Bluetooth

## Work completed (2026-10-19)

### 1. FlyWithLua quarantine errors fixed
- `CitationX_CabinOps.lua`: `sim/cockpit2/engine/indicators/N1_ratio` → `N1_percent`
- `CitationX_FailureTrainer.lua`: `sim/cockpit2/engine/actuators/throttle_lever_ratio` → `throttle_ratio`
- Both scripts were being moved to `Scripts (Quarantine)` on load; now they stay loaded.

### 2. DS4 heading mapping (MasterSuite)
- Cause: the "stick heading knob" auto-detected any unassigned raw axis. L2/R2 are analog
  trigger axes that rest at an extreme and deflect fully when squeezed, so they were being
  latched as heading controls alongside the right stick.
- Fix: only spring-centered axes (rest within `stick_hdg_center_tol` of center) are eligible;
  triggers can never be picked. Detection is sticky: the right stick stays locked until the
  module is toggled or scripts reload.
- Extra: dead-slot watchdog (`stick_hdg_stale_hold_s`, default 6 s) vetoes an axis stuck at a
  hard extreme — protects against the USB interface going silent while Bluetooth stays live.
  Vetoed axes revive when their value returns to center.
- New config options in `CONFIG`: `stick_hdg_sticky`, `stick_hdg_exclude_axes`,
  `stick_hdg_center_tol`, `stick_hdg_stale_hold_s`.
- Log line when locked: `Citation X Suite: heading knob locked to raw axis N (right stick)`.

### 3. Mission generator (`CitationX_MissionGenerator.lua`)

> **ARCHIVED — this script no longer exists.** Sections 3, 5, 8, 9 and 11 below describe work
> done on the mission generator between 2026-10-19 and 2026-10-21. It was deleted at the user's
> request; see §11. They are kept only as history of what was tried.

- Bottom-center panel. Missions only generate on the ground (< 25 kt); the clock starts at
  wheels up.
- Story missions with briefing → accept/skip → flight → debrief pages. See the 2026-10-20
  section below for the story-mission redesign.
- Rules (2–4 random): speed ≤ 250 KT below 10K, bank ≤ 35°, g-load −0.3…+2.5, mach ≤ 0.87,
  touchdown ≥ −300 fpm, reserve fuel on landing.
- Four difficulties scale distance/clock/score. Streak, best score, completed count persist in
  `Scripts/CitationX_MissionProgress.txt`.
- Commands/macros: `MissionGen/generate`, `MissionGen/accept`, `MissionGen/skip`,
  `MissionGen/abort`, `MissionGen/lesson`, `MissionGen/toggle_panel`, `MissionGen/warp`,
  `MissionGen/warp_auto`, `MissionGen/load_fms`, `MissionGen/report`.

### 4. Panel anchoring fixed
- FlyWithLua's y-axis starts at the **bottom** (`draw_string` docs). CabinOps and FailureTrainer
  anchored panels at y=60 and extended downward, leaving them mostly off-screen. All three
  panels now anchor at the bottom offset and extend upward. Overlap-free on 2560×1440:
  Failure Trainer bottom-left, Mission Gen bottom-center, Cabin Ops bottom-right.

## Work completed (2026-10-20)

### 5. Mission Generator no longer quarantined
- Log: `The variable "mg_engfla0" wants to write a DataRef, that is already handled by another
  variable` → FlyWithLua moved the script to `Scripts (Quarantine)` on every load.
- Cause: both FailureTrainer (`ft_fail_engfla0`) and MissionGenerator (`mg_engfla0`) bound
  `sim/operation/failures/rel_engfla0` as **writable**. Only one writable handle is allowed.
- Fix: MissionGenerator reuses `ft_fail_engfla0` when the trainer is loaded and only binds its
  own ref when it is absent; all writes go through `mg_set_engfla()`.

### 6. MasterSuite draw callback crash fixed
- Log: `...CitationX_MasterSuite.lua:1281: bad argument #1 to 'abs' (number expected, got boolean)`.
- Cause: two different functions were both named `stick_axis_centered`; the later boolean
  predicate shadowed the numeric re-centering helper, so AXIS MONITOR called `math.abs()` on a
  boolean and the whole draw callback aborted every frame.
- Fix: boolean predicate renamed `stick_axis_is_centered`; the numeric helper keeps its name.

### 7. Input probe noise removed
- Every script load appended `=== LEARN MODE STOP ===` because FlyWithLua runs the macro's
  deactivate chunk on load. The file therefore looked like a session had run when it had not.
- `citationx_set_input_learn(false)` now logs/toasts only when a session was actually open.

### 8. Mission Generator: story missions redesign
- GENERATE now opens a **briefing page** (client, payload, story, flight plan, goals, rules)
  with ACCEPT / SKIP; aborting from briefing discards silently, aborting in flight fails.
- Missions are **multi-leg** (2–4 short legs, 12–48 NM each per difficulty) with generated
  fix names (`mg_fix_name` syllables); the last leg is always HOME. Legs are checked off in
  order within `fix_radius_nm` (home leg uses `home_radius_nm`).
- Seven archetypes drive the goals: `MG_ARCHETYPES` (charter/airtaxi/medevac/ferry/survey/
  testflight/reliability). `setup(m, diff)` returns the story lines and sets goals
  (touchdown limit, comfort-G extra rule, door-to-pad clock, fuel budget, altitude or mach
  targets, emergency). Extra story rules live in `m.extra_rules` and flow through the same
  violation engine via `m.rule_defs`.
- Altitude profile is evaluated against `m.max_alt_ft` (peak altitude during the flight),
  mach hold only counts while airborne.
- States: `MG_IDLE=0, MG_BRIEF=1, MG_ARMED=2, MG_ACTIVE=3, MG_DONE=4`.
- FLIGHT SCHOOL lessons (steep turns / pattern work / precision approach / climb & level) carry
  an instructor grade A-F: every rule bust or missed maneuver costs one letter, a clean ride
  pays +100. `MissionGen/lesson` forces a school briefing via `MG_CONFIG.force_archetype`.
- Story promises are always enforced: a mission that sets `m.touchdown_min` forces the
  touchdown rule; ferry forces the reserve rule. Don't assume the random rule draw covers them.

## Work completed (2026-10-21)

### 9. Mission Generator: airport-aware legs, time warp, FMS loading
- **Root cause of "it does nothing":** the generated legs were synthetic lat/lon points with
  invented names, checked within 2 NM. There was nothing to see on the map or enter in the
  FMS, so flying to the "right airport" never counted. The panel now uses XPLMNavigation
  (`XPLMFindNavAid` / `XPLMGetNavAidInfo`) to snap every leg to a **real airport** near the
  projected point and to identify the departure airport (`m.home_icao`, `m.home_name`).
  Synthetic fixes remain as a fallback when navdata is unavailable.
- Radii widened: `fix_radius_nm` 2 → 3, `home_radius_nm` 3 → 5.
- Bearing readouts are **magnetic** (true bearing minus `sim/flightmodel/position/
  magnetic_variation`), matching the HSI. Briefing and flight plan show `MAG`, the airport
  ICAOs and the airport names (UTF-8-safe truncation).
- **Time warp:** `sim/time/sim_speed` is written only while the script owns it. Auto mode
  engages `warp_cruise` (4x) in stable cruise (AGL ≥ 1500 ft, bank ≤ 15°, |VS| ≤ 1200 fpm)
  more than `warp_engage_nm` from the next fix, holds through the leg and drops to 1x within
  `warp_drop_nm`. `MissionGen/warp` cycles 1x/2x/4x/8x by hand; `MissionGen/warp_auto`
  returns to automatic; the panel has a TIME WARP button on the flight page. It never fights
  a speed set by the pilot or another script, and resets to 1x on finish/abort/new mission.
- **FMS loading:** `MissionGen/load_fms` (and a briefing-page button) clears the default FMS
  and writes every leg as a lat/lon entry via `XPLMSetFMSEntryLatLon`.
- The mission clock now tolerates accelerated sim time (`dt` clamp 2 → 10 s).
- New `MG_CONFIG` knobs: `home_airport_max_nm`, `leg_airport_snap_nm`, `leg_airport_min_nm`,
  `warp_enabled`, `warp_auto`, `warp_cruise`, `warp_max`, `warp_engage_nm`, `warp_drop_nm`,
  `warp_min_agl_ft`, `warp_max_bank_deg`, `warp_max_vs_fpm`.
- Smoke tests extended for airport snapping, magnetic bearings, FMS loading, auto/manual warp,
  warp drop near the fix, warp reset after completion and the no-navdata fallback.

### 10. Third-party add-ons installed (2026-10-21)
- **KPCrew 2.3-alpha11** (`prokopiu/kpcrew`): `Scripts/kpcrew23.lua` plus the optional
  `kppanels.lua`, `kpxbrief.lua`, `kpsoundmute.lua`, `kpredline.lua`; modules in
  `Modules/kpcrew` and `Modules/kpcrew_prefs` (including `SOP_C750.lua`). The 171-command
  `kphardware.lua` hardware profile was deliberately **not** installed (DS4 controller, no
  Honeycomb/Saitek hardware; the kpcrew README warns about the `create_command` limit).
- **SimRateMonitor** (`N1K340/SimRateMonitor`): `Scripts/Sim_Rate.lua`, ground-speed
  acceleration 1x/2x/4x via macros and `FlyWithLUA/SimRateBuddy/*` commands. Note: this is
  **ground-speed compression** (`sim/time/ground_speed_flt`), not sim-time acceleration.
- **Not installed:** `karlvr/x-plane-citation-x` (patches the aircraft's own xlua files and is
  built for Honeycomb/Saitek hardware), the Saitek panel configuration (the Xsaitekpanels
  plugin is not installed), *Long Flights Compression* (x-plane.org login required) and
  *Smart Time Accelerator* (x-plane.to login required).
- Validation done before install: every kpcrew `dataref` path exists in `DataRefs.txt`; all
  172 `laminar/CitX/...` refs in the C750 SOP exist in the aircraft's xlua scripts; no
  duplicate command names and no duplicate writable DataRefs with the suite. The add-ons are
  ignored by git and are **not** part of the citationx-suite repository.

### 11. Mission Generator disabled, then deleted (2026-10-21)
- First disabled behind `MG_CONFIG.enabled = false`, then **deleted outright** at the user's
  request together with `tests/smoke_mission.lua` and the stale quarantine copy.
- Nothing in the repo references `MissionGen` any more. The remaining suite is the HUD, the
  QRH trainer and the cabin-ops flow.

### 12. KPCrew 2.3 C750 scripts un-quarantined (2026-10-21)

`kpcrew23.lua`, `kppanels.lua` and `kpxbrief.lua` were all being moved to
`Scripts (Quarantine)` on every load with

```
FlyWithLua Error: CopyDataRefsToLua() failed, can't execute script file: .../kpcrew23.lua
```

**Root cause (proven, not guessed).** Every DFLT system module ends with

```lua
local def = require("kpcrew.systems." .. kc_acf_icao .. ".sysLightsDefinitions")
```

KPCrew 2.3-alpha11 ships `Modules/kpcrew/systems/C750/sys*.lua` but **never shipped the matching
`C750/*Definitions.lua` files**. Every C750 module requires the DFLT module first, and with
`kc_acf_icao == "C750"` that `require` resolved to a non-existent file. It aborted the whole
script chunk, which FlyWithLua reports as the misleading `CopyDataRefsToLua() failed` message.

Eight requires were unresolvable: `sysAice`, `sysAir`, `sysControls`, `sysElectric`,
`sysEngines`, `sysFuel`, `sysHydraulic`, `sysLights` — all `…Definitions`.

**This is not C750-specific.** Sweeping every aircraft with
`lua tests/check_kpcrew_modules.lua --all` shows the same gap on 28 of the 34 aircraft
directories: A306, A33L, A3TL, ADC3, B46X, B738, B742, B744, B748, B7x7, C172, E1FF, E1XX,
E55P, EPIC, ER1X, EVIC, MD82, MD88, PC12, SF34, SF50, TMPL and more, each missing 8. Only five
directories ship `*Definitions.lua` at all (B737, C510, C750, DFLT, DHC8). KPCrew 2.3-alpha11 is
incomplete upstream; only the C750 path was repaired here because that is the aircraft this
install flies.

**Fix.** Added the eight missing `Modules/kpcrew/systems/C750/<sys>Definitions.lua` files as thin
wrappers: `return require("kpcrew.systems.DFLT.<sys>Definitions")`. That is correct because the
C750 system modules override every switch they care about immediately after loading the DFLT
module, and requiring the DFLT table also sets the `kc_has_*` / `kc_num_*` capability globals
that the DFLT module reads.

**Second defect, same file chain.** `Modules/kpcrew/metargen.lua` bound two `float[13]` arrays as
scalars:

```
dataref("temperatures_aloft_deg_c","sim/weather/aircraft/temperatures_aloft_deg_c","readonly")
dataref("dewpoint_deg_c",         "sim/weather/aircraft/dewpoint_deg_c",         "readonly")
```

FlyWithLua logged `should have an index. I set it to 0.` for both. They are now `dataref_table`
bindings, and the METAR builder reads element `[0]` into locals instead of writing the formatted
string back into the dataref. `sim/weather/visibility_reported_m` was marked **REPLACED** in
`DataRefs.txt`; it is no longer bound and the ceiling check uses the statute-mile ref.

**Verification.** Three offline harnesses were added so this is reproducible without launching
X-Plane:

- `tests/check_datarefs.lua` — parses `DataRefs.txt`, flags `dataref()` on a missing path or on
  an array without an index, and accepts the legal 4th-argument form.
- `tests/check_kpcrew_modules.lua` — walks the module tree, computes which DFLT
  system modules each aircraft actually inherits from disk, and reports modules that do not
  exist. For C750: 8 missing before the fix, 0 after. Takes an ICAO argument
  (`lua tests/check_kpcrew_modules.lua B738`) or `--all` to sweep every aircraft.
- `tests/probe_kpcrew.lua` — loads a KPCrew script against a mock FlyWithLua API and reports the
  exact `require`/line that aborted the chunk.
- `tests/probe_load_order.lua` — **the authoritative one.** Loads every script in `Scripts/` in
  FlyWithLua's alphabetical order in one shared LuaJIT state, exactly like X-Plane.

**Causation proven by A/B, not assumed.** Removing the eight `C750/*Definitions.lua` files and
re-running `probe_load_order.lua` reproduces the original failure verbatim:

```
FAIL  kpcrew23.lua   Modules/kpcrew/systems/DFLT/sysLights.lua:90:
                     module 'kpcrew.systems.C750.sysLightsDefinitions' not found
FAIL  kppanels.lua   Scripts/kppanels.lua:35:
                     loop or previous error loading module 'kpcrew.systems.C750.sysLights'
```

Restoring them yields `0 load failure(s), 0 binding problem(s)` across all 10 scripts.

**Why `kpxbrief.lua` failed too — it was a cascade, not its own bug.** `kpxbrief` never requires
`kpcrew.preferences.defaultPrefs`; it uses the globals `activePrefSet` and `activeBckVars` that
`kpcrew23.lua` creates. FlyWithLua loads `Scripts/` alphabetically, so `kpcrew23` normally runs
first and defines them. Once `kpcrew23` was quarantined, `kpxbrief` then died at line 1640 with
`attempt to index global 'activePrefSet' (a nil value)`. Fixing `kpcrew23` fixes `kpxbrief`
automatically. **Caveat:** `kpxbrief` still will not load on its own without `kpcrew23.lua`
present — that is upstream's design, and the `kpxbrief` test in isolation must not be used as a
pass/fail signal.

**Lua version matters for the harnesses.** FlyWithLua runs LuaJIT (Lua 5.1). The local `lua` is
5.5, which removed `module()` and makes loop variables const, so KPCrew modules abort under it
with errors like `attempt to call a nil value (global 'module')` and
`attempt to assign to const variable 'k'` — neither of which happens in-sim. `luajit` was
installed via Homebrew and is what `probe_load_order.lua` and the smoke tests should be run
with.

### 13. Panel spacing widened (2026-10-21)
- `CitationX_MasterSuite.lua`: `HUD_STYLE.row_h` 17 → 22, `status_row_h` 15 → 20,
  `sys_row_h` 15 → 19, plus matching header/group/pill/axis-monitor offsets.
- `CitationX_CabinOps.lua`: `CAB_CONFIG.row_h` 17 → 22, panel width 340 → 360, inner offsets
  retuned so nothing clips.
- `CitationX_FailureTrainer.lua`: `TRAINER_CONFIG.row_h` 17 → 22, panel width 430 → 460, same
  treatment.
- The rows are still anchored bottom-up, per FlyWithLua's bottom-left origin.

### 14. HUD toggles every control (2026-10-21)
- `SUITE_MODULES` grew from 10 to 13 rows: `cabin`, `qrh`, `landperf` were added so the three
  sibling scripts' panels are switchable from the HUD without leaving the cockpit.
- Each new row is nil-guarded (`type(CAB_CONFIG) == "table"`, `type(qrh_toggle_panel) ==
  "function"`, …), so a missing script shows `ABSENT` and clicking it is a no-op instead of a
  Lua error.
- `tests/smoke_hud_toggles.lua` asserts every row has `key`/`label`/`get`/`set`/`state`, that
  keys are unique, that `state()` returns a string plus a colour, that the sibling rows are safe
  with the other scripts absent, and that the draw callback runs.

### 15. Global `sim_time` collided with FlyWithLua's welcome script (2026-10-21)

The quarantine popup ("found bad lua scripts that have been quarantined look in Log dot text
file for more information") was real, and it was our fault:

```
FlyWithLua Error: The variable "sim_time" is still defined as DataRef "sim/time/total_running_time_sec".
FlyWithLua Info: 2nd Moved Bad Script to .../Scripts (Quarantine)/please read the manual.lua
```

`Scripts (Quarantine)/please read the manual.lua` is FlyWithLua's own bundled welcome script.
It declares `DataRef("sim_time", "sim/network/misc/network_time_sec")` — the same **global**
name the MasterSuite bound to `sim/time/total_running_time_sec` at line 230. The moment that
file is returned from quarantine (or on a fresh FlyWithLua install, where it ships in
`Scripts/`), FlyWithLua errors and quarantines it.

Fix: MasterSuite's global renamed to `citationx_sim_time` (dataref + 4 uses). No other script
bound a bare `sim_time`; `cab_sim_time` / `ft_sim_time` were already prefixed.
`tests/smoke_mastersuite.lua` drives time through `citationx_sim_time` now.

This is exactly AGENTS.md rule 5: an unprefixed global in a shared Lua state. Any new
FlyWithLua helper script that declares `sim_time` will collide again — keep the prefix.

### 16. Citation X mods: GTNXi replaced by AviTab-only (2026-10-21)

- The "Cessna Citation X GTNXi Retrofit Mod" (borisd) was installed per its README as
  `Aircraft/Cessna Citation X GTNXi`. It is **Windows-only** (TDS GTNXi plugin; the README
  says so) and its GTN screen stays dead on macOS, while both FMCs are inoperable. Removed
  (Trash) after the user chose the AviTab-only variant.
- `Aircraft/Cessna Citation X AviTab_mods` was built from a copy of the stock aircraft plus the
  mod's AviTab layer only: `AviTab.json`, `objects/ipad/*`, `plugins/xlua/scripts/avitab_guard`
  and acf objects 25/26 (`xPad_arm.obj`, `Ipad.obj`, both hidden by `citationx/gtnxi/hide_avitab`).
  The GTN object (obja 27), `TDSGTN.ini`, the GTN bezel meshes and the 14 TDS manipulator blocks
  in `cockpit_panel_interactive.obj` were stripped; the two now-orphaned `vrconfig` blocks
  (`map_zoom`, `map_copilot_zoom`) were removed as well. X-Plane aborts vrconfig parsing
  ("minor problem parsing the VRCONFIG") when a `BEGIN_MANIP` has no matching object
  manipulator, so every remaining block was re-checked against the object (56/56 match).
  Those two FMC zoom knobs simply have no VR manipulator any more.
- `acf/_name` = `Cessna Citation X AviTab` (renamed to `..._mods` on 2026-10-26, see §26),
  `acf/_ICAO` stays `C750` so the suite and KPCrew
  treat it like the stock aircraft. Stock `Cessna Citation X` untouched.
- **AviTab panel rect was wrong and is now fixed.** AviTab's panel coordinates live in a
  **1024×1024 space** (proved from AviTab's own sample: JSON 800×600 ↔ UV 0.781×0.586), but the
  mod shipped `left 1358, bottom 235, width 688, height 775` — 2048-texture pixels. At 1024 scale
  that rect starts at x=1358, i.e. outside the panel, so AviTab drew nothing on the iPad quad and
  the screen stayed blank. The iPad screen quad in `cockpit_panel_interactive.obj`
  (TRIS 57651/57657) maps to `679,208 → 344×206`, and `AviTab.json` now carries exactly that.
  `"enabled": true` makes AviTab call `enableAndPowerPanel()` itself, so `avitab/panel_enabled`
  is 1 and both the guard and `Ipad.obj`'s `ANIM_hide 0 0 avitab/panel_enabled` keep it visible.
- **The GTN monitor art was removed from the cockpit.** The mod's `Panel.png` was a 2048²
  replacement with the GTN screen painted in. It was swapped back to the stock 1024²
  `Panel.png` (normal map, LIT and DDS were already byte-identical to stock), so the centre
  console shows the normal Laminar FMCs again. UVs are normalised, so the AviTab quad and the
  1024-space rect still line up.

## 17. Session 2026-10-21 (evening): quarantine popup, Little Navmap, maps

- **The quarantine popup was two separate things.** FlyWithLua shows
  "found bad lua scripts that have been quarantined look in Log dot text file for more
  information" whenever `Scripts (Quarantine)/` is **non-empty at the end of a load** — it is not
  only a per-failure message. The folder had held FlyWithLua's own `please read the manual.lua`
  since Aug 13. It was moved to the Trash; the folder now has no `.lua` files and the popup is
  gone. The `sim_time` fix in §15 is what prevents it from being re-quarantined if it returns
  (e.g. after a FlyWithLua reinstall or "Return all quarantined Lua scripts").
- **Little Navmap 3.0.18** installed at `/Applications/Little Navmap.app` (x86_64 Qt build; runs
  under Rosetta 2, which is present). **Little Xpconnect 1.2.2** (universal arm64+x86_64) installed
  to `Resources/plugins/Little Xpconnect/`, quarantine flag cleared. Not yet connected in-sim.
- **AviTab maps:** `OpenStreetMap` re-enabled in `Resources/plugins/AviTab/online-maps/mapconfig.json`
  (it was explicitly disabled; OpenTopoMap was the only active one). The 333 MB Germany tile set
  was removed — it was the **512 px** variant nested under `512/latest/`, and AviTab's own
  `MapTiles/EPSG-3857/readme.txt` says 512 is unsupported. Correct source for Germany is
  openflightmaps.org → Downloads → ED → **merged / 256@2x / latest**, unpacked so the numbered
  zoom folders sit directly in `MapTiles/EPSG-3857/Germany/`. ChartFox is installed but not
  logged in (free account; gives real AIP plates). Navigraph folders exist but need a paid sub.
- **TDS GTNXi cannot be ported to macOS** (asked explicitly): closed-source commercial plugin
  wrapping Garmin's Windows-only trainer, no macOS build, and X-Plane 12 on Apple Silicon is a
  native arm64 process that cannot load Windows DLLs. The only routes are a Windows PC or the
  Windows X-Plane under CrossOver/Parallels.

### 18. Citation X EFB added (2026-10-21)

Requested as "the Zibo tablet for the Cessna". The Zibo EFB could not be reused (§17): it is
25,668 lines of aircraft-specific XLua bound to 776 `laminar/B738/...` datarefs plus the
`zibomod` plugin, and its licence forbids reuse. A native FlyWithLua EFB was written instead:

- **`Scripts/CitationX_EFB.lua`** (fourth suite script, prefix `EFB_CONFIG` / `EFB_STYLE` /
  `efb_*`), bottom-centre panel, 470 px wide, three pages:
  - **PERF** — gross weight, fuel, field alt/QNH, OAT/ISA, pressure + density altitude, wind
    (head/cross), V1/VR/V2/Vref, takeoff and landing distance, runway condition
    DRY/WET/CONTAM. Model: V1 = 104 + 16·f, VR = V1+5, V2 = V1+14, Vref = 112 + 10·f with
    f = (W−MLW)/(MTOW−MLW); distances scale with (W/ref)², +10 %/+7 % per 1000 ft density
    altitude, wind factor 1 − 0.015·headwind, condition multipliers. **Advisory only, not AFM.**
  - **CHECK** — 8 phases (before start → shutdown), 8 items each, click to check, per-phase
    progress and reset, next/previous phase.
  - **FUEL** — distance, cruise level, wind, taxi fuel; TAS/burn model vs level (420–470 KT,
    820–1320 kg/h), trip, 5 % contingency, 10 min alternate, 45 min reserve, block fuel and
    endurance from the current fuel load.
- 15 commands (`CitationXSuite/efb_*`) and 6 macros. HUD row 14 (`efb`) toggles the panel and
  shows `ABSENT` when the script is missing.
- Tests: new `tests/smoke_efb.lua` (panel, three pages, tab clicks, checklist counting, all
  clamps, condition cycling, hidden panel). `smoke_hud_toggles.lua` now covers 14 rows;
  `smoke_panel_geometry.lua` renders the EFB and checks it clears the QRH and cabin panels
  (40 checks total).
- Validation after the change: `62 dataref binding(s), 0 load failure(s), 0 binding problem(s)`,
  all smoke tests green.

## 19. Telemetry HUD and C750 systems readback removed (2026-10-23)

Requested: *"there is no reason for HUDs because the plane has already all information… I only
want the HUD where I can control the other HUDs."*

Removed from `CitationX_MasterSuite.lua`:

- the 8-row telemetry body (MACH LIM / AIRSPEED / ALTITUDE / ALT SEL / HDG SEL / G-LOAD /
  FUEL FLOW / ATTITUDE) — all of it is on the Pro Line 21 PFD;
- the alert pills (mach limit, structural G, emergency warning) — same reason;
- the whole right-hand `C750 SYSTEMS` readback (58 `laminar/CitX/...` datarefs via
  `XPLMFindDataRef`) — the synoptics and EICAS already show AP, electrics, fuel, ice and APU;
- `CONFIG.hud_enabled`, `systems_panel_enabled`, `show_when_hud_off`, `mach_warn`,
  `g_warn_high`, `g_warn_low`;
- `SYSTEMS_PANEL` / `SYSTEMS_ITEMS` / `SYSTEMS_GROUPS` / `SYS_REF` / `SYS_VAL` / `poll_systems`;
- `citationx_set_hud()`, `citationx_set_systems()`, `draw_systems_panel()`,
  `draw_status_section()`, `systems_panel_height()`.

What remains on screen is exactly one panel: `CONTROL PANEL`, 13 clickable rows, top-left
(hidden at load since 2026-10-24; the realism panel is the only thing painted then).
`HUD_STYLE` became `SUITE_STYLE` (only the panel, axis monitor, learn box and toast use it).
`citationx_hud()` became `citationx_overlay()`; `do_every_draw` still draws every frame but
emits nothing unless the panel, axis monitor, learn mode or a toast is active.

Contract change: `SUITE_MODULES[i].state()` now returns **one** string (`"ON"`, `"OFF"`,
`"REC"`, `"TRIGGERED"`, `"ABSENT"`, …). Colour is derived in `state_color()`. The command and
macro names for the removed rows are gone: `CitationXSuite/toggle_hud`,
`CitationXSuite/toggle_systems`, `HUD display`, `C750 systems panel`, `status panel` (renamed
`control panel`).

The emergency generator now announces itself with a toast on trigger and on clear, plus the
`EMERGENCY GEN` row showing `TRIGGERED`; it no longer needs a HUD pill.

Tests updated: `tests/smoke_hud_toggles.lua` now asserts the 13 expected keys, that `hud` /
`systems` do not exist, that `state()` returns a single value, and that the overlay draws
**zero** primitives with every display off. `tests/smoke_panel_geometry.lua` renders the control
panel, keeps the 40-check layout sweep, and adds the "draws nothing when off" assertion.

Validation: `78 dataref binding(s), 0 load failure(s), 0 binding problem(s)`; control-panel
smoke, MasterSuite stick smoke, EFB smoke, realism smoke, panel geometry (40 checks) and
`check_kpcrew_modules C750` all pass.

## 20. Realism pack + texture pass (2026-10-23)

Requested: *"a script that makes the flying more realistic, not add as many HUDs as possible"*,
covering all four areas (systems, handling, ops flow, weather), plus sharper aircraft textures.

### `Scripts/CitationX_Realism.lua`

New fifth suite script. It originally registered **no draw callback at all**; since
2026-10-24 it owns the one black realism panel (see §21, sixth request).
Everything is audio or Log.txt.

- **Callouts** (`CitationX_Callouts/*.wav`, now 19 files, generated with macOS `say`): V ONE,
  ROTATE, POSITIVE RATE, GEAR UP, ONE THOUSAND, FIVE HUNDRED, ONE HUNDRED, MINIMUMS, BRAKES HOT,
  FLAP OVERSPEED, GEAR SPEED, ICING CONDITIONS. Missing WAVs or a missing sound API degrade to
  Log.txt lines, never an error.
- **Speeds** come from the aircraft's own POM (`Citation_X_Pilot_Operating_Manual.pdf`,
  Operating-Speeds page): Vr 145, Vref 132, Vfe 180, Vle/Vlo 210, Vmo 270 below 8000 ft / 350
  above, Mmo 0.935, Vso 115, Vs1 136. V1 is **not** published by the POM; `REAL_CONFIG.v1_kt`
  defaults to 135 and is explicitly advisory.
- **Electrical load manager**: watches `generator_on[0..1]` and `bus_volts[0]`. When a generator
  is lost and the bus collapses below 24 V it fires the aircraft's real
  `laminar/CitX/electrical/cmd_load_shed_dwn` every 2.5 s, up to 4 steps. It never restores
  automatically. The LOAD SHED position is read lazily via `XPLMFindDataRef` (a `dataref()`
  binding would quarantine the script before the C750 loads).
- **Brake energy**: `sim/flightmodel2/gear/brake_absorbed_J` per wheel. Above 5 MJ it switches
  `sim/cockpit2/controls/brake_fan_on` on and calls BRAKES HOT; below 1 MJ it switches the fan
  off again.
- **Overspeed advisories**: flap Vfe (180 full, 250 at the 15° detent) and gear Vle 210, each
  latched once per event.
- **Icing**: OAT −20…+5 °C with `sim/weather/region/rain_percent` > 0, repeated at most every
  120 s.
- Commands/macros: `CitationXRealism/toggle`, `/test_callout`, `/status`.
- Added as row 13 of the MasterSuite control panel (`REALISM PACK`, `realism`), nil-guarded so
  the panel still works without the script.
- `tests/smoke_realism.lua` drives a full takeoff, approach, generator loss, hot brakes, flap
  overspeed and icing. The "no draw callback" assertion is gone: the pack now draws its own
  black panel, and the test drives that instead.

Note: `sim/weather/region/rain_percent` is a **scalar**, not an array. `probe_load_order`
caught the first version binding it with `dataref_table` (`PROBLEM dataref_table on scalar`).

### Textures

There was no resolution headroom: the aircraft ships 4096² albedos (Cascade 3 livery: 8192²
fuselage/cabin/cockpit_overall), `_tex_res` is 5 and `renopt_tex_res_04` is 4 (max), with 16×
anisotropic filtering on an M1 Max. So the pass was **sharpening**, not upscaling:

- `objects/cockpit_panel/cockpit_panel.dds` (DXT1, 4096) — unsharp mask `0x1.0+1.4+0.02`.
- `liveries/*/objects/cockpit_panel/cockpit_panel.dds` — all six livery panel copies were
  byte-identical, so they all received the same sharpened texture.
- `liveries/plain white/objects/fuselage_wing/fuselage.dds` (DXT5, 4096) — unsharp mask
  `0x1.2+1.0+0.02`. `plain white` is the active livery (`_livery_req 5`).
- Re-encoded as DXT1/DXT5 with 13 mip levels. Originals preserved in
  `Aircraft/Cessna Citation X AviTab_mods/_original_textures/` (mirrors the folder structure).

**Textures load when the aircraft loads, not when Lua reloads.** A FlyWithLua *Reload all Lua
script files* will not show them; use Developer → Reload Aircraft or restart X-Plane.

## 21. Realism callouts were silent — wrong sound API (2026-10-24)

Reported: *"you told me you developed realism lua scripts i noticed no difference at all."*

The pack **was** running. `Log.txt` from the 2026-10-23 flight proves it:

```
Citation X Realism: CALLOUT V ONE
Citation X Realism: CALLOUT ROTATE
Citation X Realism: CALLOUT POSITIVE RATE
Citation X Realism: CALLOUT GEAR UP
Citation X Realism: CALLOUT FLAP OVERSPEED
Citation X Realism: CALLOUT ONE THOUSAND
Citation X Realism: CALLOUT FIVE HUNDRED / MINIMUMS / ONE HUNDRED
Citation X Realism: LOAD SHED step 1..4
Citation X Realism: brake fan ON (5.1 MJ)
```

Two reasons nothing could be noticed:

1. **The audio never came out.** The script used the legacy FlyWithLua path
   `load_WAV_file()` + `play_sound()`, which is the OpenAL path. It loads happily
   (`12/12 callout sounds loaded`) and returns valid indices, but on X-Plane 12 the sim owns
   the audio device through FMOD, so the legacy player is inaudible. In the whole log there is
   not one `In LuaPlayFmodSoundOn…Bus()` line, because nothing ever touched FMOD.
   Fix: **`load_fmod_sound()` + `play_sound_on_master_bus()`** — the documented NG+ path
   (`Scripts (disabled)/Fmod_Demo.lua`). The legacy pair stays as a fallback, selected by
   `REAL_CONFIG.audio_backend = "auto" | "fmod" | "wav"`.
   Load now logs `N/12 callout sounds loaded (fmod bus)` and the master-group volume/mute, and
   lifts the master group back to 1.00 if it was at zero. `pcall` no longer swallows errors:
   a failed `play_sound_on_master_bus` writes the error to Log.txt.
2. **Everything else only fires in abnormal situations** (generator loss, hot brakes,
   overspeed, icing) and only wrote to Log.txt — invisible in the cockpit. Those events now
   raise a **2 s toast** through `citationx_toast()`, a new nil-guarded global in
   `CitationX_MasterSuite.lua`. Since 2026-10-24 `CitationX_Realism.lua` draws the one black
   realism panel itself (see the sixth-request section below); without the MasterSuite the
   notices stay in Log.txt.

Also fixed while in there:

- **GEAR UP called with the gear still down.** The condition was `gear > 0.05`, i.e. true
  while the gear was fully extended, so two seconds after liftoff it announced "gear up"
  whether or not the pilot had retracted. It now requires `prev_gear >= 0.95 and gear < 0.95`
  (retraction actually started). `tests/smoke_realism.lua` asserts both the silent and the
  calling case.
- `real_test_callout()` logs the backend and index before playing, so the macro
  **Citation X Realism: test callout** is a one-click audibility check.

Tests: `smoke_realism.lua` now mocks both sound APIs, asserts FMOD is preferred when present,
that every callout goes out on the master bus, that the load toast is raised, and re-loads the
script without the FMOD API to prove the legacy fallback still works.

### Panels now start hidden (2026-10-24, second request)

*"but still all huds windows open i only want the realism"* — every suite panel defaulted to
`true`, so the control panel, QRH, cabin and EFB were all painted at once. Flipped to `false`:

| Script | Flag | Line |
| --- | --- | --- |
| `CitationX_MasterSuite.lua` | `CONFIG.status_enabled` | ~36 |
| `CitationX_CabinOps.lua` | `CAB_CONFIG.panel_enabled` | ~24 |
| `CitationX_FailureTrainer.lua` | `TRAINER_CONFIG.panel_enabled` | ~31 |
| `CitationX_EFB.lua` | `EFB_CONFIG.panel_enabled` | ~34 |

Nothing else changed: the scripts still load and their logic (boarding flow, QRH scenarios,
EFB pages, heading knob, recorder) still works, they just do not paint until switched on.
Re-open any panel from the FlyWithLua macro menu — `CitationX Suite: control panel`,
`Citation X QRH: toggle panel`, `Cabin Ops: toggle panel`, `CitationX Suite: EFB panel` — or
from the matching command.

What remains on screen at load is the realism pack's own black panel (added later the same day,
see the sixth-request section) plus its 2 s `REALISM PACK READY` toast.
`LandedPerformance.lua` defaults to `la_displayMode = LA_DISPLAY_NONE`, so it is silent too.

Tests updated: `smoke_hud_toggles.lua` asserts `status_enabled`, `axis_monitor` and
`input_learn_mode` are all false at load, and that **no** `SUITE_MODULES` row reports `ON`;
`smoke_efb.lua` asserts the panel starts hidden and then opens via `efb_toggle_panel(true)`;
`smoke_panel_geometry.lua` switches each panel on explicitly before measuring it (layout checks
unchanged at the time, later raised to 47 checks when the realism panel joined the sweep);
`smoke_mastersuite.lua` enables the heading knob before driving it.

### Only the realism pack is enabled on init (2026-10-24, third request)

*"i want them disabled on int and enable them i want only realism should be enabled on init"*.
Hiding the panels was not enough — the MasterSuite's background modules were still armed. The
`CONFIG` defaults are now all off:

| Flag | Was | Now |
| --- | --- | --- |
| `status_enabled` | true | **false** |
| `log_enabled` (flight recorder CSV) | true | **false** |
| `emergency_enabled` (random bleed/press warning) | true | **false** |
| `input_map_enabled` (custom key/button bindings) | true | **false** (re-enabled 2026-10-26: losing the keyboard layers on reload was a regression; the layer draws nothing) |
| `stick_hdg_enabled` (DS4 right-stick heading bug) | true | **true** (the one exception, re-enabled 2026-10-24 on request) |
| `axis_optimizer_enabled`, `axis_monitor`, `input_learn_mode` | false | false |

`REAL_CONFIG.enabled` stays `true`, and the DS4 right-stick heading bug stays on because it is
how the user flies. Everything else is inert until switched on. CabinOps, QRH and EFB are inert
because their panels are hidden and they only start on a click or macro.

Nothing is lost: every row keeps its `set()` path, so the macros
`CitationX Suite: <row>` and `CitationXSuite/toggle_<key>` still switch each module on, and two
new macros flip the lot — `CitationX Suite: enable all modules` /
`CitationX Suite: disable all modules` (`citationx_set_all()`, which skips the panel row so
enabling everything does not paint the panel on top).

Consequence to be aware of: the suite's custom **keyboard** bindings (`input_map_enabled`) are
on at load again (2026-10-26) — they are a control layer and draw nothing, so "only realism on
init" still holds for every drawing module. The DS4 heading knob is the other deliberate
exception.

### More realism (2026-10-24, fourth request)

*"can you do more realism"* — the pack grew from five monitors to eleven, seven new WAVs
(19 total). Nothing new draws except the existing 2 s toast.

| Monitor | Trigger | Callout |
| --- | --- | --- |
| **Takeoff config** | on the ground, thrust lever ≥ 0.70, with park brake > 0.1, speedbrake > 0.1 or flaps > 0.80. Fires once per thrust application, re-arms below 0.2. | `TAKEOFF CONFIG` + toast naming the item(s) |
| **Vmo / Mmo** | IAS > Vmo + 3 (270 kt below 8 000 ft, 350 above) or M > Mmo + 0.01 (0.935); latched until 5 kt / 0.01 back inside | `OVERSPEED` |
| **Stabilised approach** | crossing 1 000 ft AGL descending > 200 fpm with gear or flaps already out. Criteria: gear down, flaps ≥ 0.30, spoiler retracted, bank ≤ 30°, VS ≥ −1 200 fpm, IAS within Vref −5/+25. Re-arms 500 ft above the gate | `STABLE` / `UNSTABLE` + toast with the failing item(s) |
| **Gear confirmation** | gear reaches down-and-locked (ratio ≥ 0.99) after being < 0.95, airborne | `GEAR DOWN` |
| **Anti-ice off** | airborne, OAT −20…+5 °C, rain > 1 %, `ice_surface_hot_bleed_air_on` = 0, at most every 60 s | `ANTI ICE` + `ICING - ANTI-ICE OFF` |
| **Cabin altitude** | airborne, cabin altitude ≥ 10 000 ft, at most every 60 s | `CABIN ALTITUDE` |

Changes to existing behaviour:

- The ICING CONDITIONS callout now only fires when the wing anti-ice is **on**; with it off the
  ANTI-ICE advisory owns the message (no double audio in the same tick).
- Icing and anti-ice advisories now require the aircraft to be **airborne**; a parked aircraft in
  cold rain is not in airframe icing conditions.
- The one-shot state (`stable_checked`, `to_config_armed`, `overspeed_warned`,
  `gear_down_called`) re-arms on touchdown / go-around / thrust reduction, so consecutive
  approaches and touch-and-gos behave.

New datarefs (all verified in `DataRefs.txt`): `sim/flightmodel/position/elevation`,
`.../position/phi`, `sim/flightmodel/controls/parkbrake`,
`sim/cockpit2/controls/speedbrake_ratio`,
`sim/cockpit2/engine/actuators/throttle_ratio_all`,
`sim/cockpit2/ice/ice_surface_hot_bleed_air_on`,
`sim/cockpit2/pressurization/indicators/cabin_altitude_ft`. The C750's `CitX_ice.lua` uses
`ice_surface_hot_bleed_air_on` for its slat deice, so the anti-ice advisory follows the real
cockpit switch.

New WAVs (same 22 050 Hz/16-bit mono recipe, `say -v Samantha`): `overspeed`, `to_config`,
`stable`, `unstable`, `gear_down`, `anti_ice`, `cabin_alt`.

Validation: `probe_load_order` 97 bindings, 0 failures; `check_datarefs` 34 declarations,
0 problems; `smoke_realism` now also drives takeoff config, Vmo, stable/unstable, gear-down,
anti-ice-off and cabin-altitude.

### Handling realism (2026-10-24, fifth request)

*"yes lets do that"* — accepting the control-response option. Two additions, both in
`CitationX_Realism.lua`:

**1. Pilot-input shaping (`REAL_CONFIG.handling_enabled`, default on).**
Reads `sim/joystick/joy_mapped_axis_value` 1/2 (pitch/roll), applies deadzone 0.02, expo 1.35
and smoothing 0.55, and writes the result to `sim/joystick/yoke_pitch_ratio` /
`yoke_roll_ratio` with `override_joystick_pitch` / `_roll` = 1. This is the same mechanism the
MasterSuite's axis optimizer uses; it makes a short-throw pad precise near neutral without
touching the flight model. `CitationXRealism/handling` and the macro *Citation X Realism:
handling curve* toggle it.

- It runs **before** the 10 Hz gate, every frame — smoothing at 10 Hz would be unusable.
- Only one script may own those two overrides. If `CONFIG.axis_optimizer_enabled` is true the
  realism curve releases and **does not write 0** (that would leave the optimizer driving an
  override it no longer owns). Same guard in `release_handling()`.
- The overrides are released when the pack is disabled, when the axes disappear, and in
  `real_shutdown()` (FlyWithLua runs the exit hook on reload, so a reload cannot leave the
  axes hijacked).

**2. Flight-controls check before takeoff (`control_check_enabled`, default on).**
While on the ground, pitch, roll and rudder (`sim/cockpit2/controls/yoke_*_ratio`) must each
reach 60 % of travel. On success: `CONTROLS CHECKED` toast, once. If the thrust levers go
forward first, the takeoff-config warning adds `CONTROL CHECK` to the list. It re-arms when the
engines spool down on the ground, so it is asked once per flight, not once per session.

**What it does not do, deliberately:** it does not inject turbulence. X-Plane already applies
the weather's turbulence/gusts, and adding random chop from a script would be fake and would
fight the weather engine. It also does not touch the flight model, trim, or control
effectiveness — those are X-Plane's.

New datarefs (all verified): `sim/joystick/joy_mapped_axis_value` (idx 1/2),
`sim/joystick/joy_mapped_axis_avail` (idx 1/2), `sim/joystick/yoke_pitch_ratio`,
`sim/joystick/yoke_roll_ratio`, `sim/operation/override/override_joystick_pitch`,
`.../override_joystick_roll`, `sim/cockpit2/controls/yoke_pitch_ratio`,
`.../yoke_roll_ratio`, `.../yoke_heading_ratio`,
`sim/cockpit2/engine/indicators/engine_speed_rpm`.

Validation: `probe_load_order` now 97 bindings, 0 failures; `check_datarefs` 34 declarations,
0 problems; `smoke_realism` covers engage/release/re-engage, the shape itself, the hand-off
guard and the control check.

### One black realism panel (2026-10-24, sixth request)

*"for all the realism controll and info i want one hud black and with a sans font"*.

`CitationX_Realism.lua` now draws exactly one panel and nothing else:

- **Black** (`0,0,0` at 90 % alpha) with a 1 px grey border, **Helvetica only**: 18 px title,
  12 px rows, 10 px footer — the `draw_string_Helvetica_*` family, i.e. actual sans-serif
  glyphs rather than FlyWithLua's default bitmap font.
- Top-left, 430 px wide, 12 rows, so it sits where the (hidden) MasterSuite control panel used
  to be. Bottom-anchored maths still follows the bottom-left origin: the panel is computed from
  the top edge and extends downward, all coordinates positive.
- Rows: **REALISM PACK**, **CALLOUTS**, **AUDIO** (backend + sounds loaded), **HANDLING CURVE**,
  **CTRL CHECK**, **LOAD SHED** (steps + bus volts), **BRAKES** (fan + hottest MJ), **ICING**
  (clear / protected / PROT OFF), **OVERSPEED**, **TAKEOFF CFG** (last item list),
  **APPROACH** (STABLE / UNSTABLE + reason), **LAST** event.
- Clickable: the four `*` rows toggle their subsystem (the CTRL CHECK row re-arms the check),
  plus footer buttons **TEST CALLOUT** and **HIDE HUD**. `RESUME_MOUSE_CLICK` is set only when
  a row is actually hit, so clicks elsewhere pass through.
- `REAL_CONFIG.hud_enabled` (default **on**), command `CitationXRealism/hud`, macro
  *Citation X Realism: realism panel*.

This is the control-panel surface AGENTS.md rule 7 allows, not a telemetry HUD: it shows the
realism pack's own state (load shed, brake energy, icing, overspeed, config, approach), never
airspeed/altitude/heading/fuel — the PFD and EICAS already show those. The MasterSuite control
panel stays hidden and its overlay still draws nothing.

Tests: `smoke_realism.lua` asserts one draw callback, >40 primitives, the title and the four
control rows, row-click toggling, and zero primitives when the panel is hidden.
`smoke_panel_geometry.lua` now renders the realism panel too — 47 checks, including the panel
fitting 1280×720.

### Heading knob on the right stick was dead (2026-10-24)

Reported: *"heading on the right stick does not work"*. Two causes:

1. **It had been switched off** with the "only realism at init" pass
   (`stick_hdg_enabled = false`). Now **true**: it is the one MasterSuite module that is on at
   load, because it is how the aircraft is flown.
2. **It could never detect the axis anyway.** The 2026-10-23 `Log.txt` has 323 `HDG scan`
   lines and **no** `heading knob locked` line. Every axis reported a learned rest of `-0.01`:
   `stick_baseline_update()` adopted the first raw value it saw, and X-Plane publishes `-0.01`
   for axes whose device has not enumerated yet. The axis then looked deflected by `1.00`
   (rest `-0.01`, raw `0.50`), so the baseline was frozen (`|d| > deadzone`) and
   `stick_axis_is_centered()` — which requires a rest within `0.25` of `0.5` — never passed.
   Detection therefore never ran, on any axis, for the whole session.

**Fix** in `stick_baseline_update()`:

- adopt a first value only if it is within `0.35` of `stick_hdg_center`; `-0.01`, `0` and `1`
  are rejected, so triggers (which rest at 0/1) simply never get a rest and stay excluded;
- repair an existing rest latched at a hard extreme (`< 0.05` or `> 0.95`) once the axis
  reports a plausible centre and is more than `0.35` away from the bad rest.

A/B proven with `tests/smoke_mastersuite.lua`: its new "late-enumerating right stick still
locks" case fails on the old baseline (`-> 0`) and passes on the new one. That harness now
publishes assignments/axes *after* reloading the script with `-0.01`, which is exactly the
startup order X-Plane uses.

### Controller bindings use only the free buttons (2026-10-24)

The blueprint prompt initially described the keyboard layers without checking what the user
already has mapped. `initial_assignments.txt` (FlyWithLua's dump for the C750) plus the HID lines
in `Log.txt` give the real picture:

- **Axes:** DS4 raw `25/26/27/28` = left stick X/Y (roll/pitch), right stick X (yaw), right stick
  Y (free → the heading knob locks here). `L2/R2` are analog axes 29/30, unused by the suite.
- **Buttons 0–7** are the D-pad hat; **9/11** are the L2/R2 digitals; **12–15** aileron trim,
  **16** cockpit look, **18** spot view, **19** thrust reversers. Only **8, 10, 17** and the
  high indices are free on that dump.

`CitationX_MasterSuite.lua` now fills `JOY_BINDINGS` at runtime instead of shipping a fixed map:

- reads `sim/joystick/joystick_button_assignments` (int[3200], 64 per device);
- scans buttons **8–17** on device slots 0 and 1 (0–127), i.e. face/shoulder buttons only — the
  D-pad hat (0–7) and non-physical 18+ are skipped;
- binds **only** indices whose assignment is `0` (X-Plane "unassigned"), so nothing the pilot has
  mapped is ever overwritten;
- the same physical button on the USB and Bluetooth slots gets the same action, so a reconnect
  does not lose it;
- order: `CONTROL PANEL`, `REALISM PANEL`, `TEST CALLOUT`, `FLIGHT RECORDER`, `EMERGENCY GEN`,
  `AXIS MONITOR`;
- logs `Citation X Suite: free joy button N -> LABEL` for each, and
  `no free controller buttons to bind` when there are none.

Gates: `CONFIG.joy_autobind_enabled` (default true) and `CONFIG.joy_map_enabled` (default true).
The latter is separate from `input_map_enabled`, which gates the keyboard layers — so the pad
works without silently enabling Ctrl+Shift+digit.

Test: `smoke_mastersuite.lua` section 8 marks a whole second slot as assigned and checks that it
is left untouched, while the free slot gets `CONTROL PANEL` / `REALISM PANEL` in order and the
bound action actually runs.

## 22. Realism pack quarantined — duplicate writable DataRefs (2026-10-26)

Reported: *"nothing works"*. The realism pack was missing from `Scripts/`; the only surviving
copy sat in `Scripts (Quarantine)/CitationX_Realism.lua` (moved 2026-10-24 18:43, byte-identical
to the committed version). With the pack gone, **no suite panel painted at all** — it is the one
surface enabled at init — and the quarantine popup appeared on every load.

`Log-2026-10-25-0109.txt` (Output/Log Archive) names the failure:

```
FlyWithLua Error: The variable "real_yoke_pitch" wants to write a DataRef, that is already handled by another variable.
... real_yoke_roll / real_ovr_pitch / real_ovr_roll ...
FlyWithLua Info: 2nd Moved Bad Script to .../Scripts (Quarantine)/CitationX_Realism.lua
```

Both scripts bound the same four refs writable:

| DataRef | MasterSuite | Realism (old) |
| --- | --- | --- |
| `sim/joystick/yoke_pitch_ratio` | `yoke_pitch_ratio` | `real_yoke_pitch` |
| `sim/joystick/yoke_roll_ratio` | `yoke_roll_ratio` | `real_yoke_roll` |
| `sim/operation/override/override_joystick_pitch` | `ovr_joystick_pitch` | `real_ovr_pitch` |
| `sim/operation/override/override_joystick_roll` | `ovr_joystick_roll` | `real_ovr_roll` |

FlyWithLua allows one **writable** owner per DataRef; a second writable `dataref()` quarantines
the later script (names sort MasterSuite before Realism). The logic guard that made the realism
curve back off while the axis optimizer was on never mattered — the binding itself is fatal.

Fix: `CitationX_Realism.lua` no longer binds those four refs. It resolves them lazily with
`XPLMFindDataRef` and writes through `XPLMSetDatai` / `XPLMSetDataf`, the same pattern already
used for `laminar/CitX/electrical/load_shed`. The MasterSuite keeps the writable bindings and the
axis optimizer; the realism curve still backs off when it is enabled.

Regression guard: `tests/probe_load_order.lua` now reports
`PROBLEM duplicate writable binding: <script>: <var> [<ref>] (already writable in <script>)`.
Verified against the old quarantined file (4 problems) and against the fixed tree (0 problems).

Validation after the fix: `94 dataref binding(s), 0 load failure(s), 0 binding problem(s)`;
realism smoke, MasterSuite stick/panel, EFB, panel geometry (47 checks) and
`check_kpcrew_modules C750` all pass.

## 23. More realism: takeoff trim, fuel balance, weight and crosswind (2026-10-26)

Requested after the quarantine fix: *"lets improve on that"* → more realism. All four new
monitors are sourced from the aircraft's own checklist/POM, not invented:

| Monitor | Source | Trigger | Output |
| --- | --- | --- | --- |
| **Takeoff trim** | `clist.txt` BEFORE TAXI: flaps 5 → trim −0.43…0, flaps 15 → −0.21…+0.42; aileron/rudder neutral | thrust ≥ 0.70 with trim outside the band for the selected flap detent | `STAB TRIM` / `LATERAL TRIM` added to the existing `TAKEOFF CONFIG` call |
| **Fuel balance** | `clist.txt` BEFORE TAXI: imbalance < 200 lb | left/right wing tank difference > 200 lb for 5 s with an engine running or airborne | `FUEL IMBALANCE` call + toast |
| **Weight** | `clist.txt` limits: MTOW 36 100 lb, MLW 31 800 lb | weight > MTOW at takeoff thrust; weight > MLW at touchdown | `WEIGHT` in `TAKEOFF CONFIG`; `OVERWEIGHT` at landing |
| **Crosswind** | POM Operating-Speeds: maximum demonstrated crosswind 10 kt | crosswind component > 10 kt during the takeoff roll (IAS > 40) or below 1 200 ft AGL on approach | `CROSSWIND` call + toast |

Implementation notes:

- `sim/cockpit2/fuel/fuel_quantity` is **kg[9]**, and the C750's `acf/_tank_name` order is
  **0 center, 1 left, 2 right**. The checklist compares [1] and [2]; the script converts the
  difference to lb (`×2.2046226`) before applying the 200 lb limit.
- The trim bands use `sim/cockpit2/controls/elevator_trim` and the checklist's own ratios;
  `aileron_trim` / `rudder_trim` must be within 0.02 of neutral.
- Takeoff flaps must be in the 5°/15° range (0.45–0.80); clean or full flaps now raise
  `FLAPS` in the takeoff-config warning, matching the checklist's "Flaps 5 or 15".
- The weight monitor reads `sim/flightmodel/weight/m_total` (kg) and compares in lb.
- Crosswind uses `wind_heading_deg_mag`, `wind_speed_kts` and the AHARS magnetic heading;
  it is an advisory, because "demonstrated" is not a hard limitation.
- **Vfe corrected**: the old code used 250 kt for the 15° detent and 180 kt for anything above
  0.60. The checklist gives **250 kt at flaps 5, 210 kt at flaps 15, 180 kt at full flaps**, so
  the overspeed monitor now selects by detent (`flap5_ratio_max` 0.60,
  `flap15_ratio_max` 0.85).
- Three new callout WAVs (`fuel_imbalance`, `crosswind`, `overweight`) were generated with
  `say -v Samantha --data-format=LEI16@22050`; the pack now loads 22.
- The realism panel grew from 12 to 16 rows (`TAKEOFF TRIM`, `FUEL BAL`, `WEIGHT`, `CROSSWIND`).
  It still fits 1280×720 (`smoke_panel_geometry.lua`, 47 checks).

Validation: `probe_load_order` → `101 dataref binding(s), 0 load failure(s), 0 binding
problem(s)`; realism smoke (including the four new sections and the 210 kt flap-15 case),
MasterSuite stick/panel, EFB, panel geometry and `check_kpcrew_modules C750` all pass.

## 24. Keyboard layer restored at load (2026-10-26)

Reported: *"and now all the keyboard bindings are gone"* — after the reload, none of the
`Ctrl+Shift` / `Ctrl+Alt` C750 system layers responded. Root cause was the 2026-10-24
"only realism at init" sweep: it set `CONFIG.input_map_enabled = false`, and
`citationx_keystroke()` returns early when that flag is off.

That was the wrong trade. The keyboard map is a **control layer**, not a drawing module — it
adds no HUD and no panel. The default is now `input_map_enabled = true`; `status_enabled`,
`log_enabled`, `emergency_enabled`, the axis optimizer, axis monitor and learn mode all stay
off. Two modules are deliberately live at init: the DS4 heading knob and the keyboard layer.
`tests/smoke_hud_toggles.lua` now asserts exactly `input + stick` are ON at load.

## 25. Cockpit texture pass: 8K panel and high-res interior (2026-10-26)

Asked how to improve the cockpit texture after the realism work. Inspection found a complete
high-resolution interior already on disk but unused by the active livery:
`objects/as/Cascade 3/objects/` contains **8192²** `cockpit_panel.dds`, `cockpit_overall/cockpit.dds`
and `cabin.dds`, plus a **4096²** `cockpit_seat.dds`. The base `objects/` tree used by
`plain white` had 4096/4096/4096/1024 versions. The high-res panel is the darker Cascade 3
finish (the other assets are colour-identical, mean difference ~1–2 %).

The bigger discovery: `objects/cockpit_panel/cockpit_panel.obj` line 5 already says
`TEXTURE cockpit_panel.png`, but only a **DXT1** `.dds` was shipped. X-Plane's own guidance is
that **the cockpit object's texture is exempt from compression** precisely to protect label
readability — so the panel was being shown through a compressed 4K DXT1 texture with no
uncompressed source. That is why the labels looked blocky even after the 2026-10-23 sharpening.

What was done:

- **Panel (plain white look preserved):** the 8192² dark panel was used as a detail source, not
  a colour source. Frequency separation —
  `out = hi + blur(current) - blur(hi)` — transfers the 8K high-frequency detail onto the
  current light panel's low-frequency tone. Then a light unsharp mask
  (`0x1.0+0.8+0.02`) and a 2× downscale.
  - `objects/cockpit_panel/cockpit_panel.png` — new **8192² lossless PNG** (62 MB), the file the
    OBJ already referenced.
  - `objects/cockpit_panel/cockpit_panel.dds` — **4096² DXT1, 13 mips** fallback.
  - `liveries/plain white/objects/cockpit_panel/cockpit_panel.png` — the same 8K PNG; its old
    DDS override was removed so the livery does not mask the lossless file.
  - the other five livery panel DDS copies were replaced with the improved 4K DDS.
- **Interior:** copied the high-res assets into the base object tree used by `plain white`:
  `cockpit_overall/cockpit.dds` → **8192² DXT5**, `cabin/cabin.dds` → **8192² DXT5**,
  `cockpit_seat/cockpit_seat.dds` → **4096² DXT5**.
- **Backups:** `Aircraft/Cessna Citation X AviTab_mods/_texture_backups/2026-10-26_cockpit_highres/`
  mirrors every replaced path (current sharpened panel, old overall/seat/cabin, all six livery
  panel DDS files).

The dark 8192² Cascade 3 panel is still available if a dark cockpit finish is wanted later; the
current install only borrows its detail.

### Dark panel installed (2026-10-26, follow-up)

*"go"* — the dark 8K panel was installed directly, replacing the light detail-transplant:

- `objects/cockpit_panel/cockpit_panel.png` — 8192² RGB, 32 MB.
- `objects/cockpit_panel/cockpit_panel.dds` — 8192² DXT5, 14 mips, 85 MB.
- `liveries/plain white/objects/cockpit_panel/cockpit_panel.png` — same dark PNG.
- the five remaining livery `cockpit_panel.dds` overrides were removed, so the base dark panel
  applies to every livery (all six had been byte-identical anyway).
- the previous **light** 8K PNG/4K DDS and every removed livery DDS are in
  `_texture_backups/2026-10-26_dark_panel/`. To restore the light look, copy them back and
  reload the aircraft.
- `cockpit_overall`, `cabin` and `cockpit_seat` remain the high-res light-beige set, which is
  the intended combination in the Cascade 3 asset pack (dark panel, light surroundings).
- Preview: `~/Desktop/CitationX_panel_light_vs_dark.png`.

**Textures load when the aircraft loads.** Use *Developer → Reload Aircraft* (or restart), not
FlyWithLua's Lua reload. In-sim confirmation of the 8K panel (texture cap, VRAM, label
readability) is still pending.

## 26. Edited aircraft renamed to `Cessna Citation X AviTab_mods` (2026-10-26)

There are four C750 copies under `Aircraft/`: the stock `Laminar Research/Cessna Citation X`,
`Laminar Research/Cessna Citation X GTNXi`, `Laminar Research/Cessna Citation X avi`, and the
one this project actually edits. To make the edit target unmistakable the folder was renamed
from `Aircraft/Cessna Citation X AviTab` to **`Aircraft/Cessna Citation X AviTab_mods`**, and
`P acf/_name` in `Cessna_CitationX.acf` was changed to match (`acf/_ICAO` stays `C750`).

- All §16 and §25 work (AviTab rect + guard, 8K/dark cockpit textures, backups) lives in that
  folder; no file was moved between copies.
- The stock `Laminar Research/Cessna Citation X` is still the canonical source for
  `laminar/CitX/...` dataref/command validation, and remains untouched.
- FlyWithLua scripts are aircraft-agnostic: they live in `Resources/plugins/FlyWithLua` and
  bind to whichever C750 is loaded, so the rename needs no script change.
- X-Plane was running with the **stock** Citation X loaded when the rename happened (Log.txt
  `Loading airplane ... Laminar Research/Cessna Citation X`); the renamed folder is picked up
  on the next aircraft selection. Stale `_loads_crc32 _AircraftCessnaCitationXAviTab...`
  bookkeeping in `Output/preferences/Freeflight.prf` is harmless.

## 27. Panel reskin, drag & drop, R3 cockpit look (2026-10-26)

Requested in one pass: every panel should look like the realism panel, be draggable, the load
state should show only the realism panel plus one hub, and right-stick click + movement should
pan the 3-D cockpit.

- **One visual language.** `SUITE_STYLE`, `CS`, `EFB_STYLE` and `ST` now carry the realism
  palette (`bg` 0/0/0 0.90, `header_bg` 0.04, `border` 0.32, white title, 0.55 sub, 0.80
  label) and 34/21/34/14 geometry (header / row / footer / pad). Titles use
  `draw_string_Helvetica_18`, sub-headers `_10`, rows `_12`; the old blue glass palette is
  gone. Every panel draws the same 1 px border, header strip, divider and footer button
  (**HIDE PANEL**); the realism panel keeps its TEST CALLOUT / HIDE HUD pair.
- **Drag & drop.** Each script stores its absolute top edge (`panel_top`, realism uses
  `REAL_STYLE.y`) and handles `MOUSE_STATUS == "drag"` in its own `do_on_mouse_click`
  callback: press the header, move, release. `MOUSE_STATUS` is `"down"`, `"drag"` or `"up"`
  in FlyWithLua NG+, so no per-frame polling is needed. Positions are session-only and are
  clamped to the screen. **Offsets are per script** (`cab_drag`, `efb_drag`, `qrh_drag`,
  `panel_drag`, `real_drag`) so a missing sibling cannot break another panel.
- **Load state.** `CONFIG.status_enabled` is now `true`: the realism panel (top-left) and the
  Master Suite hub (right of it, `SUITE_STYLE.x = 470`) are the only surfaces at load. EFB,
  cabin, QRH, landing report and axis monitor stay off; the keyboard layer, heading knob and
  the new look module stay on because they draw nothing.
- **R3 cockpit look.** Hold the right-stick click (DS4 R3 = 0-based button 11, `view_pan_button`)
  and move the stick: `sim/graphics/view/pilots_head_psi` / `_the` are integrated at
  `view_pan_rate_dps` per second, with a deadzone, pitch clamp and per-axis inversion. From a
  2-D view the press first fires `sim/view/3d_cockpit_cmnd_look`. While R3 is held the heading
  knob block is skipped, so the same stick cannot move the bug; releasing R3 resumes it. The
  axis pair is auto-detected from the most-deflected spring-centred axis plus its adjacent
  hardware partner (DS4 raw 2/3); `view_pan_axis_x/y` pin it. R3 is excluded from
  `citationx_autobind_joy`, which otherwise would have claimed it for a free-button action.
  The hub gains a **COCKPIT LOOK** row (`CitationXSuite/toggle_look`).
- **Tests.** `smoke_panel_geometry.lua` now drags all five panels and checks the new default
  positions and the active QRH (65 checks); `smoke_mastersuite.lua` proves R3 yaws/pitches, suppresses the heading
  bug, resumes it on release and holds the view at centre; `smoke_hud_toggles.lua` asserts the
  new load state and the 14th module.
- **Not verified in-sim:** the look datarefs are writable per `DataRefs.txt`, but whether
  X-Plane 12.4.3 lets a plugin hold the head offset while the aircraft is flown has not been
  seen yet. If the view snaps back, pin `view_pan_axis_x/y` first, then check Log.txt for the
  `cockpit look axes` line to confirm the button/axis detection.

## 28. Script reload CTD — FlyWithLua 2.8.16 FMOD teardown (2026-10-26)

At 19:53 on 2026-10-26 a `FlyWithLua: User forced a script reload` crashed X-Plane. The log
ends in `deinitFmodSupport() ... FmodSounds.size = 0` followed by
`--=={This application has crashed!}==--`, **before any script was loaded again**. The session
started at 19:30, i.e. it was still running the pre-change scripts; the new panel code was
never executed in that run. The crash is in the plugin's script-unload path.

- Installed plugin: **FlyWithLua NG+ 2.8.16, build 2026-08-13**.
- Upstream fixed exactly this class of CTD after that build:
  - `9d4e68db` (2026-10-20) *Prevent CTD on plugin reload by safely recycling FMOD channel groups*
  - `be39ff21` (2026-10-21) *Prevent FMOD mixer race on reload by stopping groups and flushing queue*
- Upstream `master` is **2.8.20 build 2026-10-23** (universal x86_64/arm64, ad-hoc signed) and
  contains the stop/flush fix in `fmod_uninitialize()` plus a redundant-call guard in
  `deinitFmodSupport()`.
- **Resolved on 2026-10-26:** the live plugin was updated to **2.8.20 build 2026-10-23**
  (`mac_x64/FlyWithLua.xpl`, universal x86_64/arm64), taken from upstream `master` at the
  commit that carries the FMOD reload fixes. The 2.8.16 binary is kept next to it as
  `mac_x64/FlyWithLua.xpl.2.8.16.bak` (untracked). File hashes (sha256):
  `0c3c0537…` (the 2.8.20 binary installed that day) vs `5cc54d43…` (2.8.16). Reloading
  scripts is expected to be safe again; still verify the first reload in-sim.
- **Workaround if the plugin is ever rolled back:** after editing scripts, quit and restart
  X-Plane. Do **not** use *Reload all Lua script files* on 2.8.16 while the realism pack has
  its 22 FMOD callouts loaded. There is no Lua-side workaround: FlyWithLua exposes no
  `unload_fmod_sound`, and the crash happens inside the plugin's own unload after our
  `do_on_exit` handlers have run.
- The cockpit-look writes are additionally gated on `sim/graphics/view/panel_render_type ~= 0`
  (3-D view), so no head-offset dataref is written from a 2-D panel.

## 29. Dark interior pass, texture gallery, AviTab screen check (2026-10-26)

After the texture gallery the request was **"dark and all"** — the panel was already dark, so the
three interior atlases were darkened to match it.

- **Files changed:** `objects/cockpit_overall/cockpit.dds`, `objects/cabin/cabin.dds`,
  `objects/cockpit_seat/cockpit_seat.dds`. RGB ×0.55 (sRGB multiply; alpha untouched), DXT5,
  mip chains preserved (14 levels at 8192², 13 at 4096²).
- **Livery copies:** `liveries/Cascade 3/objects/{cockpit_overall,cabin,cockpit_seat}/*.dds` were
  byte-identical to the base, so the darkened files were copied there too. Other liveries have no
  interior overrides and inherit the base.
- **Backup:** `_texture_backups/2026-10-26_dark_interior/` (the light-beige 8K set plus the
  Cascade 3 duplicates, 384 MB). The pre-8K originals remain in `_texture_backups/2026-10-26_cockpit_highres/`
  and `_original_textures/`.
- **Result (mean sRGB):** overall 0.202, cabin 0.189, seat 0.205 — the dark panel is 0.209. Stock
  was 0.357 / 0.355 / 0.689.
- **Gallery:** `~/Desktop/CitationX_textures_before_after/index.html` (+ full-page PNG), regenerated
  with the dark interior. Textures and galleries are outside the repo, so they are not committed.
- **AviTab digital screen:** the in-cockpit screen is AviTab's panel integration, not a Mac PFD/PDF
  feature. The 19:30 log loaded the **stock** `Laminar Research/Cessna Citation X`, whose
  `AviTab.json` still has the old `left 1358` rect, outside the 1024 panel. The mod has
  `679 / 208 / 344×206`; geometry verified: `TRIS 57651` in `cockpit_panel_interactive.obj` maps
  to UV 679..1023 × 208..414 of `cockpit_3d/-PANELS-/Panel.png` (1024², byte-identical to stock).
  AviTab 0.7.1 is universal and loads. **Pending in-sim:** load `Cessna Citation X AviTab_mods`;
  if the screen is blank, toggle AviTab off/on in Plugin Admin to force `createPanel()`, then
  consider TeamAvitab 1.1.0 (signature change; back up 0.7.1 first).
- **Unrelated to the screen:** the dark pass did not touch `-PANELS-/Panel.png`, `Ipad.png` or
  `xPad_arm.dds`.

## 30. Input reset: only the heading knob (2026-10-29)

*"RESET ALL YOUR LUA INPUT OVERWRITE I ONLY WANT TO BE ABLE TO CHANGE THE HEADING WITH AXIS 3
UP AND DOWN"* — the user's PS4 profile already maps every control in X-Plane, and the suite's
parallel layers were fighting it.

| Input layer | Flag | Was | Now |
| --- | --- | --- | --- |
| Keyboard / MX layers | `CONFIG.input_map_enabled` | true | **false** |
| Joystick-button map | `CONFIG.joy_map_enabled` | true | **false** |
| Analog L2/R2 throttle | `CONFIG.trigger_throttle_enabled` | true | **false** |
| Arrow-key view tilt | `CONFIG.view_tilt_enabled` | true | **false** |
| Stick ALT SEL | `CONFIG.stick_alt_enabled` | true | **false** |
| Axis optimizer | `CONFIG.axis_optimizer_enabled` | false | false |
| R3 cockpit look | `CONFIG.view_pan_enabled` | false | false |
| Realism handling curve | `REAL_CONFIG.handling_enabled` | true | **false** |

- **The one input kept:** the heading bug on **DS4 Axis 3** (right stick up/down). X-Plane's
  profile leaves Axis 3 unassigned, which is why it is the free spring-centred axis.
- **Mouse thumb buttons (added later the same day, removed 2026-10-30):** the Logitech MX
  back/forward buttons used to drive ALT SEL via `Ctrl+Shift+9` / `Ctrl+Shift+0`
  (`CONFIG.alt_keys_enabled`). That layer is gone; the keys now pass straight through to
  X-Plane like every other keystroke. The mouse **wheel** was never consumed —
  `thumbwheel_altitude` stays false, so view zoom is intact.
- **Both device slots are pinned:** `CONFIG.stick_hdg_axes = { 3, 28 }`. The pad enumerates
  twice, so Axis 3 is raw 3 in the first slot and raw 28 in the second (USB vs Bluetooth).
  `stick_hdg_axes` selects the most-deflected listed axis each frame; an axis must have been
  seen centred at least once (`stick_base_raw`), so a dead interface parked at raw 0 never
  turns the bug. The 6 s extreme watchdog still applies and vetoes a stuck slot.
- **Arrow keys are no longer consumed.** `citationx_keystroke` used to set `RESUME_KEY` for the
  view-tilt handler even with the input map off; the tilt block is now gated on
  `CONFIG.view_tilt_enabled` too, so the keys pass through to X-Plane.
- **ALT SEL moved off the stick:** one axis must never drive two bugs. `stick_alt_tick` stays
  in the file (config + `citationx_set_stick_alt`) but has no panel row; the `stick` row is now
  **STICK HDG KNOB** wired to `citationx_set_stick_hdg`.
- **Pinned look-pair bug fixed in passing:** on R3 release the "wait for the stick to centre"
  guard read the auto-detected axis locals, which stay `-1` when `view_pan_axis_x/y` are pinned.
  It now calls `view_pan_pair()`, so a pinned pair also suppresses the heading knob until the
  stick re-centres (`smoke_mastersuite.lua` covers it).

Verification (2026-10-29): `luac -p` clean; `check_datarefs.lua` 0 problems across 5 scripts;
`check_kpcrew_modules.lua C750` 0 missing; `probe_load_order.lua` 104 bindings, 0 failures;
`smoke_mastersuite` (Axis 3/28 drive the bug, triggers/yaw/dead-slot never do, watchdog,
late-enumeration, R3 hand-off), `smoke_hud_toggles` (only `status` + `stick` ON at load),
`smoke_realism` (handling OFF at load), `smoke_efb` and `smoke_panel_geometry` (65 checks) all
pass. **In-sim check pending:** reload Lua, confirm the log has no `axis optimizer engaged/released`
lines, then push the right stick up/down — HDG SEL turns; yaw, triggers, arrow keys and the D-pad
do nothing in the suite. The thumb-button ALT SEL keys were removed on 2026-10-30 (§32); the
wheel must still zoom. If the heading direction feels inverted, set
`CONFIG.stick_hdg_invert = true`.

## 31. D-pad is a HID hat; 160-slot device stride (2026-10-30)

The PS4 D-pad never appeared in learn mode because it is not a button. X-Plane enumerates the
DS4 as 6 axes + 1 hat switch (8 positions) + 14 buttons (`Log.txt`, HID lines) and stores the
hat in the same `_joy_BUTN_use` range as the buttons:

```
device base = dev * 160
base +  0..7     hat, clockwise from up (up, up_right, right, ... up_left)
base +  8..39    physical buttons
base + 40..159   unused
```

Two consequences:

- **The suite's device stride was wrong.** It read `slot * 64 + b`, but the profile, the
  dataref (`sim/joystick/joystick_button_values` int[3200] = 20 devices x 160) and
  `initial_assignments.txt` (`(dev*160)+btn`) all use 160. Fixed in `view_pan_button_held()`,
  `citationx_autobind_joy()` and both frame scans; learn mode now logs buttons 0..319 and raw
  axes 0..31 instead of 0..127 / 0..15 (the DS4's axes arrive at 25..30).
- **The two DS4 profile blocks had diverged.** USB (device 0) had hat up/right/down/left on
  flaps/gear and only the diagonals on the view; Bluetooth (device 1) had the full 8-way hat
  view but no trim, brakes or reversers. X-Plane binds the connected pad to the lowest free
  slot, so the Bluetooth pad ran on the USB block: D-pad up retracted flaps (hence the
  `FLAP OVERSPEED 253 kt` callout during the input sweep) and never moved the view.

Fixed on 2026-10-30 with X-Plane closed, by rewriting both blocks of
`Output/preferences/X-Plane Joystick Settings.prf` identically:

| Input | Binding |
| --- | --- |
| D-pad (8 positions) | `sim/general/hat_switch_*` — native cockpit look |
| L1 | `sim/flight_controls/pitch_trim_down` |
| R1 | `sim/flight_controls/pitch_trim_up` |
| L2 / R2 | `sim/engines/throttle_down` / `throttle_up` |
| □ | `sim/flight_controls/landing_gear_toggle` |
| ○ | `sim/flight_controls/brakes_regular` (hold) |
| △ / ✕ | `sim/flight_controls/flaps_up` / `flaps_down` |
| Share | `sim/flight_controls/speed_brakes_toggle` |
| Options | `sim/engines/thrust_reverse_toggle` (all engines) |
| Touchpad | `laminar/CitX/autopilot/cmd_ap_toggle` |
| PS | `sim/flight_controls/aileron_trim_left` |
| L3 / R3 | `sim/view/3d_cockpit_cmnd_look` / `sim/view/still_spot` |

Aileron trim right has no button any more (R3 gave it up for the outside view); trim left is
still on PS. Everything else on the pad is a hard requirement from the pilot.

The button labels follow the order X-Plane gives this pad (shoulders first: L1, L2, R1, R2 =
buttons 0..3, face buttons 4..7), which is what makes L2/R2 the throttle in the live profile.

**Mouse layer** (Logi MX Master 3, keys come from Logi Options+' X-Plane profile):
thumb back `Ctrl+Shift+9`, forward `Ctrl+Shift+0`, gesture `Do Nothing`, thumb wheel unchanged.
The suite used to consume back/forward (ALT SEL) and, briefly, the gesture button and thumb
wheel (landing/taxi lights). **All of that is gone since 2026-10-30:** the Logi profile matches
its pre-session backup and the script no longer listens for any of those keys, so they reach
X-Plane and can be bound natively. `tools/joymap_gui.py` still reads the profile out of
`~/Library/Application Support/LogiOptionsPlus/settings.db` and shows what each mouse input
currently sends.

The Logi agent (`com.logi.cp-dev-mgr`) rewrites that file from memory, so editing it needs
`launchctl bootout gui/$UID/com.logi.cp-dev-mgr` first, then
`launchctl bootstrap gui/$UID /Library/LaunchAgents/com.logi.optionsplus.plist`. Backups:
`settings.db.bak-2026-10-30-231926` and `…-232106`.

**X-Plane 12 stores the mapping per aircraft.** `Miscellaneous.prf` maps the aircraft folder to a
control profile (`P acf_profile Cessna___Citation___X_mods PS4-CitationX`), and that profile lives
in `Output/preferences/control profiles/<name> - Joysticks.prf`. Editing
`X-Plane Joystick Settings.prf` — the global "User Profile" — does nothing while the aircraft has a
profile of its own; that cost a whole test cycle. `joymap.default_profile()` now resolves the
active profile from `Miscellaneous.prf` and both tools default to it. The profiles also carry
different **axis** assignments, so never swap an aircraft to "User Profile" to pick up buttons:
`PS4-CitationX` has roll/pitch/yaw on 25/26/27, the global file has throttle/roll/pitch there.

Backup: `X-Plane Joystick Settings.prf.bak-before-dpad-view-2026-10-30` next to the profile.
`tools/joymap.py` performs the same edits from the command line, refuses to run while the sim
is open and backs up before every write.

The tool also carries the full control catalog: it parses `create_command("laminar/CitX/...")`
out of `Aircraft/Cessna Citation X_mods/plugins/xlua/scripts/**/*.lua` (220 commands) and merges
it with `Resources/plugins/Commands.txt` (3144 core commands), so `commands --unbound` shows
what is still free on the pad and `set` validates against both. The gear has **no** CitX
commands — its lever is dataref-driven — so gear stays on `sim/flight_controls/landing_gear_*`.

`tools/joymap_gui.py` wraps the same library in a local web GUI (stdlib `http.server`, no
tkinter — Homebrew Python ships without Tk): a drawn DualShock 4 and mouse, green controls for
bound inputs, click-to-reassign with catalog search, undo, and a hard refusal to write while
X-Plane is running. `--self-test` exercises the page and both API endpoints headlessly.

**In-sim check pending:** the D-pad must tilt/pan the 3-D cockpit, and the button order must be
confirmed. X-Plane numbers this pad with the shoulders first — L1, L2, R1, R2 = buttons 0..3,
□ ✕ ○ △ = 4..7, Share/Options/L3/R3/PS/Touchpad = 8..13 — because L2/R2 carry throttle
down/up in the live profile, which only fits that order. If a label is off in the cockpit, it
is one table in `tools/joymap_gui.py` (`CONTROLS`).

**Reverted the same evening (pilot's request).** All of the bindings above are gone again: the two
X-Plane files were restored from `X-Plane Joystick Settings.prf.bak-before-dpad-view-2026-10-30`
and `control profiles/PS4-CitationX - Joysticks.prf.bak-2026-10-30-233044`, the Logi profile from
`settings.db.bak-2026-10-30-231926`, and `MOUSE_KEY_ACTIONS` was removed from the script. Only the
suite itself (realism pack, panels, heading knob) stays as it was. The tooling
(`tools/joymap.py`, `tools/joymap_gui.py`) and the 160-slot scan fix are kept.

## 32. Every keystroke belongs to X-Plane (2026-10-30, later)

*"ich will mein natives xplane key binding benutzen"* — the last Lua keystroke listener had to
go. `CONFIG.alt_keys_enabled` and the `Ctrl+Shift+9` / `Ctrl+Shift+0` ALT SEL block were removed
from `citationx_keystroke()`. With the input mapper OFF the function now consumes **nothing**:
`RESUME_KEY` is only set by the opt-in keyboard map (`input_map_enabled`) and the opt-in
arrow-key view tilt (`view_tilt_enabled`), both false at load. The mouse wheel was already
untouched (`thumbwheel_heading` / `thumbwheel_altitude` are false).

Profile audit after the revert:

| File | State |
| --- | --- |
| `Output/preferences/X-Plane Joystick Settings.prf` | byte-identical to `.bak-before-dpad-view-2026-10-30` |
| `control profiles/PS4-CitationX - Joysticks.prf` | byte-identical to `.bak-2026-10-30-233044` (active aircraft profile, the pilot's own mapping) |
| `control profiles/citX - Joysticks.prf` | restored from `…bak2-2026-10-27`; the two edits made today (`_joy_BUTN_use162/167`) are gone |
| Logi X-Plane profile | matches `settings.db.bak-2026-10-30-231926`: gesture `Do Nothing`, thumb wheel unchanged, back/forward still `Ctrl+Shift+9/0` |

The heading knob on DS4 Axis 3 stays (the pilot's explicit 2026-10-29 request); it reads an axis,
not a key, and `_joy_AXIS_use3` / `_joy_AXIS_use28` are unassigned in the profile so it cannot
fight a native binding. Turn it off with `CitationXSuite/toggle_stick_hdg` or
`CONFIG.stick_hdg_enabled = false` if even that should be native.

Validation: `luac -p` clean; `check_datarefs` 0 problems; `probe_load_order` 104 bindings, 0
failures; `smoke_hud_toggles` now asserts the ALT SEL layer is gone and `Ctrl+Shift+0/9` pass
through; mastersuite, realism, EFB and panel geometry all pass.

## Not yet verified in-sim

Everything below passed offline harnesses but has **never been seen in X-Plane**. Do not
record these as confirmed working:

- The **visual result** of the 12-row control panel (telemetry body and C750 systems panel
  removed). Geometry is measured, not assumed (`tests/smoke_panel_geometry.lua`: 117 checks —
  panels fit the screen, no vertical text collisions, no text overflowing its panel, drag moves
  each panel, click sweep reaches every row, every QRH scenario injects and renders). What
  remains unproven is purely aesthetic: whether `row_h = 22` reads well and whether the panels
  still clear each other at other resolutions.
- The **seven new QRH scenarios** (flap actuator, gear indication, hydraulic B, APU fail to
  start, pitot/static, trim runaway, cabin decompression): the harness injects, renders and
  clears each one, but no human has flown the procedures in-sim, and X-Plane's failure enum
  values have not been observed against the aircraft's own annunciators.
- The **realism pack in flight**: callout timing (V1/rotate/positive rate/gear up/1000/500/100/
  minimums/stable/unstable), whether the synthesized WAVs are audible over engine noise, whether
  the load-shed/brake-fan thresholds match what the aircraft actually does, and whether the new
  Vmo/takeoff-config/gear-down/anti-ice/cabin-altitude triggers are free of false positives.
- The **black realism panel**: 16 rows at 430 px, Helvetica glyphs, and its click targets. The
  geometry harness measures it, but no human has looked at it in the 3D cockpit.
- The **handling curve**: whether deadzone 0.02 / expo 1.35 / smoothing 0.55 feels right on the
  DS4, and whether the control check is asked at a sensible moment (it needs 60 % travel on all
  three axes before the thrust levers advance).
- The **8K cockpit textures**: the panel is a 8192² dark Cascade 3 PNG with an 8192² DXT5
  fallback, the overall/cabin are 8192² DXT5 and the seat is 4096² DXT5. File dimensions, mip
  counts and 1:1 crops were verified, but nothing has been seen in the 3D cockpit or with the
  simulator's texture-resolution cap. The dark panel is a deliberate finish change, not just a
  resolution upgrade; the light 8K transplant is backed up.
- The KPCrew copilot, panels and briefings. Only the *loading* path was fixed; the KPCrew UI,
  the SOP checklists and the SimBrief import have had no functional test. KPCrew is disabled,
  not running.
- The `metargen.lua` METAR fix (array weather refs → `dataref_table`, visibility in statute
  miles). Statically clean, but the METAR string it builds has not been read in flight.
- The **AviTab tablet** after the §16 `AviTab.json` rect fix and the stock `Panel.png` swap. The
  aircraft loaded cleanly before those edits; the tablet itself has not been looked at since.
- Little Navmap ↔ Little Xpconnect live connection (both installed, never run together).
- The **MA dark theme** (§37): the palette and the green bottom bar are verified by the
  offline renderer and the geometry harness, but no human has seen them in the 3D cockpit yet.
  The open question is purely aesthetic — whether `#0a0a0a` at 0.95 over a bright daytime
  windscreen reads well, and whether the green HIDE strip is too loud at night.
- The **EFB** was removed on 2026-11-12; its four pages had passed the mock harness but were
  never used in a real flight.

In-sim status: the live `Log.txt` (2026-11-13 14:27) shows
`FlyWithLua NG+ 2.8.20 build Oct 23 2026`, `All script files loaded successfully` and
`Citation X Realism: loaded, 22 callouts on fmod bus`, with no `FlyWithLua Error:` and no
`Moved Bad Script`. That is the clean load for the current suite. What has **not** been
reviewed by eye/ear: the QRH's new failure procedures, the control panel without the telemetry
body, the callouts during a real takeoff/approach, the load-shed/brake-fan behaviour, the dark
interior pass and the AviTab in-cockpit screen on `Cessna Citation X_mods`.

## Validation performed
- `luac -p` on every script in `Scripts/`, including the KPCrew ones.
- Every `dataref(...)` declaration in `Scripts/CitationX_*.lua` checked with
  `tests/check_datarefs.lua`: 0 problems across 7 suite scripts (`probe_load_order` reports
  152 bindings).
- Every `require()` reachable for the C750 checked with
  `tests/check_kpcrew_modules.lua C750`: 0 missing (`--all` sweeps every aircraft).
- Every `laminar/CitX/...` command and runtime dataref checked against the Citation X's own
  `plugins/xlua/scripts/*.lua`.
- Mock-FlyWithLua smoke tests, all run under **luajit** (the sim's Lua, see below):
  - `tests/smoke_mastersuite.lua` — keyboard layer gone, main wheel zooms while the thumbwheel
    drives the heading bug, heading-bug/light commands, axis optimizer override ownership,
    flight recorder, emergency generator, livery cycler, module registry, panel drag/hide and
    clean shutdown.
  - `tests/smoke_hud_toggles.lua` — 13 rows well formed, unique keys, sibling toggles safe
    with the other scripts absent, overlay draws zero primitives when everything is off, the
    realism panel + hub + instructor panel are visible at load in the C750, and nothing draws
    after switching to a non-C750 aircraft.
  - `tests/smoke_realism.lua` — takeoff/approach callouts fire once, gear-up delay, load-shed
    command after generator loss, brake fan on/off, flap overspeed, icing, Vmo, takeoff config,
    stabilised approach, gear-down, anti-ice, cabin altitude, the handling curve, the HUD's
    draw/click/drag behaviour, and the non-C750 gate.
  - `tests/smoke_instructor.lua` — the whole state machine, a 100% ILS, a bad run, the progress
    file, the QRH failure lifecycle, the panel, and abandoning a running lesson when the
    aircraft changes.
  - `tests/smoke_panel_geometry.lua` — renders all five panels into a recording canvas and
    asserts: everything fits 2560×1440 (and the realism panel at 1280×720), no vertical text
    collisions, no text overflows its panel, the default positions do not collide, a click
    sweep reaches every row, and every header drag moves its panel by the mouse delta. It now
    also injects, renders and clears **every** QRH scenario (117 checks).
  - `tests/probe_load_order.lua` — loads all of `Scripts/` in one shared LuaJIT state in
    FlyWithLua's alphabetical order. The authoritative load test.

## Gotchas / facts
- A bad DataRef anywhere in a script makes FlyWithLua quarantine the whole file and reload Lua.
  Check `Log.txt` for `FlyWithLua Error:` and `Moved Bad Script`.
- Two scripts may not bind the same DataRef **writable**; the later script is quarantined even
  if its logic would never write. Read-only duplicates are fine. `probe_load_order.lua` now
  flags this.
- X-Plane failure enums are ints: **6 = fail now, 0 = working**. A failure enum another script
  already binds writable (the trainer needs `rel_flap_act`, Realism owns it) must be written
  through `XPLMFindDataRef` + `XPLMSetDatai`, never a second `dataref(..., "writable")`.
- FlyWithLua shows the "found bad lua scripts that have been quarantined" popup whenever
  `Scripts (Quarantine)/` is non-empty at the end of a load — even if nothing failed in that run.
  Keep the folder free of `.lua` files unless you actually want the popup.
- AviTab's `AviTab.json` panel rect is in a **1024×1024 panel space**, independent of the
  aircraft's `Panel.png` resolution. A 2048-pixel rect silently draws off-panel (blank tablet).
- "The DataRef ... is already handled in variable ..." log lines are informational, not errors.
- `laminar/CitX/...` commands/datarefs exist only at runtime via the aircraft's xlua plugin, so
  they do not appear in `Commands.txt` / `DataRefs.txt`.
- Flight recorder CSV is written to `~/Desktop/XPlane_CitationX_FlightLog.csv`.
- In zsh, `path` is a special array tied to `$PATH`; never use it as a loop variable.
- `sim/operation/override/override_joystick_pitch` / `_roll` have exactly **one owner at a
  time**. The realism handling curve and the MasterSuite axis optimizer both want them; the
  realism curve backs off when `CONFIG.axis_optimizer_enabled` is true **and must not write 0
  in that state**, or the optimizer is left driving an override it no longer owns.
- The realism panel and the Master Suite hub are the suite's drawn surfaces at load. They show
  realism/subsystem state (load shed, brake energy, icing, overspeed, config, approach, handling,
  panel toggles), never airspeed/altitude/heading/fuel — those stay on the PFD/EICAS. Every
  other panel is opt-in; axis monitor and learn mode remain explicit diagnostics.

## Repo, agent & deployment
- Git initialized in place in the FlyWithLua folder; `.gitignore` tracks only the five
  Citation X scripts (four panels + `CitationX_00_Core.lua`), `CitationX_Callouts/*.wav`,
  `tests/`, `tools/`, `docs/` and the documentation (`README.md`, `CONTEXT.md`,
  `SCRIPT_STATUS.md`, `CONTROLLER.md`). Plugin binaries, Modules, Internals, Documentation,
  runtime files, credentials and agent/editor configuration stay untracked.
- Public remote: <https://github.com/ModernAmusements/citationx-suite>
- Project agent (local only, not published): `.opencode/agents/citationx.md` (mode `all`),
  local rules in `AGENTS.md`. Both are ignored by git.
- Test harnesses (all under `tests/`): `check_datarefs.lua`, `check_kpcrew_modules.lua`,
  `probe_kpcrew.lua`, `probe_kpcrew_run.lua`, `probe_load_order.lua`,
  `smoke_mastersuite.lua`, `smoke_hud_toggles.lua`, `smoke_realism.lua`,
  `smoke_panel_geometry.lua`.
- Deploy = edit live scripts in place, validate, commit and push; reload FlyWithLua in-sim.
  Textures are outside the repo and need an aircraft reload, not a Lua reload.

## Tuning knobs
- Control panel: `SUITE_STYLE` (`x`, `top`, `row_h`, `header_h`, `footer_h`, `pad`, `width`) in
  `CitationX_MasterSuite.lua`; `CAB_CONFIG.row_h` / `panel_x` / `panel_top` in
  `CitationX_CabinOps.lua`; `TRAINER_CONFIG.row_h` / `panel_x` / `panel_top` in
  `CitationX_FailureTrainer.lua`; `REAL_STYLE.x` / `top` in `CitationX_Realism.lua`.
- Mouse wheel: `CONFIG` in `CitationX_MasterSuite.lua` — `mouse_wheel_altitude`,
  `wheel_altitude_number` (2), `wheel_heading_number` (1), `wheel_heading_enabled`,
  `hdg_step_deg` / `hdg_fast_step_deg`, `alt_step_ft`.
- QRH trainer: `TRAINER_CONFIG` in `CitationX_FailureTrainer.lua` (`panel_enabled`,
  `panel_x`, `panel_top`, `panel_w`, `row_h`, `require_c750`) and the `SCENARIOS` table —
  each entry is `{ key, title, condition, inject, clear, steps }`; a step is
  `{ label, cmd?, advisory?, check }`. Add a scenario there and the command/macro row and
  the geometry sweep pick it up automatically.
- Realism pack: `REAL_CONFIG` in `CitationX_Realism.lua` — `v1_kt`/`vr_kt`/`vref_kt`/`vfe_kt`/
  `vle_kt`, `minima_ft`, `elec_min_bus_v`/`elec_shed_interval`/`elec_max_sheds`,
  `brake_hot_j`/`brake_cool_j`, `flap15_vfe_kt`, `ice_oat_min_c`/`ice_oat_max_c`,
  `vmo_low_kt`/`vmo_high_kt`/`mmo`, `to_throttle_ratio`/`to_flap_max_ratio`,
  `stable_agl_ft`/`stable_vref_plus`/`stable_max_vs_fpm`, `anti_ice_repeat_s`,
  `cabin_alt_limit_ft`, `handling_deadzone`/`handling_exponent`/`handling_smoothing`,
  `control_check_travel`.
- Realism panel: `REAL_STYLE` in `CitationX_Realism.lua` — `x`, `top`, `width`, `pad`,
  `header_h`, `row_h`, `footer_h` and the MA dark palette (body, border, hairline, ok/warn/bad,
  `footer_bg` / `footer_fg` for the green bottom bar).
  `REAL_CONFIG.hud_enabled` hides it; `CitationXRealism/hud` and the macro *realism panel*
  toggle it.
- Textures: the pre-2026-10-26 sharpened originals and pre-8K interior are in
  `Aircraft/Cessna Citation X AviTab_mods/_texture_backups/2026-10-26_cockpit_highres/`; the light
  8K panel (and every removed livery panel DDS) is in
  `_texture_backups/2026-10-26_dark_panel/`; pre-sharpening originals are in
  `_original_textures/`. Restore a set and reload the aircraft to undo.

## 2026-10-31 — v3.0: no keyboard layer, EFB checklist/route, AviTab

### What changed
- **Every Lua input path is gone.** `CitationX_MasterSuite.lua` v3.0 has no
  `do_on_keystroke`, no controller-button map, no mouse-thumb-button ALT SEL layer, no
  autobind, no R3 view pan and no axis-to-heading-bug knob. `CONFIG.stick_hdg_*`,
  `INPUT_BINDINGS`, `CITX_BINDINGS`, `JOY_BINDINGS`, `joy_autobind_enabled`,
  `alt_keys_enabled`, `input_map_enabled` and `learn_mode` no longer exist; the smoke tests
  assert their absence so they cannot creep back.
- **The one input the suite reads is the mouse wheel** (`do_on_mouse_wheel`), because the
  pilot asked for it explicitly: main wheel → `sim/cockpit2/autopilot/altitude_dial_ft`
  (±100 ft), thumbwheel → `sim/cockpit2/autopilot/heading_dial_deg_mag_pilot` (±1°). X-Plane
  reports which wheel moved in `MOUSE_WHEEL_NUMBER`; `wheel_altitude_number` /
  `wheel_heading_number` (1 / 2 by default) plus `CitationXSuite/wheel_map_swap` and
  `CitationXSuite/wheel_report` cover a mouse that enumerates them the other way round.
  `RESUME_MOUSE_WHEEL = true` stops the notch from also zooming the view.
- **Mouse actions are commands, not captures.** `CitationXSuite/taxi_light_toggle` and
  `CitationXSuite/landing_lights_toggle` run `sim/lights/taxi_lights_toggle` /
  `sim/lights/landing_lights_toggle`. FlyWithLua cannot see individual mouse buttons, so a
  middle click or gesture has to be pointed at these commands by the mouse driver (Logi
  Options+, SteerMouse) or bound in X-Plane. Do not add a keystroke handler for them.
- **Aircraft texture cycler.** Panel row `texture` runs X-Plane's own
  `sim/operation/next_livery` / `prev_livery`; the label comes from `acf_livery_path`, which is
  a *slow* dataref, so it is cached and refreshed at 1 Hz (`livery_label(true)` forces it).
- **EFB v2.** Four pages. CHECK parses the pilot's real `clist.txt`
  (`Aircraft/Cessna Citation X_mods/clist.txt`, the file Xchecklist loads): 188 `sw_item`
  lines → 15 phases, 128 items carry a dataref expression. `efb_eval_expr` is a small
  recursive evaluator for the Xchecklist grammar (`&&`, `||`, parentheses, `= ! < > <= >=`,
  `a|b` intervals); history tests (`+>`, `-<`, `><`, `a:b`) deliberately never auto-tick.
  ROUTE is the flight-plan maker: on-screen 40-key ICAO keypad (`efb_route_press`), great-circle
  distance/track/time, and `efb_route_build` writes a 1100-format `.fms` to
  `Output/FMS plans/<DEP>-<DEST>.fms` (or `EFB_CONFIG.route_out_dir`). The airport index is
  `Scripts/CitationX_Airports.csv`, 16,398 rows generated from
  `Global Scenery/Global Airports/Earth nav data/apt.dat` (`ICAO,lat,lon,elev`); it is loaded
  lazily on the first ROUTE use, not at script load.
- **Realism panel is instruments, not numbers.** Every row leads with a state LED; trim, fuel
  balance, weight, crosswind, brake energy and bus voltage draw a bar gauge (`hud_gauge`) with
  a green band and a red limit tick. The words are status only (`GREEN`, `OUT`, `BAL`,
  `IMBAL`, `OK`, `OVER`, `XWIND`, `HOT`, `COOL`, `SHED`); the numbers moved to Log.txt.
- **AviTab 0.7.1 installed** in `Resources/plugins/AviTab/` (universal binary, arm64 OK). The
  suite only forwards to AviTab's API (`AviTab/app_charts|app_maps|app_routes|app_airports`,
  `AviTab/toggle_tablet|recentre|zoom_in|zoom_out`) and reports its map position/zoom from
  `avitab/map/*`. There is **no** AviTab API to host or control a third-party app, so FlyCharts
  (an Electron app that reads X-Plane over UDP 49000) can only run beside the sim.

### Gotchas found this session
- `luac` (Lua 5.5) rejects `for line in fd:lines() do line = ...` — loop variables are const
  from 5.2. Rename the loop variable (`for raw in ... do local line = trim(raw)`).
- `line:sub(1, 9) == "sw_item:"` can never match: the prefix is 8 characters. Use
  `line:match("^sw_item:")`.
- `byte[]` datarefs (`acf_livery_path`, `acf_relative_path`) cannot be bound at all —
  `dataref_table("sim/aircraft/view/acf_livery_path")` makes FlyWithLua fail in
  `CopyDataRefsToLua()` and quarantines the whole script (happened 2026-10-31 18:37, see §33).
  The texture row's label therefore comes from the livery index only.
- `function control_panel_height()` assigned to a `local control_panel_height` forward
  declaration stays local. The public mirror is `citationx_panel_height()`.
- A toast stays on screen for 2 s of *sim* time; tests that assert "nothing is drawn" must
  advance `citationx_sim_time` first.

## 33. Quarantine fix, AviTab cockpit restore, public repo (2026-10-31)

Three threads closed in one session:

### MasterSuite quarantine (CopyDataRefsToLua)

At 18:37 a Lua reload quarantined `CitationX_MasterSuite.lua`:
`FlyWithLua Error: CopyDataRefsToLua() failed`. The culprit was the v3.0 texture label —
`local livery_path = dataref_table("sim/aircraft/view/acf_livery_path")` on a `byte[512]`
dataref. FlyWithLua cannot copy that table; the whole script died and was moved to
`Scripts (Quarantine)/CitationX_MasterSuite.lua.bak-2026-10-31` (the quarantine popup then
re-appeared on every later reload, because FlyWithLua warns whenever the folder is non-empty
at the end of a load — §17).

Fixed in place: the binding is gone (`livery_path = nil`, English comments), and
`livery_label_now()` falls back to the livery index (`LIVERY N`). The stale `.bak` went to the
Trash so the popup stops. LUA_RUN=6 in `Log.txt` shows the fixed script loading cleanly; the
full harness suite passes (`luac`, `check_datarefs` 0 problems across 5 scripts,
`check_kpcrew_modules` 0 missing, `probe_load_order` 0/0, all five smoke tests).

### AviTab cockpit screen restored

The tablet had been missing from the cockpit since the aircraft copy was consolidated
(`Aircraft/Cessna Citation X AviTab_mods` → `Cessna Citation X_mods`, undocumented rename
between 2026-10-26 and 2026-10-30): the folder kept the texture work but lost the entire §16
AviTab layer — no `AviTab.json`, no `objects/ipad/`, no acf attachment, no screen quad.
`AviTab.log` said `No panel config - window only mode`, i.e. AviTab ran as a floating window.

Rebuilt from the stock `Laminar Research/Cessna Citation X` copy (which still has the six
`objects/ipad/*` files) and the geometry of `Ipad.obj` itself:

- `AviTab.json` — panel rect **679, 208, 344×288** (1024-space), `"enabled": true`. The §16
  rect was 344×206; the quad now covers the whole tablet face (213.3×178.4 mm, aspect 1.196,
  plane normal ≈ (0.771, 0.269, 0.578), measured from the iPad mesh), so height 288 keeps the
  pixels square-ish.
- `objects/ipad/` — the six files copied from stock; `xPad_arm.obj` got the same
  `ANIM_hide 0 0 avitab/panel_enabled` wrap as `Ipad.obj` already had, so the arm hides with
  the tablet instead of floating bare when the panel is off.
- `objects/cockpit_panel/cockpit_panel_interactive.obj` — a screen quad appended at the end:
  `TEXTURE ../../cockpit_3d/-PANELS-/Panel.png`, `ATTR_light_level 0 1 avitab/brightness`,
  six VTs (face corners, offset 1 mm along the face normal against z-fighting) with UVs
  679..1023 × 208..496, `TRIS 57627 6`, `ANIM_hide 0 0 avitab/panel_enabled`.
  `POINT_COUNTS` updated 16793→16799 verts, 57627→57633 indices.
- `Cessna_CitationX.acf` — `_obja/26 = ipad/xPad_arm.obj`, `_obja/27 = ipad/Ipad.obj`
  (flags 13, `_v10_is_internal` 32770, copied from the primus-screens object).
- The GTN-era `avitab_guard` xlua script was not rebuilt: `Ipad.obj`'s ANIM_hide reads
  `avitab/panel_enabled` directly, which AviTab publishes and `"enabled": true` sets to 1 —
  nothing else to guard.
- Backups of every modified file: `Cessna Citation X_mods/_mod_backups/2026-10-31_*_avitab_restore/`.

**Still pending in-sim** (the sim was running with the old aircraft loaded): *Developer →
Reload Aircraft* (not a Lua reload), then check the tablet on the console arm shows AviTab.
If it stays black, toggle AviTab off/on in Plugin Admin to force `createPanel()` (§29
fallback). If the UI comes up mirrored, flip the quad's v coordinates.

### Repo went public + README screenshots

- Visibility flipped private → public (`gh repo edit --visibility public`); no secrets in any
  tracked file.
- `README.md` rewritten: WIP banner, panel screenshots and texture before/after galleries
  (`docs/img/panels/`, `docs/img/textures/`).
- `tools/render_panels.lua` + `tools/render_panels.py` — new offline renderer: the Lua side
  runs each panel script in a mock FlyWithLua and dumps every primitive **with the colour the
  script set**, the Python side paints them into PNGs via ImageMagick's MVG format (no
  rsvg delegate). The README's panel images are produced from the actual draw calls, not
  hand-drawn. The texture images are copies of the §29 gallery
  (`~/Desktop/CitationX_textures_before_after/img/`).

## 34. Wheel mapping, EFB root/cycle fixes, AviTab quad repair (2026-10-31, evening)

Follow-up after the §33 restore. Four separate problems, all fixed offline; the in-sim checks
are listed at the end.

### Aircraft selection pointed at an incomplete backup

`Output/preferences/Freeflight.prf` had been left on
`Aircraft/Cessna Citation X_mods/_mod_backups/2026-10-31_191051_avitab_restore/Cessna_CitationX.acf`.
That folder holds only the ACF and `objects/cockpit_panel/`; it has no `Airfoils/` and none of
the aircraft objects, so X-Plane aborted with
`An airfoil file could not be found ... Citation Root.afl`.

- `Freeflight.prf._aircraft` points at `Aircraft/Cessna Citation X_mods/Cessna_CitationX.acf`
  again; the original pref is `Freeflight.prf.bak-20261031`.
- The partial backup moved out of the scan path to
  `Output/_mod_backups/2026-10-31_191051_avitab_restore/`, so it cannot be selected as an
  aircraft again. Nothing was deleted.

### EFB (`CitationX_EFB.lua`)

- `efb_root_dir()` was one level short. `SCRIPT_DIRECTORY` is
  `Resources/plugins/FlyWithLua/Scripts/`, so the root is **four** levels up, not
  `../../../`. The old value resolved to `Resources/`, which made the EFB miss
  `<aircraft>/clist.txt` and try to write plans under `Resources/Output/FMS plans/`.
- `efb_byte_string()` accepts a plain string as well as a table. Current FlyWithLua exposes
  `sim/aircraft/view/acf_relative_path` as a string; `string.char()` on its characters raised
  `bad argument #1 to 'char' (number expected, got string)` from the draw callback when the
  CHECK page first loaded (`Log.txt`, 2026-10-31 22:10).
- `.fms` plans no longer stamp the hard-coded `CYCLE 2601`. `efb_navdata_cycle()` reads
  `Custom Data/earth_nav.dat` first, then `Resources/default data/earth_nav.dat`, and writes
  the cycle the sim actually has (currently **2406**).
- The installed navdata is cycle **2406** (build 2025-10-02); current is 2611. Updating it
  needs Navigraph Hub → X-Plane 12 → Navdata, which writes into `Custom Data/`. There is no
  free worldwide drop-in.

### Mouse wheel / heading / altitude

The main scroll wheel is now left entirely to X-Plane (view zoom). `citationx_mouse_wheel`
sets `RESUME_MOUSE_WHEEL = false` first and only sets it true for a wheel it actually uses;
previously it consumed every notch and treated any non-heading wheel as ALT SEL.

- wheel **0** (main): X-Plane zoom.
- wheel **1** (thumbwheel): heading bug, `hdg_fast_step_deg = 10` per notch.
- wheel **2**: ALT SEL.
- `wheel_map_swap` still exchanges 1 and 2.
- New commands/macros `CitationXSuite/hdg_fast_up` / `hdg_fast_down` (+/−10°).
- Fixed the 2 s toast: the 3 px accent bar passed `box_x + 3` as `y_top` and `box_y + 22` as
  width, drawing a huge white rectangle. Correct call:
  `draw_bar(box_x, box_y - 8, box_y + 22, 3, accent, 1.0)`.

No keybinding file is written by the suite. X-Plane's active profile differs from
`control profiles/PS4-CitationX`; reselect that profile in Settings → Joystick. For reference:
K/L = altitude up/down, Z/U = heading up/down (stock 1°), B = wheel brakes, V = max brakes.

### AviTab screen quad

The §33 append ended with both `TRIS 57627 6` and a duplicate
`IDX10 16793 16794 16795 16796 16797 16798`. `POINT_COUNTS` already counts the `TRIS` six
indices, so the extra `IDX10` made X-Plane report `IDX10 index is out of range` and
`unbalanced anim begins`, which aborted the aircraft load.

- Removed only the stray `IDX10` line. The object now has `POINT_COUNTS 16799 0 0 57633`,
  16799 `VT` lines, 472 `TRIS`, no extra indices, ANIM balance 0.
- Installed in `Aircraft/Cessna Citation X_mods/objects/cockpit_panel/`.
- Stock object saved in `Output/_mod_backups/2026-10-31_2250_stock_obj/`; the repaired copy
  in `..._2245_repaired_avitab_obj/`.
- The quad UVs match `AviTab.json` (`679, 208, 344×288`).
- `Resources/plugins/FlyWithLua/CitationX_Avitab/` still holds the older full integration
  (screen + home + power buttons, 16823 points) for reference; it was not used because its
  panel rect is the old `1358, 235, 688×775`.

### Checklist

`Aircraft/Cessna Citation X_mods/clist.txt`, APPROACH & LANDING, now has
`sw_item: SPEED 180 KIAS|MAX FLAPS:sim/cockpit2/gauges/indicators/airspeed_kts_pilot:<180`.
The EFB only shows the text before `|`; the old `==>|SPEED 180 KIAS` displayed as `==>`.
It auto-ticks below 180 KIAS. Backup `clist.txt.bak-20261031-kias180`.

### Validation

`luac -p Scripts/*.lua`; `check_datarefs` 0 problems across 5 scripts; `check_kpcrew_modules`
0 missing; `probe_load_order` 103 bindings, 0 load failures, 0 binding problems;
`smoke_mastersuite`, `smoke_hud_toggles`, `smoke_efb`, `smoke_realism` and
`smoke_panel_geometry` (69 checks) all pass. `smoke_efb` now builds a sandbox
`X-Plane 12/Resources/...` tree under `TMPDIR`, writes a `data cycle 2406` header and asserts
the generated `.fms` carries it.

**Pending in-sim:** the repaired AviTab quad, the wheel mapping on the MX Master, and the EFB
checklist/route paths after the root fix.

## 35. AviTab in-sim check: still window-only (2026-11-01)

The repaired quad now loads cleanly — no `IDX10` and no aircraft-package error in the 02:24
`Log.txt`, and the installed object is the 16799-vert / 57633-index version. But the tablet is
still not on the cockpit panel:

- `Resources/plugins/AviTab/AviTab.log` at 01:26 says **`No panel config - window only mode`**,
  then `Showing tablet` at 01:30 (the floating window, not the panel).
- `Aircraft/Cessna Citation X_mods/AviTab.json` is present with the fixed rect
  (`679, 208, 344×288`, `"enabled": true`).
- `objects/ipad/*` and the ACF attachments (`_obja/26 = ipad/xPad_arm.obj`) are present.
- The repaired quad is in `objects/cockpit_panel/cockpit_panel_interactive.obj` with
  `POINT_COUNTS 16799 0 0 57633`.

So the remaining failure is in AviTab's **config discovery**, not the OBJ. Next test: start
X-Plane with the Citation X already selected (or use Developer → Reload Aircraft after AviTab
initialises) and re-read `AviTab.log`; if it still says "window only", investigate why 0.7.1
does not pick up the JSON on aircraft load. ChartFox separately reports `Login required`, so
online charts are a login issue, not the panel.

Do not treat the in-cockpit tablet as verified until that log line changes.

## 36. Overspeed damage consequences (2026-11-11)

The Realism pack's overspeed warnings now have teeth. `rel_flap_act` and `rel_gear_act` are
bound writable; sustained exceedance sets them to 6:

- Flap: more than 10 kt above the detent Vfe for 3 s → the selected flap departs
  (`rel_L_flp_off` / `rel_R_flp_off`, default right via `flap_damage_side`) and
  `rel_flap_act` fails, so the Citation X's FLAP RESET annunciator lights. `FLAP FAIL`
  callout and toast name the side.
- Gear: more than 10 kt above Vle 210 with the gear down or in transit for 5 s → `GEAR FAIL`
  callout and toast (`rel_gear_act`).
- `CitationXRealism/repair` (and its macro) clears all four failures. The tick also re-reads
  the datarefs, so X-Plane's **Fix All Systems** re-arms the script automatically.
- `REAL_CONFIG.flap_damage_enabled` / `gear_damage_enabled` opt out; `flap_damage_side`
  selects the departing flap; both damage systems default `true`.
- X-Plane's own *Remove flying surfaces when over speed or over G limits* option still owns
  Vne and over-G. This closes the Citation X-specific gap: the ACF declares one 250 kt Vfe,
  while the real limits are 250 / 210 / 180 by detent.

Validation: `luac -p`; `check_datarefs` 38 declarations, 0 problems; `smoke_realism` now
covers short-overspeed-no-failure, flap departure + repair, sustained gear failure + repair;
`probe_load_order` 107 bindings, 0 load failures, 0 binding problems.

## 37. MA dark theme + EFB removed (2026-11-12)

Two requests in one session: "check all code drift / AGENTS rules", then "the theme of this
project I'd like like the one for ma_website, but the bottom bar colour will be green", and
"CITATION X EFB REMOVE THAT".

### Theme

The palette is now `MA_WEBSITE/src/styles/globals.scss` `[data-theme='dark']`, applied to all
surviving panels:

| Token | Value | Used for |
| --- | --- | --- |
| `--background` | `#0a0a0a` | panel body (0.95 alpha over the sim) |
| card / header | `#171717` | header bar, key surfaces, zebra rows |
| `--foreground` | `#ffffff` | titles, values |
| `--muted` | `#a3a3a3` | sub-headers, captions |
| `--accent` | `#ff6600` | toast stripe, active tab/keypad label |
| `--ok` | `#2ecc71` | status green **and the bottom bar** |
| `--warn` | `#e67e22` | caution |
| `--bad` | `#e74c3c` | alert / failure |
| `--field-line` | `rgba(255,255,255,.35)` | hairline rules |

- One deliberate deviation: every panel's bottom bar (the HIDE strip) is brand green with
  `#0a0a0a` text, not white-on-orange like the site's footer curtain.
- Helvetica stays: FlyWithLua has no Neo Grotesque face, and the panel helpers already pick
  `draw_string_Helvetica_10/12/18`. The site's uppercase labels and hairlines carry the look.
- Tokens live in `Scripts/CitationX_00_Core.lua` (`CX`) and are referenced by the four panel
  style tables (`SUITE_STYLE`, `CS`, `ST`, `REAL_STYLE`). The panels keep only their geometry.
  See §38.
- `docs/img/panels/*.png` were re-rendered from the actual draw calls.

### EFB removed

Deleted at the user's request because the suite had too many scripts:

- `Scripts/CitationX_EFB.lua` (1302 lines, `CitationXSuite/efb_*` × 21, 6 macros)
- the `efb` hub row (13 → 12 rows) and therefore `CitationXSuite/toggle_efb`
- `Scripts/CitationX_Airports.csv` (484 KB, only the EFB ROUTE page read it)
- `tests/smoke_efb.lua`, `tests/smoke_checklist.lua`
- `docs/img/panels/efb.png`, plus README/SCRIPT_STATUS/AGENTS references

The EFB had passed its harnesses but had never been used in a real flight, so nothing
in-service was lost.

### Validation after both changes

`luac -p` clean; `check_datarefs` 0 problems across 4 scripts; `probe_load_order`
94 bindings, 0 load failures, 0 binding problems; `smoke_mastersuite`, `smoke_hud_toggles`,
`smoke_realism` and `smoke_panel_geometry` (44 checks) pass.

### Drift found while checking the rules

- `AGENTS.md` claimed it and `.opencode/agents/citationx.md` were tracked; both are ignored by
  `.gitignore`. Corrected.
- `AGENTS.md`/`CONTEXT.md` still described the EFB and its tests as live. Corrected.
- `CONTEXT.md` said the DS4 Axis-3 heading knob was the only input and the axis optimizer was
  off; the code has been mouse-wheel-only with the optimizer on since v3.0. Corrected.
- `CONTEXT.md` listed KPCrew's `kpcrew23.lua` / `kppanels.lua` / `kpxbrief.lua` as active; they
  were in `Scripts (Quarantine)/`, so KPCrew was not running and the quarantine popup appeared
  on every load. Resolved the same day: all three load cleanly now, so they were moved to
  `Scripts (disabled)/` and `Scripts (Quarantine)/` is empty (§39).
- `SCRIPT_STATUS.md` called the hub "13-row ... 470 px styling"; 470 is `SUITE_STYLE.x`, not a
  width. Corrected to 12 rows at `x = 470`.

## 38. Shared core: one palette, one set of draw primitives (2026-11-12)

The MA theme change touched four files because every panel carried its own copy of the
palette and of the same five drawing helpers. `Scripts/CitationX_00_Core.lua` now owns both:

- **`CX`** — the palette (`bg`, `bg_alt`, `header_bg`, `btn`, `border`, `hairline`, `track`,
  `title`, `value`, `label`, `sub`, `dim`, `ok`, `warn`, `bad`, `accent`, `footer_bg`,
  `footer_fg`, `mon_bg`, `mon`) plus the `alert` / `header_act` aliases.
- **`cx_*`** — `cx_bar` (two-corner), `cx_bar_w` (left + bottom/top + width, the shells'
  historical order), `cx_font`, `cx_measure`, `cx_text`, `cx_text_right`, `cx_fit`,
  `cx_footer_band`, `cx_footer_button`.

Why it loads first: FlyWithLua loads `Scripts/*.lua` in alphabetical order, and
`CitationX_00_Core.lua` sorts before `CitationX_CabinOps.lua`, so every panel can read `CX`
at load time. The file declares **no datarefs, commands or callbacks**, so it cannot
quarantine a panel.

The panels keep their own geometry tables and their local helper names (`draw_bar`,
`hud_text`, `txt`, `bar`, ...) as one-line wrappers over the core. That preserved every call
site — no drawing code was rewritten — while deleting the duplicated implementations.

Test harnesses now load the core first, mirroring the real load order: `smoke_mastersuite`,
`smoke_hud_toggles`, `smoke_realism` derive the core path from the panel path they are given,
`smoke_panel_geometry` loads it once before the first panel, and `tools/render_panels.lua`
loads it before `CabinOps`. `probe_load_order.lua` needed no change (it sweeps `Scripts/`).

Result: 4 panel scripts + 1 core (126 lines). Validation unchanged: `probe_load_order`
94 bindings, 0 load failures; all four smoke suites pass; geometry 44 checks.

## 39. Quarantine folder cleared; reload CTD is live again (2026-11-12)

### `Scripts (Quarantine)/`

The folder held three KPCrew 2.3-alpha11 scripts (`kpcrew23.lua`, `kppanels.lua`,
`kpxbrief.lua`, all dated 2026-10-21 00:58) plus FlyWithLua's `PlaceHolder.txt`. They were the
only copies on disk, so KPCrew had not been running since the October quarantine.

Cause was stale: the 8 `C750/*Definitions.lua` wrappers from §12 are present, and the three
scripts load in one shared state (`kpcrew23` → `kppanels` → `kpxbrief` alphabetical, 0 load
failures). `kpxbrief` alone still aborts on `activePrefSet`, which is the documented cascade —
it needs `kpcrew23` first, not a bug.

Action: moved all three to `Scripts (disabled)/`. KPCrew stays off, the files are preserved,
and `Scripts (Quarantine)/` now contains only `PlaceHolder.txt`, so FlyWithLua stops logging
`Searching for Lua quarantined script files` and stops showing the quarantine popup.

### The reload crash is back

`Log.txt` on 2026-11-12 14:45 ends with:

```
FlyWithLua: User forced a script reload.
deinitFmodSupport() FmodSounds.size = 22
--=={This application has crashed because of the plugin: FlyWithLua NG+ 2.8.16 ...}==--
```

§28 recorded the fix as installing 2.8.20, but the live `mac_x64/FlyWithLua.xpl` had reverted to
**2.8.16** and was byte-identical to `FlyWithLua.xpl.2.8.16.bak` (both sha256 `5cc54d43…`), so
the FMOD teardown CTD was reachable again: a reload at 2257 succeeded (`FmodSounds.size = 0`)
and the one at 2418 crashed.

**Fixed 2026-11-12:** reinstalled **2.8.20 build Oct 23 2026 21:10:15** from the official
GitHub Actions artifact of `X-Friese/FlyWithLua` run `40024711417`
(`FlyWithLua_NG+_v2.8.20`, `mac_x64/FlyWithLua.xpl`). Universal x86_64/arm64, ad-hoc signed,
sha256 `b14798fb…`. The 2.8.16 binary is kept as `mac_x64/FlyWithLua.xpl.2.8.16.bak`
(sha256 `5cc54d43…`). The `0c3c0537…` hash recorded in §28 was a different lipo of the same
version, not the artifact. Reloading should be safe again; verify the first reload in-sim.

## 40. Seven more QRH failures + doc drift audit (2026-11-14)

Requested as "explore more failure like flap fails". The Failure Trainer grew from 7 to
**14 scenarios**, all built from the aircraft's own datarefs/commands, never invented:

| Scenario | Injection | Mandatory self-checks |
| --- | --- | --- |
| FLAP ACTUATOR | `rel_flap_act` = 6 via XPLM | flap lever 15, IAS < 200 |
| LANDING GEAR INDICATION | `rel_gear_ind` = 6 | gear handle down, IAS < 210 |
| HYDRAULIC B PUMP | `laminar/CitX/hydraulics/cmd_unload_pump_B_toggle` | aux pump on, pump B unload, antiskid norm |
| APU FAIL TO START | `rel_apu` = 6 | APU master/starter/generator off, external power on |
| PITOT / STATIC BLOCKAGE | `rel_pitot` = 6 | both pitot heats on |
| ELEVATOR TRIM RUNAWAY | `rel_elv_trim_run` = 6 | autopilot disconnected |
| CABIN DECOMPRESSION | `rel_depres_slow` = 6 | passenger O2 on, pressurization manual, cabin alt < 10 000 ft, aircraft < 10 000 ft |

Implementation notes:

- **`rel_flap_act` is not bound here.** `CitationX_Realism.lua` already owns it writable for
  overspeed damage, and two writable bindings quarantine the later script. The trainer resolves
  the ref with `XPLMFindDataRef` and writes it with `XPLMSetDatai` (`ft_fail_lazy`), the same
  pattern Realism uses for the load-shed switch. `probe_load_order` stays at 0 duplicate
  bindings.
- All other failure enums are fresh writable bindings, checked absent from the other scripts:
  `rel_apu`, `rel_gear_ind`, `rel_pitot`, `rel_elv_trim_run`, `rel_depres_slow`.
- New CitX state refs read lazily in the frame poll: `flaps_slats/handle_ratio`,
  `ice/pitot_static_left|right`, `hydraulics/unload_pump_B`, `APU/starter_switch`,
  `oxygen/pass_oxy`, `pressurization/manual`.
- New core state bindings: indicated airspeed, elevation, `autopilot_on`, cabin altitude,
  `gear_handle_down`.
- `qrh_scenarios()` is a read-only accessor for the harnesses. The geometry test now injects,
  renders, measures and clears **every** scenario (117 checks).

**Drift found and fixed during this pass:**

- `CONTROLLER.md` still documented the removed 2026-10-30/31 input layers (right-stick Axis-3
  heading knob, mouse thumb-button ALT SEL, the whole Ctrl+Shift/Ctrl+Opt keyboard map) and
  contradicted itself in the first paragraph. Rewritten for v3.0: mouse wheel only, native
  X-Plane profiles, no keystroke layer.
- `CONTEXT.md` said 94 bindings, 19 callout WAVs and 4 suite scripts; the tree has 104 bindings,
  22 WAVs, 5 tracked Lua files including `CitationX_00_Core.lua`, and 14 QRH scenarios.
- The "Not yet verified in-sim" status claimed no clean load since 2026-10-26. `Log.txt` shows a
  clean 2026-11-13 load on 2.8.20 with 22 callouts and no `FlyWithLua Error`.
- `SCRIPT_STATUS.md` reproduced the DataRefs path as `../../Resources/plugins/DataRefs.txt`
  from the repo root, which resolves to `Resources/Resources/plugins/...`; the working path is
  `../DataRefs.txt`.
- `AGENTS.md` omitted `tests/probe_kpcrew_run.lua` from the tracked scope and did not list the
  shared `CX` / `cx_*` and QRH `qrh_*` prefixes in rule 5. Corrected.
- `docs/img/panels/*.png` were re-rendered from the current draw calls, so the QRH screenshot
  shows the 14-row scenario list instead of the old seven.

Validation: `luac -p` clean; `check_datarefs` 0 problems (21 declarations in the trainer,
104 bindings total); `probe_load_order` 104 bindings, 0 load failures, 0 binding problems;
`smoke_panel_geometry` 117 checks pass; MasterSuite, HUD-toggle and Realism smoke tests pass;
`check_kpcrew_modules C750` 393 require sites, 0 missing.

## 41. MD-80 adaptation — explored, deferred (2026-11-14)

Asked whether the Citation X failure work could be adapted to the MD-80. The reconnaissance was
done, then the user answered **"later"** to both scope and repo questions. **No MD-80 code,
tests or docs were added; nothing in `Scripts/` changed.**

### What was found

- The default MD-82 (`Aircraft/Laminar Research/McDonnell Douglas MD-82`, ICAO `MD82`) ships a
  full Laminar xLua package: `md80_electrical`, `md80_bleedair`, `md80_apu`,
  `md80_flgt_controls`, `md80_EOAP`, `md80_ice`, `md80_ignition`, `md80_autopilot`,
  `md80_switches`, `md80_TOcomputer`, PFD/ND, GPWS, WXR and sound.
- It registers ~97 commands under `laminar/md82cmd/...` (mostly lights, radios, autopilot,
  electrical cross-ties, bleed-air valves and ice) and ~80 custom datarefs under
  `laminar/md82/...` (switch positions, needles, FMA/EOAP text, flap/gear/speedbrake handles).
- Most physical systems are **stock X-Plane**, not custom: fire handles
  (`sim/cockpit2/engine/actuators/fire_extinguisher_on`), fuel pumps
  (`sim/fuel/fuel_tank_pump_*`), generators/batteries/APU (`sim/electrical/...`), starter
  engagement (`sim/starters/engage_starter_1/2`), pitot/wing/window heat (`sim/ice/...`),
  electric hydraulic pump (`sim/cockpit2/switches/electric_hydraulic_pump_on`), flaps
  (`sim/cockpit2/controls/flap_ratio`) and gear (`sim/cockpit2/controls/gear_handle_down`).
  This makes the failure-enum + self-checking-QRH pattern used by the Citation X trainer
  directly viable.
- The bundled `X-Plane MD-82 Pilot Operating Manual.pdf` covers normal procedures and the
  checklist (`clist.txt`, 16 phases from cockpit preparation to shutdown). It has **no
  emergency/QRH section**, so MD-80 failure procedures must be written from standard MD-80
  practice rather than copied from that PDF.
- There are several MD-82 copies under `Aircraft/Laminar Research/` (`MD-82`, `MD-82 Mod`,
  `MD-82 ENC`, the 4K overhaul). A script keyed on `PLANE_ICAO == "MD82"` works with all of
  them, so no copy needs to be chosen up front.
- Shared-state naming: the Citation X trainer already owns `TRAINER_CONFIG`, `ST`, `SCENARIOS`
  and `qrh_*`. An MD-80 script must use a separate prefix (`MD80_CONFIG`, `MD80_ST`,
  `MD80_SCENARIOS`, `md80_*`) or it will overwrite the C750 trainer when both are loaded.
  It can read `CX` / `cx_*` from `CitationX_00_Core.lua` only if that core is guaranteed to
  load first; a standalone palette is safer if the MD-80 script must also work outside this
  suite.

### Open decisions (deferred)

1. **Scope:** QRH failure trainer only (recommended), trainer + audio callouts, or a full
   hub/realism/cabin suite port.
2. **Repo:** add `Scripts/MD80_FailureTrainer.lua` to this repo (whitelist it in `.gitignore`,
   document it as the MD-80 companion), keep it live but untracked, or create a separate
   `md80-suite` repository.

Nothing below the two decisions was started; do not treat the MD-80 as supported until a
script exists and `probe_load_order.lua` has loaded it in the shared state.

## 42. Flight instructor — 12 graded lessons (2026-11-14)

Asked for "a flight instructor so I can genuinely learn to fly it": graded in-sim lessons
plus a written curriculum. Scope was confirmed as **panel + syllabus**, home region **SoCal**
(KLAX, KSAN, local fields). The mission generator stays deleted; this is not a mission
system. The instructor can reposition the aeroplane, but only when the pilot presses
`SET ME UP`.

### Files

- `Scripts/CitationX_FlightInstructor.lua` — the panel and the syllabus (12 lessons, 4
  sections, 66 graded items).
- `tests/smoke_instructor.lua` — drives the whole state machine, a 100% ILS, a bad run, the
  progress file, the QRH failure lifecycle and the panel.
- `docs/FLIGHT_TRAINING.md` — ground school, limitations, speeds, the 12 lesson plans, SoCal
  fields and a ten-flight study plan.
- `Scripts/CitationX_InstructorWatch.lua` — diagnostic: while the instructor panel is open,
  writes `CitationX_InstructorWatch.csv` at 1 Hz (position, local coords, config, SETUP
  result/target, jump markers). Not a panel and not part of the suite; delete when done.
- Edits to `CitationX_FailureTrainer.lua` (`qrh_is_complete`, `qrh_active_key`),
  `CitationX_MasterSuite.lua` (hub row), `tests/smoke_hud_toggles.lua` (13 rows),
  `tests/smoke_panel_geometry.lua` (instructor in all four states).

### Design decisions

- **SET ME UP.** The brief has a setup button that places and configures the aeroplane:
  threshold, 3/5/10 NM final, downwind or FL350, with gear/flaps/throttle/autopilot/NAV1.
  It also trims fuel and payload to a lesson weight (24,000 lb departure, 26,000 lb landing,
  28,000 lb cruise) so the default full-fuel C750 stops tripping the realism pack's
  OVERWEIGHT callout.
  Threshold coordinates and true headings come from X-Plane's own `apt.dat`, and the move
  is a delta on the writable `local_x/z/y` doubles, so it works without teleporting via a
  read-only lat/lon. It refuses beyond 40 NM (`setup_max_nm`) rather than tear the scenery.
  Weather is deliberately not changed; the manual Flight Configuration route still works
  (`START` does not move anything).
- **Readable status.** The brief shows the actual weight and the Vref/VR/V2 the panel will
  grade, a two-line TECHNIQUE note per lesson and the last SETUP result. The flying panel
  adds a status line (gear/flap/autopilot/NAV signal/items met), the menu shows the average
  and how many lessons are flown, and the debrief shows the best score.
- **One state machine.** `MENU → BRIEF → FLYING → DEBRIEF`. `fi_start` refuses if
  `PLANE_ICAO ~= "C750"`; `fi_menu` clears any injected failure; `fi_brief` resets the run
  but does not arm.
- **Visible at load, but only in the C750.** The panel starts on screen (bottom-right, next
  to the realism panel and hub) so the lesson list is one glance away; on any other aircraft
  it is not drawn at all, and `fi_frame` abandons a running lesson rather than keep grading.
  Hiding it via the footer or the hub abandons the run and clears the instructor's own
  failure; reopening shows the list.
- **Grading model.** Every criterion is `check(v, s)` against a snapshot of the sim's own
  datarefs, and is awarded only after being continuously true for `hold` seconds (0.6
  default, 1.5–2 s for speed/attitude/path items). This is the QRH trainer's "switch held"
  idea applied to flying. A single-frame spike cannot score.
- **Speed targets from weight.** `fi_vref_lb` interpolates the AFM simplified landing table
  (23,000 lb/108 → 31,800 lb/132), `fi_tko_speeds` picks the AFM flaps-15 band (23–27k
  114/116/129 … 33–35.7k 133/134/137). `fi_reset_run` reads `fi_weight_kg`, so a heavy
  aeroplane gets higher targets; a cold-and-dark default of 24,000 lb keeps the first brief
  sensible.
- **Failure lifecycle is shared, not duplicated.** `engfail_tkof`, `noflap` and
  `decompression` call `qrh_inject_by_key` and grade `qrh_is_complete()`. Leaving a lesson
  calls `qrh_clear()`. Only the instructor's own injection is cleared — a failure the pilot
  set by hand is left alone.
- **Progress** is `CitationX_TrainingProgress.txt` next to the scripts, one `key=percent`
  line per lesson, loaded at start-up. This is the only file the instructor writes.
- **Exposed read-only helpers.** `fi_lessons`, `fi_section_list`, `fi_state`, `fi_best`,
  `fi_snapshot`, `fi_panel_height` exist for the harnesses (the geometry test needs the
  height to click the footer). They follow the `fi_` prefix; nothing else is added to the
  shared namespace.
- **`fi_*` globals.** All dataref names and state are prefixed, so the localStorage-style
  single Lua state stays collision-free.

### Accuracy corrections made during the build

- The crosswind lesson originally taught a wing-low sideslip. The Operating Manual is
  explicit that this wing **must not** be flown wing-down: crab with wings level, rudder to
  align, land in a slight crab. The lesson was rewritten to grade wings-level-in-flare and
  alignment, and the brief now quotes the real numbers (21 kt demonstrated, not limiting;
  10 kt with manual controls).
- The "no-flap" lesson is really a **flaps 15** landing: the QRH flap-actuator procedure
  says flap lever 15 and the AFM single-engine/flap-failure technique is flaps 15 maximum.
  Renamed to "FLAPS 15 LANDING (JAM)", retargeted to Vref+10…+25 (the AFM flaps-15 table is
  the authority; full-flap Vref+15 is the training approximation).
- The single-engine ILS was grading **full flaps** and Vref+10. The book is flaps 15 maximum,
  Vref(flaps 15)+10 minimum until landing assured. Retargeted: flaps 15 + gear by 1,000 ft,
  and speed graded as a floor (not below Vref+10).
- The go-around rotation is **+7.5°** per the Operating Manual, not +10°; label, brief and
  check updated.
- Takeoff V1/VR/V2 were checked against the AFM simplified-criteria table (rendered from the
  PDF to an image, because the table is a scan): 23–27k 114/116/129, 27–30k 116/119/127,
  30–33k 125/128/132, 33–35.7k 133/134/137. The V2 dip is in the book.
- Vref/Vapp were checked against the simplified landing table (108/110/115/121/126/132 and
  +5). Vfe/Vle/Mmo/Vmo, the 500 ft speedbrake floor, the 190 KIAS VENR and the autopilot
  minimum-use heights all come from AFM Section II.

### Bugs found and fixed

- `is_c750` in `CitationX_FailureTrainer.lua` and `inst_is_c750` in the instructor were
  locals set `false` and only refreshed inside their `do_every_frame` callbacks. Any
  injection or lesson start before the first frame got "C750 ONLY" and did nothing. Both are
  now initialised from `PLANE_ICAO` at load and still refreshed every frame.
- `fi_start` had the same first-frame dependency and is covered by the same fix.
- `fi_snapshot` and `fi_panel_height` were locals; they were promoted to read-only globals
  because the harnesses need to grade a cold airframe without a frame loop and to click the
  footer without duplicating the layout maths.

### Validation

- `luac -p Scripts/*.lua` clean.
- `check_datarefs`: 134 declarations across the five panel scripts and the watcher (instructor 39, watcher 9),
  0 problems.
- `probe_load_order`: 11 scripts, 152 bindings, 0 load failures, 0 binding problems.
- `check_kpcrew_modules C750`: 0 missing.
- `smoke_instructor`: all pass (syllabus shape, cold-airframe safety, ILS 100%, bad run
  < 50%, progress file, QRH injection/clear, four panel states, click/drag).
- `smoke_panel_geometry`: 221 checks pass, including the instructor menu/brief/flying/debrief
  and the 17-row menu at 1280×720.
- `smoke_hud_toggles`: 13 rows pass.
- MasterSuite, Realism smoke tests unchanged and passing.

### Where we stopped (2026-11-15) — next session starts here

First in-sim feedback: **SET ME UP did not visibly work**; the user suspected an overload.
`Log.txt` confirms 35,733 lb and `CitationX Realism: CALLOUT OVERWEIGHT`, which is real but
does **not** explain a failure to move. A later test on `pattern` left the aeroplane
**upside down and nose down**, so the placement path was changed from XPLM classic writes to
`get()`/`set()` with the sim paused, `P/Q/R` zeroed and the gear legs forced down. Changes
committed but not yet confirmed on screen:

1. **Lesson weight.** `fi_set_weight` holds the current empty weight (`m_total - m_fuel -
   m_fixed`) and writes `m_fuel1/2/3` (0.461/0.270/0.270 of the tank total) and `m_fixed`
   to hit 24,000 lb (runway), 26,000 lb (landing/approach) or 28,000 lb (cruise).
   `fi_start(key, weight_lb)` passes that target into `fi_reset_run`, so the brief/flying
   speeds match even before the sim recomputes `m_total`.
2. **Runway height.** A threshold-elevation guess left the jet ~10 ft above KLAX and it
   fell onto the gear ("simple start: 10 feet in the air, falls down and is broken").
   Runway setups now place at +100 ft, then `fi_frame` subtracts the measured `y_agl` on
   the next frame and zeroes the local velocities; it starts on the wheels.
3. **Watcher.** `Scripts/CitationX_InstructorWatch.lua` writes
   `Scripts/CitationX_InstructorWatch.csv` at 1 Hz while the instructor panel is open:
   `sim_t, lat, lon, elev_ft, agl_ft, local_x/y/z, psi, ias, gs, gear, flap, ap, nav1,
   state, setup, target, note, weight_lb, payload_lb, fuel_lb, theta, phi, vx, vy, vz,
   onground`.
   `note` gets `JUMP <nm>` when the position moves >0.2 NM, `STATE n>m` and
   `SETUP-CHANGED`. It was quarantined twice: first because it called `XPLMGetDatad` at
   load, then because it used `do_every_second`, which is not a documented FlyWithLua
   function. It now uses `do_often` (once per second), binds only read-only datarefs and
   reads the instructor's `fi_*` globals.

**First actions next session:**

0. **Reset the flight first** (Flight Configuration → load the C750 again, or reload the
   aircraft). The current session may still be the inverted wreck; moving a wreck just moves
   the wreck.
1. Reload Lua scripts (FlyWithLua → *Reload all Lua script files*), confirm the instructor
   and `CitationX_InstructorWatch.lua` both load (the watcher was quarantined twice before
   the `do_often` fix), and press `SET ME UP` on **ILS PRECISION APPROACH**.
2. Check `Log.txt` for `FlyWithLua Error` / `Moved Bad Script` and confirm the watcher and
   instructor loaded.
3. Read `Scripts/CitationX_InstructorWatch.csv`:
   * no rows → the instructor panel is not enabled or the watcher did not load;
   * rows with `setup=NOT RUN` → the button was not pressed / state not FLYING;
   * `setup=FAILED - …` → the exact Lua error is in the column;
   * `setup=PLACED - KLAX_25L` plus a `JUMP` note → placement ran; compare `lat/lon` to the
     `target` column and check `weight_lb ≈ 26000`;
   * `JUMP` present but the aeroplane is mirrored about the field → the local **Z sign**
     (`local_z -= dNorth`) is wrong; flip it;
   * placement absent/no jump but `PLACED` → the `get()`/`set()` path is not landing;
     check the exact column values before changing it again. Attitude `theta/phi` and
     velocity `vx/vy/vz` are now logged precisely because the first attempt ended inverted.
4. If weight did not change, check that `m_fuel1/2/3` and `m_fixed` are writable in this
   build (152 bindings, 0 duplicate-writable problems) and that `m_fuel_total` is non-zero
   when the setup runs.
5. Once SET ME UP is confirmed, remove the watcher (`Scripts/CitationX_InstructorWatch.lua`
   and its CSV) or set `WATCH_CONFIG.enabled = false`, then re-run the full validation and
   commit.

**Do not assume the placement maths is wrong yet** — the watcher exists to distinguish
"button never ran", "Lua error", "moved but wrong place" and "weight unchanged" before
changing code.
