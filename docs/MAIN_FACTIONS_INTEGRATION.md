# Black Lotus — three-faction main integration

Source: e6bbb909486d15aa03321956f818d01718c2189f (includes the complete C-7 and R-3 feature histories and the verified regional parity candidate). Previous main: ea45a9769ed7a8a8a9bef80a39764024a15facc3; it is an ancestor, so no existing main changes are overwritten.

## Stable identity

- Source version 1.4.18; this merge is not a binary release or a tag.
- Stable application name and export paths, historical user:// directory Godot/app_userdata/Boxhead 2Play, Documents/Black Lotus/settings.cfg. No automatic import or modification of the Soviet/Delta beta profiles. Stable profile backup/recovery retained from main.
- Save schema and progression format remain version 2. LAN protocol 161 and exact build-version negotiation prevent legacy or experimental builds from mixing with the new mission catalog.
- Restore stable updater code. Remove branch-specific QA/publish workflows, particularly the Soviet beta publication workflow. Keep ordinary gameplay regression scenes and a manually runnable integration workflow. No tag and no binary publication.

## Integration check

Three focused groups: disposable stable profile and backup, normal lobby operation selection and initial landing on all three fronts, a compatible LAN pair and a rejected older build. Physical Windows export and manual playtest remain separate from this source merge.
