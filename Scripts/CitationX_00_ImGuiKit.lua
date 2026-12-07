-- ============================================================================
--  CESSNA CITATION X SUITE — SHARED ImGui KIT
--  X-Plane 12  |  FlyWithLua NG+ 2.8+ (ImGui floating windows)
-- ----------------------------------------------------------------------------
--  Loads after CitationX_00_Core.lua and before every panel. Owns the single
--  copy of the minimal ImGui palette and the small set of primitives the
--  Control Center and the converted panels share.
--
--  Visual rules (2026-11-30 request — supersedes the 2026-11-22 "no orange"
--  palette; square corners and regular fonts from that pass are kept):
--    * Minimal black and white: black field, white ink, grey hairlines.
--    * Neon orange #FF6A00 is the PRIMARY accent — section headers, primary
--      buttons, the selected/active item. It is the only decorative colour.
--    * Every other colour is a state: green ON/DONE, amber CAUTION/PENDING,
--      red FAIL/TRIGGERED, grey OFF/ABSENT.
--    * Neo Grotesque REGULAR only — no bold faces, no title/heading aliases.
--    * Square corners — FrameRounding / WindowRounding / ChildRounding = 0.
--    * Colours are ImGui's 0xAABBGGRR (FlyWithLua demo: 0xFF0000FF = red).
--
--  Prefix: CXUI / cxui_*. No datarefs, commands, windows or callbacks here, so
--  this file cannot quarantine a panel. Every `imgui` call resolves at draw
--  time and is guarded, which keeps the offline harnesses working.
-- ============================================================================

CXUI = {
    color = {
        -- Neutral surfaces: black field, white ink, greys in between.
        window    = 0xFF000000,  -- #000000 window field
        surface   = 0xFF111111,  -- #111111 grouped row / button
        surface2  = 0xFF1A1A1A,  -- #1A1A1A alternating row
        text      = 0xFFFFFFFF,  -- #FFFFFF primary ink
        muted     = 0xFFB8B8B8,  -- #B8B8B8 secondary ink
        dim       = 0xFF6E6E6E,  -- #6E6E6E tertiary ink
        button    = 0xFF111111,  -- #111111
        hover     = 0xFF222222,  -- #222222
        pressed   = 0xFF2E2E2E,  -- #2E2E2E
        separator = 0xFF333333,  -- #333333 hairline
        track     = 0xFF262626,  -- #262626 gauge trough
        -- Neon orange is the primary accent; the rest are states only.
        accent    = 0xFF006AFF,  -- #FF6A00 primary / selected / active
        on        = 0xFF58D130,  -- #30D158 state: ON / DONE / OK
        active    = 0xFF006AFF,  -- #FF6A00 state: ACTIVE / ARMED (primary)
        warn      = 0xFF00CCFF,  -- #FFCC00 state: CAUTION / PENDING
        bad       = 0xFF303BFF,  -- #FF3B30 state: FAIL / TRIGGERED
    },

    -- Both aliases point at the regular .ttf in Custom_Fonts. There is no bold
    -- alias by design; a larger regular face is used where a title is needed.
    font = { body = "CCBody", small = "CCSmall" },

    margin  = 16,
    row_h   = 28,
    label_w = 210,
    state_w = 92,

    -- Window lifecycle state. Every suite window is created once and then only
    -- hidden or shown. FlyWithLua's float_wnd_destroy() frees the native window
    -- asynchronously and leaves the Lua handle dangling, and touching a window
    -- from inside its own builder (or a sibling builder in the same frame)
    -- invalidates ImGui's current window while that builder is still issuing
    -- buttons - that is the ImGui::ButtonEx crash of 2026-12-05. Native calls
    -- are therefore queued and flushed after the builder returned, and a close
    -- means hide, never destroy.
    builders   = {},
    oncloses   = {},
    titles     = {},
    dead       = {},
    in_builder = false,
    deferred_visibility = {},
    deferred_moves = {},
    deferred_close = {},
    drag_last  = {},
}

