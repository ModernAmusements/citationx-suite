-- ============================================================================
--  CESSNA CITATION X — FUSION-STYLE HEAD-UP DISPLAY
--  X-Plane 12  |  FlyWithLua NG+ 2.8+
-- ----------------------------------------------------------------------------
--  This is the Head-Up Display the pilot means when he says "HUD": a fighter's
--  collimated green combiner over the windshield, not a panel and not the
--  realism window. It is drawn in screen space from the camera's own attitude,
--  so the horizon, pitch ladder and flight-path marker are conformal to the
--  world and stay glued to the nose as the jet manoeuvres.
--
--  Symbology (all flight data, none of it duplicated from the PFD):
--    · horizon line and a -80°..+80° pitch ladder, world-conformal
--    · flight-path marker at (theta - alpha, psi - beta)
--    · airspeed and altitude boxes with sliding tapes
--    · magnetic heading box with a top tape
--    · bank scale and pointer, boresight cross, G, Mach, radio altitude,
--      vertical speed, and localizer/glideslope deviation when a nav has it
--
--  Airframe: only the Citation X. The overlay hides itself in external views
--  and when the pilot looks more than 30° off the nose, so it cannot float in
--  front of the panel or the cabin.
--
--  Prefix: CHUD / chud_*. Datarefs are read-only stock sim refs, so this
--  script cannot quarantine itself with a bad binding.
-- ============================================================================

CHUD_CONFIG = {
    enabled      = true,      -- the pilot asked for a HUD; it is on at load
    brightness   = 0.85,      -- manual base, 0.15 .. 1.0
    auto_brightness = true,   -- dim at night / bright in daylight
    declutter    = 1,         -- 1 = FULL, 0 = MIN, 2 = APPROACH
    test         = false,     -- full symbology + zeroed ILS (alignment)
    shadow       = true,      -- black offset behind every glyph
    glass        = true,      -- faint green combiner tint behind the symbols
    aoa_ref_deg  = 6.0,       -- on-speed angle of attack for the bracket
    fov_w_deg    = 17.0,      -- combiner width, degrees (rect fallback)
    fov_h_deg    = 16.0,      -- combiner height, degrees (rect fallback)
    mount_pitch  = -1.4,      -- combiner centre below the nose, degrees
    ladder_span  = 5.8,       -- half-width of the pitch ladder, degrees
    speed_tape_x = 8.2,       -- tape offset from boresight, degrees
    alt_tape_x   = 8.2,
    tape_len     = 3.8,       -- half-height of the speed/alt tapes, degrees
    kt_per_deg   = 24.0,      -- knots per degree of tape travel
    ft_per_deg   = 240.0,     -- feet per degree of tape travel
    max_off_deg  = 30.0,      -- hide when the view is further off the nose

    -- Physical combiner in the cockpit, aircraft model frame (x right, y up,
    -- z aft, origin at the nose). The symbology is clipped to this pane, so it
    -- parallaxes like the glass in a fighter: lean left and the combiner slides
    -- across the symbols. Size and position were derived from the seat, the
    -- pilot model (eye y ~1.17, z ~3.10) and the glareshield top (y ~1.05).
    parallax     = true,
    physical     = true,      -- objects/HUD/hud_glass.obj is installed
    mount_x      = -0.35,     -- captain's eye line
    mount_y      = 1.155,     -- just above the glareshield
    mount_z      = 2.62,      -- ~0.50 m ahead of the eye
    mount_w      = 0.170,     -- combiner width, metres
    mount_h      = 0.185,     -- combiner height, metres
    mount_tilt   = 14.0,      -- top tilted aft toward the pilot, degrees
}

CHUD_STYLE = {
    green = {0.18, 1.00, 0.32, 0.92},   -- primary symbology
    dim   = {0.18, 1.00, 0.32, 0.42},   -- tapes, ticks, frame
    glass = {0.10, 0.90, 0.24, 0.035},  -- combiner tint
    warn  = {1.00, 0.72, 0.10, 0.95},
    bad   = {1.00, 0.22, 0.18, 0.95},
}

-- ---------------------------------------------------------------- DATA -----
dataref("chud_cam_pitch",   "sim/graphics/view/view_pitch",                 "readonly")
dataref("chud_cam_roll",    "sim/graphics/view/view_roll",                  "readonly")
dataref("chud_cam_heading", "sim/graphics/view/view_heading",               "readonly")
dataref("chud_fov_h",       "sim/graphics/view/field_of_view_deg",          "readonly")
dataref("chud_fov_hx",      "sim/graphics/view/field_of_view_horizontal_deg", "readonly")
dataref("chud_external",    "sim/graphics/view/view_is_external",           "readonly")
dataref("chud_cam_x",       "sim/graphics/view/view_x",                     "readonly")
dataref("chud_cam_y",       "sim/graphics/view/view_y",                     "readonly")
dataref("chud_cam_z",       "sim/graphics/view/view_z",                     "readonly")
dataref("chud_air_x",       "sim/flightmodel/position/local_x",             "readonly")
dataref("chud_air_y",       "sim/flightmodel/position/local_y",             "readonly")
dataref("chud_air_z",       "sim/flightmodel/position/local_z",             "readonly")

dataref("chud_theta",       "sim/flightmodel/position/theta",               "readonly")
dataref("chud_phi",         "sim/flightmodel/position/phi",                 "readonly")
dataref("chud_psi",         "sim/flightmodel/position/psi",                 "readonly")
dataref("chud_mag_psi",     "sim/flightmodel/position/mag_psi",             "readonly")
dataref("chud_alpha",       "sim/flightmodel/position/alpha",               "readonly")
dataref("chud_beta",        "sim/flightmodel/position/beta",                "readonly")
dataref("chud_ias",         "sim/flightmodel/position/indicated_airspeed",  "readonly")
dataref("chud_mach",        "sim/flightmodel/misc/machno",                  "readonly")
dataref("chud_gforce",      "sim/flightmodel2/misc/gforce_normal",          "readonly")
dataref("chud_vvi",         "sim/flightmodel/position/vh_ind_fpm",          "readonly")
dataref("chud_agl_m",       "sim/flightmodel/position/y_agl",               "readonly")
dataref("chud_alt_ft",      "sim/cockpit2/gauges/indicators/altitude_ft_pilot", "readonly")

