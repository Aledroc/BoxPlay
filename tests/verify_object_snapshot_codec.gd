extends Node
## Build actual game scenes once and benchmark identical saved snapshots.
## --capture stores only test game snapshots; --read uses that exact sample.
const CAPTURE:="res://scratch/visual-qa/object-snapshot-capture.bin"
func _ready()->void:
 var nm:=get_node("/root/NetworkManager")
 var args:=OS.get_cmdline_user_args()
 var samples:Array=[]
 if args.has("--read"):
  var file:=FileAccess.open(CAPTURE,FileAccess.READ)
  assert(file!=null);samples=file.get_var()
 else:
  var mission:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
  mission.mission_seed=3;get_tree().root.add_child.call_deferred(mission)
  await get_tree().process_frame
  get_tree().current_scene=mission;mission.set_process(false)
  samples.append(mission._build_world_snapshot())
  var origin:=mission.landing_pos
  mission.spawn_supply(origin+Vector2(70,50));mission.spawn_resupply_crate(origin+Vector2(170,70))
  mission.spawn_trophy("intel",origin+Vector2(80,120));mission.spawn_trophy("blackbox",origin+Vector2(-30,130))
  mission.spawn_turret_stratagem("turret_m60",origin+Vector2(75,150));mission.spawn_turret_stratagem("barricade_sandbags",origin+Vector2(135,150))
  mission.spawn_strike("flare",origin,origin+Vector2(120,-80));mission.spawn_strike("napalm_f4",origin+Vector2(-20,180),origin+Vector2(170,180))
  mission.spawn_mine(origin+Vector2(200,40));mission.spawn_barrel(origin+Vector2(260,70))
  samples.append(mission._build_world_snapshot())
  # Real game enemies at distinct locations, not synthetic wire records.
  for i in 36:
   var p:=origin+Vector2(cos(float(i)*.83),sin(float(i)*.83))*(250.+float(i)*7.)
   var enemy:=mission.spawn_zombie(p);enemy.set_physics_process(false)
  room_effect(mission)
  samples.append(mission._build_world_snapshot())
  if args.has("--capture"):
   var file:=FileAccess.open(CAPTURE,FileAccess.WRITE);assert(file!=null);file.store_var(samples)
 var failures:=0
 for i in samples.size():
  var packet:Dictionary=samples[i]
  var raw:=var_to_bytes(packet);var wire:Variant=nm.encode_snapshot_wire(packet,raw.size())
  var decoded:Variant=nm.decode_snapshot_wire(wire)
  var ok:bool=decoded is Dictionary and decoded.pl==packet.pl and decoded.ms==packet.ms and same_objects(packet.ob,decoded.ob) and same_enemies(packet.en,decoded.en)
  if not ok:failures+=1
  var start:=Time.get_ticks_usec()
  for j in 160:nm.encode_snapshot_wire(packet,raw.size())
  var enc:=float(Time.get_ticks_usec()-start)/160.
  start=Time.get_ticks_usec()
  for j in 160:nm.decode_snapshot_wire(wire)
  var dec:=float(Time.get_ticks_usec()-start)/160.
  print("ACTUAL_CODEC sample=",i," objects=",packet.ob.size()," enemies=",packet.en.size()," raw=",raw.size()," wire=",var_to_bytes(wire).size()," encode_us=",enc," decode_us=",dec," valid=",ok)
 if not samples[1].ob.is_empty():
  var unknown:Dictionary=samples[1].duplicate(true);unknown.ob[0][1]="future:unknown_catalog"
  var fallback:Variant=nm.decode_snapshot_wire(nm.encode_snapshot_wire(unknown))
  if not (fallback is Dictionary and fallback.ob==unknown.ob):failures+=1
 print("ACTUAL_CODEC_RESULT failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
func room_effect(mission:MissionWorld)->void:
 var room:MissionStripRoom=mission.current_room
 room.react_vegetation(mission.landing_pos+Vector2(240,150),150.,"fire")
func same_objects(a:Array,b:Array)->bool:
 if a.size()!=b.size():return false
 for i in a.size():
  if a[i].size()!=b[i].size() or a[i][0]!=b[i][0] or a[i][1]!=b[i][1]:return false
  for j in [2,3]:
   if absf(float(a[i][j])-float(b[i][j]))>.126:return false
  if a[i].size()>4 and a[i][4]!=b[i][4]:return false
 return true
func same_enemies(a:Array,b:Array)->bool:
 if a.size()!=b.size():return false
 for i in a.size():
  for j in [0,1,5]:
   if a[i][j]!=b[i][j]:return false
  for j in [2,3,4,6,7,8,9,10,11,12,13]:
   var tolerance:=.126 if j in [2,3,8,9,12,13] else .051 if j==4 else .00004
   if absf(float(a[i][j])-float(b[i][j]))>tolerance:return false
 return true
