--[[
  smoke_hud.lua — drive CitationX_03_HUD.lua, the fighter combiner overlay.

  What must hold: the overlay registers a draw callback, draws only for the
  C750 in a cockpit view looking near the nose, is conformal to the camera
  attitude (horizon at screen centre when level, tilted when banked), and the
  commands/clamps behave.

  Usage:
    HOME="$TMPDIR" TMPDIR="$TMPDIR" luajit tests/smoke_hud.lua Scripts/CitationX_03_HUD.lua
--]]

local script = arg[1] or "Scripts/CitationX_03_HUD.lua"
local fails = 0
local function check(ok, label, detail)
  if ok then
    print("PASS  " .. label)
  else
    print("FAIL  " .. label .. (detail and ("  -> " .. tostring(detail)) or ""))
    fails = fails + 1
  end
end

-- ---------- mock FlyWithLua ----------
SCREEN_WIDTH, SCREEN_HIGHT = 1920, 1080
PLANE_ICAO = "C750"

local logs, commands, macros, toasts = {}, {}, {}, {}
local draw_cb = nil
local segs, texts, rects, quadpts = {}, {}, {}, {}
local prim = nil

function dataref(name, path, mode, index)
  _G[name] = 0
  return 0
end
function dataref_table(path)
  return setmetatable({}, { __index = function() return 0 end })
