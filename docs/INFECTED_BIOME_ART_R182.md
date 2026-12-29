# R182 — Ordinary infected artwork (Black Lotus)
 
Four distinct native ordinary-infected sprite sets:
- jungle: soft battered field cap with a leaf, torn field shirt, pockets and cuffs;
- rice fields: conical straw hat, woven button shirt, short trousers and sandals;
- swamp: bare, ragged hair, wet work overalls, mud/root details;
- rocky areas: tied head bandage, light torn medical clothes, wrapped limbs.

Each atlas contains 50 independently drawn regions across eight directions. No donor RGB,
recolored hero sprites or generated image assets are used. The existing original remains
available for one third of stable actor identities; the other two thirds use the atlas
for their spawn biome. The R181 shared resource cache, immutable biome identity and
existing wire byte are unchanged. No movement, collision, damage or weapon behavior is changed.

Validation: verify_zombie_biome_art (all 32 direction/biome combinations and cached
atlas identity), verify_infected_gait_profiles (all native gait profiles and queen).
Headless actual Godot texture/transform composites reviewed against the original.
Feet have dedicated forward/rear and side-facing shapes aligned to native direction.
