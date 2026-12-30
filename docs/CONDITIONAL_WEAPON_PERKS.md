# Conditional game perks – candidate
Implemented only fictional game bonuses from six already paid perk IDs. No base art, equipment catalog or balance edits. Source scope: WeaponBase attachment, ProjectileBase HP before/after callback, helper. Each uses an immutable earned-ID snapshot + launch point; weak item/actor refs and authoritative enemy HP decrease (no post-hit signals on ricochet/corpse). Network visual puppets excluded. No duplicate kill award for subsequent contact with a corpse.
- M1 Carbine B3: exactly two damaging hits by this actor and held item including kill: +2 loaded charges.
- M3 A3: kill within 64 px of launch: up to +5 loaded charges.
- M21 B2: special infected kill at >=200 px from launch: +1 loaded charge.
- XM177 B3: special infected kill at <=110 px from launch: heals 10 HP, obeying existing heal/poison rules.
- AK47 B1: elite kill, 30% rolls, refills loaded magazine only.
- M3 B2: each third damaging hit to a living ordinary infected stuns for .8s. Counter per actor, item and target, 256 weak entries maximum, dead target removed. Soviet faction isn't a special infected; non-normal infected and elite infected qualify.
Loaded-only rewards cap at current capacity and preserve reserve and total invariants. A pending reload already fills the magazine; no new reserve or reload interruption is awarded in that interval.
Verification fixtures use real paid catalog selection/equip/fire + authoritative actual projectile damage callback, with controlled game HP and distance. Not a real-time complete mission or physical Windows test.
