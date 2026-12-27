# Отчёт о плейтесте со стороны игрока (2026-12-27)

Прогон выполнен в **Godot Engine v4.8.stable.steam** (headless) после подтягивания `origin/main` (`e1e4efbb`) и применения P0/P1 оптимизаций боя.

---

## 1. Сводка прогона ключевых сценариев

| Тест | Статус логики | Ошибки в `stderr` | Ключевой вывод |
|---|---:|---:|---|
| `verify_landing_regression.tscn` | PASS | **21** | `LANDING_REGRESSION_RESULT failures=0` |
| `verify_nests_terminal.tscn` | PASS | **19** | `entry_resume=true independent_traces=true analysis_registry=true` |
| `verify_nests_mission.tscn` | PASS | **19** | `checks=20 failures=0 seed=9` |
| `verify_spawn_director.tscn` | PASS | **18** | `VERIFY_SPAWN_DIRECTOR PASS` |
| `verify_netcode_stress.tscn` | PASS | **18** | `far_recreations=0 rollbacks=0 snap_full_bytes=6008 snap_delta_bytes=488 failures=0` |
| `verify_bad_net_resilience.tscn` | PASS | **18** | `BAD_NET_RESILIENCE_PASS` |
| `verify_lan_loopback.tscn` | PASS | **18** | `3-PLAYER LAN LOOPBACK TEST PASSED` |
| `verify_progression_unlocks.tscn` | PASS | **18** | `PASS: verify_progression_unlocks (all checks passed)` |

*Ранее также зафиксированы таймауты в headless:*
- `verify_nests_mission_lan.tscn` (завис > 180 с)
- `verify_operation_reward_cycle_lan.tscn` (завис > 60 с)

---

## 2. Найденные проблемы по приоритету

### [CRITICAL] Не импортированы новые SVG-ассеты после `git pull` (`e1e4efbb`)
- **Симптом:** во всех 8 тестах в `stderr` по **18–21 `SCRIPT ERROR`**:
  - `Parse Error: Preload file "res://assets/missions/side_camp_husk.svg" has no resource loaders (unrecognized file extension).`
  - `Parse Error: Cannot infer the type of "HUSK" constant because the value doesn't have a set type.`
  - `Parse Error: Preload file "res://assets/missions/side_camp_earth.svg" has no resource loaders (unrecognized file extension).`
  - `Parse Error: Preload file "res://assets/missions/side_medical_cot.svg" has no resource loaders (unrecognized file extension).`
- **Файлы:** `assets/missions/side_camp_*.svg`, `assets/missions/side_medical_*.svg`, `world/missions/mission_side_camp.gd`, `world/missions/mission_side_medical.gd`.
- **Причина:** после `git pull` для новых SVG не созданы `.import` / кэш `.godot/imported/`.
- **Как чинить:** выполнить разовый `godot --headless --path . --import --quit` (или открыть проект в редакторе Godot) перед запуском игры/сборки.

### [HIGH] Просадка FPS в тяжёлом бою (50+ зомби, кровь, пожары)
- **Статус:** P0/P1 оптимизации уже внесены (см. [COMBAT_FPS_OPTIMIZATION_PLAN.md](file:///c:/Users/Aledroc/Desktop/BoxPlay-main/docs/COMBAT_FPS_OPTIMIZATION_PLAN.md)):
  - Снижены лимиты крови/декалей/конечностей (`blood_pool` 64→24 с троттлингом `ImageTexture.update()` 12.5 Гц и заморозкой, `blood_splat` 24, `blood_stream` 16, `blood_spot_decal` 32, `blood_print` 24, `detached_limb` 20).
  - Введены `MAX_ACTIVE_FIRES = 28`, бюджет `LocalLight = 8` ближайших, LOD дыма > 950 px, троттлинг `actor_burn.queue_redraw()` до ~19 Гц, `MAX_SMOKE_CLOUDS = 24`, `MAX_SCORCH_DECALS = 36`, `MAX_CINDERS = 24`.
  - В `entities/` добавлены общий кэш живых игроков на физический тик, отключение `NavigationAgent2D` и физики у трупов, лимит трупов `MAX_CORPSES = 28`, перевод горячих проверок на `distance_squared_to`.
- **Что осталось сделать:** после реимпорта новых SVG прогнать живой замер кадра в сцене с 55+ зомби, активным пожаром и лужами крови (и убедиться, что укладываемся в `≤ 6.94 ms` для 144 FPS).

### [HIGH] Предсуществующая ошибка спавна пропа в лобби
- **Симптом:** при старте лобби в логе появляется `world/lobby_world.gd:1176` (`_spawn_range_barrel`: `Failed to instantiate scene state of ""`).
- **Примечание:** файл входит в список 11 защищённых файлов Кодекса — не правился.

### [MEDIUM] Таймауты в двух LAN-тестах в headless
- **Файлы:** `tests/verify_nests_mission_lan.tscn` (> 180 с), `tests/verify_operation_reward_cycle_lan.tscn` (> 60 с).
- **Риск:** возможна блокировка цикла ожидания в headless либо проблема синхронизации состояния между хостом и клиентом.

### [LOW] Мелкие несоответствия описаний оружия
- **Файл:** `scripts/weapon_data.gd` (поля `special` у `m60` и `m72_law` не совпадают с реальными `mag_size`/`reload_time`/`mag_count`).
