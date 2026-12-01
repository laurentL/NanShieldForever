# NanShield Forever

**The nanShield WeakAura, without WeakAuras, for WoW Forever.**

NanShield Forever is an unofficial port of the [nanShield Classic Era](https://wago.io/6HHBMDHTD) WeakAura (by nan, Classic Era version by Hamersteen). WeakAuras does not work on WoW Forever, so this addon draws the same thing on its own: a curved stack of glowing chevrons to the right of your character that lights up with your absorb shield (Power Word: Shield, Ice Barrier, Mana Shield…), with the shield value underneath.

## Features

- **Same look as the aura:** same chevron texture, glow, colour, curve and position.
- **Works in combat:** Forever hides shield values from addons during fights; NanShield Forever still fills the arc.
- **Full arc that adapts:** the arc is full at the biggest shield it has seen out of combat, or at a value you choose.
- **Options page** in Options → AddOns: number of chevrons, curve, rotation, direction, size, opacity, colour, value display.
- **Movable:** unlock, drag it with the mouse, click Confirm.
- **11 languages, picked automatically:** English, French, German, Spanish (EU and Latin America), Italian, Brazilian Portuguese, Russian, Korean, Simplified and Traditional Chinese.
- **Lightweight:** no libraries, no dependencies, settings saved per character.

## Commands

| Command | What it does |
|---|---|
| `/nanshield` | Open the options |
| `/nanshield test` | Show the arc for 10 seconds |
| `/nanshield move` | Unlock the arc to move it |
| `/nanshield reset` | Back to the original position, and forget the learned maximum |
| `/nanshield max <number>` | Full arc at this shield value (`/nanshield max` to go back to automatic) |

## Differences with the aura

- Forever only gives the total shield, so the arc uses one colour (the aura's cream "All" colour), which you can change.
- The full arc is learned from your shields out of combat, instead of adding up each shield's initial value.
- The number uses the game's Arial Narrow font.
- No appear and disappear animation.

## Credits

Original WeakAura by nan, Classic Era version by Hamersteen. Chevron texture from WeakAuras (GPL v2). NanShield Forever is released under the GPL v2. Source code on GitHub: https://github.com/laurentL/NanShieldForever

## Feedback

Found a bug, or want your language improved? Leave a comment on this page.
