# NanShield Forever

![NanShield Forever](media/logo.png)

Unofficial port of the [nanShield Classic Era](https://wago.io/6HHBMDHTD) WeakAura
(by nan, Classic Era version by Hamersteen) for **WoW Forever** (interface 16001), as a
standalone addon: WeakAuras is not needed.

A curved stack of chevrons to the right of your character lights up with your absorb
shield (Power Word: Shield, Ice Barrier, Mana Shield…), with its value underneath.

Geometry, texture, blend mode, colour and positions are taken from the decoded aura
(the group's custom grow, `aura_env:rotate()`, WeakAuras' `GetRotatedPoints`).

## Differences with the aura

- **Secret values:** in combat, Forever hides the shield value from addons (it cannot be
  compared or used in arithmetic). Each chevron is an invisible status bar that is either
  empty or full (threshold `(i-1)/N × max`) and clips the texture, so the arc still fills
  in combat.
- **Maximum:** the aura adds up the initial value of each shield, which is impossible with
  secret values. The full arc is the highest shield seen while the value is readable (out
  of combat), saved per character. `/nanshield max <number>` sets a fixed maximum.
- **Colour:** Forever only gives the total absorb, so the arc uses the aura's "All" school
  colour (cream). The colour can be changed in the options.
- **Font:** the number uses Arial Narrow from the game (the aura's Forced Square font
  cannot be redistributed).
- No appear and disappear animation of the chevrons.
- 40 chevrons by default (20 in the aura).

## Options

Page "NanShield Forever" in Options → AddOns:

- **Arc:** number of chevrons (3–100), curve (1–360°), rotation (−180 to 180°), direction
  (the aura's custom options);
- **Appearance:** size, opacity, show the value, colour (and back to the original colour);
- **Full arc:** maximum learned automatically, or set to your current shield;
- **Position:** unlock to drag it with the mouse, then click **Confirm** (or right-click);
  back to the original position;
- **Test:** shows the arc at 65 % for 10 seconds.

Blizzard's "Defaults" button also resets colour, position and maximum.

## Commands

| Command | What it does |
|---|---|
| `/nanshield` | Open the options (`/nshield` works too) |
| `/nanshield test` | Show the arc for 10 seconds |
| `/nanshield move` | Unlock the arc to move it; type it again to lock |
| `/nanshield reset` | Back to the original position, and forget the learned maximum |
| `/nanshield max <number>` | Full arc at this shield value |
| `/nanshield max` | Back to the automatic maximum |

## Languages

English, French, German, Spanish (EU and Latin America), Italian, Brazilian Portuguese,
Russian, Korean, Simplified and Traditional Chinese, picked from the game client.
Translations have not been reviewed by native players: corrections are welcome.

## Installation

Download it from CurseForge (search for "NanShield Forever"), or copy this repository into
`Interface/AddOns/NanShieldForever` of your `_forever_` game folder.

## Development

- `tests/run.sh`: `luac5.1 -p` on every file, a check that every language has every text,
  then a simulation of the Forever API (secret values included, with and without the
  Settings API). It runs on every push (GitHub Actions).
- `tools/preview.py`: PIL preview of the arc
  (`preview.py texture.tga font.ttf out.png [scale] [fractions…]`).

## Credits and licence

- Original WeakAura: nan, Classic Era version by Hamersteen ([wago.io](https://wago.io/6HHBMDHTD)).
- `media/target_indicator_glow.tga` comes from [WeakAuras](https://github.com/WeakAuras/WeakAuras2) (GPL v2).

NanShield Forever is released under the GNU General Public License v2 (see `LICENSE`).
