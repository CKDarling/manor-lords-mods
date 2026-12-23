# my-mods

Manor Lords mods (UE4SS Lua), for game 0.8.117 and UE4SS 4.0.0. Each mod folder is symlinked into the game's `ue4ss/Mods`. Technical notes are in `notes/discovery.md`.

## RetinueStyler

Style your retinue in bulk instead of soldier by soldier in the retinue editor. Changes the look only: shape variations, textures and colors per gear slot. Faces are never touched. Changes survive saving and reloading.

Open the console with `~`. Most commands need the retinue editor open and a soldier selected.

| Command | What it does |
|---|---|
| `rs copy_unit` | Style everyone in the open unit like the selected soldier |
| `rs copy_all` / `rs copy_all go` | Preview, then style every retinue soldier you own |
| `rs copy_weapons` | Match the weapon and shield look of everyone carrying the selected soldier's weapon |
| `rs save_style <name>` | Save the selected soldier's look as a preset |
| `rs save_weapon <name>` | Add the selected soldier's weapon look (for their weapon type) to a preset |
| `rs apply_style <name>` | Apply a preset to the open unit |
| `rs apply_style <name> all` / `... all go` | Preview, then apply a preset to every retinue soldier you own |
| `rs styles` / `rs delete_style <name>` | List and delete presets |
| `rs undo` | Revert the last copy or apply |
| `rs_reload` | Reload the mod's code without restarting the game |
| `rs_inspect`, `rs snap`, `rs diff`, `rs_find <text>` | Developer tools |

Weapon models only match between soldiers carrying the same battle weapon. Shield-and-weapon knights and two-handed knights are separate groups set by the game, so each group gets its own weapon look. Weapon colors always copy.

Presets are stored in `RetinueStyler/presets.lua`, which is readable and safe to edit.

**Never press Ctrl+R** (UE4SS hot-reload). It reloads every mod and crashes the game with C++ mods installed. Use `rs_reload` instead.