dataref("chud_nav_h",       "sim/cockpit2/radios/indicators/nav1_hdef_dots_pilot", "readonly")
dataref("chud_nav_v",       "sim/cockpit2/radios/indicators/nav1_vdef_dots_pilot", "readonly")
dataref("chud_nav_h_on",    "sim/cockpit2/radios/indicators/nav1_display_horizontal", "readonly")
dataref("chud_nav_v_on",    "sim/cockpit2/radios/indicators/nav1_display_vertical", "readonly")

dataref("chud_hdg_bug",     "sim/cockpit2/autopilot/heading_dial_deg_mag_pilot", "readonly")
dataref("chud_alt_bug",     "sim/cockpit2/autopilot/altitude_dial_ft",        "readonly")
dataref("chud_ap_on",       "sim/cockpit2/autopilot/autopilot_on",            "readonly")
dataref("chud_hdg_mode",    "sim/cockpit2/autopilot/heading_mode",            "readonly")
dataref("chud_alt_hold",    "sim/cockpit2/autopilot/altitude_hold_status",    "readonly")
dataref("chud_nav_stat",    "sim/cockpit2/autopilot/nav_status",              "readonly")
dataref("chud_app_stat",    "sim/cockpit2/autopilot/approach_status",         "readonly")
dataref("chud_gs_stat",     "sim/cockpit2/autopilot/glideslope_status",       "readonly")
dataref("chud_at_on",       "sim/cockpit2/autopilot/autothrottle_on",         "readonly")
dataref("chud_wind_spd",    "sim/cockpit2/gauges/indicators/wind_speed_kts",  "readonly")
dataref("chud_wind_dir",    "sim/weather/aircraft/wind_direction_degt",       "readonly", 0)
dataref("chud_caution",     "sim/cockpit2/annunciators/master_caution",       "readonly")
dataref("chud_warning",     "sim/cockpit2/annunciators/master_warning",       "readonly")
dataref("chud_sun_pitch",   "sim/graphics/scenery/sun_pitch_degrees",         "readonly")
dataref("chud_sim_time",    "sim/time/total_running_time_sec",                "readonly")

-- ------------------------------------------------------------- GEOMETRY ----
-- Screen state for the current frame. Everything below is recomputed in
-- chud_draw(); nothing here survives a frame on purpose.
local chud_sw, chud_sh = 1920, 1080
local chud_focal = 1000
local chud_bx, chud_by = 960, 540     -- boresight (nose axis) on screen
local chud_frame = {0, 0, 0, 0}       -- combiner bounding box (fallback/rect)
local chud_quad = nil                 -- projected combiner pane, 4 points
local chud_quad_ccw = 1
local chud_lines = {}

local function chud_num(v, fallback)
    local n = tonumber(v or fallback)
    if n == nil or n ~= n then return fallback or 0 end
    return n
end

local function chud_deg_px(deg)
    return chud_focal * math.tan(math.rad(deg))
end

local function chud_clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

-- Declutter modes: 1 FULL, 0 MIN, 2 APPROACH. The test page forces FULL.
local function chud_mode()
    if CHUD_CONFIG.test then return 1 end
    return CHUD_CONFIG.declutter or 1
end
local function chud_is_full() return chud_mode() == 1 end
local function chud_is_min() return chud_mode() == 0 end
local function chud_is_app() return chud_mode() == 2 end

-- Compass angle difference in -180..180.
local function chud_delta(a, b)
    local d = (a - b) % 360
    if d > 180 then d = d - 360 end
    return d
end

-- Project a world direction (elevation, azimuth) through the camera. This is
-- the whole conformal trick: the camera's own attitude comes from the sim, so
-- the ladder tracks the real horizon whatever the jet is doing.
local function chud_project(elev, az)
    local dz = math.rad(az - chud_cam_heading)
    local el = math.rad(elev)
    local x  = math.sin(dz) * math.cos(el)
    local y  = math.sin(el)
    local z  = math.cos(dz) * math.cos(el)
    local p  = math.rad(chud_cam_pitch)
    local y1 = y * math.cos(p) - z * math.sin(p)
    local z1 = y * math.sin(p) + z * math.cos(p)
    local r  = math.rad(chud_cam_roll)
    local x2 = x * math.cos(r) - y1 * math.sin(r)
    local y2 = x * math.sin(r) + y1 * math.cos(r)
    if z1 < 0.08 then return nil end
    return chud_sw * 0.5 + chud_focal * (x2 / z1),
           chud_sh * 0.5 + chud_focal * (y2 / z1)
end

-- --------------------------------------------------------------- PAINT -----
local function chud_seg(x1, y1, x2, y2)
    local n = #chud_lines + 1
    chud_lines[n] = {x1, y1, x2, y2}
end

-- Conformal symbols are clipped to the combiner, exactly like the real glass:
-- the pitch ladder must not spill onto the panel or the canopy. The combiner
-- is a projected quad (a real pane in the cockpit), so clipping is Cyrus-Beck
-- against its four edges; with the rect fallback it is plain Liang-Barsky.
local function chud_clip_rect(x1, y1, x2, y2)
    local x0, y0 = chud_frame[1], chud_frame[2]
    local x3, y3 = chud_frame[3], chud_frame[4]
    local dx, dy = x2 - x1, y2 - y1
    local t0, t1 = 0, 1
    local p = {-dx, dx, -dy, dy}
    local q = {x1 - x0, x3 - x1, y1 - y0, y3 - y1}
    for i = 1, 4 do
        if p[i] == 0 then
            if q[i] < 0 then return end
        else
            local r = q[i] / p[i]
            if p[i] < 0 then
                if r > t1 then return end
                if r > t0 then t0 = r end
            else
                if r < t0 then return end
                if r < t1 then t1 = r end
            end
        end
    end
    chud_seg(x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy)
