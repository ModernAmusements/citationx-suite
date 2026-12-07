-- ============================================================================
--  CESSNA CITATION X CONTROL CENTER
--  X-Plane 12  |  FlyWithLua NG+ 2.8+ (ImGui floating window)
-- ----------------------------------------------------------------------------
--  One Apple-like window is the only suite surface shown at load. Its rows
--  open or close every other panel through the existing SUITE_MODULES mapping,
--  so nothing here duplicates a panel's state machine or binds a dataref.
--
--  Style: Neo Grotesque REGULAR (fwl_prefs.ini aliases CCBody / CCSmall),
--  square corners, and a neutral palette — no bold faces and no orange.
--  Shared primitives live in CitationX_00_ImGuiKit.lua (CXUI / cxui_*).
--
--  Prefix: CC / cc_*. No datarefs are bound here, so this script cannot
--  quarantine a panel on a bad X-Plane data path.
-- ============================================================================

CC = {
    window_w = 360,
    -- 620 keeps the new SIM TIME block visible without a scrollbar; the old
    -- 480 was sized before that block existed.
    window_h = 620,

    -- SIM TIME: the values X-Plane's sim_speed dataref takes. 0 is the sim's
    -- own pause, 1 is realtime; anything above 1 also fast-forwards the clock.
    time_steps = {
        { label = "PAUSE", n = 0, w = 70 },
        { label = "1X",    n = 1, w = 52 },
        { label = "2X",    n = 2, w = 52 },
        { label = "4X",    n = 4, w = 52 },
        { label = "8X",    n = 8, w = 52 },
    },

    panels = {
        { key = "status",     label = "SUITE HUB" },
        { key = "realism",    label = "REALISM PANEL" },
        { key = "cabin",      label = "CABIN OPS" },
        { key = "qrh",        label = "QRH TRAINER" },
        { key = "efb",        label = "EFB TABLET" },
        { key = "instructor", label = "FLIGHT INSTRUCTOR" },
        { key = "landperf",   label = "LANDING REPORT" },
    },
    diagnostics = {
        { key = "axmon", label = "AXIS MONITOR" },
    },
}

