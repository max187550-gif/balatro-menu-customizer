-- Значения по умолчанию. Steamodded сам подхватывает этот файл
-- и сохраняет изменения через SMODS.save_mod_config(mod).
return {
    music = "music1",          -- music1 .. music5, свои треки из assets/sounds/custom
    background = "original",   -- "original" = родной красно-синий фон
    ace_image = "default",     -- "default" или имя файла из assets/ace/
    hide_logo = false,         -- убрать надпись BALATRO
    hide_ace = false,          -- убрать туз
    hide_socials = false,      -- убрать значки Discord и X
    hide_language = false,     -- убрать кнопку языка
    hide_version = false,      -- убрать версии игры и Steamodded
    hide_profile = false,      -- убрать профиль
    arrow = true,              -- стрелка для сворачивания меню
}