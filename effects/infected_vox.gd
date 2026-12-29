class_name InfectedVox
extends RefCounted

## Presentation-only vocabulary; these are distinct recorded takes.
const FAMILIES:Array[String]=["walker","runner","brute","swamper","spitter","screamer","bomber","tank","queen","commander"]
const HURT_FAMILIES:Array[String]=["walker","runner","brute","swamper","tank","commander"]
const CASTS:Dictionary={
	"Creature.Devil.Cast.wav":"Creature.Infected.commander.cast.1.ogg",
	"Creature.Screamer.Cast.wav":"Creature.Infected.screamer.cast.1.ogg",
	"Creature.Spitter.Cast.wav":"Creature.Infected.spitter.cast.1.ogg",
	"Creature.Acid.Cast.wav":"Creature.Infected.queen.cast.1.ogg"
}
static func family(actor:Node)->String:
	if not is_instance_valid(actor):return "walker"
	var kind:=str(actor.get("monster_id"))
	if kind=="devil":return "commander"
	if kind=="zombie":
		var variant:=str(actor.get("zombie_variant"))
		return variant if variant in ["runner","brute"] else "walker"
	return kind if kind in FAMILIES else "walker"

static func cue(kind:String,role:String,variant:int=1)->String:
	return "Creature.Infected.%s.%s.%d.ogg"%[kind,role,variant]

static func alert(actor:Node,variant:int)->String:
	return cue(family(actor),"alert",clampi(variant,1,2))

static func attack(actor:Node)->String:
	var kind:=family(actor)
	return "Creature.Zombie.Attack.wav" if kind=="walker" else cue(kind,"attack")

static func hurt(actor:Node)->String:
	var kind:=family(actor)
	if kind not in HURT_FAMILIES:
		kind=str({"spitter":"swamper","screamer":"runner","bomber":"walker","queen":"tank"}.get(kind,"walker"))
	return cue(kind,"hurt")

static func is_attack(cue_id:String)->bool:
	if not cue_id.begins_with("Creature.Infected.") or not cue_id.ends_with(".attack.1.ogg"):return false
	return cue_id.get_slice(".",2) in FAMILIES and cue_id.get_slice_count(".")==6

static func action_settings(cue_id:String)->Vector2:
	return Vector2(420.,.56) if is_attack(cue_id) else Vector2.ZERO

static func attacking(actor:Node)->bool:
	if not is_instance_valid(actor):return false
	return ("melee_draw_left" in actor and float(actor.get("melee_draw_left"))>0.) or ("is_attacking" in actor and bool(actor.get("is_attacking"))) or ("acid_charge_remaining" in actor and float(actor.get("acid_charge_remaining"))>0.)
