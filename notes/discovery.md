# Manor Lords modding notes

## Setup

- Game 0.8.117, Steam build 26185246, Unreal Engine 5.5. Runs under CrossOver 26.3 with the D3DMetal backend (the only backend that runs this DirectX 12 game).
- UE4SS 4.0.0, Realmwake's build (Nexus mod 485).
- Game folder: `~/Library/Application Support/CrossOver/Bottles/Steam/drive_c/Program Files (x86)/Steam/steamapps/common/Manor Lords/ManorLords/`
- UE4SS log: `Binaries/Win64/ue4ss/UE4SS.log`. Lua `print()` output goes there; output from C++ mods does not.
- Our mods are symlinked from this repo into `Binaries/Win64/ue4ss/Mods/`.
- **UE4SS hot-reload is OFF and must stay off.** Ctrl+R reloads every mod, and unloading the C++ mods (AllRess, MaxFertility, Rich) crashed the game on 12-22. Use `rs_reload` instead: it reloads only `RetinueStyler/Scripts/retinue.lua`. `main.lua` is a permanent shell. New commands run as `rs <name>` without a restart; `rs_*` shortcuts in `main.lua` need a game restart.
- Dump tools: Ctrl+H writes C++ headers for every class, Ctrl+J dumps all live objects. Run them inside a loaded save.

## Retinue and squads (learned from ManorLordsPlus's source)

- `SquadComponent` (use `FindFirstOf("SquadComponent")`) manages squads.
  - `PlayerSquadUIOrder`: the player's squads, in UI order.
- Pawn: `PawnCPP` / `MyPawnCPP_BP3_C`. It has `commandedSquads`.
- Each soldier has `assignedSquadID`, which tells us which squad it belongs to.
- **Do not call `SquadComponent:GetSquad`.** The FSquad struct is over 512 bytes and the call overflows the stack and crashes the game. Read squad lists through the properties above instead.
- Item ids: `shields_small`, `shields_large`, `militia_helmets_resource`, `mail_armor`, `PlateArmor`.

## Retinue editor (from the 12-22 dump, `dumps/CXXHeaderDump/retinueEditor.hpp`)

Widget class `retinueEditor_C` (`/Game/UI/Army/retinueEditor`). Opened via `Open(ManorRef)`.

- `squadID` (FSquadHandle `.Value`): the squad being edited. This is our "selected unit".
- `retinue` (TArray<ASMUnit*>): the soldiers in that squad.
- `selectedRetainer` (ASMUnit*): the soldier being edited. `setSelectedRetainer(unit)` changes it.
- `Equipment` (FSquadEquipment): squad-level goods for weapon, shield, armor, helmet, mount and bonus.
- `RS_Body`, `RS_Helmet`, `RS_Weapons`, `RS_Shields`, `RS_Mounts` (TArray<FRetinueSet>), plus `ID_*` indices.
- `colorA_UV`, `colorB_UV`, `helardryA` (sic), `heraldryB`: squad or editor-level colors.
- Cost: `upgradeCurrentRetainersArmor(buyLocally)` (true = local goods, false = treasury funds), `isCurrentRetainerUpgraded()`, `armorUpgradeTooltipAndPrices()`, `heavyArmorPriceFull`.
- `propagateColorChange()`, `onAppearanceCustomizationChanged()`, `redressPreviewGuyVAMP(bReinitPose)`.
- Per-slot sub-widget `equipmentVariationCustomizationWidget_C`: `EquipmentSlot`, `retainer`, prev/next mesh variation buttons, color A/B/C combos, `currentColorScheme` (FVector).

## Soldier look (`ASMUnit`, ManorLords.hpp)

- `Equipment` / `equipmentOnRally` (FEquipment): bodyType, headType, wpnType, shieldType, coifType, helmetType, bonusType (good ids)
- `equipmentMeshVariations`, `equipmentTextureVariations`: TMap<EEquipmentSlot, uint8>
- `equipmentColorSchemeUVs`: TMap<EEquipmentSlot, FVector>. X/Y/Z are probably colors A/B/C.
- `shieldSymbolIndex` (float), `cosmeticEquipmentOverride` (bool), `assignedMilitaryEquipment` (TArray<FGood>), `customUnitData` (TMap<FName,FString>)
- Setters: `equip(goodID, forceChange, useCarryingVariationIfPossible)`, `equipCosmeticOnly(goodID)`, `changeEquipmentVariation(slot, FName)`, `changeMapVariationID(map, slot, change)`, `setVAMPColorSchemeUVsForSlot(slot, FVector)`, `SetVAMPVariationsToEquipment()`
- Getters: `GetEquippedID(slot)`, `getCurrentEquipmentVariation(slot)`, `getVAMPMeshVariationIDForSlot(slot)`, `getVAMPTextureVariationIDForSlot(slot)`, `getVAMPColorSchemeUVsForSlot(slot)`

