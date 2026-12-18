# ArgentisPaladin – WoW Forever Edition

**ArgentisPaladin** is the Paladin module of the Argentis addon suite. It builds prioritized
Ret / Prot / Holy shortcut macros (plus a utility macro) and hands them to secure buttons.

Requires **ArgentisCore 1.13-forever** or newer.

## Compatibility

- Game: WoW Forever
- Client: WoW Forever (Mainline-family UI, Lua 5.1)
- TOC interface: `16001`
- Addon folder: `ArgentisPaladin`

> Versions up to 2.0 targeted Vanilla 1.12 (Lua 5.0) and cast spells from addon code. That is not
> possible on the Forever client, so 2.1-forever was rebuilt around secure buttons and macros.
> Checked against Blizzard's UI source for the Forever client (build 1.60.1.71427). If the game
> flags the addon as out of date, enable "Load out of date AddOns".

## Installation

1. Download the latest release.
2. Extract `ArgentisPaladin` **and** `ArgentisCore` into `Interface/AddOns/`.
3. Launch the game on a Paladin.

## Usage

Create one macro per shortcut and put it on your action bar:

| Shortcut | Macro body |
| --- | --- |
| 1 – Ret | `/click ArgentisPaladinRet` |
| 2 – Prot | `/click ArgentisPaladinProt` |
| 3 – Holy | `/click ArgentisPaladinHoly` |
| Utility | `/click ArgentisPaladinUtil` |

`/ag paladin` opens the panel. `/agpal ret|prot|holy|util` prints the generated macro for reference
and `/agpal check` lists spells the macros reference that were not found (not learned yet, or named
differently in Forever).

> The generated macros are longer than 255 characters, the limit of Blizzard's macro editor, so they only
> work through the secure buttons (`/click ...`); do not paste the printed text into a regular macro.

### Modifiers

| Key | Ret | Prot | Holy | Util |
| --- | --- | --- | --- | --- |
| *(none)* | rotation | rotation | Holy Light | Aura |
| Shift | Main seal | Seal of Righteousness | Flash of Light | Righteous Fury |
| Shift+Ctrl | Opener seal | Seal of Wisdom | Lay on Hands | – |
| Ctrl | Holy Strike | Consecration | Cleanse | Aura 2 |
| Alt | Smart Buff | Smart Buff | Smart Buff | Smart Buff |
| Ctrl+Alt | Greater Blessing | Greater Blessing | Greater Blessing | Greater Blessing |

Smart Buff casts your chosen blessing on the mouseover friend, otherwise on you. Holy heals
target the mouseover friend, then your current friendly target, then you.

Only spells you already know are written into the macros; they are rebuilt when you learn spells
and after combat ends (secure attributes cannot change during combat).

## What changed from 2.0

Macros cannot read mana, health, buffs or debuffs, and the Forever client hides that data from
addons in restricted combat. Removed or replaced:

- Mana/HP% thresholds (Consecration, Holy Strike, Lay on Hands, Holy Light, Flash of Light) → modifiers.
- Automatic Cleanse by Poison/Disease → Ctrl = Cleanse on your target.
- Seal upkeep, opener-until-debuff logic and the low-mana switch to Seal of Wisdom → Shift / Shift+Ctrl.
- Sanctity Aura and Righteous Fury upkeep → the Util macro. If the configured aura is unknown,
  the macro falls back to a basic aura you know.
- `/agpal1`, `/agpal2` and `/agpal3` are deprecated; use `/click` macros instead.

## Version

Current version: 2.1-forever

## License

This project is licensed under the MIT License.
