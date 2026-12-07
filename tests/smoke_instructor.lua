--[[
  smoke_instructor.lua — drive the flight instructor end to end.

  What this pins down:
    * the syllabus is complete (unique keys, sections, briefs, criteria)
    * every criterion is safe to evaluate against a cold aeroplane
    * the lesson state machine really runs MENU -> BRIEF -> FLYING -> DEBRIEF
    * a good ILS run scores 100% and a bad one does not
    * the best score is written to CitationX_TrainingProgress.txt
    * the instructor and the QRH trainer share one failure lifecycle
    * the panel draws in all four states without error

  Usage:
    TMPDIR="$TMPDIR" luajit tests/smoke_instructor.lua Scripts/CitationX_FlightInstructor.lua
--]]

local script = arg[1] or "Scripts/CitationX_FlightInstructor.lua"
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
local tmp = os.getenv("TMPDIR") or os.getenv("TMP") or "/tmp/"
if tmp:sub(-1) ~= "/" then tmp = tmp .. "/" end
SCRIPT_DIRECTORY = tmp .. "citationx_instructor_test/"
os.execute("mkdir -p '" .. SCRIPT_DIRECTORY .. "'")
os.execute("rm -f '" .. SCRIPT_DIRECTORY .. "CitationX_TrainingProgress.txt'")

SCREEN_WIDTH, SCREEN_HIGHT = 2560, 1440
VKEY, CKEY, MOUSE_X, MOUSE_Y = 0, "", 0, 0
MOUSE_STATUS, MOUSE_WHEEL_NUMBER, MOUSE_WHEEL_CLICKS = "up", 0, 0
PLANE_ICAO = "C750"
Control = {} ; Menu = {}

local datarefs, commands, macros = {}, {}, {}
local MOCK_POS = { lat = 33.9373695, lon = -118.3827247, elev = 38.1 }
local MOCK_SET = {}
local draw_cb, frame_cb

