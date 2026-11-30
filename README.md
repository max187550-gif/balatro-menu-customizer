[README.md](https://github.com/user-attachments/files/35647673/README.md)
Menu Customizer

A Balatro mod (Steamodded + Lovely) that lets you choose the main menu music and background directly in the mod's settings.

Features
Menu music. Pick any track from the game (music1–music5 and every other musicN.ogg shipped with the game), plus tracks from other mods registered via SMODS.Sound.
Menu background. The original animated splash shader (the swirling vortex) is kept, but recoloured to your chosen colour. Available backgrounds
Original and Showdown the native redblue backgrounds.
Packs Buffoon (Jokers), Celestial (Planets), Arcana (Tarot), Standard (Playing Cards), Spectral.
Blinds Small, Big, Boss, Won, and every boss from G.P_BLINDS, including bosses from other mods.
Plain colours Red, Blue, Green, Gold, Purple, Orange, Black, White.
Changes apply immediately, without restarting the game.
Installation
Install Steamodded and Lovely.
Download the repository and extract the menu_customizer folder into your Balatro Mods directory
Windows %AppData%BalatroMods
Launch the game. The mod will appear in the Steamodded mod list.
Open Settings → Mods → Menu Customizer and choose your music and background.
Structure
menu_customizer
├── manifest.json   # mod metadata for Steamodded
├── config.lua      # default values (saved automatically)
├── main.lua        # logic background, music, settings tab
└── README.md
How it works
Background. When the G.SPLASH_BACK sprite is first updated, the mod redirects the colour_1 and colour_2 uniforms of the splash shader to its own table of four numbers. The game's G.C colours are untouched, so the UI keeps its colours.
Music. The mod overrides SMODS.Soundget_current_music(). In the main menu, if a track other than music1 is selected, that track is returned.
Similar background colours are not listed twice.
Known limitations
The pack colours were chosen from memory and may differ slightly from the originals.
The background applies to the main menu only. Inside a run, the game's own background is used.
Tracks music3 and above have no names in the game files, so they are shown by number.
