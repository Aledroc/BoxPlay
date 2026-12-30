# Black Lotus — post-merge faction parity

Baseline: main 015c58b121710f16426a986c7cc23cbcbdc969ec (source 1.4.18). No changes to player weapon art, core infected sprites, persistence schema, gameplay damage parameters or network protocol.

## Visual lifecycle

- Both human factions: existing wound overlay clips to source sprite alpha; persistent injury mask remains authoritative. Select cached irregular warm angular marks instead of fixed circular spots. Existing wound and decorative layers share body burn tint. Explicit empty mask hides former marks. Severed visual pieces retain appropriate visible decorations, without separate combat state.
- Native final presentation is established on death and fresh replica even if the previous frame was skipped; crawling orientation doesn't accumulate duplicate tilt. Delta tree-lift visual returns to its ground anchor, C-7 presentation stops updating decorative cycles when dead. Original infected rendering is the unchanged visual reference.
- GPU clipping is presentation only, cached tile composition occurs on actual mask changes, no per-frame new sprite or pixel bake. Physical Windows performance/subjective art quality requires playtesting; no claimed FPS measurement.

## Faction briefing

- Selected mission always uses its own front, HQ and regional mission count. Wide and compact layouts remain the existing native style, with short regional cues. C-7 and R-3 no longer share a misleading briefing; hide extra guide on small windows instead of forcing an oversized layout. No mission map, selection data, or enemy state changes.
- Tests: real GL briefing screenshots and guest read-only selection, real visual lifecycle at a shared scale, existing same-version LAN state checks. No binary release.
