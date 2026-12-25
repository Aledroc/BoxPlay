# Fictional combat game balance

Head impact is a moderate HP bonus (1.4×). At baseline health, the ordinary infected requires three starter-sidearm head hits or five torso hits; difficulty and enemy-specific health can increase these counts. There is no automatic headshot execution. Limb integrity is independent from actor HP; each focused limb hit also reduces HP, and losing a leg preserves the existing crawl animation and the one-arm variants. A second missing arm causes very slow movement.

Below are the game-only limb separation chances when accumulated local damage reaches the limb's nominal integrity. Each new focused hit evaluates the chance based on its class, the infected type and accumulated local damage. Below 20% progress there is no separation; intermediate progress scales the chance smoothly; from 160% onward separation is guaranteed. This avoids an indefinitely surviving limb. The values are gameplay tuning, not physical modeling.

| Infected | Arm light / moderate / heavy | Leg light / moderate / heavy |
| --- | --- | --- |
| Ordinary | 42 / 68 / 90% | 30 / 55 / 80% |
| Runner | 50 / 78 / 94% | 43 / 70 / 90% |
| Devil | 28 / 56 / 82% | 22 / 44 / 74% |
| Screamer | 46 / 73 / 92% | 34 / 60 / 84% |
| Spitter | 43 / 70 / 90% | 32 / 58 / 82% |
| Swamper | 22 / 47 / 74% | 18 / 38 / 68% |
| Bomber | 37 / 65 / 86% | 28 / 53 / 76% |
| Tank | 8 / 24 / 55% | 5 / 18 / 45% |

The creature's own gameplay health and per-type integrity modifiers make stronger variants more durable. The gameplay class is captured on projectile spawn; switching the equipped item later cannot affect the shot. Mission-spawned creatures get repeatable random streams from the mission seed and spawn serial. LAN authority computes all damage and transmits the resulting limb mask (without rerolling on clients), specialist type, movement state and player reserve / reload state. Old snapshots without the appended player state still work.

Finite firearm and support-item reserves were increased by approximately half, keeping the previous magazine size and reload behavior. Infinite-reserve sidearms and thrown utility items retain their existing behavior.

The existing abstract armor grade is resolved even at grade zero; a previously resolved game hit is not reduced a second time by the Tank legacy HP handler. Ordinary infected keep an unarmored head in the game and the agreed starter result (three head and five torso hits). Specialist head grades are preserved, and equipped/upgrade game penetration is retained by the spawned digital projectile. Penetration grade and the category of carried support equipment are separate gameplay properties.
