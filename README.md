# Spellsteps

Spellsteps provides two-key ability menus for supported classes in World of Warcraft: Forever.
Use `/spellsteps` to open its settings and create character-specific menu macros.

The interface follows the game client language: English, French, German, Italian,
Spanish (Spain and Mexico), Brazilian Portuguese, Russian, Korean, and Simplified
or Traditional Chinese. Unsupported locales fall back to English. Spell and item
names come from the game client.

Macro names and slash commands remain in English across locales so existing macros
and saved slots continue to work when changing languages.

Run the mocked localization checks from the addon directory with
`lua tests\localization.lua` (Lua 5.1 or later).
