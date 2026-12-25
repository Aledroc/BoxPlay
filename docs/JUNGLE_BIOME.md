# Jungle biome, clearing and environmental hazards

A seeded sector has a 256×256 biome mask: 26,214 cells (39.9994%) are jungle. Natural forest covers the external perimeter, except reserved access and river mouths. The interior maintains distinct rice paddies, swamps and rock zones; 40% is **biome** coverage, not a claim that 40% of the map is a solid collision obstacle.

## Vegetation

Five separate bushes, six separate tropical trees, fern, bamboo and three forms of liana share the approved chunky faceted game art. Species are grouped into coherent groves with varying sizes; a lighter loose understory spreads throughout forest around the connected dense blocks. Plants are instanced by art type with shared materials and shadow batches. Permanent tree trunks and outside forest footprints have physical collision and flashlight occlusion; occluders are culled near the local operative. Required routes, roads, bridges, fields and mission approach exclusions are reserved in generation. Enemies retain conservative navmesh paths around the solid grove outlines.

## Standard clearing tool

Every character has the independent default utility machete without sacrificing any equipped combat item. **V** (local second player **K**) plays the draw, timed swing and return action, aiming toward a nearby brush section. Each swing removes only the selected small interior brush section and its actual collision. Advance and repeat to create a route; any separate inner bush may also be removed. Trees and the external boundary cannot be cut. There is no combat damage from this utility. The host checks proximity and action timing; the compact bitset of individual cleared patches is monotonic and idempotent on clients.

The whoosh and a separate rustling contact use short edits of public CC0 recordings; see `assets/sounds/brush/SOURCES.json`. Swing playback is tied to the animation phase, while rustle plays only on actual nearby brush removal. Existing ambient recordings smoothly blend with the local player's terrain biome.

## Forest hazards

The host rolls a rare, seed-reproducible game snake event by distance walked near live interior brush, never on a safe road or while stationary. The existing temporary poison status is used, with a cooldown and a visible status label. Seeded abstract forest hazard markers are off protected roads, reveal at nearby distance, and trigger once. Their small game HP/slow effect, spent state, and authoritative health/status data replicate to clients. Neither the placement nor the visuals describe real-world trap construction.

The mission automatically uses configured finite game reserves; the distinct lobby practice mode is unchanged.

## Verification

`verify_jungle_massifs`, `verify_jungle_routes`, `verify_forest_hazards`, `verify_foliage`, `verify_lan_loopback` exercise actual Godot room generation, 40% mask, perimeter, every new species, progressive physical clearing and separate tool/recorded sound timing, all fourteen hero skins, actual route and replicated brush bitset, reachable objectives on eight seeds, poison damage/cooldown and trap state, and the 3-player ENet loopback. Visual quality is separately judged using actual game-camera render footage.
