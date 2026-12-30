extends Node
## Dual-front acceptance: real mission generator, enemy scenes, faction-only
## visuals and field device compatibility. No player weapon changes.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("FACTION "+label)
func _ready()->void:run.call_deferred()
func run()->void:
 catalog()
 await front(false)
 await front(true)
 print("FACTION_AUDIT_RESULT scenarios=3 checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)

func catalog()->void:
 var sov:=SovietFaction.operation_pool()
 var sov_ids:Array=[]
 var sov_modes:Array=[]
 for task in sov:
  sov_ids.append(task.id);sov_modes.append(task.mode)
 var infected_only:Array=[]
 for task in MissionTypes.OBJECTIVES:
  ck(not sov_ids.has(task.id),"distinct catalog id "+str(task.id))
  if not sov_modes.has(task.mode):infected_only.append(task.mode)
 ck(sov.size()==9 and MissionTypes.OBJECTIVES.size()==15,"catalog sizes")
 var bad:int=0
 var count_mismatch:int=0
 var infected_specials:Dictionary={}
 for level in range(1,11):
  for n in 12:
   var a:=RandomNumberGenerator.new();a.seed=3800+level*100+n
   var b:=RandomNumberGenerator.new();b.seed=a.seed
   var neutral:=MissionModifiers.roll_for_station(level,a,SovietFaction.EXCLUDED_MODIFIERS)
   var original:=MissionModifiers.roll_for_station(level,b)
   for mod in neutral:
    if str(mod.id) in SovietFaction.EXCLUDED_MODIFIERS:bad+=1
   for mod in original:
    if str(mod.id) in SovietFaction.EXCLUDED_MODIFIERS:infected_specials[mod.id]=true
   if neutral.size()!=original.size():count_mismatch+=1
 ck(bad==0 and count_mismatch==0 and infected_specials.has("agent_purple"),"faction modifiers drawn before selection, base pool remains")
 var all_sov:Dictionary={}
 for n in 20:
  var seed_value:=SovietFaction.mark_seed(700+n,true)
  var summary:=MissionGenerator.generate_summary(seed_value,9)
  ck(summary.faction=="soviet" and not summary.side_types.has("side_infected_camp"),"S-7 summary optional pool")
  for st in summary.stations:
   all_sov[str(st.objective.id)]=true
   for mod in st.modifiers:
    ck(not str(mod.id) in SovietFaction.EXCLUDED_MODIFIERS,"S-7 summary compatible modifier")
 print("FACTION_CATALOG infected=",MissionTypes.OBJECTIVES.size()," soviet=",sov.size()," infected_only_modes=",infected_only," excluded_rolls=",bad," count_mismatch=",count_mismatch," sampled_soviet_tasks=",all_sov.keys())

func front(soviet:bool)->void:
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=SovietFaction.mark_seed(777,soviet);w.difficulty_index=9;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 if p.airlift_active:p.finish_airlift()
 for enemy in w.enemies():enemy.queue_free()
 await get_tree().process_frame
 w.spawn_director.virtual_squads.clear()
 var ground:=Vector2.INF
 for radius in [80.,145.,215.,290.,390.]:
  for n in 24:
   var pos:Vector2=p.global_position+Vector2.from_angle(float(n)*TAU/24.)*float(radius)
   if w.is_spawn_pos_walkable(pos,16.) and w.current_room.is_ground_mark_surface(pos,6.) and str(w.current_room.footstep_surface_at(pos)) not in ["water","wood"]:
    ground=pos;break
  if ground.is_finite():break
 ck(ground.is_finite(),"walkable ground "+str(soviet))
 if not ground.is_finite():w.queue_free();return
 var ids:Array[String]=[]
 if soviet:ids.assign(SovietFaction.IDS)
 else:ids.assign(["normal","brute","runner","screamer","spitter","swamper","bomber","tank","queen","devil"])
 var seen:Dictionary={}
 var emerged:=0
 var limb:=false
 var ward_applied:=false
 for id in ids:
  var actor:=w.spawn_monster(ground,id,0,true) as CreatureBase
  ck(is_instance_valid(actor),"actual scene "+id)
  if not is_instance_valid(actor):continue
  actor.set_physics_process(false)
  seen[id]=str(actor.get_script().resource_path)
  if actor.is_ground_emerging():emerged+=1
  ck((actor is SovietUnit)==soviet,"actor faction "+id)
  if soviet:ck(not actor.is_ground_emerging() and not actor.supports_limb_damage(),"no inherited infected visual "+id)
  if id=="normal" or id=="sov_rifle":
   limb=actor.supports_limb_damage()
   actor.is_emerging=false
   actor.global_position=ground
   var device:=w.field_devices
   var did:int=device.deliver("field_lotus",ground,{})
   if did<=0:
    failures+=1
   else:
    var rec:Dictionary=device.devices[did]
    rec.active=true;actor.global_position=rec.pos
    device._update_wards([actor])
    ward_applied=actor.has_status(DamageSystem.STATUS_STUN)
    device.devices.erase(did)
  actor.queue_free()
  await get_tree().process_frame
 ck(emerged==0 if soviet else emerged>0,"faction emergence policy")
 ck(not ward_applied if soviet else ward_applied,"current field lotus compatibility baseline")
 ck(not limb if soviet else limb,"body rig policy")
 ck(w.is_soviet_operation()==soviet,"full plan faction")
 ck((w.current_room.get_node_or_null("NorthernFrontDressing")!=null)==soviet,"regional signage isolated")
 print("FACTION_WORLD ",JSON.stringify({"soviet":soviet,"actors":seen,"ground_emergence":emerged,"limb_damage":limb,"lotus_applies":ward_applied,"biome":w.plan.biome,"side_ids":w.plan.side_types}))
 w.queue_free();await get_tree().process_frame;await get_tree().process_frame
