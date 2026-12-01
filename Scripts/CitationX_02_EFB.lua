-- ============================================================================
--  CESSNA CITATION X ELECTRONIC FLIGHT BAG
--  X-Plane 12  |  FlyWithLua NG+ 2.8+ (ImGui floating window)
-- ----------------------------------------------------------------------------
--  A Zibo-style tablet launcher in the suite's own glass language. It is a
--  planning surface only: no telemetry HUD, no airspeed/altitude/EICAS readback
--  and no duplicate aircraft-system annunciators. The PFD and EICAS already
--  own those.
--
--  Apps: PERFORMANCE, CHECKLIST, ROUTE, FUEL, NOTES and an AviTab page that
--  forwards to the same AviTab commands the hub already uses. AviTab remains a
--  separate plugin; this panel never invents a dataref or command of its own.
--
--  All numbers are ADVISORY estimates for simulation use. They are NOT AFM data
--  and must never be used for real flight planning.
--
--  Prefix: EFB / efb_*. No datarefs are bound, so this script cannot quarantine
--  itself on a bad X-Plane data path.
-- ============================================================================

EFB_CONFIG = {
    panel_enabled = false,
    page          = "apps",

    -- Performance inputs. Everything is local and editable with buttons so the
    -- harnesses (and FlyWithLua 2.8's ImGui binding) need no text widgets.
    weight_kg      = 17000,
    pressure_alt   = 0,
    oat_c          = 15,
    wind_kt        = 0,
    rwy_condition  = 1,
    condition_names = { "DRY", "WET", "ICE" },

    -- Route / fuel inputs.
    dep_index     = 1,
    dest_index    = 2,
    dist_nm       = 180,
    cruise_alt_ft = 35000,
    taxi_kg       = 180,
    contingency   = 1,
    cont_names    = { "5%", "10%", "15%" },
    alternate_min = 30,
    reserve_min   = 45,

    -- Checklist state and the small built-in notes pages.
    check_phase = 1,
    check_done  = {},
    note_page   = 1,
}

EFB_AIRPORTS = { "KTEB", "KDCA", "KJFK", "KBOS", "KORD", "KLAX", "KSFO", "KDFW", "EDDF", "EGLL" }

EFB_CHECKS = {
    {
        name = "PREFLIGHT",
        items = {
            "Aircraft documents and weight/balance",
            "Fuel quantity, caps and drains",
            "Control locks removed, surfaces free",
            "Doors and windows secured",
            "Navigation lights and anti-collision ON",
            "IRS/GPS aligned, FMS route loaded",
        },
    },
    {
        name = "BEFORE START",
        items = {
            "Parking brake set",
            "Electrical system checked",
            "Fuel pumps ON, crossfeed OFF",
            "Air conditioning and pressurisation set",
            "Anti-ice as required",
            "Clearance received",
        },
    },
    {
        name = "TAKEOFF",
        items = {
            "Flaps set, trim set",
            "Flight controls free and correct",
            "Engine instruments in limits",
            "Cabin secured, doors locked",
            "Takeoff clearance received",
            "V1 / VR / V2 called",
        },
    },
    {
        name = "APPROACH",
        items = {
            "Fuel balanced, pumps ON",
            "Landing data set",
            "Anti-ice as required",
            "Cabin secured for landing",
            "gear down, flaps set",
            "Stable approach criteria met",
        },
    },
    {
        name = "SHUTDOWN",
        items = {
            "Parking brake set",
            "Engines off, fuel pumps OFF",
            "Electrical off as appropriate",
            "IRS off, lights off",
            "Doors open, chocks in place",
        },
    },
}

EFB_NOTES = {
    [1] = {
        "DISPATCH",
        "Trip data is advisory only.",
        "Verify the filed route, alternates and fuel against company standards.",
        "Cross-check V-speeds against the actual weight and runway condition.",
        "Use the aircraft FMS for the filed flight plan.",
    },
    [2] = {
        "AVITAB",
        "AviTab is a separate plugin.",
        "The AVITAB app forwards to the same commands the suite hub uses.",
        "If the hub reports ABSENT, install and enable AviTab first.",
        "The aircraft's iPad panel is configured in AviTab.json.",
    },
    [3] = {
        "SUITE",
        "This tablet adds no flight-data readback.",
        "The PFD, EICAS and synoptics remain the authoritative displays.",
        "Panel state is shared with the Control Center and the hub.",
        "Reload Lua scripts after editing suite files.",
    },
}

local EFB_WINDOW_W = 520
local EFB_WINDOW_H = 700
local efb_wnd = nil

local function efb_clamp(v, lo, hi)
    v = tonumber(v) or lo
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function efb_adjust(key, delta, lo, hi)
    EFB_CONFIG[key] = efb_clamp((tonumber(EFB_CONFIG[key]) or lo) + delta, lo, hi)
end

local function efb_cycle(key, count)
    EFB_CONFIG[key] = ((tonumber(EFB_CONFIG[key]) or 1) - 1) % count + 1
end

local function efb_log(text)
    if type(logMsg) == "function" then logMsg("Citation X EFB: " .. tostring(text)) end
end

-- ------------------------------------------------------------- APP LAUNCHER --
local function efb_tile(label, id, page, color)
    if cxui_button(label .. "###efb_tile_" .. id, 220, 70, color) then
        efb_set_page(page)
    end
end

local function efb_draw_apps()
    cxui_muted("APPS", "small")
    cxui_spacing()

    efb_tile("PERFORMANCE", "perf", "perf", CXUI.color.accent)
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    efb_tile("CHECKLIST", "check", "check", CXUI.color.accent)
    cxui_spacing()

    efb_tile("ROUTE", "route", "route", CXUI.color.accent)
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    efb_tile("FUEL", "fuel", "fuel", CXUI.color.accent)
    cxui_spacing()

    efb_tile("NOTES", "notes", "notes", CXUI.color.accent)
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    efb_tile("AVITAB", "avitab", "avitab", CXUI.color.accent)
    cxui_spacing()

    cxui_section("TABLET")
    cxui_muted("Advisory planning only. Not AFM data.", "small")
    cxui_muted("No flight-data readback is drawn here.", "small")
end

local function efb_back(label)
    if cxui_button("< " .. label .. "###efb_back", 180, CXUI.row_h) then
        efb_set_page("apps")
    end
    cxui_spacing()
end

local function efb_pair(label, value, id, minus_fn, plus_fn)
    cxui_muted(label, "small")
    if cxui_button("-###efb_" .. id .. "_minus", 40, CXUI.row_h) then minus_fn() end
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    cxui_text(value, "body", CXUI.color.accent)
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    if cxui_button("+###efb_" .. id .. "_plus", 40, CXUI.row_h) then plus_fn() end
end

-- ------------------------------------------------------------- PERFORMANCE --
local function efb_isa_temp()
    return 15.0 - 1.98 * (EFB_CONFIG.pressure_alt / 1000.0)
end

local function efb_density_alt()
    return EFB_CONFIG.pressure_alt + 118.8 * (EFB_CONFIG.oat_c - efb_isa_temp())
end

local function efb_perf_values()
    local w  = EFB_CONFIG.weight_kg
    local f  = efb_clamp((w - 14000) / (19500 - 14000), 0, 1)
    local v1 = 104 + 16 * f
    local da = efb_density_alt()
    local hw = EFB_CONFIG.wind_kt
    local wind_factor = efb_clamp(1.0 - 0.015 * hw, 0.70, 1.30)
    local cond = ({ 1.00, 1.25, 1.55 })[EFB_CONFIG.rwy_condition] or 1.0
    local lcond = ({ 1.00, 1.30, 1.70 })[EFB_CONFIG.rwy_condition] or 1.0
    local wf = efb_clamp(w / 19500, 0.5, 1.0)

    local takeoff = 1600 * wf * wf * (1 + 0.10 * da / 1000) * wind_factor * cond
    local landing = 1050 * wf * wf * (1 + 0.07 * da / 1000) * wind_factor * lcond
    return v1, v1 + 5, v1 + 14, 112 + 10 * f, da, takeoff, landing
end

local function efb_draw_perf()
    efb_back("APPS")
    cxui_section("PERFORMANCE / ADVISORY")
    cxui_muted("Use +/- to set the planning inputs.", "small")

    efb_pair("GROSS WEIGHT", string.format("%d kg", EFB_CONFIG.weight_kg), "wt",
        function() efb_adjust("weight_kg", -500, 14000, 19500) end,
        function() efb_adjust("weight_kg", 500, 14000, 19500) end)
    efb_pair("PRESSURE ALT", string.format("%d ft", EFB_CONFIG.pressure_alt), "pa",
        function() efb_adjust("pressure_alt", -1000, 0, 14000) end,
        function() efb_adjust("pressure_alt", 1000, 0, 14000) end)
    efb_pair("OAT", string.format("%d C", EFB_CONFIG.oat_c), "oat",
        function() efb_adjust("oat_c", -5, -40, 45) end,
        function() efb_adjust("oat_c", 5, -40, 45) end)
    efb_pair("HEADWIND", string.format("%d kt", EFB_CONFIG.wind_kt), "wind",
        function() efb_adjust("wind_kt", -5, -30, 60) end,
        function() efb_adjust("wind_kt", 5, -30, 60) end)

    cxui_spacing()
    if cxui_button("RUNWAY: " .. EFB_CONFIG.condition_names[EFB_CONFIG.rwy_condition]
        .. "###efb_condition", 260, CXUI.row_h) then
        efb_cycle("rwy_condition", 3)
    end
    cxui_spacing()

    local v1, vr, v2, vref, da, takeoff, landing = efb_perf_values()
    cxui_section("COMPUTED")
    cxui_text(string.format("DENSITY ALT  %d ft", math.floor(da)), "small", CXUI.color.muted)
    cxui_text(string.format("V1 / VR / V2  %d / %d / %d KIAS",
        math.floor(v1), math.floor(vr), math.floor(v2)), "small", CXUI.color.text)
    cxui_text(string.format("VREF         %d KIAS", math.floor(vref)), "small", CXUI.color.text)
    cxui_text(string.format("T/O DIST     %d m", math.floor(takeoff)), "small", CXUI.color.text)
    cxui_text(string.format("LND DIST     %d m", math.floor(landing)), "small", CXUI.color.text)
    cxui_spacing()
    cxui_muted("Unfactored simulation estimates.", "small")
end

-- --------------------------------------------------------------- CHECKLIST --
local function efb_check_reset()
    EFB_CONFIG.check_done[EFB_CONFIG.check_phase] = {}
end

local function efb_draw_check()
    efb_back("APPS")
    local phase = EFB_CHECKS[EFB_CONFIG.check_phase]
    cxui_section("CHECKLIST / " .. phase.name)

    if cxui_button("PREV###efb_check_prev", 120, CXUI.row_h) then
        efb_cycle("check_phase", #EFB_CHECKS)
    end
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    if cxui_button("NEXT###efb_check_next", 120, CXUI.row_h) then
        efb_cycle("check_phase", #EFB_CHECKS)
    end
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    if cxui_button("RESET###efb_check_reset", 120, CXUI.row_h) then
        efb_check_reset()
    end
    cxui_spacing()

    local done = EFB_CONFIG.check_done[EFB_CONFIG.check_phase]
    if type(done) ~= "table" then done = {} EFB_CONFIG.check_done[EFB_CONFIG.check_phase] = done end
    for i, item in ipairs(phase.items) do
        local state = done[i] and "DONE" or "PENDING"
        if cxui_button(string.format("%02d  %s", i, item) .. "###efb_chk_" .. i,
                       470, CXUI.row_h) then
            done[i] = not done[i]
        end
        if type(imgui.SameLine) == "function" then imgui.SameLine() end
        cxui_text(state, "small", cxui_status_color(state))
    end

    cxui_spacing()
    local n, total = 0, #phase.items
    for i = 1, total do if done[i] then n = n + 1 end end
    cxui_progress(n / math.max(total, 1), 440, CXUI.color.on)
    cxui_muted(string.format("%d / %d items complete", n, total), "small")
end

-- ------------------------------------------------------------------- ROUTE --
local function efb_route_values()
    local alt  = efb_clamp(EFB_CONFIG.cruise_alt_ft, 5000, 45000)
    local tas  = efb_clamp(420 + (alt - 35000) / 8000 * 40, 360, 470)
    local burn = efb_clamp(1150 - (alt - 35000) / 8000 * 200, 820, 1320)
    local gs   = math.max(tas - EFB_CONFIG.wind_kt, 120)
    local hours = math.max(EFB_CONFIG.dist_nm, 1) / gs
    return tas, burn, gs, hours
end

local function efb_draw_route()
    efb_back("APPS")
    cxui_section("ROUTE / ADVISORY")

    if cxui_button("DEP  " .. EFB_AIRPORTS[EFB_CONFIG.dep_index] .. "###efb_dep",
                   220, CXUI.row_h) then
        efb_cycle("dep_index", #EFB_AIRPORTS)
    end
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    if cxui_button("DEST " .. EFB_AIRPORTS[EFB_CONFIG.dest_index] .. "###efb_dest",
                   220, CXUI.row_h) then
        efb_cycle("dest_index", #EFB_AIRPORTS)
    end
    cxui_spacing()

    efb_pair("DISTANCE", string.format("%d nm", EFB_CONFIG.dist_nm), "dist",
        function() efb_adjust("dist_nm", -10, 50, 3000) end,
        function() efb_adjust("dist_nm", 10, 50, 3000) end)
    efb_pair("CRUISE FL", string.format("FL%03d", EFB_CONFIG.cruise_alt_ft / 100), "alt",
        function() efb_adjust("cruise_alt_ft", -1000, 5000, 45000) end,
        function() efb_adjust("cruise_alt_ft", 1000, 5000, 45000) end)
    efb_pair("WIND", string.format("%d kt", EFB_CONFIG.wind_kt), "rwind",
        function() efb_adjust("wind_kt", -5, -30, 100) end,
        function() efb_adjust("wind_kt", 5, -30, 100) end)

    local tas, burn, gs, hours = efb_route_values()
    cxui_section("ESTIMATE")
    cxui_text(string.format("TAS %d kt   GS %d kt   BURN %d kg/h",
        math.floor(tas), math.floor(gs), math.floor(burn)), "small", CXUI.color.text)
    cxui_text(string.format("TIME  %.1f h  (%d nm)", hours, EFB_CONFIG.dist_nm),
        "small", CXUI.color.text)
    cxui_muted("Load the filed route in the aircraft FMS.", "small")
end

-- -------------------------------------------------------------------- FUEL --
local function efb_draw_fuel()
    efb_back("APPS")
    cxui_section("FUEL / ADVISORY")

    local tas, burn, gs, hours = efb_route_values()
    local trip = burn * hours
    local cont = trip * ({ 0.05, 0.10, 0.15 })[EFB_CONFIG.contingency]
    local altn = burn * (EFB_CONFIG.alternate_min / 60)
    local resv = burn * (EFB_CONFIG.reserve_min / 60)
    local total = trip + cont + altn + resv + EFB_CONFIG.taxi_kg

    efb_pair("TAXI", string.format("%d kg", EFB_CONFIG.taxi_kg), "taxi",
        function() efb_adjust("taxi_kg", -10, 50, 600) end,
        function() efb_adjust("taxi_kg", 10, 50, 600) end)
    if cxui_button("CONTINGENCY " .. EFB_CONFIG.cont_names[EFB_CONFIG.contingency]
        .. "###efb_cont", 260, CXUI.row_h) then
        efb_cycle("contingency", 3)
    end
    cxui_spacing()
    efb_pair("ALTERNATE", string.format("%d min", EFB_CONFIG.alternate_min), "altn",
        function() efb_adjust("alternate_min", -5, 0, 90) end,
        function() efb_adjust("alternate_min", 5, 0, 90) end)
    efb_pair("RESERVE", string.format("%d min", EFB_CONFIG.reserve_min), "resv",
        function() efb_adjust("reserve_min", -5, 15, 120) end,
        function() efb_adjust("reserve_min", 5, 15, 120) end)

    cxui_section("PLAN")
    cxui_text(string.format("TRIP       %5d kg", math.floor(trip)), "small", CXUI.color.text)
    cxui_text(string.format("CONT       %5d kg", math.floor(cont)), "small", CXUI.color.text)
    cxui_text(string.format("ALTERNATE  %5d kg", math.floor(altn)), "small", CXUI.color.text)
    cxui_text(string.format("RESERVE    %5d kg", math.floor(resv)), "small", CXUI.color.text)
    cxui_text(string.format("TAXI       %5d kg", EFB_CONFIG.taxi_kg), "small", CXUI.color.text)
    cxui_text(string.format("TOTAL      %5d kg", math.floor(total)), "small", CXUI.color.accent)
    cxui_spacing()
    cxui_progress(efb_clamp(total / 7000, 0, 1), 440, CXUI.color.on)
end

-- ------------------------------------------------------------------- NOTES --
local function efb_draw_notes()
    efb_back("APPS")
    local note = EFB_NOTES[EFB_CONFIG.note_page] or EFB_NOTES[1]
    cxui_section("NOTES / " .. note[1])
    for i = 2, #note do cxui_muted(note[i], "small") end
    cxui_spacing()
    if cxui_button("NEXT NOTE###efb_note_next", 180, CXUI.row_h) then
        efb_cycle("note_page", 3)
    end
end

-- ------------------------------------------------------------------ AVITAB --
local function efb_avitab_call(name)
    local fn = _G[name]
    if type(fn) == "function" then fn() end
end

local function efb_draw_avitab()
    efb_back("APPS")
    cxui_section("AVITAB")
    if cxui_button("CHARTS###efb_av_charts", 220, 64, CXUI.color.accent) then
        efb_avitab_call("citationx_avitab_charts")
    end
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    if cxui_button("MAPS###efb_av_maps", 220, 64, CXUI.color.accent) then
        efb_avitab_call("citationx_avitab_maps")
    end
    cxui_spacing()
    if cxui_button("ROUTES###efb_av_routes", 220, 64, CXUI.color.accent) then
        efb_avitab_call("citationx_avitab_routes")
    end
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    if cxui_button("AIRPORTS###efb_av_airports", 220, 64, CXUI.color.accent) then
        efb_avitab_call("citationx_avitab_airports")
    end
    cxui_spacing()
    if cxui_button("HOME###efb_av_home", 220, 64) then
        efb_avitab_call("citationx_avitab_home")
    end
    if type(imgui.SameLine) == "function" then imgui.SameLine() end
    if cxui_button("SHOW / HIDE TABLET###efb_av_toggle", 220, 64) then
        efb_avitab_call("citationx_avitab_toggle")
    end
    cxui_spacing()
    cxui_muted("AviTab is a separate plugin. The hub reports ABSENT if it is not installed.", "small")
end

-- --------------------------------------------------------------- WINDOW LIFE --
function efb_create_window()
    if efb_wnd then return efb_wnd end
    if type(cxui_create_window) ~= "function" then return nil end
    efb_wnd = cxui_create_window(EFB_WINDOW_W, EFB_WINDOW_H, "Citation X EFB",
        "efb_on_build", "efb_on_close", 520, 24)
    cxui_show(efb_wnd, false)
    return efb_wnd
end

function efb_on_close(wnd)
    local _ = wnd
    efb_wnd = nil
end

function efb_toggle_panel(on)
    if on == nil then on = not EFB_CONFIG.panel_enabled end
    EFB_CONFIG.panel_enabled = (on == true)
    if EFB_CONFIG.panel_enabled then efb_create_window() end
    cxui_show(efb_wnd, EFB_CONFIG.panel_enabled)
    if EFB_CONFIG.panel_enabled and type(float_wnd_bring_to_front) == "function" then
        float_wnd_bring_to_front(efb_wnd)
    end
    efb_log("EFB " .. (EFB_CONFIG.panel_enabled and "ON" or "OFF"))
end

function efb_aircraft_guard()
    if PLANE_ICAO ~= "C750" and EFB_CONFIG.panel_enabled then
        efb_toggle_panel(false)
    end
end

function efb_set_page(page)
    if type(page) ~= "string" then page = "apps" end
    EFB_CONFIG.page = page
end

-- ----------------------------------------------------------------- BUILDER --
function efb_on_build(wnd, x, y)
    local _ = wnd
    local _x = x
    local _y = y
    if PLANE_ICAO ~= "C750" then return end
    if EFB_CONFIG.panel_enabled == false then return end
    if type(imgui) ~= "table" then return end

    local style = cxui_begin_style()
    cxui_text("CITATION X")
    cxui_text("ELECTRONIC FLIGHT BAG", "small", CXUI.color.accent)
    if type(imgui.Separator) == "function" then imgui.Separator() end
    cxui_spacing()

    local page = EFB_CONFIG.page
    if page == "perf" then
        efb_draw_perf()
    elseif page == "check" then
        efb_draw_check()
    elseif page == "route" then
        efb_draw_route()
    elseif page == "fuel" then
        efb_draw_fuel()
    elseif page == "notes" then
        efb_draw_notes()
    elseif page == "avitab" then
        efb_draw_avitab()
    else
        efb_draw_apps()
    end

    cxui_spacing()
    if cxui_button("HIDE PANEL###efb_hide", 170, CXUI.row_h) then
        efb_toggle_panel(false)
    end
    cxui_muted("ADVISORY - SIM USE ONLY", "small")
    cxui_end_style(style)
end

-- ------------------------------------------------------------- COMMANDS -----
create_command("CitationXSuite/efb_toggle",
    "Citation X Suite: toggle the electronic flight bag", "efb_toggle_panel()", "", "")
create_command("CitationXSuite/efb_apps",
    "Citation X Suite: EFB app launcher", "efb_toggle_panel(true) efb_set_page('apps')", "", "")
create_command("CitationXSuite/efb_perf",
    "Citation X Suite: EFB performance app", "efb_toggle_panel(true) efb_set_page('perf')", "", "")
create_command("CitationXSuite/efb_check",
    "Citation X Suite: EFB checklist app", "efb_toggle_panel(true) efb_set_page('check')", "", "")
create_command("CitationXSuite/efb_route",
    "Citation X Suite: EFB route app", "efb_toggle_panel(true) efb_set_page('route')", "", "")
create_command("CitationXSuite/efb_fuel",
    "Citation X Suite: EFB fuel app", "efb_toggle_panel(true) efb_set_page('fuel')", "", "")
create_command("CitationXSuite/efb_notes",
    "Citation X Suite: EFB notes app", "efb_toggle_panel(true) efb_set_page('notes')", "", "")
create_command("CitationXSuite/efb_avitab",
    "Citation X Suite: EFB AviTab app", "efb_toggle_panel(true) efb_set_page('avitab')", "", "")

add_macro("Citation X Suite: EFB tablet", "efb_toggle_panel()")
add_macro("Citation X Suite: EFB app launcher", "efb_toggle_panel(true) efb_set_page('apps')")
add_macro("Citation X Suite: EFB performance", "efb_toggle_panel(true) efb_set_page('perf')")
add_macro("Citation X Suite: EFB checklist", "efb_toggle_panel(true) efb_set_page('check')")
add_macro("Citation X Suite: EFB AviTab", "efb_toggle_panel(true) efb_set_page('avitab')")

efb_create_window()
-- An aircraft reload destroys the floating window and leaves the tablet
-- hidden; open it with the aircraft so the EFB is there on load.
if PLANE_ICAO == "C750" and type(cxui_create_window) == "function" then
    efb_toggle_panel(true)
end
do_often("efb_aircraft_guard()")
efb_log("EFB loaded (6 apps)")
