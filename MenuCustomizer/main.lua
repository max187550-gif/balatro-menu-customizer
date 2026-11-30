local mod = SMODS.current_mod
local config = mod.config

----------------------------------------------------------------
-- COLOURS
----------------------------------------------------------------
local function hex(h)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, 1 }
end

local function valid(c)
    if type(c) ~= "table" then return false end
    for i = 1, 4 do if type(c[i]) ~= "number" then return false end end
    return true
end

local function copy(c) return { c[1], c[2], c[3], c[4] } end
local function darken(c, k) return { c[1] * k, c[2] * k, c[3] * k, 1 } end

local function shade(c)
    local lum = 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3]
    if lum < 0.25 then
        return { c[1] + (1 - c[1]) * 0.3, c[2] + (1 - c[2]) * 0.3, c[3] + (1 - c[3]) * 0.3, 1 }
    end
    return darken(c, 0.55)
end

local function dist(a, b)
    return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
end

-- цвет из игры, а если его нет — запасной hex
local function col(c, h) return valid(c) and copy(c) or hex(h) end

----------------------------------------------------------------
-- BACKGROUNDS
----------------------------------------------------------------
local PLAIN = {
    { "red", "Red", "FE5F55" }, { "blue", "Blue", "009DFF" }, { "green", "Green", "4BC292" },
    { "gold", "Gold", "EAC058" }, { "purple", "Purple", "8867A5" }, { "orange", "Orange", "FDA200" },
    { "black", "Black", "374244" }, { "white", "White", "FFFFFF" },
}

local bgs

