# Citation X Suite for FlyWithLua (X-Plane 12)

The FlyWithLua NG+ suite for the Laminar Research Cessna Citation X (C750): one
ImGui Control Center that opens every other panel, a Zibo-style advisory EFB tablet, a
flight-instructor syllabus with twelve graded lessons, and a standalone landing-performance
scorer.

> ⚠️ **WORK IN PROGRESS** — v3.0 is being verified in-sim. What has never been seen in
> X-Plane yet: the Neo Grotesque ImGui Control Center (2026-11-22), the restored AviTab
> cockpit screen (2026-10-31), the advisory EFB tablet (2026-12-01), callout timing in flight,
> the 16-row black realism panel, the expanded 14-scenario QRH trainer, the 12-lesson flight
> instructor, and the 8K dark cockpit textures under the simulator's texture cap.
> Every script passes the offline harnesses (see *Development and validation*); the
> remaining items are recorded in `CONTEXT.md`.

**Version 3.0 has no keyboard layer.** The suite reads exactly one pilot input — the mouse
wheel — and everything else is a panel, a diagnostic or a command you can bind yourself.

## Screenshots

### The panels

Historical renders of the old Helvetica panels are kept below for reference. Since 2026-11-22
every suite panel is an **ImGui floating window** in regular Neo Grotesque with square corners
and a neutral dark palette, so these offline draw-call images no longer match the live UI. All
panels are hidden at load; only the Control Center is visible. There is no telemetry HUD —
airspeed, altitude, heading, Mach, G, fuel flow, electrics, fuel and anti-ice stay on the
aircraft's own PFD, EICAS and synoptics. The one flight-data surface is the pilot-requested
fighter **Head-Up Display** (`CitationX_03_HUD.lua`), which projects the approach/attitude
symbology onto the windshield the way a fighter combiner does.

| Old load view (historical) | Old hub (historical) | Old realism panel (historical) |
| --- | --- | --- |
| [![load](docs/img/panels/load.png)](docs/img/panels/load.png) | [![hub](docs/img/panels/hub.png)](docs/img/panels/hub.png) | [![realism](docs/img/panels/realism.png)](docs/img/panels/realism.png) |

| Cabin ops | QRH trainer | Flight instructor |
| --- | --- | --- |
| [![cabin](docs/img/panels/cabin.png)](docs/img/panels/cabin.png) | [![qrh](docs/img/panels/qrh.png)](docs/img/panels/qrh.png) | [![instructor](docs/img/panels/instructor.png)](docs/img/panels/instructor.png) |

| Flight instructor — ILS brief |
| --- |
| [![instructor brief](docs/img/panels/instructor_brief.png)](docs/img/panels/instructor_brief.png) |

### Upscaled cockpit textures (work in progress)

The cockpit panel was shipped only as a compressed 4K DXT1 texture; the 8K Cascade 3 panel
was on disk but unused. The panel is now an **8192² PNG** (X-Plane's cockpit-object texture is
exempt from compression) with an 8192² DXT5 fallback, and the interior atlases run 8192² /
4096². Before/after pairs:

| Stock (4K DXT1) | Upscaled (8K, current) |
| --- | --- |
| [![stock](docs/img/textures/panel_full_stock.png)](docs/img/textures/panel_full_stock.png) | [![dark](docs/img/textures/panel_full_dark.png)](docs/img/textures/panel_full_dark.png) |
| [![gear stock](docs/img/textures/panel_gear_stock.png)](docs/img/textures/panel_gear_stock.png) | [![gear dark](docs/img/textures/panel_gear_dark.png)](docs/img/textures/panel_gear_dark.png) |
| [![overall stock](docs/img/textures/int_overall_stock.png)](docs/img/textures/int_overall_stock.png) | [![overall new](docs/img/textures/int_overall_new.png)](docs/img/textures/int_overall_new.png) |
| [![cabin stock](docs/img/textures/int_cabin_stock.png)](docs/img/textures/int_cabin_stock.png) | [![cabin new](docs/img/textures/int_cabin_new.png)](docs/img/textures/int_cabin_new.png) |
| [![seat stock](docs/img/textures/seat_crop_stock.png)](docs/img/textures/seat_crop_stock.png) | [![seat new](docs/img/textures/seat_crop_new.png)](docs/img/textures/seat_crop_new.png) |

