# Spellsteps

Spellsteps provides two-key ability menus for supported classes in World of Warcraft: Forever.
Use `/spellsteps` to open its settings and create character-specific menu macros.

The ability popup can be resized, spaced, recolored, and given a custom
background texture and opacity. Its border texture is configurable too. Unlock
its position in settings to drag it by the title bar; lock it again to prevent
accidental movement, or use **Reset position** to restore its default location.
Icon borders and the popup's rendering layer are also configurable. Scale,
spacing, and position apply to the list and action-bar layouts; the overlay
layout follows the native action bar.

The interface follows the game client language: English, French, German, Italian,
Spanish (Spain and Mexico), Brazilian Portuguese, Russian, Korean, and Simplified
or Traditional Chinese. Unsupported locales fall back to English. Spell and item
names come from the game client.

Macro names and slash commands remain in English across locales so existing macros
and saved slots continue to work when changing languages.

Run the mocked localization checks from the addon directory with
`lua tests\localization.lua` (Lua 5.1 or later).
