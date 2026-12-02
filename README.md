# Spellsteps

Spellsteps provides two-key ability menus for supported classes in World of Warcraft: Forever.
Use `/spellsteps` to open its settings and create character-specific menu macros.

`/spellsteps` or the minimap button (a standard LibDataBroker/LibDBIcon launcher: drag to reposition; it also appears in the game's Addons menu (the minimap addon compartment). Hide either in the Layout tab) opens a settings window with a live preview of the popup and five tabs:

- **Layout** – list, action-bar or overlay style; rendering layer; minimap and Addons-menu toggles.
- **Position** – a 3×3 **anchor point** picker (corners, sides or center),
  horizontal and vertical offset sliders, arrow nudging (1 px, or 10 px with
  Shift; arrow keys work while the tab is open), **Center horizontally/vertically**,
  **Reset position**, and the icon size, icon spacing and container padding sliders.
- **Appearance** – one scrolling tab in three sections, each with its own **Reset**:
  - **Window** – background and border textures from any
    [LibSharedMedia](https://www.curseforge.com/wow/addons/libsharedmedia-3-0)
    source (the bundled library lets other addons' media appear here), background
    and border colors with opacity, and border size.
  - **Icons** – icon zoom (crops the icon edges), the action-bar style frame and a custom per-icon border
    (LibSharedMedia texture, color, size).
  - **Glow** – a glow around the overlay icons (proc, button, pixel or autocast; LibCustomGlow), tinted with your class color by default (or a custom color). It only appears on the overlay style, but the preview always shows it.- **Header** – show or hide the title and the "Esc to cancel" hint independently,
  each with its own size and color.
- **Slots** – drop a spell (or poison) from your spellbook or bags onto a slot to
  replace it, override its icon with a file ID, or reset it.

Position is set only in the settings window. Size,
spacing, padding, border and header options apply to the list and action-bar
layouts; the overlay layout follows the native action bar.

The interface follows the game client language: English, French, German, Italian,
Spanish (Spain and Mexico), Brazilian Portuguese, Russian, Korean, and Simplified
or Traditional Chinese. Unsupported locales fall back to English. Spell and item
names come from the game client.

Macro names and slash commands remain in English across locales so existing macros
and saved slots continue to work when changing languages.

Run the mocked localization checks from the addon directory with
`lua tests\localization.lua` (Lua 5.1 or later).
