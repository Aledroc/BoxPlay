extends Node
func _ready()->void:
 var m:MissionWorld=load("res://world/missions/mission_world.tscn").instantiate();m.mission_seed=777;add_child(m)
 var nm:=get_node("/root/NetworkManager")
 var snap:=m._build_world_snapshot()
 var raw:=var_to_bytes(snap)
 var wire:Variant=nm.encode_snapshot_wire(snap);var size:=var_to_bytes(wire).size()
 var decoded:Variant=nm.decode_snapshot_wire(wire)
 var passed:bool=decoded is Dictionary and decoded.en.size()==snap.en.size() and decoded.pl==snap.pl and same_objects(decoded.ob,snap.ob) and decoded.ms==snap.ms
 for i in snap.en.size():
  for j in [0,1,5]:passed=passed and snap.en[i][j]==decoded.en[i][j]
  for j in [2,3,4,6,7,8,9,10,11,12,13]:
   var tolerance:=.126 if j in [2,3,8,9,12,13] else .051 if j==4 else .00004
   passed=passed and absf(float(snap.en[i][j])-float(decoded.en[i][j]))<tolerance
 var t:=Time.get_ticks_usec()
 for i in range(100):nm.encode_snapshot_wire(snap)
 var enc:=float(Time.get_ticks_usec()-t)/100.
 t=Time.get_ticks_usec()
 for i in range(100):nm.decode_snapshot_wire(wire)
 var dec:=float(Time.get_ticks_usec()-t)/100.
 print("CODEC raw=",raw.size()," wire=",size," reduction=",1.-float(size)/raw.size()," encode_usec=",enc," decode_usec=",dec," equal=",passed," enemy_count=",snap.en.size())
 var room:=m.current_room as MissionStripRoom;var grove:=room._jungle_root
 var origin:=Vector2(1375.477,4312.513)
 var expected:Dictionary={}
 for o in grove._occluders:
  if is_instance_valid(o) and origin.distance_squared_to(o.global_position)<1050.*1050.:expected[o.get_instance_id()]=true
 var begin:=Time.get_ticks_usec()
 for i in 200:
  for o in grove._occluders:
   if is_instance_valid(o):o.visible=origin.distance_squared_to(o.global_position)<1050.*1050.
 var old_usec:=float(Time.get_ticks_usec()-begin)/200.
 grove.update_occlusion_visibility(origin)
 begin=Time.get_ticks_usec()
 for i in 200:grove.update_occlusion_visibility(origin)
 var new_usec:=float(Time.get_ticks_usec()-begin)/200.
 var same:=true
 for o in grove._occluders:
  if is_instance_valid(o) and o.visible!=expected.has(o.get_instance_id()):same=false
 print("OCCLUSION total=",grove._occluders.size()," visible=",expected.size()," same=",same," old_usec=",old_usec," new_usec=",new_usec)
 get_tree().quit(0 if passed and size<1392 and same else 1)

func same_objects(a:Array,b:Array)->bool:
 if a.size()!=b.size():return false
 for i in a.size():
  if a[i].size()!=b[i].size() or a[i][0]!=b[i][0] or a[i][1]!=b[i][1]:return false
  if absf(float(a[i][2])-float(b[i][2]))>.126 or absf(float(a[i][3])-float(b[i][3]))>.126:return false
  if a[i].size()>4 and a[i][4]!=b[i][4]:return false
 return true
