# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

<!-- Assumption: none of web/ios/android/adaptive fits. SpellSteps is a World of Warcraft addon (Lua, Blizzard frame API, Interface 16001), so browser-only Impeccable tooling (live, detect) does not apply. -->

## Users
Assumed (not confirmed by the user): WoW players who open an ability popup during play and pick a spell from their action-bar spells, plus the same players configuring how that popup looks and where it sits.

## Product Purpose
SpellSteps shows a popup of spells in three styles (list, action bar, overlay on the native buttons) and gives players a settings window with a live preview to customise it.

## Positioning
Assumed: it feels native to WoW, using LibDataBroker/LibDBIcon and the Addons menu, LibSharedMedia textures, and Blizzard-style glows, and it exposes detailed appearance controls.

## Operating Context
Runs in the WoW client; settings open with `/spellsteps`, the minimap button or the Addons menu. Settings are saved in `SpellstepsOptions`. The author cannot run Lua outside the game, so changes are syntax-checked with luaparse and verified in game.

## Capabilities and Constraints
- Settings tabs: Layout, Position, Appearance, Icons, Header, Slots, with a live preview.
- Position is set with an anchor point, X/Y offsets, nudging and reset. There is no edit mode and no dragging; the user rejected edit mode.
- The minimap button and the Addons menu entry must stay native (LibDBIcon compartment support).
- Bundled libraries: LibStub, CallbackHandler, LibDataBroker-1.1, LibDBIcon-1.0, LibSharedMedia-3.0, LibCustomGlow-1.0.
- Ten locales are supported (enUS plus deDE, frFR, esES, itIT, ptBR, ruRU, koKR, zhCN, zhTW); every new string needs all of them.
- The overlay style must let clicks fall through to the native buttons.
- Spacing and size come from icon size, spacing and padding, not an overall scale. Sliders also take typed values.

## Brand Commitments
Icon: `Media\Icon.tga`, used for the addon list and the minimap button.

## Evidence on Hand
No testimonials, usage data or screenshots are in the repository. Do not fabricate any.

## Product Principles
- Prefer native WoW integrations over hand-built replacements.
- Give players direct, precise control (typed values, anchors, offsets) over blunt global settings.
- Keep the preview and the live popup on the same render path.
- Never break combat or click-through behaviour for visual polish.

## Accessibility & Inclusion
Localised in 10 languages. No other accessibility requirement has been established.
