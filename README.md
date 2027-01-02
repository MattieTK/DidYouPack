# Did You Pack?: WoW Forever add-on

Stops you at the flight master if you're short of reagents or ammo, or your gear needs repairing.

![A leather pack with arrows, and the warning: 4 of 600 arrows, and durability at 38%](media/feature.png)

The folder players install is [`DidYouPack/`](DidYouPack/README.md), which also has the player-facing
description. It has no dependencies and saves its settings per character.

## Layout

| Path | What it is |
| --- | --- |
| `DidYouPack/Supplies.lua` | What your character should carry, and how much of it you have. |
| `DidYouPack/Window.lua` | The warning over the flight map, and the settings. |
| `DidYouPack/Core.lua` | Game events and slash commands. |
| `tests/pack_test.lua` | Loads the add-on against a small WoW mock and opens flight maps. |
| `media/logo.png`, `media/feature.png` | CurseForge logo and gallery image: Blender renders, from the scripts and page in `media/source/`. |
| `tools/check.sh` | Syntax check, tests, then package. |
| `tools/package.py` | Builds `dist/DidYouPack-<version>.zip`. |

## Develop

```sh
LUA=/path/to/lua5.1 LUAC=/path/to/luac5.1 sh tools/check.sh
```

To try it in game, copy or symlink `DidYouPack/` into the WoW: Forever `Interface/AddOns/` folder and
restart the client. A `/reload` isn't enough for a newly added add-on.

The mock tests prove wiring and math, not rendering, taint or exact layout. Check those in game.

## Release

1. Bump `## Version` in the TOC and add a matching `## x.y.z` section to `CHANGELOG.md`.
2. Merge to `main`, then push an annotated tag: `git tag -a v1.0.0 -m "Did You Pack? 1.0.0"`.
3. **Release addon** runs the tests, builds the zip, publishes a GitHub Release, then uploads the same zip
   to CurseForge for WoW Forever 1.60.1. `-alpha.N` and `-beta.N` tags upload as alpha and beta files.

CurseForge project: [Did You Pack? (1927691)](https://authors.curseforge.com/#/projects/1927691/files).

Uploads need `## X-Curse-Project-ID` in the TOC and the `CF_API_TOKEN` repository secret. Without the secret,
the GitHub Release still publishes: add it, then re-run **Release addon** with the same tag.

A `curseforge-upload-pending.json` asset on a GitHub Release means an upload started but wasn't confirmed.
Check the project's files on CurseForge before deleting that asset and retrying.
