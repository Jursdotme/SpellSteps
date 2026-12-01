# Spellsteps

Spellsteps provides two-key ability menus for supported classes in World of Warcraft: Forever.
Use `/spellsteps` to open its settings and create character-specific menu macros.

`/spellsteps` opens a settings window with a live preview of the popup and four tabs:

- **Layout** – list, action-bar or overlay style; icon size, icon spacing and
  container padding; icon borders; position lock and **Reset position**; rendering layer.
- **Appearance** – background and border textures from any
  [LibSharedMedia](https://www.curseforge.com/wow/addons/libsharedmedia-3-0)
  source (the bundled library lets other addons' media appear here), background
  and border colors with opacity, and border size.
- **Header** – show or hide the title and the "Esc to cancel" hint independently,
  each with its own size and color.
- **Slots** – drop a spell (or poison) from your spellbook or bags onto a slot to
  replace it, override its icon with a file ID, or reset it.

Unlock the position to drag the popup by any empty part of its window. Size,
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
