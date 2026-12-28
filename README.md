<div align="center">

<img src="docs/title.png" width="620" alt="MageFocusMagic">

[![Game Version](https://img.shields.io/badge/wow-3.3.5a-blue.svg)](https://github.com/arkrosclou/MageFocusMagic)

For mages: who trades **Focus Magic** with whom, so nobody has to sort it out in raid chat.

<sub>An addon for World of Warcraft 3.3.5a (Wrath of the Lich King) — Warmane, Icecrown, Lordaeron and other 3.3.5 realms.</sub>

</div>

One button:

- **Left click** casts Focus Magic on the mage the plan gave you.
- **Right click** announces the plan in raid (or party) chat:
  `[Focus Magic]: Aaa <> Bbb | Ccc > Ddd > Eee > Ccc`
- **Hover** shows the plan; your line is yellow.
- **Yellow border**: your Focus Magic is not on your mage.
- **Drag** to move.

## The plan

- **Even number of mages**: pairs inside a raid group first, the rest are paired in group order.
- **Odd number**: pairs in alphabetical order, and the last three form a ring (A to B, B to C, C to A).

In combat the game does not let the button be re-aimed: it keeps the target it had when the fight started.

## Install and update

1. Download `MageFocusMagic-x.y.z.zip` from the **[latest release](https://github.com/arkrosclou/MageFocusMagic/releases/latest)**.
2. Extract it into `Interface/AddOns`, replacing the old `MageFocusMagic` folder.

## Commands

| Command | What it does |
|---|---|
| `/mfm lock`, `/mfm unlock` | lock the button in place, or let it be dragged |
| `/mfm reset` | move the button back to the center |
| `/mfm size 32` | button size, 16 to 64 |

The addon does nothing on other classes.

## Releasing

Set `## Version` in the `.toc`, add the changes to `CHANGELOG.md`, commit, then:

```
git tag v2.0.0
git push origin master v2.0.0
```

GitHub builds the zip and publishes the release.

## Problems

Found a bug or got a Lua error? Please [open an issue](https://github.com/arkrosclou/MageFocusMagic/issues).
