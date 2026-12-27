# План оптимизации тяжёлого боя (50+ зомби, кровь, огонь)

Документ описывает причины сильного падения FPS при массовых убийствах зомби (50+ активных врагов, текущая кровь, повсеместные пожары и дым) и пошаговый план возвращения к стабильным **144 FPS**.

> **Ограничение:** правки не должны затрагивать 11 файлов Кодекса (`NetworkManager.gd`, `lobby_world.gd`, `ui/hud.gd`, `ui/hud.tscn`, `ui/delta9_stage.gd`, `oyster_party_rules.gd`, `verify_hud.gd`, `verify_mode_single.gd`, `verify_operation_summary.gd`, `verify_oyster_rules.gd`, `verify_upgrades.gd`).

## 1. Целевой бюджет кадра (144 FPS)

| Метрика | Бюджет |
|---|---|
| Полное время кадра | **≤ 6.94 ms** |
| CPU (логика, физика, AI, симуляция крови/огня) | **≤ 4.0 ms** |
| GPU / Render (`GL Compatibility`, draw calls, overdraw) | **≤ 2.9 ms** |
| Пиковая тестовая сцена | 60 зомби, 30 трупов, 30 луж крови, 25 очагов огня |

---

## 2. P0 — Кровь (`effects/blood_*.gd`)

**Файлы:** `effects/blood_pool.gd`, `effects/blood_splat.gd`, `effects/blood_stream.gd`, `effects/blood_spot_decal.gd`, `effects/blood_print.gd`, `effects/detached_limb.gd`.

### Причины просадки
1. `BloodPoolEffect.LIMIT = 64` отдельных узлов с клеточной симуляцией (`STEP = 3.0`, 8 соседей `NEIGHBORS`).
2. У каждой лужи собственный `ShaderMaterial` (`blood_surface.gdshader`) — это ломает 2D-батчинг.
3. Частые `ImageTexture.update()` при растекании вызывают загрузку текстур на GPU каждый кадр на десятках луж одновременно.
4. `blood_splat` / `blood_stream` / `detached_limb` создают много короткоживущих нод при очередях по толпе.

### План исправления
- **Снизить лимит активных симулируемых луж:** `LIMIT: 64 → 20–24` (старые лужи плавно затухают или удаляются).
- **Замораживать остановившиеся лужи:** когда `_steps_left <= 0`, вызывать `set_process(false)` / `set_physics_process(false)`, чтобы готовая лужа стала статичным спрайтом с нулевой стоимостью по CPU.
- **Троттлинг `ImageTexture.update()`:** обновлять GPU-текстуру не чаще **10–15 Гц** вместо каждого кадра (144 Гц) и только если в текущем тике изменилась хотя бы одна клетка.
- **Общий `ShaderMaterial`:** шарить единый `static var _shared_surface: ShaderMaterial` между лужами, различающиеся параметры передавать через `modulate` / `instance_shader_parameters` (если поддерживается).
- **Жёсткие лимиты:** ввести cap на одновременные `blood_splat`, `blood_stream`, `blood_spot_decal`, `blood_print` и `detached_limb` с вытеснением самых старых.

---

## 3. P0 — Огонь, дым и свет (`effects/environment_fire.gd`, `actor_burn.gd`, `smoke_cloud.gd`)

**Файлы:** `effects/environment_fire.gd`, `effects/actor_burn.gd`, `effects/smoke_cloud.gd`, `effects/local_light.gd`, `effects/infected_cinders.gd`, `effects/scorch_mark_decal.gd`.

### Причины просадки
1. Каждый очаг `EnvironmentFire` создаёт до 6–7 узлов (`_flame_quad`, `_smoke_quad`, `_charred_underlay`, `_surface_flame`, `CPUParticles2D`, `LocalLight`) с индивидуальными `ShaderMaterial`.
2. В `GL Compatibility` большие перекрывающиеся квады пламени и дыма дают тяжёлый **overdraw**.
3. `actor_burn.gd` вызывает `queue_redraw()` каждый кадр на каждом горящем зомби (при 50+ горящих врагах это десятки полных перерисовок `_draw()` в секунду × 144).
4. Множество `LocalLight` / `PointLight2D` увеличивают число проходов освещения.