function dataref(name, path, mode, index)
  datarefs[#datarefs + 1] = { name = name, path = path, mode = mode, index = index }
  _G[name] = 0
end
function dataref_table(path) return setmetatable({}, { __index = function() return 0 end }) end
function get(path)
  if path:find("latitude")  then return MOCK_POS.lat end
  if path:find("longitude") then return MOCK_POS.lon end
  if path:find("elevation") then return MOCK_POS.elev end
  return 0
end
function set(path, v) MOCK_SET[path] = v end
function set_array() end
function logMsg(s) if os.getenv("VERBOSE") then print("      [log] " .. tostring(s)) end end
function create_command(name) commands[#commands + 1] = name return { name = name } end
function add_macro(name) macros[#macros + 1] = name end
function do_every_draw(f) if type(f) == "string" then draw_cb = assert(load(f)) else draw_cb = f end end
function do_every_frame(f) if type(f) == "string" then frame_cb = assert(load(f)) else frame_cb = f end end
function do_often() end
function do_sometimes() end
function do_every_second() end
function do_on_exit() end
function do_on_keystroke() end
function do_on_mouse_click() end
function do_on_mouse_wheel() end
function draw_string() end
function draw_string_Helvetica_10() end
function draw_string_Helvetica_12() end
function draw_string_Helvetica_18() end
function measure_string(t) return #tostring(t) * 7 end
function command_once() end
function toast() end
function XPLMFindDataRef(p) return { path = p } end
function XPLMGetDataf() return 0 end
function XPLMGetDatai() return 0 end
function XPLMGetDatad(h)
  local p = type(h) == "table" and h.path or ""
  if p:find("latitude")  then return MOCK_POS.lat end
  if p:find("longitude") then return MOCK_POS.lon end
  if p:find("elevation") then return MOCK_POS.elev end
  return 0
end
function XPLMSetDatad(h, v) MOCK_SET[type(h) == "table" and h.path or "?"] = v end
function XPLMGetDatavf() return {0.46, 0.27, 0.27, 0, 0, 0, 0, 0, 0} end
function XPLMSetDatavf() end
function XPLMSetDataf() end
function XPLMSetDatai() end
function XPLMSetGraphicsState() end
function glColor4f() end
function glRectf() end
function load_preferences() end
function save_preferences() end
function read_preferences() end
function float_wnd_create() return {} end
function float_wnd_set_title() end
function float_wnd_set_imgui_builder() end
function float_wnd_set_onclose() end
function float_wnd_destroy() end
function XPLMGetScreenSize() return 2560, 1440 end

-- ---------- load, in FlyWithLua order ----------
-- The panels are ImGui builders now; install a recording imgui table first.
dofile("tests/fwl_imgui_capture.lua")
assert(loadfile("Scripts/CitationX_00_Core.lua"))()
assert(loadfile("Scripts/CitationX_00_ImGuiKit.lua"))()
assert(loadfile("Scripts/CitationX_FailureTrainer.lua"))()
assert(loadfile(script))()
assert(loadfile("Scripts/CitationX_InstructorWatch.lua"))()

check(type(FI_CONFIG) == "table", "FI_CONFIG exists")
check(type(FI_STYLE) == "table", "FI_STYLE exists")
check(FI_CONFIG.panel_enabled == false, "instructor panel is hidden at load; the Control Center opens it")
check(FI_CONFIG.enabled == false, "master switch is OFF at load (pilot request 2026-12-07)")
check(WATCH_CONFIG.enabled == false, "setup watcher is OFF by default")

-- With the master switch off nothing may open the panel or grade a lesson.
fi_toggle_panel(true)
check(FI_CONFIG.panel_enabled == false, "disabled instructor refuses to open")
ImgCap.reset()
fi_on_build(nil, 0, 0)
check(#ImgCap.text == 0 and #ImgCap.buttons == 0, "disabled instructor draws nothing")

-- Every remaining check exercises the code itself, so switch it back on here.
-- The script skips its do_every_frame() registration while disabled, so the
-- harness has to register the frame callback the same way FlyWithLua would.
FI_CONFIG.enabled = true
WATCH_CONFIG.enabled = true
watch_start()
do_every_frame("fi_frame()")

-- A realistic loaded aeroplane: 35,733 lb, most of it fuel and payload.
fi_weight_kg, fi_fuel_kg, fi_payload_kg = 16208, 3040, 1400

-- ---------- syllabus ----------
local lessons = fi_lessons()
check(type(lessons) == "table" and #lessons == 12, "twelve graded lessons", tostring(#lessons))

local sections = {}
for _, s in ipairs(fi_section_list()) do sections[s] = true end
check(sections["DEPARTURE"] and sections["PATTERN & LANDING"]
  and sections["INSTRUMENT"] and sections["EMERGENCY"],
  "all four syllabus sections present")

local seen, total_criteria = {}, 0
for _, lesson in ipairs(lessons) do
  local tag = "lesson " .. tostring(lesson.key)
  check(type(lesson.key) == "string" and lesson.key ~= "", tag .. " has a key")
  check(not seen[lesson.key], tag .. " key is unique", lesson.key)
  seen[lesson.key] = true
  check(type(lesson.title) == "string" and #lesson.title > 4, tag .. " has a title")
  check(type(lesson.section) == "string" and lesson.section ~= "", tag .. " has a section")
  check(type(lesson.brief) == "table" and #lesson.brief >= 2, tag .. " has a brief")
  check(type(lesson.detail) == "table" and #lesson.detail >= 2, tag .. " has technique notes")
  check(type(lesson.place) == "table" and lesson.place.runway ~= nil, tag .. " has an auto setup")
  check(type(lesson.setup) == "table" and #lesson.setup >= 2, tag .. " has a setup")
  check(type(lesson.waiting) == "string", tag .. " has a waiting hint")
  check(type(lesson.arm) == "function", tag .. " has an arm condition")
  check(type(lesson.criteria) == "table" and #lesson.criteria >= 4,
    tag .. " has at least four graded items", tostring(#lesson.criteria))
  check(type(lesson.end_when) == "function", tag .. " has an end condition")

  -- a brief is only useful if it fits the panel
  for _, line in ipairs(lesson.brief) do
    check(#line <= 60, tag .. " brief line fits the panel", line)
  end
  for _, line in ipairs(lesson.setup) do
    check(#line <= 60, tag .. " setup line fits the panel", line)
  end
  for _, line in ipairs(lesson.detail) do
    check(#line <= 60, tag .. " technique line fits the panel", line)
  end
  check(lesson.place.kind == "final" or lesson.place.kind == "runway"
    or lesson.place.kind == "downwind" or lesson.place.kind == "cruise",
    tag .. " auto setup kind is known", lesson.place.kind)

  for i, c in ipairs(lesson.criteria) do
    total_criteria = total_criteria + 1
    check(type(c.label) == "string" and c.label ~= "", tag .. " item " .. i .. " has a label")
    check(type(c.hint) == "string" and c.hint ~= "", tag .. " item " .. i .. " has a hint")
    check(type(c.check) == "function", tag .. " item " .. i .. " has a check")
    check(#c.label <= 34, tag .. " item " .. i .. " label fits the row", c.label)
  end
end
check(total_criteria >= 50, "syllabus has a real number of graded items",
  tostring(total_criteria))

-- ---------- commands and macros ----------
local cmd_set = {}
for _, n in ipairs(commands) do cmd_set[n] = true end
for _, n in ipairs({ "CitationXInstructor/toggle_panel", "CitationXInstructor/finish",
                     "CitationXInstructor/menu", "CitationXInstructor/start_next" }) do
  check(cmd_set[n] == true, "command registered: " .. n)
end
for _, lesson in ipairs(lessons) do
  check(cmd_set["CitationXInstructor/lesson_" .. lesson.key] == true,
    "command registered: lesson_" .. lesson.key)
end
check(#macros >= 4, "menu macros registered", tostring(#macros))

-- ---------- every check survives a cold, parked aeroplane ----------
-- All fi_* datarefs read 0 here, i.e. a cold and dark C750.
local S0 = { met = {}, hold = {}, elapsed = 0, vref = 110, vr = 116, v2 = 129 }
for _, d in ipairs(datarefs) do _G[d.name] = 0 end
fi_weight_kg, fi_fuel_kg, fi_payload_kg = 16208, 3040, 1400
local V0 = fi_snapshot()
for _, lesson in ipairs(lessons) do
  local ok_arm, err_arm = pcall(lesson.arm, V0, S0)
  check(ok_arm, "lesson " .. lesson.key .. " arm() is safe", err_arm)
  for i, c in ipairs(lesson.criteria) do
    local ok, err = pcall(c.check, V0, S0)
    check(ok, "lesson " .. lesson.key .. " item " .. i .. " check() is safe", err)
  end
end

-- ---------- the state machine ----------
fi_toggle_panel(true)
check(FI_CONFIG.panel_enabled == true, "panel opens")

-- The watcher is a diagnostic; it must write a header and one row per call
-- while the instructor panel is open.
watch_log()
watch_log()
local wf = io.open(SCRIPT_DIRECTORY .. "CitationX_InstructorWatch.csv", "r")
check(wf ~= nil, "watcher writes its CSV file")
if wf then
  local body = wf:read("*a")
  wf:close()
  local lines = select(2, body:gsub("\n", ""))
  check(lines >= 3, "watcher wrote a header and two rows", lines)
  check(body:find("sim_t\tlat\tlon", 1, true) ~= nil, "watcher header is present")
  local first = body:match("\n([^\n]+)")
  local fields = select(2, (first or ""):gsub("\t", "")) + 1
  check(fields == 28, "watcher row has 28 fields", fields)
end
local st = fi_state()
check(st == 1, "opening the panel shows the lesson list", tostring(st))

fi_brief("ils")
st = fi_state()
check(st == 2, "fi_brief() moves to the brief", tostring(st))
check(type(fi_on_build) == "function", "instructor exposes an ImGui builder")
check(type(draw_cb) ~= "function", "no GL draw callback is registered")

-- SET ME UP places the aeroplane and starts the lesson without any manual
-- Flight Configuration. The mock starts sitting on the KLAX 25L threshold.
local ok_setup, why_setup = fi_setup("ils")
check(ok_setup == true, "SET ME UP places and starts the aircraft", why_setup)
check(fi_state() == 3, "SET ME UP leaves the lesson flying")
check(fi_run_weight() == 26000, "SET ME UP sets the lesson weight", tostring(fi_run_weight()))
check(MOCK_SET["sim/flightmodel/position/local_x"] ~= nil,
  "SET ME UP moves the local X coordinate")
check((MOCK_SET["sim/flightmodel/position/local_x"] or 0) > 0,
  "a 10 NM final east of KLAX moves the aircraft east")

-- A distant field is refused instead of tearing the scenery.
MOCK_POS.lat, MOCK_POS.lon = 0, 0
local far_ok, far_why = fi_setup("ils")
check(far_ok == false, "SET ME UP refuses a distant field", far_why)
MOCK_POS.lat, MOCK_POS.lon = 33.9373695, -118.3827247

fi_start("ils", 26000)
st = fi_state()
check(st == 3, "fi_start() moves to flying", tostring(st))

-- Fly a perfect ILS: descend through the graded windows with the needles
-- centred, then touch down. Time advances 0.25 s per frame.
local t = 100.0
local function frame(agl, ias, fpm, hdef, vdef, extra)
  t = t + 0.25
  fi_time = t
  fi_agl_m = agl / 3.28084
  fi_elev_m = 900 / 3.28084
  fi_ias = ias
  fi_gs = ias * 0.514444          -- the dataref is m/s; the script converts to kt
  fi_fpm = fpm
  fi_hdef = hdef or 0
  fi_vdef = vdef or 0
  fi_nav1_h, fi_nav1_v = 1, 1
  fi_gear = 1
  fi_flap = 1.0
  fi_n1_l, fi_n1_r = 62, 62
  fi_ap_on = 0
  fi_on_ground = 0
  if extra then extra() end
  frame_cb()
end

-- Not armed yet: too high.
frame(3000, 160, -800, 0, 0, function() fi_ap_on = 1 fi_flap = 0.75 end)
st = fi_state()
check(st == 3, "still flying while waiting to arm")

-- Armed once inside 800-4500 ft AGL with the needles alive.
for agl = 2800, 1200, -100 do
  frame(agl, 145, -700, 0)   -- on glideslope, configuring
end
check(select(3, fi_state()) == 0, "nothing graded yet above 1,100 ft")

-- Gear and full flaps inside the 900-1,100 ft window, held long enough to
-- count: four frames.
for agl = 1050, 900, -50 do
  frame(agl, 135, -700, 0.1, 0.1)
end

-- Through the 420-540 ft window: five frames for the localiser, glideslope,
-- Vref and sink-rate items.
for agl = 600, 400, -25 do
  frame(agl, 118, -700, 0.2, 0.3)
end

-- Hand-flown below 175 ft with the autopilot out.
for agl = 170, 100, -20 do
  frame(agl, 116, -640, 0.05, 0.05)
end

-- Touchdown, with enough ground frames for the 0.6 s hold to mature.
frame(30, 113, -300, 0, 0, function() fi_on_ground = 1 fi_gs = 40 end)
frame(20, 112, -140, 0, 0, function() fi_on_ground = 1 fi_gs = 25 end)
frame(10, 110, -130, 0, 0, function() fi_on_ground = 1 fi_gs = 10 end)
frame(0, 100, -120, 0, 0, function() fi_on_ground = 1 fi_gs = 3 end)
frame(0, 80, 0, 0, 0, function() fi_on_ground = 1 fi_gs = 0 end)

st = fi_state()
check(st == 4, "touchdown ends the lesson in the debrief", tostring(st))
local _, key, pct = fi_state()
check(key == "ils", "debrief keeps the lesson", tostring(key))
check(pct == 100, "a clean ILS scores 100%", tostring(pct))
check(fi_best("ils") == 100, "best score recorded in memory", tostring(fi_best("ils")))

-- The progress file must be on disk and readable.
local fh = io.open(SCRIPT_DIRECTORY .. "CitationX_TrainingProgress.txt", "r")
check(fh ~= nil, "progress file written")
if fh then
  local body = fh:read("*a")
  fh:close()
  check(body:find("ils=100", 1, true) ~= nil, "progress file records ils=100", body)
end

-- ---------- a bad run does not score well ----------
fi_start("visual")
for agl = 2500, 100, -100 do
  frame(agl, 200, -1500, 0)      -- too fast, too steep
end
frame(20, 150, -900, 0, 0, function() fi_on_ground = 1 fi_gs = 40 end)
frame(0, 60, -900, 0, 0, function() fi_on_ground = 1 fi_gs = 3 end)
local _, _, bad_pct = fi_state()
check(fi_state() == 4, "the bad run also debriefs")
check(bad_pct < 50, "a bad run scores below 50%", tostring(bad_pct))

-- ---------- waiting state is honest ----------
fi_start("pattern")
fi_on_ground = 1
fi_agl_m = 0
fi_ias = 0
frame_cb()
check(select(3, fi_state()) == 0, "a parked aeroplane scores nothing")
check(type(fi_on_build) == "function", "builder survives the waiting state")
FI_CONFIG.panel_enabled = true
ImgCap.reset()
local ok_draw = pcall(fi_on_build, nil, 0, 0)
check(ok_draw, "panel builds while waiting for the setup")
check(ImgCap.has("FLIGHT INSTRUCTOR"), "waiting state still has its header")

-- ---------- failure lifecycle is shared with the QRH ----------
fi_menu()
fi_start("engfail_tkof")
check(type(qrh_active_key) == "function", "QRH exposes qrh_active_key()")
check(qrh_active_key() == nil, "no failure before the lesson arms")

-- Arm during a takeoff roll, exactly as the lesson expects.
fi_on_ground, fi_agl_m, fi_ias = 1, 0, 100
fi_gs, fi_fpm = 100, 0
fi_time = t + 1
frame_cb()
check(qrh_active_key() == nil, "no failure while still on the runway")

-- Rotate and climb through 400 ft: the instructor fails the left engine.
fi_on_ground = 0
fi_agl_m = 450 / 3.28084
fi_ias, fi_gs = 150, 150
fi_time = t + 1.25
frame_cb()
check(qrh_active_key() == "flameout_l", "the lesson injects the flameout at 400 ft",
  tostring(qrh_active_key()))
check(qrh_is_complete() == false, "QRH starts incomplete")

fi_menu()
check(qrh_active_key() == nil, "leaving the lesson clears the injected failure")

-- Hiding the panel abandons the run; it must not keep grading (or keep a
-- lesson's failure injected) behind a closed panel.
fi_toggle_panel(true)
fi_start("engfail_tkof")
fi_on_ground, fi_agl_m, fi_ias, fi_gs, fi_fpm = 1, 0, 100, 50, 0
fi_time = t + 2
frame_cb()
fi_on_ground, fi_agl_m = 0, 500 / 3.28084
fi_time = t + 2.25
frame_cb()
check(qrh_active_key() == "flameout_l", "the hide test re-injects the failure",
  tostring(qrh_active_key()))
fi_toggle_panel(false)
check(qrh_active_key() == nil, "hiding the panel clears the injected failure")
check(fi_state() == 1, "hiding the panel returns to the lesson list")
fi_toggle_panel(true)

-- ---------- panel interaction ----------
-- Drag and click are ImGui's job now; the old GL hit-test handler is inert.
fi_toggle_panel(true)
fi_menu()
MOUSE_STATUS = "down"
MOUSE_X, MOUSE_Y = 5, 5
RESUME_MOUSE_CLICK = false
fi_mouse_click()
check(RESUME_MOUSE_CLICK == false, "legacy GL click handler is inert")

ImgCap.reset()
fi_on_build(nil, 0, 0)
check(ImgCap.has("FLIGHT INSTRUCTOR"), "panel builds while open")
check(ImgCap.has("fi_hide"), "panel has a HIDE PANEL button")
check(ImgCap.has("fi_lesson_"), "lesson buttons are present")
check(ImgCap.push_color == ImgCap.pop_color, "style colour stack balances")
check(ImgCap.push_var == ImgCap.pop_var, "style variable stack balances")
check(ImgCap.push_font == ImgCap.pop_font, "font stack balances")
for _, id in ipairs({ 3, 7, 12, 17, 18, 21 }) do
  check(ImgCap.vars[id] == 0, "square corners: style var " .. id .. " is 0")
end
for name, _ in pairs(ImgCap.fonts) do
  check(name == "CCBody" or name == "CCSmall", "regular font only: " .. name)
end

fi_toggle_panel(false)
check(FI_CONFIG.panel_enabled == false, "panel closes")
ImgCap.reset()
fi_on_build(nil, 0, 0)
check(#ImgCap.text == 0 and #ImgCap.buttons == 0, "closed panel builds nothing")

-- ---------- inert on another aircraft --------------------------------------
fi_toggle_panel(true)
fi_start("pattern")
check(fi_state() == 3, "lesson running before the aircraft change")
PLANE_ICAO = "B738"
frame_cb()
check(fi_state() == 1, "another aircraft abandons the lesson and returns to the list")
PLANE_ICAO = "C750"
frame_cb()

-- ---------- report ----------
print("")
if fails == 0 then
  print("ALL FLIGHT INSTRUCTOR TESTS PASSED")
  os.exit(0)
else
  print(fails .. " FAILURE(S)")
  os.exit(1)
end