end
function logMsg(s) logs[#logs + 1] = tostring(s) end
function create_command(name, desc, act, on, off)
  commands[#commands + 1] = { name = name, act = act }
  return { name = name }
end
function add_macro(name, act, on, off) macros[#macros + 1] = { name = name } end
function do_every_draw(f)
  if type(f) == "string" then draw_cb = assert(load(f))
  elseif type(f) == "function" then draw_cb = f end
end
function do_every_frame() end
function do_often() end
function do_sometimes() end
function do_on_exit() end
function do_on_mouse_click() end
function command_once() end

function glColor4f() end
function glRectf(x0, y0, x1, y1) rects[#rects + 1] = { x0, y0, x1, y1 } end
function glLineWidth() end
function glBegin_LINES() prim = "lines" end
function glBegin_QUADS() prim = "quads" end
function glEnd() prim = nil end
function glVertex2f(x, y)
  if prim == "lines" then segs[#segs + 1] = { x, y }
  elseif prim == "quads" then quadpts[#quadpts + 1] = { x, y } end
end

function draw_string() end
function draw_string_Helvetica_10(x, y, t) texts[#texts + 1] = tostring(t) end
function draw_string_Helvetica_12(x, y, t) texts[#texts + 1] = tostring(t) end
function draw_string_Helvetica_18(x, y, t) texts[#texts + 1] = tostring(t) end
function measure_string(t, font) return #tostring(t) * 6 end

function citationx_toast(text) toasts[#toasts + 1] = text end
function toast(text) toasts[#toasts + 1] = text end

dofile(script)

for i, r in ipairs(rects) do rects[i] = r end

local function reset()
  segs, texts, rects, quadpts = {}, {}, {}, {}
end

local function drawn()
  return #segs > 0 or #texts > 0 or #rects > 0
end

check(type(draw_cb) == "function", "registers a draw callback")
check(#commands >= 6, "registers the HUD commands", #commands)
check(CHUD_CONFIG.enabled == true, "HUD is on at load for the C750")
check(#segs == 0 and #texts == 0, "draws nothing until the draw callback runs")

-- ---------------------------------------------------------------- level -----
-- Level, runway heading, no view offset: the horizon must be the screen
-- centre line (FlyWithLua y grows up, so centre is 540, with a centre gap).
chud_theta, chud_phi, chud_psi = 0, 0, 0
chud_cam_pitch, chud_cam_roll, chud_cam_heading = 0, 0, 0
chud_fov_h = 60
chud_external = 0
chud_ias = 180
chud_alt_ft = 12000
chud_mag_psi = 360
chud_alpha, chud_beta = 0, 0

reset()
draw_cb()
check(drawn(), "level forward view draws the symbology")
local horizon_hits = 0
for i = 1, #segs, 2 do
  local a, b = segs[i], segs[i + 1]
  if a and b and math.abs(a[2] - 540) < 2 and math.abs(b[2] - 540) < 2
      and math.abs(a[1] - b[1]) > 20 then
    horizon_hits = horizon_hits + 1
  end
end
check(horizon_hits >= 2, "horizon bar sits on the screen centre line", horizon_hits)

local has_speed, has_alt = false, false
for _, t in ipairs(texts) do
  if t == "180" then has_speed = true end
  if t == "12000" then has_alt = true end
end
check(has_speed, "shows the airspeed readout")
check(has_alt, "shows the altitude readout")

-- ---------------------------------------------------------------- bank ------
-- 30 degrees of right bank: the horizon line must tilt, not stay level.
chud_cam_roll = 30
reset()
draw_cb()
local tilted = false
for i = 1, #segs, 2 do
  local a, b = segs[i], segs[i + 1]
  if a and b and math.abs(a[1] - b[1]) > 40 then
    if math.abs(a[2] - b[2]) > 20 then tilted = true end
  end
end
check(tilted, "pitch ladder and horizon rotate with bank")

-- -------------------------------------------------------------- limits ------
chud_cam_roll = 0
CHUD_CONFIG.enabled = false
reset(); draw_cb()
check(not drawn(), "hidden when the HUD is switched off")

CHUD_CONFIG.enabled = true
PLANE_ICAO = "B738"
reset(); draw_cb()
check(not drawn(), "hidden on another aircraft")

PLANE_ICAO = "C750"
chud_external = 1
reset(); draw_cb()
check(not drawn(), "hidden in an external view")

chud_external = 0
chud_cam_heading = 70
reset(); draw_cb()
check(not drawn(), "hidden when the view is more than 30 deg off the nose")

chud_cam_heading = 0
chud_fov_h = 0
reset(); draw_cb()
check(drawn(), "a bad FOV falls back instead of dividing by zero")
chud_fov_h = 60

-- ------------------------------------------------------------ controls ------
reset()
chud_set_enabled(false)
check(CHUD_CONFIG.enabled == false, "chud_set_enabled(false) hides it")
check(toasts[#toasts]:find("OFF", 1, true) ~= nil, "hiding raises a toast")
chud_toggle()
check(CHUD_CONFIG.enabled == true, "chud_toggle() shows it again")

chud_brightness_step(1)
check(CHUD_CONFIG.brightness == 1.0, "brightness clamps at 100%",
      CHUD_CONFIG.brightness)
chud_brightness_step(-5)
check(math.abs(CHUD_CONFIG.brightness - 0.15) < 1e-9,
      "brightness clamps at 15%", CHUD_CONFIG.brightness)
chud_brightness_step(0.5)

local mode = CHUD_CONFIG.declutter
chud_declutter_toggle()
check(CHUD_CONFIG.declutter ~= mode, "declutter cycles")
local seen_modes = {}
for _ = 1, 3 do
  seen_modes[CHUD_CONFIG.declutter] = true
  chud_declutter_toggle()
end
check(seen_modes[0] and seen_modes[1] and seen_modes[2],
      "declutter covers FULL, MIN and APPROACH")
CHUD_CONFIG.declutter = 1
check(chud_state() == "FULL", "chud_state reports FULL")
CHUD_CONFIG.declutter = 2
check(chud_state() == "APP", "chud_state reports APP")
CHUD_CONFIG.test = true
check(chud_state() == "TEST", "test page reports TEST")
CHUD_CONFIG.test = false
CHUD_CONFIG.declutter = 1

check(#macros >= 4, "registers the HUD macros", #macros)

-- ---------------------------------------------- physical combiner (parallax)
-- With the aircraft and camera placed in world space, the combiner must be a
-- four-point pane, and leaning the head must slide it across the symbology.
chud_theta, chud_phi, chud_psi = 0, 0, 0
chud_cam_pitch, chud_cam_roll, chud_cam_heading = 0, 0, 0
chud_air_x, chud_air_y, chud_air_z = 1000, 100, 500
chud_cam_x = 1000 + CHUD_CONFIG.mount_x
chud_cam_y = 100 + 1.170
chud_cam_z = 500 + 3.100
CHUD_CONFIG.enabled = true
CHUD_CONFIG.parallax = true
CHUD_CONFIG.physical = false   -- draw the fill so the pane can be measured
CHUD_CONFIG.glass = true

reset()
draw_cb()
check(#quadpts == 4, "combiner is a four-point 3D pane", #quadpts)
local quad_cx = 0
for i = 1, 4 do quad_cx = quad_cx + quadpts[i][1] end
if #quadpts == 4 then quad_cx = quad_cx / 4 end

chud_cam_x = chud_cam_x - 0.05            -- lean left
reset()
draw_cb()
local lean_cx = 0
if #quadpts == 4 then
  for i = 1, 4 do lean_cx = lean_cx + quadpts[i][1] end
  lean_cx = lean_cx / 4
end
check(#quadpts == 4 and (lean_cx - quad_cx) > 40,
      "leaning left slides the combiner right", lean_cx - quad_cx)

CHUD_CONFIG.parallax = false
reset()
draw_cb()
check(#quadpts == 0 and #rects > 0,
      "parallax can be switched off (rect fallback)")
CHUD_CONFIG.parallax = true
CHUD_CONFIG.physical = true

reset()
draw_cb()
check(#quadpts == 0 and #segs > 0,
      "installed combiner leaves only a hairline overlay")

print("")
if fails == 0 then
  print("ALL HUD CHECKS PASSED")
else
  print(fails .. " HUD CHECK(S) FAILED")
  os.exit(1)
end
