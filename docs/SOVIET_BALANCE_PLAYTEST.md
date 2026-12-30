# Soviet beta — controlled game balance

Three actual generated Godot mission worlds, seeds 777, 22 and 431 at difficulties 1, 5 and 10; 1, 2 and 4 local player actors respectively. Each test samples 150 seconds of the real ambient director, real terrain and game NPCs. Player avatars remain stationary, receive damage and are restored to full HP to keep the measuring period comparable. No player attacks, actual cooperative human decisions, mission win-rate, GPU measurement or physical audio playback are inferred. Different seeds and party sizes confound cross-level results; baseline versus adjusted within each profile is the useful comparison. The first run did not seed the global phase RNG, so timing is not claimed to be bit-identical.

| Difficulty / roster | Mean live enemies before → after | Peak live enemies | Game HP damage/min/avatar | New RELAX seconds |
|---|---:|---:|---:|---:|
| 1 / 1 | 12.47 → 8.19 | 18 → 9 | 763.56 → 587.16 | 20.75 |
| 5 / 2 | 27.13 → 16 | 29 → 16 | 1242.86 → 506.88 | 18.75 |
| 10 / 4 | 40.21 → 25.07 | 45 → 27 | 316.03 → 254.54 | 20.5 |

Baseline `37b2743d06728e272961ffc457fd120e2276a8bd`, CI [52783798900](https://github.com/Aledroc/BoxPlay/actions/runs/52783798900): 3/3, no over-cap samples; no RELAX in 150 seconds; 3 simultaneous heavy actors in the highest profile, no rare aircraft instance. Adjusted `c8328ee28869497a7928ba3f57173fd5b290ce10`, CI [52784754717](https://github.com/Aledroc/BoxPlay/actions/runs/52784754717): 3/3, no cap overruns, over 18 seconds of RELAX in every profile, rare aircraft instance in the highest profile, peak heavy actors 2.

The faction-specific live ceiling now includes roster size, including downed teammates, and the two highest difficulties reserve one of the existing live slots for an independent rare cinematic event. The ambient rest threshold is shorter only for Soviet beta; Delta-9 retains existing formulas. No enemy damage, weapon assets, visual art or real-world weapon modeling are changed. Ambient rest pauses new director waves, not existing NPCs or explicit mission queues.

Remaining acceptance: hands-on mission completion and perceived fairness with real players in solo and four-person LAN; monitor damage distribution because stationary test actors can concentrate incoming effects on a single avatar. Do not equate this controlled pressure benchmark with human win-rate.