EEquipmentSlot: Body=0 Weapon=1 Shield=2 Helmet=3 Accessory=4 Bonus=5 Head=6 None=7

## Plan for version 1 (copy)

Run with the editor open. Template = `selectedRetainer`. For each target (the editor's `retinue`, or every retinue squad):
1. If the template's armor is upgraded and the target's isn't: select the target and call `upgradeCurrentRetainersArmor` so the game charges as usual.
2. Copy the mesh and texture variation per slot, the colors per slot (`setVAMPColorSchemeUVsForSlot`), and `shieldSymbolIndex`.
3. `SetVAMPVariationsToEquipment()` to refresh. Then confirm it survives save and reload.

## Confirmed in game (rs_inspect, 12-22, squad 114, 24 soldiers)

- There are two `retinueEditor_C` instances. The live one is under `/Engine/Transient...MainUICPP_C...retiuneEditor_C_0`, has retinue > 0 and is visible. The other is the blueprint archetype (`/Game/UI/HUD/MainUICPP...`): empty and collapsed.
- `selectedRetainer` follows the soldier you click. Soldiers are `VAMP_DefaultUnit_C_*`.
- `equipmentOnRally` is the battle loadout. Body 293, helmet 294 and bonus 247 are shared. Weapons split: 278 with shield 290 (11 soldiers), or 250 with no shield (9). `Equipment` is the at-rest outfit.
- `equipmentMeshVariations`: 0–255 per slot (random). `equipmentTextureVariations`: 0–3. Both cover all 7 slots, Head included.
- `equipmentColorSchemeUVs`: X/Y/Z in 0.0–1.0 in steps of 0.1, so 11 palette entries per color.
- `shieldSymbolIndex` is 0 for everyone. The editor's `colorA_UV`, `colorB_UV`, `helardryA` and `heraldryB` are 0: an old, unused system.

## Confirmed by testing (12-22)

- `TMap:Add(slot, value)` writes `equipmentMeshVariations` and `equipmentTextureVariations`. `setVAMPColorSchemeUVsForSlot` writes the colors.
- `SetVAMPVariationsToEquipment()` alone updates colors and textures but NOT meshes. You also need `changeEquipmentVariation(slot, FName(name))` with the name from `getCurrentEquipmentVariation(slot)` (e.g. `MGGN_MAA_body_Blue_T1_puff`, `MGGN_helmet_hair_MedievalA`). After that, armor and helmets copy correctly.
- The editor's left/right arrows for weapon, armor and helmet only step the mesh variation (+1, sometimes skipping). They never change the item.
- At rest, the Weapon and Shield slots are empty (variation name "hidden"). The weapon in the editor preview comes from `equipmentOnRally`.
- The battle weapon type (278 + shield 290, or two-handed 250) is assigned by the game per knight and can't be changed in the editor. Mesh variation numbers are item-specific, so weapon and shield shapes copy only between matching `equipmentOnRally.wpnType` / `shieldType`. Colors copy across.
- Copied looks survive a save and reload.
- `SquadComponent.PlayerSquadUIOrder` plus `RTSMultiEngineCPP.unitArr` filtered by `assignedUnitRole == 4` (Retainer) finds the player's retinue (24 in 1 squad in this save).

## Release 1.0.0 decisions (12-22)

- Presets are stored at `%LOCALAPPDATA%\ManorLords\Saved\RetinueStyler-presets.lua`, next to the saves, so Vortex purges and reinstalls don't delete them. If that folder can't be written, they fall back to the mod folder. The 0.5.0 `presets.lua` in the mod folder migrates once and is renamed `.migrated`.
- Hotkeys: Ctrl+Shift+C runs copy_unit and Ctrl+Shift+Z runs undo. Registered in main.lua and run through `ExecuteInGameThread`.
- A competing mod (probably Adaptive Retinue Manager, which needs Retinue Expansion) has Copy Style, Paste Style and Apply to Squad, but keeps each knight's colors and weapons. Ours copies the full look, including colors and per-type weapon looks, stands alone, and has presets.

## Open

- Premium armor upgrade (`upgradeCurrentRetainersArmor`) isn't used yet. Copying only changes variations within the armor each knight already has.
