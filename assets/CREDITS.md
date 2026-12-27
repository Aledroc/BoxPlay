# Assets Credits

- `assets/missions/terrain/grass.png`, `mud.png`, `moss.png`, `silt.png`
  - Author: Boxhead 2Play (local procedural generation)
  - License: CC0 / Project-internal
  - Source: generated via `tools/generate_terrain_textures.gd` using Godot `FastNoiseLite.get_seamless_image(512, 512)`.

## Kenney Top-Down Tanks Redux (GitHub mirror)
- **Файлы**: `assets/missions/terrain/src_gh_road.png`, `assets/missions/terrain/src_gh_sand.png` (база для `dirt_road.png`)
- **Автор**: Kenney (kenney.nl)
- **Лицензия**: CC0 1.0 (Public Domain)
- **Источник**: https://github.com/StenBone/KennyTopDownTanksReduxTankGame

## Poly Haven — Brown Mud Leaves 01
- **Файл**: `assets/missions/terrain/src_ph_mud.jpg` (база для `mud.png` и `silt.png`)
- **Автор**: Poly Haven
- **Лицензия**: CC0 1.0 (Public Domain)
- **Источник**: https://polyhaven.com/a/brown_mud_leaves_01

## Kenney Top-Down Tanks Redux — Trees & Bridge Wood
- **Файлы**: `assets/missions/props/tree_large.png`, `tree_small.png`, `wood_planks.png`, `bridge_rail.png`
- **Автор**: Kenney (kenney.nl)
- **Лицензия**: CC0 1.0 (Public Domain)
- **Источник**: https://github.com/StenBone/KennyTopDownTanksReduxTankGame

## Jeep Engine Loop
- **Файл**: `assets/sounds/jeep_engine_loop.wav`
- **Автор**: Boxhead 2Play (локальный синтезированный луп)
- **Лицензия**: CC0 1.0 / Project-internal

## Jeep Recorded Engine
- **Файл**: `assets/sounds/jeep_engine_recorded.wav`
- **Автор**: Mihacappy, «djeep_idle.wav» (запись работающего двигателя Jeep)
- **Лицензия**: CC0 1.0, https://creativecommons.org/publicdomain/zero/1.0/
- **Источник**: https://freesound.org/people/Mihacappy/sounds/840649/
- **Обработка**: публичное HQ-превью Freesound, моно 32 кГц, коррекция полосы и сглаживание стыка петли. Не музыкальная запись. Исходный синтезированный файл оставлен для тяжёлого меха.

## Weapon Loadout Icons (D3)
- **Файлы**: `assets/weapons/icons/pistol.png`, `shotgun.png`, `uzi.png`, `railgun.png`, `mine.png`, `barrel.png`, `rocket.png`, `grenade.png` (512×256 RGBA, прозрачный фон)
- **Автор**: Boxhead 2Play (генерация через Nano Banana / `image-generator`, постобработка RGBA flood-fill + центрирование в `512×256`)
- **Лицензия**: Project-internal

## Stratagem, Turret & Trophy Icons (E13)
- **Файлы**: `assets/stratagems/*.png` (26 иконок 128×128 RGBA: 23 стратагемы/турели из `StratagemData` + `trophy_dog_tag.png`, `trophy_secret_map.png`, `trophy_radio_part.png`)
- **Автор**: Boxhead 2Play (локальная процедурная генерация через `tools/generate_stratagem_icons.gd`)
- **Лицензия**: CC0 1.0 / Project-internal

## Weapon Loadout Icons & Top-Down Sprites (F4)
- **Файлы**: `assets/weapons/icons/<id>.png` (24 файла, 512×256 RGBA, прозрачный фон) и `assets/weapons/sprites/<id>.png` (24 файла, 64×32 RGBA, прозрачный фон) для всех 24 оружий из `scripts/weapon_data.gd` (§24.3, §24.4)
- **Автор**: Boxhead 2Play (локальная процедурная генерация через `tools/generate_weapon_assets.gd`)
- **Лицензия**: CC0 1.0 / Project-internal

## Legacy Weapon Icon Redraw
- **Файлы**: 16 моделей оружия и два дубликата для совместимости в `assets/weapons/` (icons, held_hd, sprites). M14, M34 WP и M67 сохранены в актуальных утверждённых версиях.
- **Автор**: Boxhead 2Play (локальная векторная отрисовка через `tools/redraw_legacy_weapon_icons.ps1`)
- **Лицензия**: CC0 1.0 / Project-internal

## Спрайты монстров (F6, §25)
- `assets/enemies/*_sheet.png` (1280×512, 10×4 кадра по 128×128) и `assets/enemies/*_frames.tres` (`runner`, `screamer`, `spitter`, `swamper`, `bomber`, `tank`, `queen`):
  - Процедурно сгенерированы для проекта скриптом `tools/generate_enemy_assets.gd` по описаниям бестиария §25 `docs/DESIGN_HD1_VIETNAM.md` (стиль Boxhead, 4 направления, анимации stand/walk/attack/dying/dead).
