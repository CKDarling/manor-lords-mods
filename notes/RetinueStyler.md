# RetinueStyler: developer notes

Player docs are in [RetinueStyler/README.txt](../RetinueStyler/README.txt). What we know about the game's retinue and soldier data is in [discovery.md](discovery.md).

## Files

```
RetinueStyler/
  enabled.txt           UE4SS loads the mod when this file exists
  VERSION               release version; must match M.VERSION in retinue.lua
  README.txt            shipped to players
  Scripts/main.lua      loader: console commands, hotkeys, rs_reload
  Scripts/retinue.lua   all mod logic; reloadable in game with rs_reload
```

Presets are saved to `%LOCALAPPDATA%\ManorLords\Saved\RetinueStyler-presets.lua`, so they survive mod updates. They are never committed or packaged.

## Workflow

- After editing `retinue.lua`, type `rs_reload` in the UE4SS console (`~`). A failed reload keeps the old code running.
- Changes to `main.lua` (commands, hotkeys) need a game restart.

## Developer commands

These are left out of `rs help` and the player README.

- `rs_ping`: checks the mod is loaded.
- `rs_inspect`: logs every knight in the open retinue editor.
- `rs snap`, then `rs diff`: shows exactly what one click in the editor changed.
- `rs_find <text>`: searches the game's classes and functions.
