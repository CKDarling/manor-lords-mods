# manor-lords-mods

Lua mods for [Manor Lords](https://store.steampowered.com/app/1363080/Manor_Lords/), built on [UE4SS](https://www.nexusmods.com/manorlords/mods/485). Each mod is a self-contained folder that installs straight into `ue4ss\Mods` and is released on its own.

## Mods

| Mod | Summary |
|---|---|
| [RetinueStyler](RetinueStyler/README.txt) | Style your whole retinue from one knight: colors, armor and weapons, with saved presets. |

Each mod's `README.txt` covers requirements, install and usage, and is shipped to players with the mod.

## Layout

```
<Mod>/                one folder per mod, shipped as-is
  enabled.txt         UE4SS loads the mod when this file exists
  VERSION             the mod's release version
  README.txt          player-facing docs
  Scripts/            the mod's Lua code
notes/                developer notes: game internals and per-mod details
tools/package.sh      builds a release zip for one mod
dumps/                UE4SS class dumps (gitignored; regenerate in game)
```

## Development

- Symlink a mod folder into the game's mods folder: `ln -s "$PWD/<Mod>" "<game>/ManorLords/Binaries/Win64/ue4ss/Mods/<Mod>"`.
- **Never use UE4SS hot-reload (Ctrl+R).** It reloads every mod, and with C++ mods installed it crashes the game. Mods here provide their own reload command instead.
- Developer tools are switched on by an empty `dev.txt` in the mod's folder. It is gitignored and left out of release zips, so players only get the player commands.
- Notes on the game's internals are in [notes/discovery.md](notes/discovery.md). Each mod's developer notes are in `notes/<Mod>.md`.

## Releasing

1. Bump the mod's `VERSION` (and the version in its code, if it declares one).
2. Run `tools/package.sh <Mod> [game-version]` to build `dist/<Mod>-<version>-ML<game>.zip`. Player data is left out.
3. Upload the zip to the mod's Nexus page as the main file, versioned with both versions, e.g. `1.0.0 (0.8.117)`.
4. Tag the commit `<mod>-v<version>`, e.g. `retinuestyler-v1.0.0`.

## License

MIT, see [LICENSE](LICENSE).
