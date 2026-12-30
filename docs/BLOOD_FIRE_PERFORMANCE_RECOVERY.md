# Blood & crowd frame-time recovery (2026-12-31)

Goal: preserve permanent injury state, blood appearance, lighting, fire duration and all gameplay while reducing repeated CPU work. Comparison is on real OpenGL compatibility rendering where possible; Linux software GL is not the owner's RTX 5060. No claim about total FPS from a microbenchmark.

## Ground marks: immutable geometry and shader lifetime
- Existing geometry, painter order, age, growth, retirement, and ground layer retained. The CPU builds a single mesh only when a mark is added, retired or removed; the shader advances growth/fade with one clock uniform. No per-frame rebuilding of settled geometry. Same scene-local allocation cap and lifetime maintained.
- Real GL comparison against the original CPU triangles at 13 ages (including overlaps and retirement), 565,500 pixel comparisons, 31,146 visible blood pixels, mean absolute RGB error 0.000431 and zero pixels over threshold 0.18. 600 animation updates: zero mesh rebuilds, legacy CPU geometry 108,561 µs, new uniform/lifecycle CPU 9,273 µs (−91.46%). This is a focused CPU measurement, not full-game FPS.
- Existing exact mesh and real splat landing/lifecycle checks pass. [CI run](https://github.com/Aledroc/BoxPlay/actions/runs/52864325956).

Methods: persistent vertex data, batching and shader animation based on the [Godot GPU optimization guide](https://docs.godotengine.org/en/latest/tutorials/performance/gpu_optimization.html), [CanvasItem shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/canvas_item_shader.html) and [ArrayMesh](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html).