-- --------------------------------------------------------------- IMGUI ENUM --
-- The sim exposes imgui.constant; the numeric 1.92 values below are the mock
-- fallback so the harnesses can draw without the plugin.
local COLOR_FALLBACK = {
    Text = 0, TextDisabled = 1, WindowBg = 2, ChildBg = 3, PopupBg = 4,
    Border = 5, FrameBg = 7, FrameBgHovered = 8, FrameBgActive = 9,
    Button = 21, ButtonHovered = 22, ButtonActive = 23, Separator = 27,
    PlotHistogram = 40,
}
local VAR_FALLBACK = {
    WindowPadding = 2, WindowRounding = 3, ChildRounding = 7,
    FramePadding = 11, FrameRounding = 12, ItemSpacing = 14,
    ScrollbarRounding = 17, GrabRounding = 18, TabRounding = 21,
}

local function cxui_enum(kind, name)
    local group = (type(imgui) == "table" and imgui.constant)
        and imgui.constant[kind] or nil
    if type(group) == "table" and group[name] ~= nil then return group[name] end
    return (kind == "Col" and COLOR_FALLBACK or VAR_FALLBACK)[name]
end

function cxui_push_color(name, col)
    local id = cxui_enum("Col", name)
    if id ~= nil and type(imgui.PushStyleColor) == "function" then
        imgui.PushStyleColor(id, col)
        return true
    end
    return false
end

function cxui_pop_color(count)
    for _ = 1, (count or 1) do
        if type(imgui.PopStyleColor) == "function" then imgui.PopStyleColor() end
    end
end

function cxui_push_var(name, a, b)
    local id = cxui_enum("StyleVar", name)
    if id == nil then return false end
    if b ~= nil then
        if type(imgui.PushStyleVar_2) == "function" then
            imgui.PushStyleVar_2(id, a, b)
            return true
        end
    elseif type(imgui.PushStyleVar) == "function" then
        imgui.PushStyleVar(id, a)
        return true
    end
    return false
end

function cxui_pop_var(count)
    for _ = 1, (count or 1) do
        if type(imgui.PopStyleVar) == "function" then imgui.PopStyleVar() end
    end
end

-- ------------------------------------------------------------- FONT HANDLING --
local font_names = nil

local function cxui_font_list()
    if font_names ~= nil then return font_names end
    font_names = {}
    local getter = nil
    if type(imgui) == "table" then getter = imgui.get_font_list or imgui.GetFontList end
    if type(getter) == "function" then
        local ok, list = pcall(getter)
        if ok and type(list) == "table" then
            for _, n in ipairs(list) do font_names[tostring(n):lower()] = true end
        end
    end
    return font_names
end

function cxui_push_font(name)
    -- If the atlas is not queryable, trust the alias and let FlyWithLua fall
    -- back. If it is queryable, never push an alias that is not loaded.
    local names = cxui_font_list()
    if next(names) ~= nil and names[tostring(name):lower()] ~= true then
        return false
    end
    local ok = pcall(imgui.PushFont, name)
    return ok
end

function cxui_pop_font(pushed)
    if pushed and type(imgui.PopFont) == "function" then imgui.PopFont() end
end

-- ------------------------------------------------------------------- TEXT ----
-- kind: "small" (12 px) or anything else (15 px). Both are regular weight.
function cxui_text(text, kind, col)
    if type(imgui.TextUnformatted) ~= "function" then return end
    local pushed = cxui_push_color("Text", col or CXUI.color.text)
    local font = cxui_push_font(kind == "small" and CXUI.font.small or CXUI.font.body)
    imgui.TextUnformatted(tostring(text or ""))
    cxui_pop_font(font)
    cxui_pop_color(pushed and 1 or 0)
end

function cxui_muted(text, kind)
    cxui_text(text, kind, CXUI.color.muted)
end

-- State language for every row pill in the suite: green is on/done, orange
-- is the primary active state, amber is caution, red is failure and grey is
-- off/absent. Decorative text never uses these colours.
function cxui_status_color(state)
    if state == "ON" or state == "SHOWN" or state == "DONE" or state == "OK" then
        return CXUI.color.on
    end
    if state == "ACTIVE" or state == "ARMED" or state == "REC"
       or state == "OPEN" or state == "MENU" then
        return CXUI.color.accent
    end
    if state == "TRIGGERED" or state == "FAIL" or state == "BAD" then
        return CXUI.color.bad
    end
    if state == "WARN" or state == "CAUTION" or state == "PENDING"
       or state == "UNSTABLE" then
        return CXUI.color.warn
    end
    if state == "OFF" or state == "HIDDEN" or state == "IDLE" then
        return CXUI.color.muted
    end
    return CXUI.color.dim
