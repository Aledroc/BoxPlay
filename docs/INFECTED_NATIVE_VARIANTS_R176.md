# R176 — native infected surface variety

## Intent
The approved eight infected types (ordinary, runner, devil, screamer,
spitter, swamper, bomber and tank) retain their original reference atlases,
silhouettes, ink edges, faceted materials, proportions, independently painted
parts, damage layers and animation. Queen is intentionally unchanged.
Each type gets two hand-directed surface treatments besides its original.
These are not new anatomical models or combat variants.

- Ordinary: khaki or cool field cloth, helmet repairs and sleeve markings.
- Runner: aged bone, fissures and different scalp tones.
- Devil: warm/dark plate treatments, chips and angular repairs.
- Screamer: different worn clothing and sleeves; purple throat remains.
- Spitter: mottled surface details and distinct weathering; purple accents remain.
- Swamper: dry or living vegetation nuances and leaf plaques.
- Bomber: contrasting canvas/armor and sleeve repairs; purple equipment remains.
- Tank: alternate plate finish and repair bands; original armored proportions.

## Implementation
`tools/build_infected_texture_variants.py` derives lossless WebP atlases
from the actual native reference sprites, layered inside the exact alpha and
region rectangles. The Godot enemy reference rig makes a stable three-way
selection from the same existing entity identity as gait. Original appearance
is one of three equally weighted identities. Variant texture and region resources
are shared, lazily loaded once, not copied per actor or animation frame.
No stats or gameplay behavior change.

## QA
- Lossless source alpha equality for all 16 atlases.
- Existing native Godot pose scenario: eight types, three identities, eight
  directions; shared metadata identity, atlas regions, gait, limb visibility,
  crawl and Queen regression.
- Visual comparison composed from the actual exported Godot Sprite2D art
  and transforms. Not a GPU-rendered gameplay screenshot.
