RetinueStyler 1.0.0
For Manor Lords 0.8.117 (Steam) with UE4SS 4.0.0

Dress your whole retinue in one uniform. Style one knight in the game's
retinue editor, then copy that look (armor, helmet, weapon, shield and
accessory shapes, textures and colors) to the rest of the unit or to every
retinue knight you own. Save looks as named presets and reuse them on new
units and in other saves. Faces are never changed. Changes survive saving
and loading.

REQUIREMENTS
  UE4SS for Manor Lords 4.0.0 (Nexus Mods, Manor Lords mod 485)

INSTALL
  Vortex: install and deploy. If asked for a mod type, choose UE4SS Scripts.
  Manual: put the RetinueStyler folder in
    Manor Lords\ManorLords\Binaries\Win64\ue4ss\Mods\
  so that ...\ue4ss\Mods\RetinueStyler\Scripts\main.lua exists.
  The included enabled.txt switches the mod on.

USE
  Open the retinue editor and click the knight whose look you want, then:
    Ctrl+Shift+C   style everyone in this unit like the selected knight
    Ctrl+Shift+Z   undo the last change

  More in the UE4SS console (~). Type rs for this list:
    rs copy_unit                  style this unit like the selected knight
    rs copy_all                   preview styling every retinue knight you own
    rs copy_all go                do it
    rs copy_weapons               match the weapon look of knights with the
                                  same weapon as the selected one
    rs save_style <name>          save the selected knight's look as a preset
    rs save_weapon <name>         add the selected knight's weapon look to a
                                  preset (for their weapon type)
    rs apply_style <name>         apply a preset to this unit
    rs apply_style <name> all     preview applying it to every retinue knight
    rs apply_style <name> all go  do it
    rs styles                     list presets
    rs delete_style <name>        delete a preset
    rs undo                       undo the last change

WEAPONS
  The game assigns each knight a battle weapon: a weapon and shield, or a
  two-handed weapon. A weapon look only fits its own weapon type, so knights
  with the other weapon get the weapon colors only. To match them too, style
  one of them, select it, and run rs copy_weapons. Presets keep one weapon look
  per weapon type: add the second with rs save_weapon <name>.

PRESETS
  Stored next to your game saves, so updating or reinstalling the mod keeps
  them:
    %LOCALAPPDATA%\ManorLords\Saved\RetinueStyler-presets.lua
  The file is plain text and safe to edit or share.

NOTES
  - Only the look changes. No stats, skills, items or costs are touched.
  - Your own retinue only. AI lords' retinues are never changed.
  - Works with mods that add retinue squads: "all" covers every squad you own.
  - The game's developer asks players not to send bug reports from a modded
    game. Report problems with this mod on its Nexus page instead.
  - Do not use UE4SS hot-reload (Ctrl+R) with C++ mods installed: it reloads
    every mod and can crash the game.

Source code (MIT license): https://github.com/CKDarling/manor-lords-mods
