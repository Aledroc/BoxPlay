# R189 — Decorative gear finish
This feature implements four game-art families (Ithaca 37, M16A1,
M1911, M3) as a field-armory presentation feature. The 30 independent
paint/insignia sprites cover the existing two branches of M1911 and M3
and three branches of Ithaca and M16A1, with three levels per branch.
All retain the original 220×100 canvas, per-pixel alpha and ink silhouette.
The feature intentionally changes no underlying item statistics,
mechanics, geometry, controls or interactions.

The armory adds one compact styled selector using the existing branch
and purchased-level data. Standard art is always selectable, unavailable
finishes remain visibly locked, a selected finish is distinct from the
upgrade purchase. A reset returns to standard art. Selection is an
independent preference in the existing Documents profile; unsuccessful
save rolls back the choice. Aliases share existing family preferences.
Local loadout cards and the local on-character game sprite display the
selected decorative texture. Remote players keep their original art in
the current version; remote synchronization and expansion to the remaining
catalog are separate work. The owner approved the appearance on 29 December
2026 and the feature is integrated into main.

Three targeted headless presentation tests: actual armory eligibility
and texture selection, isolated profile save/reload/reset, exact alpha
and canvas for 30 images. All pass. The mock comparison is a designed
preview, not a physical GPU capture. No actual firing or gameplay
behavior tested or modified.
Pending visual approval; local draft only.