end

local function chud_clip_quad(x1, y1, x2, y2)
    local poly = chud_quad
    local dx, dy = x2 - x1, y2 - y1
    local t0, t1 = 0, 1
    local n = #poly
    for i = 1, n do
        local a = poly[i]
        local b = poly[(i % n) + 1]
        local ex, ey = b[1] - a[1], b[2] - a[2]
        -- inward normal, corrected for the polygon's winding
        local nx, ny = -ey * chud_quad_ccw, ex * chud_quad_ccw
        local num = nx * (x1 - a[1]) + ny * (y1 - a[2])
        local den = nx * dx + ny * dy
        if den == 0 then
            if num < 0 then return end
        else
            local t = -num / den
            if den > 0 then
                if t > t0 then t0 = t end
            else
                if t < t1 then t1 = t end
            end
            if t0 > t1 then return end
        end
    end
    chud_seg(x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy)
end

local function chud_seg_clip(x1, y1, x2, y2)
    if chud_quad then chud_clip_quad(x1, y1, x2, y2)
    else chud_clip_rect(x1, y1, x2, y2) end
end

local function chud_quad_winding()
    local area = 0
    for i = 1, #chud_quad do
        local a = chud_quad[i]
        local b = chud_quad[(i % #chud_quad) + 1]
        area = area + (a[1] * b[2] - b[1] * a[2])
    end
    chud_quad_ccw = (area >= 0) and 1 or -1
end

local function chud_inside(x, y)
    if chud_quad then
        local inside = false
        local n = #chud_quad
        local j = n
        for i = 1, n do
            local a, b = chud_quad[i], chud_quad[j]
            if ((a[2] > y) ~= (b[2] > y))
                and (x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1]) then
                inside = not inside
            end
            j = i
        end
        return inside
    end
    return x >= chud_frame[1] and x <= chud_frame[3]
       and y >= chud_frame[2] and y <= chud_frame[4]
end

local function chud_flush(col, width)
    local n = #chud_lines
    if n == 0 then return end
    glColor4f(col[1], col[2], col[3], col[4])
    glLineWidth(width or 1)
    glBegin_LINES()
    for i = 1, n do
        local s = chud_lines[i]
        glVertex2f(s[1], s[2])
        glVertex2f(s[3], s[4])
    end
    glEnd()
    chud_lines = {}
end

local function chud_rect(x0, y0, x1, y1, col)
    glColor4f(col[1], col[2], col[3], col[4])
    glRectf(x0, y0, x1, y1)
end

local function chud_text(x, y, text, size, col)
    local f = draw_string_Helvetica_12
    if size == 18 then f = draw_string_Helvetica_18 or f
    elseif size == 10 then f = draw_string_Helvetica_10 or f end
    local s = tostring(text or "")
    if CHUD_CONFIG.shadow then
        glColor4f(0, 0, 0, 0.55 * (col[4] or 1))
        f(x + 1, y - 1, s)
    end
    glColor4f(col[1], col[2], col[3], col[4])
    f(x, y, s)
end

-- measure_string is a font metric query, not a draw, and the HUD asks for the
-- same handful of strings ("100", "FL350", axis labels) frame after frame.
-- Memoise it; the table is bounded so no unusual value can grow it.
local chud_measure_cache = {}
local chud_measure_count = 0
local CHUD_MEASURE_MAX = 512

local function chud_measure(text, size)
    local s = tostring(text or "")
    local sz = tonumber(size) or 12
    local key = sz .. "\0" .. s
    local hit = chud_measure_cache[key]
    if hit then return hit end
    local w = nil
    if type(measure_string) == "function" then
        local ok, v = pcall(measure_string, s, "Helvetica_" .. tostring(sz))
        if ok and type(v) == "number" then w = v end
    end
    if not w then w = #s * (sz * 0.62) end
    if chud_measure_count < CHUD_MEASURE_MAX then
        chud_measure_cache[key] = w
        chud_measure_count = chud_measure_count + 1
    end
    return w
end

local function chud_text_right(x, y, text, size, col)
    chud_text(x - chud_measure(text, size), y, text, size, col)
end

local function chud_text_center(x, y, text, size, col)
    chud_text(x - chud_measure(text, size) * 0.5, y, text, size, col)
end

-- Local screen-space helpers (frame/tapes/ticks are fixed to the combiner,
-- not to the world, exactly like the glass they are projected on).
local function chud_at(dx_deg, dy_deg)
    return chud_bx + chud_deg_px(dx_deg), chud_by + chud_deg_px(dy_deg)
end

-- --------------------------------------------------------------- FRAME -----
-- The physical combiner: four corners of a real pane bolted into the cockpit,
-- transformed from the aircraft model frame (x right, y up, z aft) to the
-- world, then projected through the camera. Because the camera position is
-- part of the transform, leaning out of the seat slides the pane across the
-- symbology exactly like a real HUD glass.
local atan2 = math.atan2 or function(y, x)
    if x > 0 then return math.atan(y / x) end
    if x < 0 then return math.atan(y / x) + (y >= 0 and math.pi or -math.pi) end
    return (y >= 0) and math.pi * 0.5 or -math.pi * 0.5
end

local function chud_mount_quad()
    if not CHUD_CONFIG.parallax then return nil end
    local ax = chud_num(chud_air_x)
    local ay = chud_num(chud_air_y)
    local az = chud_num(chud_air_z)
    local ex = chud_num(chud_cam_x)
    local ey = chud_num(chud_cam_y)
    local ez = chud_num(chud_cam_z)
    if ax == 0 and ay == 0 and az == 0 then return nil end
    if ex == 0 and ey == 0 and ez == 0 then return nil end

    local psi = math.rad(chud_num(chud_psi))
    local the = math.rad(chud_num(chud_theta))
    local phi = math.rad(chud_num(chud_phi))
    local tilt = math.rad(chud_num(CHUD_CONFIG.mount_tilt, 0))
    local cp, sp = math.cos(psi), math.sin(psi)
    local ct, st = math.cos(the), math.sin(the)
    local cr, sr = math.cos(phi), math.sin(phi)
    local upy, upz = math.cos(tilt), math.sin(tilt)

    local hw = chud_num(CHUD_CONFIG.mount_w, 0.17) * 0.5
    local hh = chud_num(CHUD_CONFIG.mount_h, 0.185) * 0.5
    local mx = chud_num(CHUD_CONFIG.mount_x)
    local my = chud_num(CHUD_CONFIG.mount_y)
    local mz = chud_num(CHUD_CONFIG.mount_z)

    local signs = {{-1, -1}, {1, -1}, {1, 1}, {-1, 1}}
    local poly = {}
    for i = 1, 4 do
        local sx, sy = signs[i][1], signs[i][2]
        local bx = mx + sx * hw
        local by = my + sy * hh * upy
        local bz = mz + sy * hh * upz
        -- body -> world: pitch, then roll, then heading
        local y1 = by * ct - bz * st
        local z1 = by * st + bz * ct
        local x2 = bx * cr + y1 * sr
        local y2 = -bx * sr + y1 * cr
        local z2 = z1
        local wx = ax + cp * x2 - sp * z2
        local wy = ay + y2
        local wz = az + sp * x2 + cp * z2
        local dx, dy, dz = wx - ex, wy - ey, wz - ez
        local horiz = math.sqrt(dx * dx + dz * dz)
        if horiz < 1e-6 then return nil end
        local elev = math.deg(atan2(dy, horiz))
        local azm = math.deg(atan2(dx, -dz))
        local px, py = chud_project(elev, azm)
        if not px then return nil end
        poly[i] = {px, py}
    end
    return poly
end

local function chud_draw_glass()
    local x0, y0, x1, y1 = chud_frame[1], chud_frame[2], chud_frame[3], chud_frame[4]

    -- With the aircraft's real combiner pane installed (tools/hud_glass.py) the
    -- bezel is 3D geometry, so only a hairline goes on top: it keeps the HUD
    -- legible if the object ever fails to load, and traces the same quad.
    if CHUD_CONFIG.physical and chud_quad then
        for i = 1, 4 do
            local a = chud_quad[i]
            local b = chud_quad[(i % 4) + 1]
            chud_seg(a[1], a[2], b[1], b[2])
        end
        chud_flush({CHUD_STYLE.green[1], CHUD_STYLE.green[2], CHUD_STYLE.green[3],
                    0.16 * (CHUD_STYLE.green[4] / 0.92)}, 1)
        return
    end

    if CHUD_CONFIG.glass then
        if chud_quad then
            glColor4f(CHUD_STYLE.glass[1], CHUD_STYLE.glass[2], CHUD_STYLE.glass[3],
                      CHUD_STYLE.glass[4])
            glBegin_QUADS()
            for i = 1, 4 do glVertex2f(chud_quad[i][1], chud_quad[i][2]) end
            glEnd()
        else
            chud_rect(x0, y0, x1, y1, CHUD_STYLE.glass)
        end
    end

    if chud_quad then
        -- Thin outline plus brighter corner brackets: a physical bezel.
        for i = 1, 4 do
            local a = chud_quad[i]
            local b = chud_quad[(i % 4) + 1]
            chud_seg(a[1], a[2], b[1], b[2])
        end
        chud_flush(CHUD_STYLE.dim, 1)

        for i = 1, 4 do
            local a = chud_quad[i]
            local prev = chud_quad[((i - 2) % 4) + 1]
            local nextp = chud_quad[(i % 4) + 1]
            local arm = 0.18
            chud_seg(a[1], a[2],
                     a[1] + (prev[1] - a[1]) * arm, a[2] + (prev[2] - a[2]) * arm)
            chud_seg(a[1], a[2],
                     a[1] + (nextp[1] - a[1]) * arm, a[2] + (nextp[2] - a[2]) * arm)
        end
        chud_flush(CHUD_STYLE.green, 2)
    else
        -- Rect fallback: four corner brackets, no heavy box.
        local arm = math.max(10, (x1 - x0) * 0.10)
        chud_seg(x0, y1 - arm, x0, y1)      chud_seg(x0, y1, x0 + arm, y1)
        chud_seg(x1 - arm, y1, x1, y1)      chud_seg(x1, y1, x1, y1 - arm)
        chud_seg(x0, y0, x0 + arm, y0)      chud_seg(x0, y0, x0, y0 + arm)
        chud_seg(x1 - arm, y0, x1, y0)      chud_seg(x1, y0, x1, y0 + arm)
        chud_flush(CHUD_STYLE.dim, 1)
    end
end

-- ------------------------------------------------------------ ATTITUDE -----
local function chud_draw_ladder()
    local psi = chud_num(chud_psi)
    local span = CHUD_CONFIG.ladder_span
    local gap = 0.8

    -- Horizon: two bars with the classic centre gap, plus outer stubs.
    local l1x, l1y = chud_project(0, psi - span)
    local l2x, l2y = chud_project(0, psi - gap)
    local r1x, r1y = chud_project(0, psi + gap)
    local r2x, r2y = chud_project(0, psi + span)
    if l1x and l2x then chud_seg_clip(l1x, l1y, l2x, l2y) end
    if r1x and r2x then chud_seg_clip(r1x, r1y, r2x, r2y) end
    local h1x, h1y = chud_project(0, psi - span - 2.2)
    local h2x, h2y = chud_project(0, psi + span + 2.2)
    if h1x and l1x then chud_seg_clip(h1x, h1y, l1x, l1y) end
    if h2x and r2x then chud_seg_clip(r2x, r2y, h2x, h2y) end
    chud_flush(CHUD_STYLE.green, 3)

    if chud_is_min() then return end

    for rung = -80, 80, 5 do
        if rung ~= 0 then
            local major = (math.abs(rung) % 10) == 0
            local half = major and 2.9 or 1.8
            local g = major and 0.75 or 1.05
            local ax, ay = chud_project(rung, psi - half)
            local bx, by = chud_project(rung, psi - g)
            local cx, cy = chud_project(rung, psi + g)
            local dx, dy = chud_project(rung, psi + half)
            if ax and bx then chud_seg_clip(ax, ay, bx, by) end
            if cx and dx then chud_seg_clip(cx, cy, dx, dy) end
            if major then
                -- inward end ticks, fighter style
                local tax, tay = chud_project(rung + 0.55, psi - half)
                local tbx, tby = chud_project(rung - 0.55, psi - half)
                local tcx, tcy = chud_project(rung + 0.55, psi + half)
                local tdx, tdy = chud_project(rung - 0.55, psi + half)
                if tax and tbx then chud_seg_clip(tax, tay, tbx, tby) end
                if tcx and tdx then chud_seg_clip(tcx, tcy, tdx, tdy) end
                local lx, ly = chud_project(rung, psi + half + 0.55)
                if lx and chud_is_full() and chud_inside(lx, ly) then
                    local label
                    if rung > 0 then label = string.format("%d", rung)
                    else label = string.format("-%d", -rung) end
                    chud_text(lx + 4, ly - 6, label, 10, CHUD_STYLE.green)
                end
            end
        end
    end
    chud_flush(CHUD_STYLE.green, 2)
end

local function chud_draw_bank()
    local r = chud_deg_px(6.0)
    -- No connecting arc: the ticks alone read as a scale and never look like a
    -- second horizon line when the real horizon passes behind the combiner.
    for _, tick in ipairs({0, 10, 20, 30, 45, 60, -10, -20, -30, -45, -60}) do
        local a = math.rad(tick)
        local len = (tick == 0 or math.abs(tick) == 30 or math.abs(tick) == 60)
            and 9 or 5
        local x1 = chud_bx + math.sin(a) * r
        local y1 = chud_by - math.cos(a) * r
        local x2 = chud_bx + math.sin(a) * (r - len)
        local y2 = chud_by - math.cos(a) * (r - len)
        chud_seg(x1, y1, x2, y2)
    end
    chud_flush(CHUD_STYLE.dim, 2)

    -- Pointer shows the aircraft's bank, clamped to the scale.
    local bank = chud_clamp(chud_num(chud_phi), -60, 60)
    local a = math.rad(bank)
    local r0 = r - 13
    local x1 = chud_bx + math.sin(a) * r0
    local y1 = chud_by - math.cos(a) * r0
    local x2 = chud_bx + math.sin(a - math.rad(2.4)) * (r0 - 10)
    local y2 = chud_by - math.cos(a - math.rad(2.4)) * (r0 - 10)
    local x3 = chud_bx + math.sin(a + math.rad(2.4)) * (r0 - 10)
    local y3 = chud_by - math.cos(a + math.rad(2.4)) * (r0 - 10)
    chud_seg(x1, y1, x2, y2)
    chud_seg(x1, y1, x3, y3)
    chud_seg(x2, y2, x3, y3)
    chud_flush(CHUD_STYLE.green, 2)
end

-- ---------------------------------------------------------------- TAPES ----
local function chud_draw_speed()
    local ias = chud_num(chud_ias)
    local x, _ = chud_at(-CHUD_CONFIG.speed_tape_x, 0)
    local _, ytop = chud_at(0, CHUD_CONFIG.tape_len)
    local _, ybot = chud_at(0, -CHUD_CONFIG.tape_len)

    chud_seg(x, ybot, x, ytop)
    -- Ticks every 10 kt; the digital readout carries the number, so the tape
    -- stays clean (labels collided with the digits at the old offsets).
    local step = 10
    local first = math.floor((ias - CHUD_CONFIG.tape_len * CHUD_CONFIG.kt_per_deg) / step) * step
    local last = ias + CHUD_CONFIG.tape_len * CHUD_CONFIG.kt_per_deg
    for v = first, last, step do
        local dy = (v - ias) / CHUD_CONFIG.kt_per_deg
        local _, ty = chud_at(0, chud_clamp(dy, -CHUD_CONFIG.tape_len, CHUD_CONFIG.tape_len))
        local len = (v % 50 == 0) and 12 or 6
        chud_seg(x, ty, x + len, ty)
    end
    chud_flush(CHUD_STYLE.dim, 2)

    -- Current-value caret on the tape.
    local _, cy = chud_at(0, 0)
    chud_seg(x, cy - 4, x + 14, cy)
    chud_seg(x, cy + 4, x + 14, cy)
    chud_flush(CHUD_STYLE.green, 2)

    -- Digital readout, right-aligned against the tape.
    local dx, dy = chud_at(-2.35, 0)
    chud_text_right(dx, dy - 8, string.format("%d", math.floor(ias + 0.5)), 18,
                    CHUD_STYLE.green)
end

local function chud_draw_alt()
    local alt = chud_num(chud_alt_ft, 0)
    local x = chud_at(CHUD_CONFIG.alt_tape_x, 0)
    local _, ytop = chud_at(0, CHUD_CONFIG.tape_len)
    local _, ybot = chud_at(0, -CHUD_CONFIG.tape_len)

    chud_seg(x, ybot, x, ytop)
    local step = 100
    local first = math.floor((alt - CHUD_CONFIG.tape_len * CHUD_CONFIG.ft_per_deg) / step) * step
    local last = alt + CHUD_CONFIG.tape_len * CHUD_CONFIG.ft_per_deg
    for v = first, last, step do
        local dy = (v - alt) / CHUD_CONFIG.ft_per_deg
        local _, ty = chud_at(0, chud_clamp(dy, -CHUD_CONFIG.tape_len, CHUD_CONFIG.tape_len))
        local len = (v % 500 == 0) and 12 or 6
        chud_seg(x, ty, x - len, ty)
    end
    chud_flush(CHUD_STYLE.dim, 2)

    local _, cy = chud_at(0, 0)
    chud_seg(x, cy - 4, x - 14, cy)
    chud_seg(x, cy + 4, x - 14, cy)
    chud_flush(CHUD_STYLE.green, 2)

    -- Selected-altitude bug: a hollow diamond on the tape.
    local bug = chud_num(chud_alt_bug, 0)
    if bug > 0 and (chud_is_full() or chud_is_app()) then
        local dy = (bug - alt) / CHUD_CONFIG.ft_per_deg
        if math.abs(dy) <= CHUD_CONFIG.tape_len then
            local _, by = chud_at(0, dy)
            local bx0 = x - 5
            chud_seg(bx0, by - 6, bx0 + 6, by)
            chud_seg(bx0 + 6, by, bx0, by + 6)
            chud_seg(bx0, by + 6, bx0 - 6, by)
            chud_seg(bx0 - 6, by, bx0, by - 6)
            chud_flush(CHUD_STYLE.green, 2)
        end
    end

    local dx, dy = chud_at(2.35, 0)
    chud_text(dx, dy - 8, string.format("%d", math.floor(alt + 0.5)), 18,
              CHUD_STYLE.green)
end

local function chud_draw_heading()
    local hdg = chud_num(chud_mag_psi)
    local _, y = chud_at(0, CHUD_CONFIG.fov_h_deg * 0.5 - 1.0)
    local half = 5.6
    local first = math.floor((hdg - half) / 5) * 5
    for snapped = first, hdg + half, 5 do
        local d = snapped - hdg
        local x = chud_bx + chud_deg_px(d)
        local len = (snapped % 10 == 0) and 9 or 5
        if x > chud_frame[1] + 2 and x < chud_frame[3] - 2 then
            chud_seg(x, y, x, y - len)
            if snapped % 10 == 0 and chud_is_full() then
                local n = math.floor((snapped % 360) / 10)
                if n < 0 then n = n + 36 end
                chud_text_center(x, y - len - 11, string.format("%02d", n), 10,
                                 CHUD_STYLE.dim)
            end
        end
    end
    chud_flush(CHUD_STYLE.dim, 2)

    -- Selected heading bug: a diamond hanging under the tape.
    local hb = chud_num(chud_hdg_bug, 0)
    local db = chud_delta(hb, hdg)
    if math.abs(db) <= half then
        local x = chud_bx + chud_deg_px(db)
        chud_seg(x, y - 2, x + 5, y - 7)
        chud_seg(x + 5, y - 7, x, y - 12)
        chud_seg(x, y - 12, x - 5, y - 7)
        chud_seg(x - 5, y - 7, x, y - 2)
        chud_flush(CHUD_STYLE.green, 2)
    end

    -- Digital heading box with the lubber caret.
    local box_y = y + 2
    chud_seg(chud_bx - 7, box_y, chud_bx, box_y + 9)
    chud_seg(chud_bx + 7, box_y, chud_bx, box_y + 9)
    chud_flush(CHUD_STYLE.green, 2)
    local degrees = math.floor((hdg % 360) + 0.5) % 360
    chud_text_center(chud_bx, box_y + 11, string.format("%03d", degrees), 10,
                     CHUD_STYLE.green)
end

-- ------------------------------------------------------------- SYMBOLS -----
local function chud_draw_boresight()
    local s = 7
    chud_seg(chud_bx - s, chud_by, chud_bx - 2, chud_by)
    chud_seg(chud_bx + 2, chud_by, chud_bx + s, chud_by)
    chud_seg(chud_bx, chud_by - s, chud_bx, chud_by - 2)
    chud_seg(chud_bx, chud_by + 2, chud_bx, chud_by + s)
    chud_flush(CHUD_STYLE.green, 2)
end

local function chud_draw_fpm()
    local elev = chud_num(chud_theta) - chud_num(chud_alpha)
    local az   = chud_num(chud_psi) - chud_num(chud_beta)
    local x, y = chud_project(elev, az)
    if not x then return end

    local r = 11
    local prev
    for i = 0, 12 do
        local a = math.rad(i * 30)
        local px = x + math.cos(a) * r
        local py = y + math.sin(a) * r
        if prev then chud_seg(prev[1], prev[2], px, py) end
        prev = {px, py}
    end
    chud_seg(x - 18, y, x - r - 1, y)
    chud_seg(x + r + 1, y, x + 18, y)
    chud_seg(x, y + r + 1, x, y + r + 8)
    chud_flush(CHUD_STYLE.green, 2)
end

local function chud_draw_ils()
    local test = CHUD_CONFIG.test
    if not test and chud_num(chud_nav_h_on) == 0 and chud_num(chud_nav_v_on) == 0 then return end
    if chud_is_min() and not test then return end
    local app = chud_is_app() or test
    local dot = app and math.max(12, chud_deg_px(0.80)) or math.max(9, chud_deg_px(0.55))

    if test or chud_num(chud_nav_h_on) ~= 0 then
        local y = chud_by - chud_deg_px(4.2)
        for i = -2, 2 do
            local x = chud_bx + i * dot
            chud_seg(x, y, x, y + (app and 5 or 3))
        end
        local dev = test and 0 or chud_clamp(chud_num(chud_nav_h), -2, 2)
        local x = chud_bx - dev * dot
        chud_seg(x - 6, y + 6, x, y + 12)
        chud_seg(x + 6, y + 6, x, y + 12)
        if app then
            chud_text(chud_bx - 3 * dot - 34, y + 1, "LOC", 10, CHUD_STYLE.dim)
        end
    end
    if test or chud_num(chud_nav_v_on) ~= 0 then
        local x = chud_bx + chud_deg_px(3.6)
        for i = -2, 2 do
            local y = chud_by + i * dot
            chud_seg(x, y, x + (app and 5 or 3), y)
        end
        local dev = test and 0 or chud_clamp(chud_num(chud_nav_v), -2, 2)
        local y = chud_by - dev * dot
        chud_seg(x - 6, y - 6, x - 12, y)
        chud_seg(x - 6, y + 6, x - 12, y)
        if app then
            chud_text(x + 8, chud_by + 2 * dot + 6, "GS", 10, CHUD_STYLE.dim)
        end
    end
    chud_flush(app and CHUD_STYLE.green or CHUD_STYLE.dim, 2)
end

local function chud_draw_data()
    if chud_is_min() then return end
    local _, y = chud_at(0, -CHUD_CONFIG.fov_h_deg * 0.5 + 1.0)
    local left, _ = chud_at(-CHUD_CONFIG.fov_w_deg * 0.5 + 0.55, 0)
    local right, _ = chud_at(CHUD_CONFIG.fov_w_deg * 0.5 - 0.55, 0)

    if chud_is_full() then
        local mach = chud_num(chud_mach)
        local g = chud_num(chud_gforce)
        chud_text(left, y, string.format("M %.2f", mach), 10, CHUD_STYLE.green)
        chud_text(left + 74, y, string.format("%.1fG", g), 10, CHUD_STYLE.green)
    end

    -- Radio altitude is approach data, so it stays in FULL and APPROACH.
    local agl_ft = chud_num(chud_agl_m) * 3.28084
    if agl_ft < 5000 then
        chud_text(left + (chud_is_full() and 132 or 0), y,
                  string.format("RA %04d",
                      math.max(0, math.floor(agl_ft / 10 + 0.5) * 10)), 10,
                  CHUD_STYLE.green)
    end
    local vvi = chud_num(chud_vvi)
    chud_text_right(right, y,
                    string.format("%+d", math.floor(vvi / 10 + 0.5) * 10), 10,
                    CHUD_STYLE.green)

    if chud_is_full() then
        local spd = chud_num(chud_wind_spd)
        if spd >= 1 then
            local dir = math.floor((chud_num(chud_wind_dir) % 360) + 0.5) % 360
            chud_text_right(right, y + 18,
                            string.format("%03d/%02d", dir, math.floor(spd + 0.5)),
                            10, CHUD_STYLE.dim)
        end
    end
end

-- Autopilot / autothrottle annunciators, top-left of the glass. Captured modes
-- are bright, armed modes carry a trailing star.
local function chud_draw_apmodes()
    if chud_is_min() then return end
    local items = {}
    local function add(state, label)
        if (tonumber(state) or 0) > 0 then
            items[#items + 1] = label .. ((tonumber(state) == 1) and "*" or "")
        end
    end
    if chud_num(chud_ap_on) ~= 0 then items[#items + 1] = "AP" end
    local hm = chud_num(chud_hdg_mode)
    if hm == 1 or hm == 14 then items[#items + 1] = "HDG" end
    add(chud_nav_stat, "NAV")
    add(chud_app_stat, "APR")
    add(chud_gs_stat, "GS")
    add(chud_alt_hold, "ALT")
    if chud_num(chud_at_on) ~= 0 then items[#items + 1] = "AT" end
    if #items == 0 then return end
    chud_text(chud_frame[1] + 10, chud_frame[4] - 22, table.concat(items, " "), 10,
              CHUD_STYLE.dim)
end

-- Angle-of-attack bracket: an open "[" at the on-speed alpha, left of the nose.
local function chud_draw_aoa()
    if chud_is_min() then return end
    local ref = chud_num(CHUD_CONFIG.aoa_ref_deg, 6.0)
    local x, y = chud_project(chud_num(chud_theta) - ref, chud_num(chud_psi) - 2.8)
    if not x then return end
    local on = math.abs(chud_num(chud_alpha) - ref) <= 0.6
    local s = 8
    chud_seg(x - s, y - s, x - s, y + s)
    chud_seg(x - s, y + s, x, y + s)
    chud_seg(x - s, y - s, x, y - s)
    chud_flush(on and CHUD_STYLE.green or CHUD_STYLE.warn, 2)
end

-- Master caution / warning, blinking, at the top centre of the glass.
local function chud_draw_master()
    local level = 0
    local col = CHUD_STYLE.warn
    if chud_num(chud_warning) ~= 0 then
        level, col = 2, CHUD_STYLE.bad
    elseif chud_num(chud_caution) ~= 0 then
        level, col = 1, CHUD_STYLE.warn
    end
    if level == 0 then return end
    if (chud_num(chud_sim_time) * 2) % 1 > 0.72 then return end
    chud_text_center((chud_frame[1] + chud_frame[3]) * 0.5, chud_frame[4] - 15,
                     level == 2 and "WARNING" or "CAUTION", 10, col)
end

-- ------------------------------------------------------------- OVERLAY -----
function chud_visible()
    if not CHUD_CONFIG.enabled then return false end
    if PLANE_ICAO ~= "C750" then return false end
    if chud_num(chud_external) ~= 0 then return false end
    local off = math.abs(chud_delta(chud_num(chud_cam_heading), chud_num(chud_psi)))
    if off > CHUD_CONFIG.max_off_deg then return false end
    local dp = math.abs(chud_num(chud_cam_pitch) - chud_num(chud_theta))
    if dp > CHUD_CONFIG.max_off_deg then return false end
    return true
end

-- A HUD needs less light at night. Sun pitch > ~15 deg is full daylight;
-- below the horizon the symbology comes down to 55 % of the manual setting.
local function chud_day_factor()
    if not CHUD_CONFIG.auto_brightness then return 1 end
    local p = chud_num(chud_sun_pitch, 20)
    return 0.55 + 0.45 * chud_clamp((p + 5) / 20, 0, 1)
end

function chud_draw()
    if not chud_visible() then return end

    chud_sw = SCREEN_WIDTH or 1920
    chud_sh = SCREEN_HEIGHT or SCREEN_HIGHT or 1080
    local fov = chud_num(chud_fov_hx, 0)
    if fov < 10 or fov > 140 then fov = chud_num(chud_fov_h, 60) end
    if fov < 10 or fov > 140 then fov = 60 end
    chud_focal = (chud_sw * 0.5) / math.tan(math.rad(fov) * 0.5)

    -- Boresight: the aircraft's nose axis, projected through the camera. With
    -- the physical combiner the optics centre on the pane instead, so the tapes
    -- and bank scale stay inside the glass.
    chud_bx, chud_by = chud_project(
        chud_num(chud_theta) + chud_num(CHUD_CONFIG.mount_pitch, 0),
        chud_num(chud_psi))
    if not chud_bx then return end
    local hw = chud_deg_px(CHUD_CONFIG.fov_w_deg * 0.5)
    local hh = chud_deg_px(CHUD_CONFIG.fov_h_deg * 0.5)
    chud_quad = nil
    chud_frame = {chud_bx - hw, chud_by - hh, chud_bx + hw, chud_by + hh}

    local quad = chud_mount_quad()
    if quad then
        chud_quad = quad
        chud_quad_winding()
        local sx, sy = 0, 0
        local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
        for i = 1, 4 do
            sx = sx + quad[i][1]
            sy = sy + quad[i][2]
            x0 = math.min(x0, quad[i][1])
            x1 = math.max(x1, quad[i][1])
            y0 = math.min(y0, quad[i][2])
            y1 = math.max(y1, quad[i][2])
        end
        chud_bx, chud_by = sx / 4, sy / 4
        chud_frame = {x0, y0, x1, y1}
    end

    local b = chud_clamp(chud_num(CHUD_CONFIG.brightness, 0.85), 0.15, 1.0)
    b = b * chud_day_factor()
    CHUD_STYLE.green[4] = 0.92 * b
    CHUD_STYLE.dim[4]   = 0.42 * b
    CHUD_STYLE.glass[4] = 0.035 * b
    CHUD_STYLE.warn[4]  = 0.95 * b
    CHUD_STYLE.bad[4]   = 0.95 * b

    chud_draw_glass()
    chud_draw_ladder()
    chud_draw_bank()
    chud_draw_speed()
    chud_draw_alt()
    chud_draw_heading()
    chud_draw_boresight()
    chud_draw_fpm()
    chud_draw_aoa()
    chud_draw_ils()
    chud_draw_apmodes()
    chud_draw_master()
    chud_draw_data()
    if CHUD_CONFIG.test then
        chud_text_center((chud_frame[1] + chud_frame[3]) * 0.5,
                         chud_frame[2] + 14, "HUD TEST", 10, CHUD_STYLE.warn)
    end
end

-- ------------------------------------------------------------- CONTROLS ----
function chud_toast(text)
    if type(citationx_toast) == "function" then
        citationx_toast(text)
    elseif type(toast) == "function" then
        toast(text)
    end
end

function chud_set_enabled(on)
    CHUD_CONFIG.enabled = (on == true)
    logMsg("Citation X HUD: " .. (CHUD_CONFIG.enabled and "on" or "off"))
    chud_toast("HEAD-UP DISPLAY " .. (CHUD_CONFIG.enabled and "ON" or "OFF"))
end

function chud_toggle()
    chud_set_enabled(not CHUD_CONFIG.enabled)
end

function chud_brightness_step(delta)
    CHUD_CONFIG.brightness = chud_clamp(
        chud_num(CHUD_CONFIG.brightness, 0.85) + (tonumber(delta) or 0), 0.15, 1.0)
    chud_toast(string.format("HUD BRIGHTNESS %d%%",
        math.floor(CHUD_CONFIG.brightness * 100 + 0.5)))
end

function chud_declutter_toggle()
    local d = CHUD_CONFIG.declutter or 1
    if d == 1 then d = 0
    elseif d == 0 then d = 2
    else d = 1 end
    CHUD_CONFIG.declutter = d
    chud_toast("HUD " .. (d == 1 and "FULL" or (d == 0 and "MIN" or "APPROACH")))
end

function chud_test_toggle()
    CHUD_CONFIG.test = not CHUD_CONFIG.test
    chud_toast("HUD TEST " .. (CHUD_CONFIG.test and "ON" or "OFF"))
end

function chud_state()
    if not CHUD_CONFIG.enabled then return "OFF" end
    if CHUD_CONFIG.test then return "TEST" end
    local d = CHUD_CONFIG.declutter or 1
    if d == 0 then return "MIN" end
    if d == 2 then return "APP" end
    return "FULL"
end

-- ---------------------------------------------------------- COMMANDS ------
create_command("CitationXSuite/hud_toggle",
    "Citation X Suite: toggle the fighter Head-Up Display",
    "chud_toggle()", "", "")
create_command("CitationXSuite/hud_on",
    "Citation X Suite: show the fighter Head-Up Display",
    "chud_set_enabled(true)", "", "")
create_command("CitationXSuite/hud_off",
    "Citation X Suite: hide the fighter Head-Up Display",
    "chud_set_enabled(false)", "", "")
create_command("CitationXSuite/hud_brighter",
    "Citation X Suite: raise the Head-Up Display brightness",
    "chud_brightness_step(0.1)", "", "")
create_command("CitationXSuite/hud_dimmer",
    "Citation X Suite: lower the Head-Up Display brightness",
    "chud_brightness_step(-0.1)", "", "")
create_command("CitationXSuite/hud_declutter",
    "Citation X Suite: cycle the Head-Up Display declutter",
    "chud_declutter_toggle()", "", "")
create_command("CitationXSuite/hud_test",
    "Citation X Suite: toggle the Head-Up Display test page",
    "chud_test_toggle()", "", "")

add_macro("Citation X Suite: Head-Up Display (fighter)", "chud_toggle()")
add_macro("Citation X Suite: HUD brighter", "chud_brightness_step(0.1)")
add_macro("Citation X Suite: HUD dimmer", "chud_brightness_step(-0.1)")
add_macro("Citation X Suite: HUD declutter", "chud_declutter_toggle()")
add_macro("Citation X Suite: HUD test page", "chud_test_toggle()")

do_every_draw("chud_draw()")
logMsg("Citation X HUD loaded (fighter combiner overlay)")
