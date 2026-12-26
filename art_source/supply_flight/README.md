# Field canvas backpack — R10 costume study

Original eight-direction faceted backpack with distinct inner shoulder-webbing and outer flap. Both straps originate on the same body-facing surface. Worn perspective is fitted against the native GIJoe torso, including diagonals 06/08; the separately drawn loose views preserve the same form. Rebuild the two SVG atlases with `python3 art_source/supply_flight/softpack.py`.

Open `res://assets/stratagems/supply_flight/profile_study/showcase.tscn` as a standalone scene; `target_direction` selects 0–7. The authored gesture is turn toward the pack → bend and grasp → transfer the load to one thigh → first shoulder → step/turn → second shoulder and adjust. The single approved profile is the source of the eight-view choreography. Padding, body occlusion and character transforms are visual only.

This source-art commit does not connect item ownership, a hidden inventory slot, multiplayer delivery or gameplay effects. The normal player rig remains unchanged outside this isolated study.

Pose references for ordinary backpack wearing (not copied artwork or video frames): [Scouting Backpacking pamphlet, p. 57](https://filestore.scouting.org/filestore/Merit_Badge_ReqandRes/Pamphlets/Backpacking.pdf#page=59), [Atom Packs](https://atompacks.co.uk/blogs/how-to/how-to-put-on-a-backpack), [REI](https://www.rei.com/learn/expert-advice/loading-backpack.html#how-to-hoist-your-loaded-pack). The public video was inaccessible; still-photo sequence and illustrated/text instructions informed the original game poses.

Focused art checks: `tests/profile_fitting/verify.tscn`, `tests/profile_fitting/verify_all.tscn`.

## Additional hand-held views / R11 (isolated candidate)
`pack_perspectives.py` projects the same original bag across 24 yaw angles and five modest tilts. The body-only atlas is for the moving pose, where the line art follows the hands. The loose atlas adds both shoulder-webbing loops on the same body-facing surface; occlusion follows that projected face. The original eight-view SVGs are unchanged. `profile_study/perspective_showcase.tscn` opts into the additional hand-held views, keeping the R10 original `showcase.tscn` and pose keys unchanged. One-profile visual proof only, not a match or a new gameplay system.
