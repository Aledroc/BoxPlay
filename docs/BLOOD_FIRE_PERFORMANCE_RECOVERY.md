# Blood & crowd frame-time recovery (2026-12-31)

Goal: preserve permanent injury state, blood appearance, lighting, fire duration and all gameplay while reducing repeated CPU work. Comparison is on real OpenGL compatibility rendering where possible; Linux software GL is not the owner's RTX 5060. No claim about total FPS from a microbenchmark.

## Ground marks: immutable geometry and shader lifetime
- Existing geometry, painter order, age, growth, retirement, and ground layer retained. The CPU builds a single mesh only when a mark is added, retired or removed; the shader advances growth/fade with one clock uniform. No per-frame rebuilding of settled geometry. Same scene-local allocation cap and lifetime maintained.
- Real GL comparison against the original CPU triangles at 13 ages (including overlaps and retirement), 565,500 pixel comparisons, 31,146 visible blood pixels, mean absolute RGB error 0.000431 and zero pixels over threshold 0.18. 600 animation updates: zero mesh rebuilds, legacy CPU geometry 108,561 µs, new uniform/lifecycle CPU 9,273 µs (−91.46%). This is a focused CPU measurement, not full-game FPS.
- Existing exact mesh and real splat landing/lifecycle checks pass. [CI run](https://github.com/Aledroc/BoxPlay/actions/runs/52864325956).

Methods: persistent vertex data, batching and shader animation based on the [Godot GPU optimization guide](https://docs.godotengine.org/en/latest/tutorials/performance/gpu_optimization.html), [CanvasItem shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html) and [ArrayMesh](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html).

## Cinder burst admission
- The old three-stage transition created 578 temporary emitters on 200 real infected rigs, though only 12 could be active. Now a deferred scene-local queue simulates the exact same group/tree-order eviction rule before allocating, creating 14 total. All 200 permanent scorch uniforms and identical 12 survivors at each stage verified; identical digest. No damage/status changes. A null heat value during eviction is also safely ignored.
- Two paired runs: 56.195→33.760 ms and 67.668→41.117 ms (−39.9% and −39.2%) for the three stage bursts together; 578→14 emitters (−97.6%). Actual OpenGL compatibility and randomized stage order. [Run 1](https://github.com/Aledroc/BoxPlay/actions/runs/52864836746), [guard verification](https://github.com/Aledroc/BoxPlay/actions/runs/52865271047).

## Body wound mask uploads
- CPU pages are allocated lazily; a burst publishes a single expanded GPU texture array after all changes, instead of repeatedly rebuilding 1/2/4/8/16 pages. Newly allocated slots are published only once texture data exists. No extra upload for old unchanged masks; released slots remain reusable.
- On 200 real native infected rigs (600 sprite masks), GPU readback of all 600 RGBA fields was byte-for-byte identical; both variants use 16 pages. Upload count 7→1, 8.014→7.142 ms for this isolated burst. Repeat changes/rotations/detach/reuse/persistence all passed; scene cleanup leaves no assigned slots. [Run](https://github.com/Aledroc/BoxPlay/actions/runs/52865208403).

## Persistent body stamp CPU work
- The fixed 48x48 lattice and chip pattern are computed once. A pixel already at the highest possible priority for a new stamp is skipped, without an artificial count limit, clearing or moving existing damage. Exact same input/output byte fields.
- 3,600 cumulative stamps across different anatomy, directions, aspect ratios and repeated hit positions: identical SHA-256 of every intermediate output; 1,717,386→986,698 µs (−42.55%). [Run](https://github.com/Aledroc/BoxPlay/actions/runs/52865396932).

## Blood pool terrain and stationary flow
- Liquid pools now share the immutable ground-cell height results per mission (bounded to 32,768 entries, cleared on new plan), instead of rescanning river/plateau/terrain geometry for repeated fresh deposits. Zero-radius samples no longer perform five identical terrain checks. A solver pass in exact equilibrium cannot move any cell until new liquid enters; skip equivalent passes while preserving clocks and settling. Stream flight duration is calculated once at birth.
- 8,192 samples across 512 real map cells: 1,189,457/1,194,584→70,299/70,116 µs, identical SHA-256, approximately 17x faster for this isolated operation. Five blood-field snapshots byte-identical; mass, merging and layer checks pass. Fixed 8 render frames/s simulation (wall timing measured separately): 120 measured frames, 19.375 s sim, all 200 moving/visible/burning as applicable. Clean 258.644 ms median; fire 323.442 ms; all effects baseline medians 325.975/330.623, candidate 323.287/342.903. Mean medians +1.46% (no clear total FPS improvement); p95 mean 372.432→364.468 ms (−2.14%), local terrain CPU saving is independently proven. [Run](https://github.com/Aledroc/BoxPlay/actions/runs/52864960701).

## Cumulative wounded-crowd verification
- Paired A/B/A on one runner, actual 1280×720 software OpenGL mission, seed 777, 200 native moving/visible/burning zombies, 780 wound events, 120 sampled frames and fixed 19.375 seconds total simulation, continued streams, 48 settled pools at the end. No reduction of wounds or actors. This pair includes ground GPU, cinder scheduler, body atlas batching and stamp lattice; terrain cache was separately tested above and is not included in this cumulative numerical comparison.

| Metric | Baseline A | Candidate | Baseline repeat |
|---|---:|---:|---:|
| Median frame ms | 397.344 | 385.787 | 396.429 |
| p95 frame ms | 560.487 | 437.540 | 443.063 |
| Initial 400 body mask events, ms | 231.453 | 198.670 | 231.984 |
| Median process ms | 279.476 | 278.869 | 278.785 |
| Median physics ms | 21.207 | 21.156 | 21.576 |

- Versus mean baseline median −2.80%, p95 −12.80% (baseline p95 varies substantially; versus faster control −1.25%), initial wound burst −14.26%. Three valid runs, all 200 moved and reached navigation targets. This establishes reduced stutter/initial wound work on this software-rendered fixture, not a physical RTX FPS guarantee. [Run and actual frames](https://github.com/Aledroc/BoxPlay/actions/runs/52865799242).
- Diagnostic clean vs fire on 200 moving native actors: 258.644→323.442 ms median. The expensive remaining component is continuous actor/fire/render processing, not just ground stains. Do not treat microbenchmark gains as full-game FPS gains.
- Rejected separate candidates: redundant rig/corpse/actor property guards (plain median +2.74%, burn −5.35%, corpse essentially unchanged), and isolated actor-burn guard A/B/A (median 173.622/169.425/165.267 ms, no gain outside baseline spread). [Visual comparison](https://github.com/Aledroc/BoxPlay/actions/runs/52864170038); [isolated fire result](https://github.com/Aledroc/BoxPlay/actions/runs/52865811987). No unproven changes to live rigs or fire budgets entered main.

## Staggered crowded native pose schedule
- At more than 60 nearby actors, the existing 30 Hz pose update used to synchronize every body on the same display frame. The first deadline now separates the crowded actors by stable identity; actual elapsed delta, later cadence, hit zone matching and camera-return behavior remain unchanged.
- Actual 200 moving burning infected, 60 Hz simulation, 210 measured frames: old and candidate both exactly 21,000 pose updates. Peak/p95 update count 200→108, minimum 0→92. Baseline A/B/A median frame 172.069/171.546/173.656 ms; p95 202.715/186.418/201.696 ms. Relative to mean baseline, median −0.76%, p95 −7.81%; engine process worst-per-second monitor −10.97%. All 200 moved, burned and remained visible; camera return passed. [Real renderer run and frames](https://github.com/Aledroc/BoxPlay/actions/runs/52869476466). This distributes CPU work, not a reduction in animation rate.

## Current target-path profiling (diagnostic source only)
- The installed performance-optimization/Godot shader guidance was used: identical simulation workload, A/B/A where applicable, actual renderer, separate CPU/GPU rendering timings, and no claiming a gain smaller than measurement spread.
- Current source, compatibility renderer on llvmpipe with `--batched-crowd-materials` (hardware-like shared path), 200 real moving actors, fixed 8 rendered frames/s of simulation, measured wall time. Instrumentation is diagnostic only and never enters main. Each frame has ~7.5 simulation physics ticks, so the inclusive times cannot be compared directly to a 60 Hz one-tick hardware frame or summed with nested measurements.

| Workload | Median wall ms | p95 ms | Render CPU ms | Render GPU ms (software GL) |
|---|---:|---:|---:|---:|
| Clean | 230.168 | 258.392 | 69.043 | 69.168 |
| Burning | 281.494 | 303.562 | 123.432 | 123.818 |
| Burning + 780 wound events + streams + settled marks | 323.334 | 437.499 | 128.643 | 128.914 |

- Heavy workload inclusive ms/frame: zombie movement/physics 77.51 (move_and_slide 49.83), visual process 36.95 (rig pose 17.93, light 6.62), deferred shadow contour flush 14.74, pool process 7.75 (solver 7.17), status 7.59, body stamp 1.30, actor flame script 1.25, stream 1.86. The rendering increase from the fire state is much larger than the direct flame script. On physical RTX the shader/CPU balance needs a fresh target comparison. [Current profile](https://github.com/Aledroc/BoxPlay/actions/runs/52869934739).

## Rejected packed liquid topology prototype
- Packed neighbor/depth arrays retained bitwise identical flow snapshots, mass, old and new layers; all three real crowd trials passed. However 16-pool timing varied: baseline 158.758/156.361/181.394 ms, candidate 171.405/185.716/148.505, baseline repeat 159.281/242.307/279.128. Whole-scene medians 301.112/296.393/296.376 ms and p95 370.710/349.485/326.991. No improvement beyond repeat noise, so the extra solver complexity is **not merged**. [Run](https://github.com/Aledroc/BoxPlay/actions/runs/52869717797).

## Shadow contour CPU work off the render deadline
- Conservative rectangle broad phase skips only polygon unions with clearly separated, nondegenerate bounding rectangles. Original clipping/fallback and winding remain exact. 1,032 real native posed silhouettes across eight skins, direction/attack/crawl/death; all output bytes identical in three repetitions. Old 676.702/671.714/683.518 ms → new 628.798/630.730/644.992 ms (about −6.3% median). Full crowd A/B/A medians 395.272/385.835/386.954, p95 536.553/428.282/422.784: no definitive whole-frame gain for this alone. [Broad-phase comparison](https://github.com/Aledroc/BoxPlay/actions/runs/52870760604).
- For sky-only dense crowds, pure contour workers now overlap rendering; the existing silhouette remains in place until the next process-frame join. The first silhouette and local flashlight paths remain synchronous; serial check discards stale state. This is intentionally a one-render-frame pipeline, not a lower resolution or simplified contour.
- Real shared-material 200 wounded burning crowd A/B/A: median 296.665/288.343/296.133 ms (−2.72% versus mean baseline); p95 384.905/316.108/324.839 ms (−10.92% versus mean, also −2.69% versus faster baseline); process monitor 214.259/203.567/214.790. Existing ground and local flashlight regression passed. [Async run](https://github.com/Aledroc/BoxPlay/actions/runs/52871370486).
- Integrated source: exact 1,032 silhouettes, worker deferred state, all 200 visible/moving/burning, 780 wound events, local light regression passed. [Integration run](https://github.com/Aledroc/BoxPlay/actions/runs/52872260828). Independent test runner times are not summed or used as a single cumulative FPS claim.

## Shared flame and scorch cache experiments
- Single GPU baked flame atlas (2016×2320, ~18.7 MiB uncompressed) rendered all phases once; actual play-size native/dog/enlarged comparisons 38,328 pixels, mean absolute RGB 0.00843, no severe deviations. Private-material full A/B/A showed a small gain, but three alternating pairs in hardware-like shared mode showed medians average 216.381→214.697 (−0.78%) and p95 average 237.507→242.289 (+2.01%). With one-time bake and memory cost this standalone atlas is **not merged**. [Visual/mission](https://github.com/Aledroc/BoxPlay/actions/runs/52869314171), [shared test](https://github.com/Aledroc/BoxPlay/actions/runs/52870416035).
- Cold body ash field LUT 640×128 (~82 KiB), exact same-frame GL bytes in both private and shared materials; private median +0.64%, forced shared −1.73% but p95 +0.12%, no proof of target GPU benefit. Not merged. [Private](https://github.com/Aledroc/BoxPlay/actions/runs/52870200752), [shared](https://github.com/Aledroc/BoxPlay/actions/runs/52870764627). More radical shared instanced flame submission is separate QA, not silently enabled.

## Shared flame field rewrite — tested, not shipped
- Original cheap flames were rewritten in two architectures: one instanced renderer fed from existing movement, and one shared live GPU field with native CanvasItem ordering. Both use a compact 336×58 field with eight common phase buckets; individual ignition strength and gameplay state remain independent. Actual GL matches the original phase shapes at normal/enlarged size (mean absolute RGB 0.00803/0.00797, zero severe deviations); all 200 flames return after moving the camera and field render stops when offscreen.
- Large atlas+instancing first attempt: baseline median 224.770/222.616 ms, candidate 230.169 (≈+2.9%), with per-physics transform tracking overhead; rejected. [Run](https://github.com/Aledroc/BoxPlay/actions/runs/52872605263).
- Compact field + instancing with existing movement-fed positions: 192 cheap flames really batched, baseline median 206.885/204.999, candidate 206.524 (+0.28%); p95 baseline 224.948/221.659, candidate 228.814. No meaningful improvement. [Run](https://github.com/Aledroc/BoxPlay/actions/runs/52873913570).
- Compact field with original CanvasItem positions and painter ordering: baseline median 170.513/173.646, candidate 173.148 (+0.62%); p95 188.694/187.501 vs 187.296. No meaningful improvement. [Run](https://github.com/Aledroc/BoxPlay/actions/runs/52874127998). Neither version is merged. Shared flame computation is feasible, but extra render work/native object submission and the much larger body/physics workload obscure the benefit. The original verified fire path remains in the release unless a target-hardware comparison justifies replacing it.