end

-- ---------------------------------------------------------------- BUTTONS ----
-- label must include a unique "###id" so ImGui does not merge same-named rows.
function cxui_button(label, w, h, col)
    if type(imgui.Button) ~= "function" then return false end
    local pushed = col and cxui_push_color("Button", col) or false
    local clicked = imgui.Button(label, w, h)
    cxui_pop_color(pushed and 1 or 0)
    return clicked == true
end

function cxui_sameline()
    if type(imgui) == "table" and type(imgui.SameLine) == "function" then
        imgui.SameLine()
    end
end

-- Width the current window can really use, scrollbar included. Rows that use a
-- configured constant (446 - margins) overflow into the scrollbar as soon as
-- the content grows, which is how a full-width row ends up with its right edge
-- under the scrollbar - unclickable, and it looks like a broken hit box.
-- Returns the fallback when the binding is unavailable (test harnesses).
function cxui_avail_w(fallback)
    if type(imgui) ~= "table" or type(imgui.GetContentRegionAvail) ~= "function" then
        return fallback
    end
    local ok, w = pcall(imgui.GetContentRegionAvail)
    if ok and type(w) == "number" and w > 80 then return w end
    return fallback
end

-- A clickable label + coloured state pill on one line (the hub's row pattern).
--
-- w is AUTHORITATIVE when given: the label absorbs exactly what the pill does
-- not use, minus the 8 px horizontal ItemSpacing cxui_begin_style() pushes, so
-- label + gutter + pill == w. The previous version accepted w and ignored it,
-- drawing a fixed 210 px label: every row was shorter than its window, and the
-- leftover strip of window surface looked clickable but did nothing. That was
-- the pilot's "the click zones of the buttons are buggy" (2026-12-07).
local ROW_GAP = 8

function cxui_row(label, state, id, w, label_w, state_w)
    local sw = state_w or CXUI.state_w
    local lw
    if w then
        lw = math.max(60, w - sw - ROW_GAP)
    else
        lw = label_w or CXUI.label_w
    end
    local clicked = cxui_button(label .. "###" .. id, lw, CXUI.row_h)
    cxui_sameline()
    local pushed = cxui_push_color("Text", cxui_status_color(state))
    if cxui_button(tostring(state) .. "###" .. id .. "_state", sw, CXUI.row_h) then
        clicked = true
    end
    cxui_pop_color(pushed and 1 or 0)
    return clicked
end

-- ------------------------------------------------------------ STATE CACHE ---
-- Panel rows ask their module for a state string every frame, and every state()
-- formats a string. Four refreshes a second is plenty for a label and keeps the
-- per-frame path free of pcall + string.format churn. The cache is disabled
-- when no sim clock is available (test harnesses), so a click still updates the
-- row on the very next frame there.
local sim_time_ref = nil

function cxui_now()
    if sim_time_ref == nil then
        if type(XPLMFindDataRef) == "function" then
            sim_time_ref = XPLMFindDataRef("sim/time/total_running_time_sec") or false
        else
            sim_time_ref = false
        end
    end
    if sim_time_ref and type(XPLMGetDataf) == "function" then
        local ok, v = pcall(XPLMGetDataf, sim_time_ref)
        if ok and type(v) == "number" then return v end
    end
    return nil
end

CXUI.cache = {}

function cxui_state_cached(id, read, ttl)
    local now = cxui_now()
    if not now or now <= 0 or type(read) ~= "function" then
        local ok, text = pcall(read)
        if ok and type(text) == "string" then return text end
        return "ABSENT"
    end
    local e = CXUI.cache[id]
    if e and (now - e.t) < (ttl or 0.25) then return e.text end
    local ok, text = pcall(read)
    if not ok or type(text) ~= "string" then text = "ABSENT" end
    CXUI.cache[id] = { t = now, text = text }
    return text
end

-- Same window, for a non-string value (used by the flow rows' progress).
function cxui_value_cached(id, read, ttl)
    local now = cxui_now()
    if not now or now <= 0 or type(read) ~= "function" then return read() end
    local e = CXUI.cache[id]
    if e and (now - e.t) < (ttl or 0.25) then return e.value end
    local ok, v = pcall(read)
    if not ok then v = nil end
    CXUI.cache[id] = { t = now, value = v }
    return v
end

function cxui_state_invalidate(id)
    if id ~= nil then
        CXUI.cache[id] = nil
    else
        CXUI.cache = {}
    end
end

-- Section headings carry the primary neon orange; the hairline stays grey.
function cxui_section(label)
    cxui_text(label, "small", CXUI.color.accent)
    if type(imgui.Separator) == "function" then imgui.Separator() end
    cxui_spacing()
end

function cxui_spacing()
    if type(imgui.Spacing) == "function" then imgui.Spacing() end
end

-- The optional colour lets a gauge report its own state (green/amber/red)
-- without a second writable dataref; the stack is balanced by construction.
function cxui_progress(fraction, w, col)
    if type(imgui.ProgressBar) ~= "function" then return end
    local f = math.max(0, math.min(1, tonumber(fraction) or 0))
    local pushed = col and cxui_push_color("PlotHistogram", col) or false
    imgui.ProgressBar(f, w or 240, 14, "")
    cxui_pop_color(pushed and 1 or 0)
end

-- ----------------------------------------------------------- WINDOW STYLE ----
-- Call at the top of a builder; pass the returned token to cxui_end_style at
-- the bottom. Every push is counted so the stack always balances.
function cxui_begin_style()
    local s = { colors = 0, vars = 0 }
    local vars = {
        { "WindowPadding", CXUI.margin, 12 },
        { "FramePadding", 12, 7 },
        { "ItemSpacing", 8, 6 },
        { "FrameRounding", 0 },
        { "WindowRounding", 0 },
        { "ChildRounding", 0 },
        { "ScrollbarRounding", 0 },
        { "GrabRounding", 0 },
        { "TabRounding", 0 },
    }
    for _, v in ipairs(vars) do
        if cxui_push_var(v[1], v[2], v[3]) then s.vars = s.vars + 1 end
    end
    local colors = {
        { "WindowBg", CXUI.color.window },
        { "Border", CXUI.color.separator },
        { "Button", CXUI.color.button },
        { "ButtonHovered", CXUI.color.hover },
        { "ButtonActive", CXUI.color.pressed },
        { "Separator", CXUI.color.separator },
        { "FrameBg", CXUI.color.surface },
        { "FrameBgHovered", CXUI.color.hover },
        { "FrameBgActive", CXUI.color.pressed },
    }
    for _, c in ipairs(colors) do
        if cxui_push_color(c[1], c[2]) then s.colors = s.colors + 1 end
    end
    return s
end

function cxui_end_style(s)
    if type(s) ~= "table" then return end
    cxui_pop_color(s.colors)
    cxui_pop_var(s.vars)
end

-- ------------------------------------------------------------ WINDOW CHROME --
-- The suite used FlyWithLua decoration 1 (X-Plane's native title bar). The
-- pilot asked for the X-Plane chrome to go away, so every window is created
-- undecorated (mode 2: no decoration, but clicks are still captured) and this
-- header is drawn instead: a flat dark strip with the window title, a drag
-- area and a close button. Title text and drag live in the content area, so
-- they follow the suite's palette and square-corner style.

-- Desktop bounds in global boxels (y grows upward from the main monitor's
-- bottom-left). Falls back to the FlyWithLua screen globals in the harnesses.
local function cxui_screen_bounds()
    if type(XPLMGetScreenBoundsGlobal) == "function" then
        local ok, l, t, r, b = pcall(XPLMGetScreenBoundsGlobal)
        if ok and tonumber(l) and tonumber(t)
            and tonumber(r) and tonumber(b) then
            return l, t, r, b
        end
    end
    local w = tonumber(SCREEN_WIDTH) or 1920
    local h = tonumber(SCREEN_HIGHT) or 1080
    return 0, h, w, 0
end

-- Keep at least a header-sized strip of the window on the desktop. A panel
-- dragged fully off screen makes X-Plane clip the ImGui viewport, and a
-- clipped viewport is exactly where a builder can end up with no current
-- ImGui window while it is still issuing buttons.
function cxui_clamp_geometry(l, t, r, b)
    local sl, st, sr, sb = cxui_screen_bounds()
    local w, h = r - l, t - b
    if w <= 0 then w = 240 end
    if h <= 0 then h = 240 end
    local keep_x = math.min(120, w)
    local keep_y = math.min(26, h)
    local min_l, max_l = sl - (w - keep_x), sr - keep_x
    local min_t, max_t = sb + keep_y, st
    if l < min_l then l = min_l end
    if l > max_l then l = max_l end
    if t < min_t then t = min_t end
    if t > max_t then t = max_t end
    return l, t, l + w, t - h
end

local function cxui_header(wnd)
    if type(imgui) ~= "table" then return end
    local title = tostring(CXUI.titles[wnd] or "")
    local avail = 300
    if type(imgui.GetContentRegionAvail) == "function" then
        local ok, w = pcall(imgui.GetContentRegionAvail)
        if ok and type(w) == "number" and w > 40 then avail = w end
    end

    local vars, colors = 0, 0
    if cxui_push_var("FramePadding", 8, 4) then vars = vars + 1 end
    if cxui_push_var("ItemSpacing", 6, 3) then vars = vars + 1 end
    if cxui_push_var("FrameRounding", 0) then vars = vars + 1 end
    -- Left-align the title inside its drag button; ignored by harnesses that
    -- do not expose ButtonTextAlign.
    if cxui_push_var("ButtonTextAlign", 0, 0.5) then vars = vars + 1 end
    if cxui_push_color("Button", CXUI.color.surface) then colors = colors + 1 end
    if cxui_push_color("ButtonHovered", CXUI.color.hover) then colors = colors + 1 end
    if cxui_push_color("ButtonActive", CXUI.color.pressed) then colors = colors + 1 end
    if cxui_push_color("Text", CXUI.color.muted) then colors = colors + 1 end
    local font = cxui_push_font(CXUI.font.small)

    -- The drawing itself runs protected: a single failing ImGui primitive must
    -- not leave the style/font stack pushed for every later window, and the
    -- dispatcher's pcall cannot restore it. The pops below always run.
    local ok_draw, err_draw = pcall(function()
        if #title > 32 then title = title:sub(1, 31) .. "..." end
        if type(imgui.Button) == "function" then
            imgui.Button(title .. "###cxui_header_" .. tostring(wnd),
                         math.max(60, avail - 30), 20)
        end

        -- Drag: while the header button is held, queue an absolute window geometry
        -- derived from the geometry captured when the drag started. The native call
        -- (float_wnd_set_geometry) is applied by cxui_flush_native() after the
        -- builder returns, because touching a window from inside its own builder
        -- invalidates ImGui's current window and crashed ImGui::ButtonEx.
        local active = false
        if type(imgui.IsItemActive) == "function" then
            local ok, v = pcall(imgui.IsItemActive)
            active = ok and v == true
        end
        if active then
            local mx, my = 0, 0
            if type(imgui.GetMousePos) == "function" then
                local ok, px, py = pcall(imgui.GetMousePos)
                if ok then mx, my = tonumber(px) or 0, tonumber(py) or 0 end
            end
            local drag = CXUI.drag_last[wnd]
            if not drag and type(float_wnd_get_geometry) == "function" then
                local ok, l, t, r, b = pcall(float_wnd_get_geometry, wnd)
                if ok and tonumber(l) and tonumber(t)
                    and tonumber(r) and tonumber(b) then
                    drag = { mx = mx, my = my, l = l, t = t, r = r, b = b }
                    CXUI.drag_last[wnd] = drag
                end
            end
            if drag then
                -- Native boxels vs ImGui units: on a scaled display the two can
                -- differ by the backing scale. Detect a 2x/0.5x mismatch once.
                local scale = 1
                if drag.scale == nil then
                    drag.scale = 1
                    if type(float_wnd_get_dimensions) == "function"
                        and type(imgui.GetWindowSize) == "function" then
                        local okn, nw = pcall(float_wnd_get_dimensions, wnd)
                        local oki, iw = pcall(imgui.GetWindowSize)
                        if okn and oki and tonumber(nw) and tonumber(iw) and iw > 0 then
                            local ratio = nw / iw
                            if ratio > 1.5 or ratio < 0.67 then drag.scale = ratio end
                        end
                    end
                end
                scale = drag.scale or 1
                local dx, dy = (mx - drag.mx) * scale, (my - drag.my) * scale
                if math.abs(dx) >= 1 or math.abs(dy) >= 1 then
                    -- ImGui mouse y grows downward, window geometry is y-up.
                    local l, t, r, b = cxui_clamp_geometry(
                        drag.l + dx, drag.t - dy, drag.r + dx, drag.b - dy)
                    CXUI.deferred_moves[#CXUI.deferred_moves + 1] =
                        { wnd = wnd, l = l, t = t, r = r, b = b }
                end
            end
        else
            CXUI.drag_last[wnd] = nil
        end

        if type(imgui.SameLine) == "function" then imgui.SameLine() end
        local close = false
        if type(imgui.Button) == "function" then
            close = imgui.Button("X###cxui_close_" .. tostring(wnd), 22, 20)
        end
        if close then
            -- Close = hide. Never float_wnd_destroy(): the handle would dangle and
            -- the panel could not be reopened without recreating the window.
            CXUI.deferred_close[#CXUI.deferred_close + 1] = wnd
        end
        if type(imgui.Separator) == "function" then imgui.Separator() end
    end)
    if not ok_draw then
        logMsg("Citation X Suite: window chrome failed: " .. tostring(err_draw))
    end

    cxui_pop_font(font)
    cxui_pop_color(colors)
    cxui_pop_var(vars)
end

-- -------------------------------------------------------- WINDOW LIFECYCLE ----
-- FlyWithLua calls a global builder by name between ImGui Begin/End. We route
-- every suite window through one dispatcher so the kit always knows when a
-- builder is active and can defer visibility changes until it has returned.
function cxui_dispatch_build(wnd, x, y)
    if CXUI.dead[wnd] then return end
    local name = CXUI.builders[wnd]
    local fn = type(name) == "string" and _G[name] or nil
    if type(fn) ~= "function" then return end
    CXUI.in_builder = true
    local ok_hdr, err_hdr = pcall(cxui_header, wnd)
    if not ok_hdr then
        logMsg("Citation X Suite: header failed: " .. tostring(err_hdr))
    end
    local ok, err = pcall(fn, wnd, x, y)
    CXUI.in_builder = false
    if not ok then
        logMsg("Citation X Suite: builder " .. tostring(name) .. " failed: " .. tostring(err))
        error(err, 0)
    end
end

function cxui_dispatch_close(wnd)
    -- Only reached when FlyWithLua itself destroys the native window (script
    -- reload, or an aircraft change tearing windows down). The suite never
    -- calls float_wnd_destroy(), so every close button arrives here through
    -- the deferred hide path below instead.
    local name = CXUI.oncloses[wnd]
    CXUI.builders[wnd] = nil
    CXUI.oncloses[wnd] = nil
    CXUI.titles[wnd] = nil
    CXUI.dead[wnd] = true
    CXUI.drag_last[wnd] = nil

    local q = CXUI.deferred_visibility
    for i = #q, 1, -1 do
        if q[i].wnd == wnd then table.remove(q, i) end
    end
    for i = #CXUI.deferred_moves, 1, -1 do
        if CXUI.deferred_moves[i].wnd == wnd then table.remove(CXUI.deferred_moves, i) end
    end
    for i = #CXUI.deferred_close, 1, -1 do
        if CXUI.deferred_close[i] == wnd then table.remove(CXUI.deferred_close, i) end
    end

    if type(name) ~= "string" then return end
    local fn = _G[name]
    if type(fn) == "function" then
        local ok, err = pcall(fn, wnd)
        if not ok then logMsg("Citation X Suite: close callback " .. name .. " failed: " .. tostring(err)) end
    end
end

-- Hide a window and tell its panel, so the panel's own enabled flag follows
-- the close. No native window is ever freed, which keeps the handle valid and
-- makes reopen a plain show.
function cxui_hide(wnd, notify)
    if not wnd then return end
    CXUI.drag_last[wnd] = nil
    if CXUI.dead[wnd] then return end
    if type(float_wnd_set_visible) == "function" then
        local ok, err = pcall(float_wnd_set_visible, wnd, 0)
        if not ok then
            logMsg("Citation X Suite: hide failed: " .. tostring(err))
            return
        end
    end
    if notify ~= true then return end
    local name = CXUI.oncloses[wnd]
    if type(name) ~= "string" then return end
    local fn = _G[name]
    if type(fn) == "function" then
        local ok, err = pcall(fn, wnd)
        if not ok then
            logMsg("Citation X Suite: close callback " .. name .. " failed: " .. tostring(err))
        end
    end
end

-- Flushed by do_every_frame, which ImGuiKit registers before any panel loads.
-- No native window is ever hidden or moved while a builder is still on the Lua
-- stack. Dragging the custom header and the header's close button both queue
-- their native calls here.
function cxui_flush_visibility()
    if CXUI.in_builder then return end
    local q = CXUI.deferred_visibility
    if #q == 0 then return end
    CXUI.deferred_visibility = {}
    if type(float_wnd_set_visible) ~= "function" then return end
    for _, item in ipairs(q) do
        if item.wnd and not CXUI.dead[item.wnd] then
            local ok, err = pcall(float_wnd_set_visible, item.wnd, item.on and 1 or 0)
            if not ok then
                logMsg("Citation X Suite: deferred visibility failed: " .. tostring(err))
            end
        end
    end
end

function cxui_flush_native()
    if CXUI.in_builder then return end

    local moves = CXUI.deferred_moves
    if #moves > 0 then
        CXUI.deferred_moves = {}
        if type(float_wnd_set_geometry) == "function" then
            for _, m in ipairs(moves) do
                if m.wnd and m.l and m.t and m.r and m.b
                    and not CXUI.dead[m.wnd] then
                    pcall(float_wnd_set_geometry, m.wnd, m.l, m.t, m.r, m.b)
                end
            end
        end
    end

    local closes = CXUI.deferred_close
    if #closes > 0 then
        CXUI.deferred_close = {}
        for _, wnd in ipairs(closes) do
            cxui_hide(wnd, true)
        end
    end
end

-- Creates an ImGui floating window and returns it. The real builder/onclose
-- names stay in CXUI maps; FlyWithLua receives the two dispatchers above.
-- x/y are top-left offsets from the desktop corner, as the panels have always
-- passed them; the global geometry is derived from the screen bounds.
function cxui_create_window(w, h, title, builder, onclose, x, y)
    if SUPPORTS_FLOATING_WINDOWS == false then
        logMsg("Citation X Suite: this FlyWithLua has no floating windows")
        return nil
    end
    -- Decoration 2: no X-Plane title bar, but clicks are still captured. The
    -- suite draws its own header (cxui_header) instead.
    local wnd = float_wnd_create(w, h, 2, true)
    if not wnd then return nil end
    CXUI.builders[wnd] = builder
    CXUI.oncloses[wnd] = onclose
    CXUI.titles[wnd] = title
    if type(float_wnd_set_title) == "function" then
        float_wnd_set_title(wnd, title)
    end
    if type(float_wnd_set_imgui_builder) == "function" then
        float_wnd_set_imgui_builder(wnd, "cxui_dispatch_build")
    end
    if type(float_wnd_set_onclose) == "function" then
        float_wnd_set_onclose(wnd, "cxui_dispatch_close")
    end
    if x ~= nil and y ~= nil and type(float_wnd_set_geometry) == "function" then
        local sl, st = cxui_screen_bounds()
        local l, t = sl + x, st - y
        pcall(float_wnd_set_geometry, wnd, l, t, l + w, t - h)
    elseif x ~= nil and y ~= nil and type(float_wnd_set_position) == "function" then
        float_wnd_set_position(wnd, x, y)
    end
    return wnd
end

function cxui_show(wnd, on)
    if not wnd or CXUI.dead[wnd] then return end
    if CXUI.in_builder then
        CXUI.deferred_visibility[#CXUI.deferred_visibility + 1] =
            { wnd = wnd, on = (on == true) }
        return
    end
    if type(float_wnd_set_visible) ~= "function" then return end
    float_wnd_set_visible(wnd, on == true and 1 or 0)
end

-- Bring a window forward without letting a stale handle reach X-Plane.
function cxui_front(wnd)
    if not wnd or CXUI.dead[wnd] then return end
    if type(float_wnd_bring_to_front) == "function" then
        float_wnd_bring_to_front(wnd)
    end
end

if type(do_every_frame) == "function" then
    do_every_frame("cxui_flush_visibility()")
    do_every_frame("cxui_flush_native()")
end
