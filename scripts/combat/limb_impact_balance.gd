class_name LimbImpactBalance
extends RefCounted

## Fictional combat game balance, not physical simulation.
## Base chances at 100% accumulated local integrity loss. Lower progress
## reduces chance smoothly; repeated focused damage cannot stall forever.
enum {LIGHT, MEDIUM, HEAVY}
const PROFILES:Dictionary={
	"zombie":{"arm":[.42,.68,.90],"leg":[.30,.55,.80],"durability":[1.,1.]},
	"runner":{"arm":[.50,.78,.94],"leg":[.43,.70,.90],"durability":[.82,.85]},
	"devil":{"arm":[.28,.56,.82],"leg":[.22,.44,.74],"durability":[1.15,1.25]},
	"screamer":{"arm":[.46,.73,.92],"leg":[.34,.60,.84],"durability":[.90,.95]},
	"spitter":{"arm":[.43,.70,.90],"leg":[.32,.58,.82],"durability":[.95,1.]},
	"swamper":{"arm":[.22,.47,.74],"leg":[.18,.38,.68],"durability":[1.35,1.4]},
	"bomber":{"arm":[.37,.65,.86],"leg":[.28,.53,.76],"durability":[1.,1.08]},
	"tank":{"arm":[.08,.24,.55],"leg":[.05,.18,.45],"durability":[1.65,1.8]},
}
const GUARANTEED_PROGRESS:=1.6

static func threshold(kind:String,limb:String,max_hp:float)->float:
	var arm:=limb.begins_with("arm_")
	var profile:Dictionary=PROFILES.get(kind,PROFILES.zombie)
	return maxf(14.0,max_hp*(.25 if arm else .30))*float(profile.durability[0 if arm else 1])

static func chance(kind:String,limb:String,tier:int,progress:float)->float:
	if progress>=GUARANTEED_PROGRESS-.0001:return 1.
	var profile:Dictionary=PROFILES.get(kind,PROFILES.zombie)
	var table:Array=profile.arm if limb.begins_with("arm_") else profile.leg
	return float(table[clampi(tier,LIGHT,HEAVY)])*smoothstep(.20,1.0,progress)

# Classifications are deliberately in-game categories. The shot snapshots
# this tier when spawned: switching equipment mid-flight cannot change it.
static func weapon_tier(id:String,category:String)->int:
	if category=="heavy" or id in ["railgun","rocket","m60","m79","m67","flamethrower","blooper_m79"]:return HEAVY
	if category=="secondary" or id in ["pistol","uzi","m3_grease_gun","tunnel_rat"]:return LIGHT
	return MEDIUM
