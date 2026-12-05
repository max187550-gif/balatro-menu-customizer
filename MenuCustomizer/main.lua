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
-- STATE
----------------------------------------------------------------
local state = { collapsed = false, arrow = { text = "" }, up = "^", down = "v" }

local function hide(obj, flag)
    if not obj or not obj.states then return end
    if flag then
        obj.states.visible = false
        obj.mc_hidden = true
    elseif obj.mc_hidden then
        obj.states.visible = true
        obj.mc_hidden = nil
    end
end

local function warn(msg)
    if sendWarnMessage then sendWarnMessage(tostring(msg), "MenuCustomizer") else print("[MenuCustomizer] " .. tostring(msg)) end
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

----------------------------------------------------------------
-- ACE IMAGE  (assets/ace/*.png, *.jpg; recommended size 140x190)
----------------------------------------------------------------
local ace_files = {}
do
    local ok, items = pcall(NFS.getDirectoryItems, mod.path .. "assets/ace/")
    if ok and type(items) == "table" then
        table.sort(items)
        for _, f in ipairs(items) do
            local ext = f:match("%.(%w+)$")
            ext = ext and ext:lower()
            if ext == "png" or ext == "jpg" or ext == "jpeg" then ace_files[#ace_files + 1] = f end
        end
    end
end

local ace_atlases = {}

local function get_ace_atlas(file)
    if ace_atlases[file] ~= nil then return ace_atlases[file] or nil end
    local ok, atlas = pcall(function()
        local data = NFS.newFileData(NFS.getNormalizedPath(mod.path .. "assets/ace/" .. file))
        local img = love.graphics.newImage(data)
        img:setFilter("linear", "linear")
        local a = { name = "mc_ace_" .. file, image = img, px = img:getWidth(), py = img:getHeight(), type = "asset_atlas" }
        G.ASSET_ATLAS[a.name] = a   -- Sprite:reset() ищет атлас по имени
        return a
    end)
    if not ok then warn("ace image '" .. file .. "' failed: " .. tostring(atlas)) end
    ace_atlases[file] = ok and atlas or false
    return ok and atlas or nil
end

local function apply_ace()
    local card = G.title_top and G.title_top.cards and G.title_top.cards[1]
    if not card or not card.children or not card.children.center then return end

    hide(card, config.hide_ace)

    local want = config.ace_image or "default"
    card.mc_image = card.mc_image or "default"
    if want == card.mc_image then return end

    local center = card.children.center
    card.mc_orig = card.mc_orig or {
        atlas = center.atlas, pos = center.sprite_pos_copy or center.sprite_pos,
        scale = center.scale, scale_mag = center.scale_mag, front = card.children.front,
    }
    local o = card.mc_orig

    if want == "default" then
        center.atlas, center.scale, center.scale_mag = o.atlas, o.scale, o.scale_mag
        center:set_sprite_pos(o.pos)
        card.children.front = o.front
    else
        local atlas = get_ace_atlas(want)
        if atlas then
            center.atlas = atlas
            center.scale = { x = atlas.px, y = atlas.py }
            center.scale_mag = math.min(atlas.px / card.T.w, atlas.py / card.T.h)
            center:set_sprite_pos({ x = 0, y = 0 })
            card.children.front = nil   -- убираем масть и ранг поверх картинки
        end
    end
    card.mc_image = want
end

----------------------------------------------------------------
-- MENU BUILD  (Discord/X and language are part of the main menu box)
----------------------------------------------------------------
local function has_button(node, name)
    if type(node) ~= "table" then return false end
    if node.config and node.config.button == name then return true end
    for _, c in pairs(node.nodes or {}) do
        if has_button(c, name) then return true end
    end
    return false
end

-- спрайты из удаляемого узла нужно убрать, иначе они рисуются в углу экрана
local function drop_objects(node)
    if type(node) ~= "table" then return end
    local obj = node.n == G.UIT.O and node.config and node.config.object
    if obj and obj.remove then obj:remove() end
    for _, c in pairs(node.nodes or {}) do drop_objects(c) end
end

local function hide_in_column(col, button)
    for k, c in pairs(col.nodes or {}) do
        if type(c) == "table" and has_button(c, button) then
            drop_objects(c)
            col.nodes[k] = { n = G.UIT.R, config = { align = "cm", minh = 0.01 }, nodes = {} }
        end
    end
end

local menu_buttons_ref = create_UIBox_main_menu_buttons
function create_UIBox_main_menu_buttons()
    local t = menu_buttons_ref()
    local col = t.nodes and t.nodes[2]    -- правая колонка: Discord/X и язык
    if type(col) == "table" then
        if config.hide_socials then hide_in_column(col, "go_to_discord") end
        if config.hide_language then hide_in_column(col, "language_selection") end
    end
    return t
end

local function rebuild_menu()
    local old = G.MAIN_MENU_UI
    if not old then return end
    local ok, new = pcall(UIBox, {
        definition = create_UIBox_main_menu_buttons(),
        config = { align = "bmi", offset = { x = 0, y = 0 }, major = G.ROOM_ATTACH, bond = "Weak" },
    })
    if ok and new then
        old:remove()
        G.MAIN_MENU_UI = new
    end
end

-- версия игры и версия Steamodded: безымянные UIBox, создаются внутри main_menu
local version_boxes = {}

local main_menu_ref = Game.main_menu
function Game:main_menu(change_context)
    local before = {}
    for _, b in ipairs(G.I.UIBOX) do before[b] = true end
    main_menu_ref(self, change_context)
    version_boxes = {}
    for _, b in ipairs(G.I.UIBOX) do
        local c = b.config
        if not before[b] and c and c.align == "tri" and c.major == G.ROOM_ATTACH then
            version_boxes[#version_boxes + 1] = b
        end
    end
    state.collapsed = false
end

----------------------------------------------------------------
-- COLLAPSE ARROW
----------------------------------------------------------------
local tab

local function glyphs()
    for _, k in ipairs({ "all1", "all2" }) do
        local L = G.LANGUAGES and G.LANGUAGES[k]
        if L and L.font and L.font.FONT and L.font.FONT:hasGlyphs("▲▼") then return "▲", "▼", L end
    end
    return "^", "v", nil
end

local function remove_tab()
    if tab then tab:remove(); tab = nil end
end

local function ensure_tab()
    if not config.arrow or not G.MAIN_MENU_UI then return remove_tab() end
    if tab and tab.mc_for ~= G.MAIN_MENU_UI then remove_tab() end

    if not tab then
        local play = G.MAIN_MENU_UI:get_UIE_by_ID("main_menu_play")
        local panel = play and play.parent          -- тёмная плашка с кнопками
        if not panel then return end
        local up, down, lang = glyphs()
        state.up, state.down = up, down
        state.arrow.text = state.collapsed and up or down
        tab = UIBox({
            definition = { n = G.UIT.ROOT, config = { align = "cm", colour = G.C.CLEAR }, nodes = {
                { n = G.UIT.R, config = { align = "cm", r = 0.1, padding = 0.06, minw = 1.6, minh = 0.42,
                    emboss = 0.1, colour = G.C.L_BLACK, button = "mc_toggle_menu", hover = true }, nodes = {
                    { n = G.UIT.T, config = { ref_table = state.arrow, ref_value = "text", scale = 0.32,
                        colour = G.C.UI.TEXT_LIGHT, lang = lang } },
                } },
            } },
            config = { align = "tm", offset = { x = 0, y = 0.1 }, major = panel, bond = "Weak" },
        })
        tab.mc_for, tab.mc_panel, tab.mc_state = G.MAIN_MENU_UI, panel, false
    end

    if tab.mc_state ~= state.collapsed then
        tab.mc_state = state.collapsed
        if state.collapsed then   -- меню уехало вниз: язычок прилипает к нижнему краю
            tab:set_alignment({ major = G.ROOM_ATTACH, type = "bmi", offset = { x = 0, y = 0 }, bond = "Weak" })
        else
            tab:set_alignment({ major = tab.mc_panel, type = "tm", offset = { x = 0, y = 0.1 }, bond = "Weak" })
        end
        tab:align_to_major()
    end
end

local function slide(box, x, y)
    if not box or not box.alignment or not box.alignment.offset then return end
    if box.mc_x == nil and x == 0 and y == 0 then box.mc_x, box.mc_y = 0, 0; return end
    if box.mc_x == x and box.mc_y == y then return end
    box.alignment.offset.x, box.alignment.offset.y = x, y
    box:align_to_major()
    box.mc_x, box.mc_y = x, y
end

----------------------------------------------------------------
-- PER-FRAME UPDATE
----------------------------------------------------------------
local function update_menu()
    hide(G.SPLASH_LOGO, config.hide_logo)
    apply_ace()

    for i = #version_boxes, 1, -1 do
        local b = version_boxes[i]
        if b.REMOVED then table.remove(version_boxes, i) else hide(b, config.hide_version) end
    end

    local y = state.collapsed and 10 or 0
    slide(G.MAIN_MENU_UI, 0, y)
    slide(G.PROFILE_BUTTON, config.hide_profile and -20 or 0, y)
    ensure_tab()
end

local game_update_ref = Game.update
function Game:update(dt)
    game_update_ref(self, dt)
    patch_splash()
    if G.STAGES and G.STAGE == G.STAGES.MAIN_MENU then
        local ok, err = pcall(update_menu)
        if not ok and not state.failed then state.failed = true; warn(err) end
    else
        remove_tab()
    end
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

G.FUNCS.mc_update_ace = function(args)
    config.ace_image = args.to_key == 1 and "default" or ace_files[args.to_key - 1]
    SMODS.save_mod_config(mod)
end

G.FUNCS.mc_toggle_menu = function()
    state.collapsed = not state.collapsed
    state.arrow.text = state.collapsed and state.up or state.down
end

----------------------------------------------------------------
-- CONFIG TAB
----------------------------------------------------------------
local function labels(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = v.label end
    return out
end

local function toggle(label, key, after)
    return create_toggle({
        label = label, ref_table = config, ref_value = key, scale = 0.8,
        callback = function()
            SMODS.save_mod_config(mod)
            if after then after() end
        end,
    })
end

local function cycle(label, options, callback, current)
    return { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = {
        create_option_cycle({ label = label, scale = 0.7, w = 6, options = options,
            opt_callback = callback, current_option = current }),
    } }
end

mod.config_tab = function()
    local music, list = get_music(), get_backgrounds()

    local ace_labels, ace_current = { "Default" }, 1
    for i, f in ipairs(ace_files) do
        ace_labels[i + 1] = (f:gsub("%.%w+$", ""))
        if f == config.ace_image then ace_current = i + 1 end
    end

    return {
        n = G.UIT.ROOT,
        config = { align = "cm", minw = 8, minh = 5, r = 0.1, padding = 0.1, colour = G.C.BLACK },
        nodes = {
            cycle("Menu Music", labels(music), "mc_update_music", index_of(music, config.music) or 1),
            cycle("Menu Background", labels(list), "mc_update_background", index_of(list, config.background) or 1),
            cycle("Ace Image", ace_labels, "mc_update_ace", ace_current),
            { n = G.UIT.R, config = { align = "cm", padding = 0.1 }, nodes = {
                { n = G.UIT.C, config = { align = "tm", padding = 0.05 }, nodes = {
                    toggle("Hide logo text", "hide_logo"),
                    toggle("Hide Ace", "hide_ace"),
                    toggle("Hide Discord / X", "hide_socials", rebuild_menu),
                    toggle("Hide language", "hide_language", rebuild_menu),
                } },
                { n = G.UIT.C, config = { align = "tm", padding = 0.05 }, nodes = {
                    toggle("Hide version", "hide_version"),
                    toggle("Hide profile", "hide_profile"),
                    toggle("Collapse arrow", "arrow"),
                } },
            } },
        },
    }
end