local function get_backgrounds()
    if bgs then return bgs end
    local C = G.C
    local raw = {}
    -- keep = true: пункт никогда не склеивается с похожими
    local function add(key, label, c, c2, keep)
        if valid(c) then raw[#raw + 1] = { key = key, label = label, c = c, c2 = c2 or shade(c), keep = keep } end
    end

    local red, blue, black = col(C.RED, "FE5F55"), col(C.BLUE, "009DFF"), col(C.BLACK, "374244")
    add("original", "Original (Red/Blue)", red, blue, true)
    add("showdown", "Showdown (Blue/Red)", blue, red, true)

    add("pack_buffoon",   "Pack: Buffoon (Jokers)",    col(C.FILTER, "FF9A00"), black, true)
    add("pack_celestial", "Pack: Celestial (Planets)", darken(blue, 0.6), black, true)
    add("pack_arcana",    "Pack: Arcana (Tarot)",      col(C.PURPLE, "8867A5"), black, true)
    add("pack_standard",  "Pack: Standard (Cards)",    red, black, true)
    add("pack_spectral",  "Pack: Spectral",            col(C.SECONDARY_SET and C.SECONDARY_SET.Spectral, "4584FA"), black, true)

    add("win", "Victory (Green)", col(C.GREEN, "4BC292"))
    if type(C.BLIND) == "table" then
        for _, n in ipairs({ "Small", "Big", "Boss", "Won" }) do add("blind_" .. n:lower(), "Blind: " .. n, C.BLIND[n]) end
    end

    local blinds = {}
    for k, v in pairs(G.P_BLINDS or {}) do
        if type(v) == "table" and valid(v.boss_colour) then
            blinds[#blinds + 1] = { key = "blind:" .. k, name = tostring(v.name or k), c = v.boss_colour }
        end
    end
    table.sort(blinds, function(a, b) return a.name == b.name and a.key < b.key or a.name < b.name end)
    for _, b in ipairs(blinds) do add(b.key, "Blind: " .. b.name, copy(b.c)) end

    for _, p in ipairs(PLAIN) do add(p[1], p[2], hex(p[3])) end

    bgs = {}
    for _, e in ipairs(raw) do
        local twin
        if not e.keep then
            for _, k in ipairs(bgs) do
                if dist(e.c, k.c) < 0.1 and dist(e.c2, k.c2) < 0.1 then twin = k break end
            end
        end
        if not twin then bgs[#bgs + 1] = e end
    end
    return bgs
end

local function index_of(list, key)
    for i, v in ipairs(list) do if v.key == key then return i end end
end

----------------------------------------------------------------
-- CUSTOM MUSIC  (assets/sounds/custom/*.ogg, *.wav, *.mp3)
----------------------------------------------------------------
local custom_labels = {}   -- ключ трека -> имя файла без расширения

local ok, files = pcall(NFS.getDirectoryItems, mod.path .. "assets/sounds/custom/")
if ok and type(files) == "table" then
    table.sort(files)
    local used = {}
    for _, f in ipairs(files) do
        local name, ext = f:match("^(.+)%.(%w+)$")
        ext = ext and ext:lower()
        if ext == "ogg" or ext == "wav" or ext == "mp3" then
            local id = (name:gsub("[^%w_]", "_"))
            while used[id] do id = id .. "_" end
            used[id] = true
            -- ключ обязан содержать "music", иначе Steamodded не загрузит файл как музыку
            local snd = SMODS.Sound({ key = "music_" .. id, path = "custom/" .. f })
            if snd then custom_labels[snd.key] = name end
        end
    end
end

----------------------------------------------------------------
-- MUSIC
----------------------------------------------------------------
local NAMES = { [1] = "Main Theme", [2] = "Booster Pack", [3] = "Celestial Pack", [4] = "Shop", [5] = "Boss Blind" }

local tracks

local function get_music()
    if tracks then return tracks end
    local nums, seen = {}, {}
    local function addnum(n) if not seen[n] then seen[n] = true; nums[#nums + 1] = n end end
    for n = 1, 5 do addnum(n) end
    for _, f in ipairs(love.filesystem.getDirectoryItems("resources/sounds")) do
        local n = f:match("^music(%d+)%.ogg$")
        if n then addnum(tonumber(n)) end
    end
    table.sort(nums)

    tracks = {}
    for _, n in ipairs(nums) do
        tracks[#tracks + 1] = { key = "music" .. n, label = (NAMES[n] or ("Track " .. n)) .. " (music" .. n .. ")" }
    end

    local modded = {}
    for k in pairs(SMODS.Sounds or {}) do
        if type(k) == "string" and k:find("music", 1, true) and not index_of(tracks, k) then modded[#modded + 1] = k end
    end
    table.sort(modded, function(a, b)
        local ca, cb = custom_labels[a] and 0 or 1, custom_labels[b] and 0 or 1
        if ca ~= cb then return ca < cb end
        return (custom_labels[a] or a) < (custom_labels[b] or b)
    end)
    for _, k in ipairs(modded) do tracks[#tracks + 1] = { key = k, label = custom_labels[k] or k } end
    return tracks
end

-- для ванильных треков get_current_music() возвращает nil, поэтому просто подставляем свой выбор
local current_music_ref = SMODS.Sound.get_current_music
function SMODS.Sound:get_current_music()
    if G.STAGES and G.STAGE == G.STAGES.MAIN_MENU and config.music ~= "music1" and index_of(get_music(), config.music) then
        return config.music
    end
    return current_music_ref(self)
end

----------------------------------------------------------------
-- MENU SHADER
----------------------------------------------------------------
local menu_uniform = { colour_1 = hex("FE5F55"), colour_2 = hex("009DFF") }

local function apply_background()
    local list = get_backgrounds()
    local bg = list[index_of(list, config.background) or index_of(list, "original") or 1]
    for i = 1, 4 do
        menu_uniform.colour_1[i] = bg.c[i]
        menu_uniform.colour_2[i] = bg.c2[i]
    end
end

local function patch_splash()
    local sprite = G.SPLASH_BACK
    if not sprite or sprite.mc_patched or type(sprite.draw_steps) ~= "table" then return end
    sprite.mc_patched = true
    for _, step in ipairs(sprite.draw_steps) do
        if step.shader == "splash" and type(step.send) == "table" then
            for _, u in ipairs(step.send.name and { step.send } or step.send) do
                if u.name == "colour_1" or u.name == "colour_2" then
                    u.ref_table, u.ref_value, u.val = menu_uniform, u.name, nil
                end
            end
            apply_background()
        end
    end
end

local game_update_ref = Game.update
function Game:update(dt)
    game_update_ref(self, dt)
    patch_splash()
end

----------------------------------------------------------------
-- CALLBACKS
----------------------------------------------------------------
G.FUNCS.mc_update_music = function(args)
    local t = get_music()[args.to_key]
    if t then config.music = t.key; SMODS.save_mod_config(mod) end
end

G.FUNCS.mc_update_background = function(args)
    local b = get_backgrounds()[args.to_key]
    if b then config.background = b.key; apply_background(); SMODS.save_mod_config(mod) end
end

----------------------------------------------------------------
-- CONFIG TAB
----------------------------------------------------------------
local function labels(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = v.label end
    return out
end

mod.config_tab = function()
    local music, list = get_music(), get_backgrounds()
    return {
        n = G.UIT.ROOT,
        config = { align = "cm", minw = 8, minh = 5, r = 0.1, padding = 0.1, colour = G.C.BLACK },
        nodes = {
            { n = G.UIT.R, config = { align = "cm", padding = 0.1 }, nodes = {
                create_option_cycle({ label = "Menu Music", scale = 0.8, w = 7, options = labels(music),
                    opt_callback = "mc_update_music", current_option = index_of(music, config.music) or 1 }),
            }},
            { n = G.UIT.R, config = { align = "cm", padding = 0.1 }, nodes = {
                create_option_cycle({ label = "Menu Background", scale = 0.8, w = 7, options = labels(list),
                    opt_callback = "mc_update_background", current_option = index_of(list, config.background) or 1 }),
            }},
        },
    }
end