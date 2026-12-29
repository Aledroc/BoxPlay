class_name SquadRoles
extends RefCounted
## Voluntary game loadout coverage, never a gate or reward multiplier.
const ORDER:Array[String]=["supply","medical","survey","engineer","transport"]
const FULL:Dictionary={"supply":"СНАБЖЕНИЕ","medical":"МЕДИЦИНА","survey":"РАЗВЕДКА","engineer":"ИНЖЕНЕР","transport":"ТРАНСПОРТ"}
const SHORT:Dictionary={"supply":"ТЫЛ","medical":"МЕД","survey":"РАЗВ","engineer":"ИНЖ","transport":"ТР"}
const ITEM_ROLES:Dictionary={
 "pack_supply":["supply"],"pack_courier":["supply"],
 "pack_medical":["medical"],"field_stretcher":["medical"],
 "pack_survey":["survey"],"bird_dog":["survey"],"field_lantern":["survey"],"field_relay":["survey"],"support_smoke":["survey"],"prc25":["survey"],"flare":["survey"],
 "pack_repair":["engineer"],"pack_screen":["engineer"],"field_lure":["engineer"],"field_lotus":["engineer"],"field_stasis":["engineer"],"field_crossing":["engineer"],"barricade_sandbags":["engineer"],
 "jeep_m151":["transport"],"furry_mech":["transport"],"transport_evacuator":["transport","medical"]
}
static func roles_for(id:String)->Array:
 return ITEM_ROLES.get(id,[]).duplicate()
static func names(roles:Array,compact:bool=false)->String:
 var out:PackedStringArray=[]
 for key in roles:
  if FULL.has(key):out.append(str(SHORT[key] if compact else FULL[key]))
 return "/".join(out) if compact else ", ".join(out)
static func valid_roles(selected:Array,rank:int)->Array:
 var result:Array=[]
 for id in selected.slice(0,4):
  var key:=str(id)
  if key in StratagemData.get_general_ids() or not StratagemData.STRATAGEMS.has(key) or not StratagemData.unlocked_at_rank(key,rank):continue
  for role in roles_for(key):
   if not role in result:result.append(role)
 return result
static func coverage(roster:Dictionary,local_slot:int,local_selected:Array,local_rank:int,local_random:bool)->Dictionary:
 var covered:Array=[];var occupied:=0;var mystery:=0
 for slot in range(1,5):
  var entry:Dictionary=roster.get(slot,roster.get(str(slot),{}))
  if slot!=local_slot and entry.is_empty():continue
  occupied+=1
  var rolled:=local_random if slot==local_slot else bool(entry.get("random",false))
  if rolled:mystery+=1;continue
  var rank:=local_rank if slot==local_slot else int(entry.get("rank",1))
  var selected:Array=local_selected if slot==local_slot else entry.get("stratagems",[])
  for role in valid_roles(selected,rank):
   if not role in covered:covered.append(role)
 var missing:Array=[]
 for role in ORDER:
  if not role in covered:missing.append(role)
 return {"covered":covered,"missing":missing,"occupied":occupied,"mystery":mystery}
