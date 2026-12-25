# План оптимизации BoxPlay (Godot 4.8)

## Целевой бюджет (60 FPS)
- Бюджет кадра: **`16.67 ms`**
- Целевой ориентир в стресс-тесте (`mission_world.tscn`, 50 активных зомби, headless `--fixed-fps 60`, 300 кадров после 60 кадров прогрева):
  - `avg < 12.0 ms`
  - `p95 < 16.67 ms`
  - `over_budget = 0/300`

## Журнал замеров

| Этап | avg | p95 | p99 | max | over_budget | nodes | objs | time_proc | time_phys |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Baseline** | `26.955 ms` | `31.645 ms` | `37.416 ms` | `56.238 ms` | `300/300` | `13 544` | `22 366` | `20.54 ms` | `7.19 ms` |
| **O1 (Раунд 1)** | `20.694 ms` | `23.141 ms` | `29.507 ms` | `43.339 ms` | `300/300` | `13 544` | `22 365` | `17.45 ms` | `6.56 ms` |
| **O2 (Раунд 2)** | `17.131 ms` | `24.586 ms` | `31.794 ms` | `43.359 ms` | `120/300` | `13 235` | `22 059` | `20.83 ms` | `7.98 ms` |
| **O3 (Раунд 3)** | `17.121 ms` | `23.993 ms` | `27.534 ms` | `39.120 ms` | `123/300` | `13 235` | `22 058` | `18.18 ms` | `7.42 ms` |
| **O4 (Раунд 4)** | `19.712 ms` | `32.094 ms` | `40.236 ms` | `60.310 ms` | `190/300` | `13 235` | `22 057` | `36.05 ms` | `14.49 ms` |
| **O5+O6 (Итог)** | **`16.321 ms`** | `24.171 ms` | `27.480 ms` | **`30.914 ms`** | **`118/300`** | **`12 830`** | **`21 694`** | `20.09 ms` | `9.10 ms` |
| **O7 (144 FPS pass)** | `18.860 ms` | `27.551 ms` | `30.451 ms` | `33.903 ms` | `300/300` (бюджет `6.94 ms`) | `12 830` | `21 691` | `21.70 ms` | `9.12 ms` |

## Фазы оптимизации

- [x] **O1 — Снижение частоты перерисовок и горячих аллокаций**
  - `world/missions/atmosphere_layer.gd`: троттлинг светлячков до ~15 Гц (`0.065 s`), убраны ежекадровые аллокации и `sort_custom`.
  - `world/missions/mission_world.gd`: троттлинг `_markers.queue_redraw()` до ~16 Гц (`0.06 s`), `distance_to` → `distance_squared_to`.
  - `world/missions/mission_hud.gd`: убран `duplicate(true)` и лишний `queue_redraw()` индикаторов тиммейтов.
  - `entities/zombie.gd`: увеличен интервал пересчёта пути для далёких зомби (`> 900 px`), `distance_to` → `distance_squared_to`.

- [x] **O2 — Физика рек и offscreen-троттлинг визуалов**
  - `world/missions/mission_strip_room.gd`: сегменты коллизий каждой реки объединены в один `StaticBody2D` на реку (−309 узлов), `monitorable = false` для `FordArea`.
  - `assets/characters/boxhead_visual.gd`: расширен offscreen-троттлинг визуальных обновлений (`~6.6 Гц`) на всех не-игроков за пределами экрана / `> 1100 px`.

- [x] **O3 — Кеширование запросов групп и статических `Area2D` / коллайдеров**
  - `entities/zombie.gd`: статический кеш списка игроков на 1 физический кадр (`Engine.get_physics_frames()`), чтобы 50 зомби не дёргали `get_nodes_in_group("players")` каждый по отдельности.
  - `world/missions/mission_strip_room.gd`, `marsh_districts.gd`, `rocky_districts.gd`: `monitorable = false` на статических `Area2D` поверхности (если они не детектируются другими `Area2D`).
  - `world/missions/jungle_thickets.gd`: проверка и безопасное объединение статических коллайдеров/окклюдеров.

- [x] **O4 — Пулинг пуль и эффектов, оптимизация `Bone2D` / `body_rig`**
  - Пулинг для `blood_splat.gd`, `muzzle_flash.gd` и снарядов.
  - Оптимизация обновлений скелета `Bone2D` у далёких зомби.

- [x] **O5 — Батчинг статичных `Sprite2D` и `Polygon2D` окружения**
  - `marsh_districts.gd` (`_boardwalk_art`): ~40–100 `Polygon2D` на мостик объединены в 6 `MeshInstance2D` (`ArrayMesh`).
  - `rocky_districts.gd` (`_build`): полигоны щебня объединены в 1 `MeshInstance2D` + 1 `Area2D` на хребет.
  - `rice_paddy_fields.gd` (`_make_district`): кромки террас объединены в 1 `MeshInstance2D` (`TerraceRims`) на район.
  - Итоговая экономия по сцене: **−714 узлов** относительно baseline (`13 544 → 12 830`).

- [x] **O6 — Аудит шейдеров и GPU**
  - `rocky_soil.gdshader`: цикл Voronoi 3×3 пропущен при `fissure_mask <= 0.0`.
  - `paddy_plants.gdshader`: `pow(1.0 - local_uv.y, 2.0)` → `sway_mask * sway_mask`.
  - `mud_puddle.gdshader`, `marsh_bog.gdshader`, `river.gdshader`, `trail.gdshader`: добавлен ранний `if (alpha <= 0.0) discard;`.
  - В Visual Profiler редактора Godot дополнительно стоит проверить `terrain.gdshader` (5 `noise21()` + 3 `hash21()` на пиксель), `station_fog.gdshader`, `paddy_water.gdshader` и `marsh_water.gdshader`.