The dark panel is a deliberate finish change, not just a resolution upgrade; the light 8K
transplant is backed up. **The textures themselves live in the aircraft mod**
(`Aircraft/Cessna Citation X_mods/`), outside this repo — the images above are captures.

## Scripts

| File | Purpose |
| --- | --- |
| `Scripts/CitationX_00_Core.lua` | Shared core, loaded first: the MA dark palette (`CX`) and the `cx_*` bar/text/fit/footer helpers for the remaining toast/diagnostic draw calls. No datarefs, commands or callbacks. |
| `Scripts/CitationX_00_ImGuiKit.lua` | Shared ImGui kit, loaded second: the `CXUI` palette and `cxui_*` primitives. Square corners, regular Neo Grotesque only, black field / white ink / grey hairlines, neon orange as the primary accent, and green/amber/red only as states. It also owns the safe window lifecycle: builders are dispatched through the kit, visibility changes made from inside a builder are deferred, and stale window handles are dropped on native close. No datarefs, commands or callbacks of its own. |
| `Scripts/CitationX_01_ControlCenter.lua` | ImGui Control Center: the one surface shown at load. Rows open or close the hub, realism, cabin, QRH, EFB, instructor and landing-report panels; SHOW ALL / HIDE ALL, the axis monitor and two shortcuts sit below. Uses the existing `SUITE_MODULES` mapping, binds no datarefs, and hides itself off the C750. |
| `Scripts/CitationX_02_EFB.lua` | Zibo-style advisory EFB tablet: an app launcher with PERFORMANCE, CHECKLIST, ROUTE, FUEL, NOTES and AVITAB pages. It is a planning surface only — no telemetry HUD, no airspeed/altitude/EICAS readback and no duplicate aircraft-system annunciators. The AVITAB page forwards to the same `citationx_avitab_*` commands the hub uses. No datarefs are bound here. |
| `Scripts/CitationX_03_HUD.lua` | The fighter **Head-Up Display**: a green collimated combiner overlay over the windshield, drawn in screen space from the camera's own attitude. Horizon and a -80…+80° flight-path-conformal pitch ladder, flight-path marker, airspeed/altitude boxes with tapes, magnetic heading tape, bank scale, G/Mach/radio-altitude/VSI and ILS localizer/glideslope. The symbols are clipped to a **real 3D combiner pane** installed in the aircraft (`objects/HUD/hud_glass.obj`, attached as `_obja/28` by `tools/hud_glass.py`), so the glass parallaxes as you move your head. Only on the C750, only in cockpit views near the nose. Toggle, brightness and declutter from the hub or `CitationXSuite/hud_*`. X-Plane's own HUD overlay (`sim/HUD/power_toggle`) stays separately available as `CitationXSuite/sim_hud_toggle`. |
| `Scripts/CitationX_MasterSuite.lua` | The hub. Axis optimizer (pitch/roll and rudder deadzone, expo and frame-rate-independent lag, so a short-throw gamepad stick flies like a yoke), 1 Hz flight recorder CSV, simulated bleed-air/pressurization emergency, opt-in axis monitor, aircraft texture cycler (X-Plane's own next/previous livery), AviTab app shortcuts, and the ImGui hub window (CONTROL / FLOWS tabs plus the dark AXIS MONITOR section). The thumbwheel moves the heading bug and wheel 2 moves ALT SEL; the main wheel stays with X-Plane's view zoom. Taxi and landing lights are published as commands. No keystrokes, no button map, no telemetry HUD. |
| `Scripts/CitationX_FailureTrainer.lua` | 14 QRH-style failure scenarios (engine fire, generator trip, bleed air, boost pump, flameout, APU fire, hydraulic A/B, flap actuator, gear indication, APU fail-to-start, pitot/static, trim runaway, cabin decompression) with checklists that self-check against the aircraft's own datarefs. |
| `Scripts/CitationX_FlightInstructor.lua` | 12 graded lessons in four sections (departure, pattern & landing, instrument, emergency), each with a written brief and a sim setup, graded against the sim's own datarefs and held for a moment so a lucky frame does not score. Speeds from actual weight; best score per lesson in `CitationX_TrainingProgress.txt`; three lessons inject their own failure through the QRH trainer. Written syllabus: [`docs/FLIGHT_TRAINING.md`](docs/FLIGHT_TRAINING.md). |
| `Scripts/CitationX_CabinOps.lua` | Boarding / ground-power / cabin-lights flow with a clickable panel, passenger progress and automatic phase handling. |
| `Scripts/CitationX_Realism.lua` | Realism pack: one MA-dark panel of LEDs and bar gauges (trim band, fuel balance, weight against MTOW/MLW, crosswind against the demonstrated limit, brake energy, bus voltage) with clickable toggles. Behind it: audio callouts (V1, rotate, positive rate, gear up/down, 1000/500/100, minimums, stable/unstable, fuel imbalance, crosswind, overweight) on FlyWithLua's FMOD master bus; flight-controls check; takeoff trim/flap gate; fuel-balance monitor; MTOW/MLW limits; electrical load manager that drives the aircraft's own LOAD SHED switch; brake-energy monitor that runs the brake fan; Vmo/Mmo overspeed, takeoff-config, flap/gear overspeed, anti-ice-off, icing, cabin-altitude and crosswind advisories (each also raises a 2 s toast); sustained flap overspeed tears off one flap (default right, `flap_damage_side`) and fails the actuator, sustained gear overspeed fails the gear actuator (`rel_gear_act`), repairable with `CitationXRealism/repair`. |
| `Scripts/LandingPerformance.lua` | Standalone landing scoring and debrief card (third-party, untracked in git). |

## Control panel

**One panel is on screen at load: the ImGui Control Center.** Its rows open the hub, realism,
cabin, QRH, EFB tablet, instructor and landing-report panels; SHOW ALL / HIDE ALL work on those
seven. The EFB opens at its app launcher and can be sent straight to a page with
`CitationXSuite/efb_apps`, `efb_perf`, `efb_check`, `efb_route`, `efb_fuel`, `efb_notes` or
`efb_avitab`. Reopen the Control Center with `CitationXSuite/control_center` or the FlyWithLua
macro *Citation X Control Center: show* if you close it.

The suite registers no keystroke handler and no controller-button map, so every key and every
button belongs to X-Plane's own profiles. It reads exactly one pilot input — the mouse wheel —
and only to move the two autopilot selectors:

| Mouse | Action |
| --- | --- |
| main wheel (wheel 0) | view zoom — the suite leaves it to X-Plane |
| thumbwheel (wheel 1) | heading bug, 10° per notch |
| wheel 2 | ALT SEL, 100 ft per notch |
| middle click | *bind `CitationXSuite/taxi_light_toggle` in your mouse driver* |
| gesture | *bind `CitationXSuite/landing_lights_toggle` in your mouse driver* |

X-Plane reports which wheel moved in `MOUSE_WHEEL_NUMBER`; if your mouse enumerates them the
other way round run `CitationXSuite/wheel_map_swap`, and `CitationXSuite/wheel_report` logs what
the last notch reported. The **WHEEL = ALT SEL** row switches the ALT SEL wheel off (the
thumbwheel heading bug stays); the main wheel is always X-Plane's view zoom.

FlyWithLua cannot see individual mouse buttons, so middle click and gestures cannot be captured
by the suite. Both actions exist as real X-Plane commands — point the mouse driver (Logi
Options+, SteerMouse, …) at `CitationXSuite/taxi_light_toggle` and
`CitationXSuite/landing_lights_toggle`, or bind them to any controller button in X-Plane. If
your driver can only send a keystroke, bind that keystroke **in X-Plane** to the command; the
suite never reads a key.

All suite panels share one look: **Neo Grotesque REGULAR** (no bold faces), **square corners**,
a dark undecorated window with the suite's own header bar (title, drag, close) and grouped rows, plus neutral state pills — green for ON, blue for
ACTIVE, grey for off. There is no orange accent anywhere. The font lives in `Custom_Fonts/`
and is registered through `fwl_prefs.ini` (`CCBody`, `CCSmall`, plus `UseCustomFonts = 1` so
the standalone landing-report window matches). FlyWithLua reloads the font atlas when you
reload all Lua scripts. The shared palette and primitives are in
`Scripts/CitationX_00_ImGuiKit.lua`; ImGui handles dragging and clicking for every panel.

The hub lists every subsystem with a live state. Click a row to toggle it. The same toggles
are available as X-Plane commands (`CitationXSuite/toggle_<key>`) and as FlyWithLua macro
menu entries. Its realism row switches the **panel**, not the background pack.

The MasterSuite panel is the only surface *it* draws. It has no telemetry panel and no C750
systems readback: the aircraft's PFD, EICAS and synoptics already show airspeed, altitude,
heading, Mach, G, fuel flow, electrics, fuel and anti-ice, so duplicating them on screen adds
nothing. The separate fighter Head-Up Display is a flight instrument, not a panel — see
**Head-Up Display** below.

| Row | Key | What it toggles |
| --- | --- | --- |
| CONTROL PANEL | `status` | This panel itself |
| AXIS OPTIMIZER | `axis` | Custom pitch/roll response curve |
| FLIGHT RECORDER | `log` | 1 Hz CSV recorder |
| EMERGENCY GEN | `emerg` | Bleed-air / pressurization emergency triggers |
| AXIS MONITOR | `axmon` | Raw axis overlay |
| AIRCRAFT TEXTURE | `texture` | Next installed livery (X-Plane reloads the art) |
| WHEEL = ALT SEL | `wheel` | Mouse wheel drives the altitude selector |
| AVITAB CHARTS | `avitab` | Opens AviTab's charts app |
| CABIN OPS | `cabin` | `CitationX_CabinOps` panel |
| QRH TRAINER | `qrh` | `CitationX_FailureTrainer` panel |
| FLIGHT INSTRUCTOR | `instructor` | `CitationX_FlightInstructor` lesson panel |
| LANDING PERF | `landperf` | `LandingPerformance` result card |
| REALISM PANEL | `realism` | `CitationX_Realism` panel (the pack stays armed) |

The sibling rows are nil-guarded: if that script is not installed the row shows
`ABSENT` and clicking it does nothing.

## Head-Up Display

The suite ships the HUD the pilot asked for on 2026-12-03: a **fighter-style head-up display**,
not a panel. `Scripts/CitationX_03_HUD.lua` draws a green combiner over the windshield and
projects the horizon, pitch ladder and flight-path marker conformally from the camera's own
attitude, so they track the real world instead of sitting flat on the glass. It is on at load
for the C750 and hides itself in external views and whenever the view is more than 30° off the
nose.

Symbology: horizon + ±80° pitch ladder, flight-path marker, speed and altitude tapes with
selected-altitude bug, magnetic heading tape with heading bug, bank scale, AoA/on-speed bracket,
AP/AT mode annunciators, wind, master caution/warning, G/Mach/radio-altitude/VSI and ILS
localizer/glideslope. Three declutter modes: **FULL**, **MIN** and **APPROACH** (ILS-focused).
Brightness auto-dims at night, and a **HUD TEST** page lights every element (ILS zeroed) for
alignment.

The hub's **HEAD-UP DISPLAY** block holds every control:

| Control | Command | Macro |
| --- | --- | --- |
| HUD SHOW / HIDE | `CitationXSuite/hud_toggle` (`hud_on`, `hud_off`) | `CitationX Suite: Head-Up Display (fighter)` |
| Brightness ±10 % | `CitationXSuite/hud_brighter` / `hud_dimmer` | `HUD brighter` / `HUD dimmer` |
| Declutter FULL / MIN / APPROACH | `CitationXSuite/hud_declutter` | `HUD declutter` |
| Symbology test page | `CitationXSuite/hud_test` | `HUD test page` |
| X-Plane's own HUD overlay | `CitationXSuite/sim_hud_toggle` | `sim HUD overlay` |

The overlay is clipped to the combiner so it never spills onto the panel or canopy. It binds
only stock read-only sim datarefs; no aircraft dataref or command is invented. The sim's own
HUD (`sim/HUD/power_toggle`) is a view overlay that only draws in X-Plane's "forward with HUD"
view, so it is kept as a separate convenience, not as the pilot's HUD.

Tuning lives in `CHUD_CONFIG` (combiner size, mount angle, ladder span, tape scale, brightness,
declutter); `CHUD_STYLE` holds the green palette. `tests/smoke_hud.lua` checks the registration,
the conformal horizon, the bank rotation, the gating and the controls.

### The 3D combiner

The glass the symbology sits on is a real object in the cockpit, not a painted rectangle:
`tools/hud_glass.py` writes `objects/HUD/hud_glass.obj` (one 170 × 185 mm `BLEND_GLASS` pane,
tilted 14° back, with a metal bezel texture) and attaches it to the aircraft as `_obja/28`. The
Lua HUD projects that pane's four corners from the aircraft's own frame and clips the symbols to
the projected quad, so the combiner slides across the symbology when you lean — the symbology
stays fixed in the world, exactly like a HUD at infinity.

```sh
python3 tools/hud_glass.py            # build + attach (ACF backed up once)
python3 tools/hud_glass.py --remove   # detach the object
```

The mount numbers (`mount_x/y/z/w/h/tilt`) exist in both `CHUD_CONFIG` and the tool and must
match. A Developer → Reload Aircraft is required for the pane to appear; a Lua reload only
reloads the symbology. With `CHUD_CONFIG.physical = true` the overlay draws only a hairline on
the pane, so a missing object still leaves a visible combiner edge.

## Flight training

`CitationX_FlightInstructor.lua` turns the suite into a graded course: twelve lessons in
four sections — normal takeoff, rejected takeoff, engine failure at 400 ft, visual pattern,
visual approach, crosswind, flaps-15 jam, ILS, RNAV, single-engine ILS, go-around and
emergency descent.

* Pick a lesson from the panel, read the brief, then press `SET ME UP` to be placed and
  configured on the runway, final, downwind or cruise altitude — including a lesson weight
  (24,000 lb departure, 26,000 lb landing) so a full-fuel jet is not over MLW — or `START`
  if you set the scenario up yourself.
* The brief shows the computed weight and Vref/VR/V2, the graded items, two lines of
  technique, and whether the setup has been run; the flying panel adds a live status line
  (gear, flap, autopilot, NAV signal, items met).
* Each item is checked against the sim's own datarefs and only awarded after it has been
  held for a moment, so a single lucky frame does not score.
* Vref, VR and V2 come from the aeroplane's actual weight, so a heavy jet gets higher
  targets.
* The best score per lesson is kept in `CitationX_TrainingProgress.txt`.
* Three lessons inject their own failure through the QRH trainer, so the checklist and the
  lesson work on the same aeroplane.

The written syllabus — limitations, speeds, the normal profile, all twelve lesson plans, a
SoCal practice-field table and a ten-flight study plan — is
[`docs/FLIGHT_TRAINING.md`](docs/FLIGHT_TRAINING.md).

### AviTab

[AviTab](https://github.com/fpw/avitab) 0.7.1 is installed in
`Resources/plugins/AviTab/`. The suite only forwards to AviTab's own API — it never draws or
replaces it:

| Command | Effect |
| --- | --- |
| `CitationXSuite/avitab_charts` | AviTab → Charts |
| `CitationXSuite/avitab_maps` | AviTab → Maps |
| `CitationXSuite/avitab_routes` | AviTab → Routes |
| `CitationXSuite/avitab_airports` | AviTab → Airports |
| `CitationXSuite/avitab_toggle` | show/hide the tablet |
| `CitationXSuite/avitab_recentre` | recentre the map |
| `CitationXSuite/avitab_zoom_in` / `_out` | map zoom |

The in-cockpit AviTab screen (the iPad on the console arm, restored 2026-10-31) is part of the
aircraft mod `Aircraft/Cessna Citation X_mods/`: `AviTab.json` carries the corrected 1024-space
panel rect and the screen quad lives in `cockpit_panel_interactive.obj`. See `CONTEXT.md` §16
and §33.

AviTab has no API to host or drive a third-party application, so **FlyCharts cannot be
controlled from AviTab**. FlyCharts is a separate Electron app that reads X-Plane over UDP
port 49000; run it beside the sim. What the two can share is data, not control: AviTab 0.7.1
publishes `avitab/map/latitude`, `avitab/map/longitude`, `avitab/map/zoom` and
`avitab/map/vertical_range`, and `CitationXSuite/avitab_report` logs them.

## Requirements

- X-Plane 12
- FlyWithLua NG+ 2.8 or newer (mac / win / lin build)
- Laminar Research Cessna Citation X (most features degrade gracefully in other aircraft)

## Install

Copy the `Scripts/CitationX_*.lua` files into:

```
X-Plane 12/Resources/plugins/FlyWithLua/Scripts/
```

Then **restart X-Plane** (or reload the scripts from the FlyWithLua menu). This
repository is designed to live directly inside that folder: git tracks only the first-party
suite, while the rest of the FlyWithLua install (binaries, Modules, Internals, Documentation)
stays untracked via `.gitignore`.

> **FlyWithLua 2.8.16 and older:** *Reload all Lua script files* can crash X-Plane while it
> tears down the realism pack's FMOD sounds. This install is on **2.8.20** (build 2026-10-23,
> reinstalled 2026-11-12 from the official `X-Friese/FlyWithLua` CI artifact), which contains
> the upstream fix; if you ever roll the plugin back, quit and restart the sim after changing
> scripts instead of reloading.

## Configuration

- `CitationX_MasterSuite.lua` — `CONFIG` table: flight recorder, axis optimizer
  (`axis_optimizer_enabled`, `deadzone`, `curve_exponent`, `smoothing_tau`, plus
  `yaw_enabled`, `yaw_deadzone`, `yaw_curve_exponent`, `yaw_smoothing_tau`,
  `yaw_gain` for the rudder curve), emergency
  generator, the mouse wheel (`mouse_wheel_altitude`, `wheel_altitude_number`,
  `wheel_heading_number`, `alt_step_ft`, `hdg_step_deg`), texture cycling and the opt-in axis
  monitor. Panel layout lives in `SUITE_STYLE` (`row_h`, `header_h`, `footer_h`, `pad`, `x`/`top`).
- `CitationX_CabinOps.lua` — `CAB_CONFIG` (`row_h` controls row spacing).
- `CitationX_FailureTrainer.lua` — `TRAINER_CONFIG` (`row_h` controls row spacing).
- `CitationX_FlightInstructor.lua` — `FI_CONFIG` (`panel_w`, `row_h`, `require_c750`) and
  `FI_STYLE`. Lesson content (briefs, setups, criteria, target speeds) lives in `FI_LESSONS`
  in the same file; the AFM speed tables are the file-local `FI_VREF_TABLE` and `FI_TKO_TABLE`.
- `CitationX_Realism.lua` — `REAL_CONFIG`: callout speeds (V1/Vr/Vref/Vfe/Vle), Vmo/Mmo,
  minima, load-shed threshold, brake-energy limits, icing window, anti-ice/cabin-altitude
  triggers, stabilised-approach gate, takeoff trim/flap gate (`to_flap_*`,
  `to_trim_tolerance`), fuel balance (`fuel_imbalance_lb`, `fuel_rearm_lb`,
  `fuel_imbalance_delay_s`), weight limits (`mtow_lb`, `mlw_lb`), crosswind
  (`crosswind_limit_kt`), handling curve (`handling_deadzone`, `handling_exponent`,
  `handling_smoothing`), control-check travel, overspeed damage (`flap_damage_*`,
  `flap_damage_side`, `gear_damage_*`; enabled by default, `CitationXRealism/repair`
  clears it), `audio_backend` (`auto`/`fmod`/`wav`) and `toasts_enabled`.

## Bindable commands

```
CitationXSuite/toggle_status     CitationXSuite/toggle_axis     CitationXSuite/toggle_log
CitationXSuite/toggle_emerg      CitationXSuite/toggle_axmon    CitationXSuite/toggle_wheel
CitationXSuite/toggle_texture    CitationXSuite/toggle_cabin    CitationXSuite/toggle_qrh
CitationXSuite/toggle_landperf   CitationXSuite/toggle_realism

CitationXSuite/texture_next      CitationXSuite/texture_prev
CitationXSuite/alt_sel_up        CitationXSuite/alt_sel_down
CitationXSuite/hdg_bug_up        CitationXSuite/hdg_bug_down
CitationXSuite/taxi_light_toggle CitationXSuite/landing_lights_toggle
CitationXSuite/wheel_report      CitationXSuite/wheel_map_swap
CitationXSuite/avitab_charts     CitationXSuite/avitab_maps     CitationXSuite/avitab_routes
CitationXSuite/avitab_airports   CitationXSuite/avitab_toggle   CitationXSuite/avitab_recentre
CitationXSuite/avitab_zoom_in    CitationXSuite/avitab_zoom_out
CitationXSuite/status_report     CitationXSuite/test_emergency

CitationXQRH/*                 CabinOps/*                    CitationXRealism/*
```

## Development and validation

```sh
# syntax check every script in Scripts/
luac -p Scripts/*.lua

# every dataref() binding is legal: the ref exists and array refs carry an index
for f in Scripts/CitationX_*.lua; do
  lua tests/check_datarefs.lua ../DataRefs.txt "$f"
done

# every require() reachable for the C750 resolves on disk (--all sweeps every aircraft)
lua tests/check_kpcrew_modules.lua C750

# the authoritative load test: every script in one shared LuaJIT state
luajit tests/probe_load_order.lua ../../plugins/DataRefs.txt Scripts

# mock-FlyWithLua smoke tests (luajit, never lua: the suite is Lua 5.1)
export TMPDIR="$(mktemp -d)/"
luajit tests/smoke_control_center.lua Scripts/CitationX_01_ControlCenter.lua
HOME="$TMPDIR" TMPDIR="$TMPDIR" luajit tests/smoke_mastersuite.lua Scripts/CitationX_MasterSuite.lua
HOME="$TMPDIR" TMPDIR="$TMPDIR" luajit tests/smoke_hud_toggles.lua Scripts/CitationX_MasterSuite.lua
HOME="$TMPDIR" TMPDIR="$TMPDIR" luajit tests/smoke_realism.lua Scripts/CitationX_Realism.lua
HOME="$TMPDIR" TMPDIR="$TMPDIR" luajit tests/smoke_instructor.lua Scripts/CitationX_FlightInstructor.lua
HOME="$TMPDIR" TMPDIR="$TMPDIR" luajit tests/smoke_hud.lua Scripts/CitationX_03_HUD.lua
luajit tests/smoke_panel_geometry.lua

# re-render the README panel screenshots from the actual draw calls
luajit tools/render_panels.lua > /tmp/panels.json
python3 tools/render_panels.py /tmp/panels.json docs/img/panels
```

Every DataRef used by the scripts must exist in
`Resources/plugins/DataRefs.txt` (or be a runtime `laminar/CitX/...` dataref registered by the
aircraft's xlua plugin). A single invalid DataRef makes FlyWithLua quarantine the whole script.

If X-Plane is available, load a flight and check `Log.txt` for `FlyWithLua Error`. The
"DataRef ... is already handled in variable ..." lines are informational, not errors.

See `CONTEXT.md` for the engineering history and the validation notes above.

## Offline joystick mapper

`tools/joymap.py` reads and writes the saved X-Plane joystick profile, so a controller can be
re-mapped **with X-Plane closed** — the in-sim LEARN MODE can only record while the sim runs.
It also knows every control of the aircraft: the 220 `laminar/CitX/...` commands the Citation X
registers from its xlua scripts, plus the core `sim/...` commands from `Commands.txt`.

```sh
python3 tools/joymap.py list                       # devices + every assignment
python3 tools/joymap.py show 0                     # one device
python3 tools/joymap.py set 0 hat_up sim/general/hat_switch_up
python3 tools/joymap.py set 0 btn13 laminar/CitX/lights/cmd_taxi_toggle
python3 tools/joymap.py commands                   # the 220 Citation X controls
python3 tools/joymap.py commands lights            # search names + descriptions
python3 tools/joymap.py commands --unbound         # what is still free
python3 tools/joymap.py commands gear --core       # core sim/ commands
python3 tools/joymap.py axes                       # axis assignments
python3 tools/joymap.py clear 0 btn13
python3 tools/joymap.py check                      # every binding exists in the catalog
python3 tools/joymap.py log                        # hardware X-Plane last enumerated
python3 tools/joymap.py restore                    # undo the last write (repeatable)
```

A `*` in the `commands` listing marks a command that is already bound. Inputs are `hat_up`,
`hat_up_right`, `hat_right`, `hat_down_right`, `hat_down`, `hat_down_left`, `hat_left`,
`hat_up_left`, `btn0`..`btn31`, or a raw `slotN`. Each device owns 160 slots: `0..7` is the
8-position hat, `8..39` the physical buttons. The tool refuses to write while X-Plane is
running (the sim rewrites the profile on exit) and takes a timestamped `.bak-*` copy first.
The aircraft folder is auto-detected from `Aircraft/*/Cessna_CitationX.acf`; override it with
`--aircraft PATH`.

### GUI

```sh
python3 tools/joymap_gui.py          # opens http://127.0.0.1:8765/ in the browser
python3 tools/joymap_gui.py --self-test
```

A DualShock 4 and a mouse are drawn on one page: every bound control is green, clicking one
shows its command and opens the catalog search, and picking a command writes the binding
(backup first, undo button included). It is served by Python's standard library — no packages,
no tkinter (Homebrew Python ships without Tk). X-Plane must be closed; the page says so and
refuses to write while the sim runs.

## Repository

Public: <https://github.com/ModernAmusements/citationx-suite>