-- The instructor is off by default (FI_CONFIG.enabled = false), so its row is
-- not drawn at all while the master switch says so.
local function cc_panels()
    local list = {}
    for _, item in ipairs(CC.panels) do
        local hidden = item.key == "instructor"
            and type(fi_is_disabled) == "function" and fi_is_disabled()
        if not hidden then list[#list + 1] = item end
    end
    return list
end

local cc_wnd = nil
local cc_closed = false

-- ------------------------------------------------------------ MODULE ACCESS --
-- SUITE_MODULES is created by CitationX_MasterSuite.lua, which loads after
-- this file. Resolve it at draw time, never at load time.
local function cc_find_module(key)
    if type(SUITE_MODULES) ~= "table" then return nil end
    for _, m in ipairs(SUITE_MODULES) do
        if m.key == key then return m end
    end
    return nil
end

-- State strings are cached for a quarter second by the kit (they are labels,
-- not instruments) and invalidated the instant this panel changes one.
local function cc_state(key)
    local m = cc_find_module(key)
    if not m then return "ABSENT" end
    if type(cxui_state_cached) == "function" then
        return cxui_state_cached("mod_" .. key, m.state)
    end
    local ok, text = pcall(m.state)
    if not ok or type(text) ~= "string" then return "ABSENT" end
    return text
end

local function cc_set_module(key, on)
    local m = cc_find_module(key)
    if m and type(m.set) == "function" then
        m.set(on == true)
        if type(cxui_state_invalidate) == "function" then
            cxui_state_invalidate("mod_" .. key)
        end
    end
end

local function cc_toggle_module(key)
    local m = cc_find_module(key)
    if not m or type(m.set) ~= "function" then return end
    if m.cycle then
        m.set(true)
    else
        local on = false
        if type(m.get) == "function" then on = (m.get() == true) end
        m.set(not on)
    end
    if type(cxui_state_invalidate) == "function" then
        cxui_state_invalidate("mod_" .. key)
    end
end

local function cc_run_action(key)
    if key == "flows" then
        if type(citationx_set_status) == "function" then citationx_set_status(true) end
        if type(citationx_set_flow_tab) == "function" then
            citationx_set_flow_tab("flows")
        end
    elseif key == "livery" and type(citationx_texture_next) == "function" then
        citationx_texture_next()
    end
end

-- ---------------------------------------------------------------- ROW PAINT --
-- Rows are as wide as the window: cxui_row sizes the label to fill everything
-- the state pill does not need, so there is no dead strip to the right of the
-- state and no gutter between the two halves.
local CC_ROW_W = nil   -- resolved per draw from the window width

local function cc_row(item)
    if cxui_row(item.label, cc_state(item.key), "cc_" .. item.key,
                CC_ROW_W, CXUI.label_w, CXUI.state_w) then
        cc_toggle_module(item.key)
    end
end

local function cc_sameline()
    if type(cxui_sameline) == "function" then
        cxui_sameline()
    elseif type(imgui) == "table" and type(imgui.SameLine) == "function" then
        imgui.SameLine()
    end
end

-- Time speed controls. They forward to CitationX_MasterSuite.lua (loaded after
-- this file), which owns the single writable binding of sim/time/sim_speed.
local function cc_time_section()
    local speed = 1
    if type(citationx_sim_speed_get) == "function" then
        local ok, v = pcall(citationx_sim_speed_get)
        if ok and type(v) == "number" then speed = math.floor(v + 0.5) end
    end
    cxui_section("SIM TIME")
    for i, step in ipairs(CC.time_steps) do
        if i > 1 then cc_sameline() end
        local col = (speed == step.n) and CXUI.color.active or nil
        if cxui_button(step.label .. "###cc_time_" .. step.n,
                step.w, CXUI.row_h, col) then
            if type(citationx_sim_speed_set) == "function" then
                citationx_sim_speed_set(step.n)
            end
        end
    end
    local label = (speed == 0) and "TIME: PAUSED" or ("TIME: " .. speed .. "x")
    local actual = nil
    if type(citationx_sim_speed_actual) == "function" then
        local ok, v = pcall(citationx_sim_speed_actual)
        if ok and type(v) == "number" then actual = v end
    end
    if actual and actual > 0.05 then
        label = label .. string.format("  (actual %.2fx)", actual)
    end
    cxui_text(label, "small",
        (speed ~= 1) and CXUI.color.active or CXUI.color.muted)
end

local function cc_action_button(item, w)
    if cxui_button(item.label .. "###cc_action_" .. item.key, w, CXUI.row_h) then
        cc_run_action(item.key)
    end
end

-- ------------------------------------------------------------------ BUILDER --
-- Called by FlyWithLua every frame while the floating window is visible.
function cc_on_build(wnd, x, y)
    local _ = wnd
    local _x = x
    local _y = y
    if PLANE_ICAO ~= "C750" then return end
    if type(imgui) ~= "table" then return end

    local style = cxui_begin_style()

    cxui_text("CITATION X")
    cxui_text("CONTROL CENTER", "small", CXUI.color.accent)
    cxui_spacing()
    if type(imgui.Separator) == "function" then imgui.Separator() end
    cxui_spacing()

    -- Resolve the real content width every frame: the window has a vertical
    -- scrollbar once the SIM TIME block is present, and a row wider than the
    -- content region hides its right edge under the scrollbar.
    CC_ROW_W = cxui_avail_w(CC.window_w - 2 * CXUI.margin)

    cxui_section("PANELS")
    for _, item in ipairs(cc_panels()) do cc_row(item) end

    cxui_spacing()
    cxui_section("DIAGNOSTICS")
    for _, item in ipairs(CC.diagnostics) do cc_row(item) end

    cxui_spacing()
    cc_time_section()

    cxui_spacing()
    cxui_section("SHORTCUTS")
    cc_action_button({ key = "flows", label = "OPEN FLOWS" }, 150)
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    cc_action_button({ key = "livery", label = "NEXT TEXTURE" }, 150)

    cxui_spacing()
    if cxui_button("SHOW ALL###cc_show_all", 150, CXUI.row_h) then
        for _, item in ipairs(CC.panels) do cc_set_module(item.key, true) end
    end
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    if cxui_button("HIDE ALL###cc_hide_all", 150, CXUI.row_h) then
        for _, item in ipairs(CC.panels) do cc_set_module(item.key, false) end
    end

    cxui_spacing()
    cxui_muted("C750 ONLY - NO KEYBINDS", "small")

    cxui_end_style(style)
end

-- ------------------------------------------------------------ WINDOW LIFE ----
function cc_set_visible(on)
    cxui_show(cc_wnd, on)
end

function cc_aircraft_guard()
    if cc_closed then return end
    cc_set_visible(PLANE_ICAO == "C750")
end

function cc_on_close(wnd)
    -- Hide only. The kit keeps the native window alive, so cc_open() reuses it.
    local _ = wnd
    cc_closed = true
end

function cc_open()
    cc_closed = false
    if cc_wnd then
        cxui_show(cc_wnd, true)
        cxui_front(cc_wnd)
        return
    end
    local sh = tonumber(SCREEN_HIGHT) or 1440
    local y = sh - CC.window_h - 72
    if y < 24 then y = 24 end
    cc_wnd = cxui_create_window(CC.window_w, CC.window_h,
        "Citation X Control Center", "cc_on_build", "cc_on_close", 24, y)
    if cc_wnd then
        cxui_show(cc_wnd, true)
        cxui_front(cc_wnd)
    end
end

cc_open()
do_often("cc_aircraft_guard()")

create_command("CitationXSuite/control_center",
    "Citation X Suite: show the Control Center", "cc_open()", "", "")
add_macro("Citation X Control Center: show", "cc_open()")