### План исправления
- **Глобальный бюджет очагов огня:** ввести `MAX_ACTIVE_FIRES = 24–32` (старые или дальние догорающие очаги гасить/объединять).
- **Бюджет света:** не более **6–8 ближайших к камере** `LocalLight` активны одновременно; остальные очаги рендерятся без динамического света.
- **LOD по дистанции от камеры:**
  - Вне экрана + запас (например, > 1.2× полуширины/полувысоты вьюпорта) отключать `_smoke_quad`, `CPUParticles2D` и обновление шейдерных параметров.
  - На среднем расстоянии уменьшать частоту эмиссии частиц и отключать вторичный `_surface_flame`.
- **Троттлинг `actor_burn.gd`:** перерисовывать (`queue_redraw()`) с частотой **15–20 Гц** по таймеру вместо каждого кадра (разнести фазу через `get_instance_id()`).
- **Лимиты для дыма и гари:** жёсткий cap на `SmokeCloudEffect` (например, 20–24) и `scorch_mark_decal` (32–40).

---

## 4. P1 — 50+ зомби и трупы (`entities/creature_base.gd`, `entities/enemy*.gd`)

**Файлы:** `entities/creature_base.gd`, `entities/bomber.gd`, `entities/devil.gd`, остальные враги в `entities/`.

### Причины просадки
1. 50+ активных `CharacterBody2D` + `NavigationAgent2D` + многослойные риги/тени.
2. Постоянный расчёт путей и поиск ближайшего игрока в каждом физическом тике.
3. Оставшиеся коллайдеры и активный `_process` у трупов и оторванных частей.

### План исправления
- **Стаггеринг AI и навигации:** обновлять цель/путь раз в `3–6` тиков со сдвигом фазы по `get_instance_id() % N` (дальние зомби — реже).
- **Кэширование списка игроков:** собирать список живых игроков один раз за физический тик вместо `get_nodes_in_group("players")` внутри каждого врага.
- **Отключение физики у трупов:** сразу после смерти отключать `CollisionShape2D`, `NavigationAgent2D`, `set_physics_process(false)` и ненужные `_process`.
- **Лимит трупов и конечностей:** жёсткий cap (например, `MAX_CORPSES = 24–30`, `MAX_DETACHED_LIMBS = 20`) с плавным исчезновением самых старых.

---

## 5. P2 — Проверка и критерии приёмки

1. **Стресс-сцена:** 60 живых зомби (из них 25 горят) + 30 трупов + 30 луж крови + 25 очагов огня + дым.
2. **Замеряемые метрики** (до и после каждого этапа P0/P1):
   - Среднее и p99 время кадра (`frame_time_ms`).
   - `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`.
   - `Performance.RENDER_TOTAL_OBJECTS_IN_FRAME`.
   - `Performance.OBJECT_NODE_COUNT`.
3. **Условие завершения:** нет `SCRIPT ERROR` / `Failed to load resource`, визуально кровь и пожары остаются выразительными, время кадра в стресс-сцене стабильно укладывается в бюджет **≤ 6.94 ms** (или снижено минимум в 2× относительно базового замера на слабом/среднем кадре).

---

## 6. Порядок реализации

1. **Этап 1 (P0):** `effects/blood_pool.gd` (лимит, заморозка, троттлинг `ImageTexture.update()`, общий материал).
2. **Этап 2 (P0):** `effects/environment_fire.gd` + `effects/actor_burn.gd` + `effects/smoke_cloud.gd` (бюджеты, LOD, лимит света, троттлинг `_draw()`).
3. **Этап 3 (P1):** `entities/creature_base.gd` и враги (стаггеринг AI/навигации, кэш игроков, лимит трупов и конечностей).
4. **Этап 4 (P2):** прогон стресс-теста и фиксация замеров до/после.
