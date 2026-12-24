extends Node
## Compare actual rendered grenade sprite transforms, not game collision or damage.
const PORT:=17999
const ITEMS:=["m26","m18_smoke","m34_wp","dynamite"]
var host:=true
var baseline:=false
var nm:Node
var mission:MissionWorld
var step:=0
var ack:=-1
var t0:=0
var at:=0
var items:Array[GrenadeProjectile]=[]
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client");baseline=OS.get_cmdline_user_args().has("--baseline")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_thrown_art":ack=maxi(ack,int(v)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>60000:push_error("thrown art timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1;nm.send_client_weapon_action("qa_thrown_art",0)
 if host:
  if step==1 and ack>=0:
   var actor:=mission._get_local_player()
   var start:=actor.global_position
   for i in ITEMS.size():
    var w:=WeaponData.create_weapon_instance(ITEMS[i]);actor.add_child(w);w.weapon_owner=actor
    assert(w.fire(start+Vector2(-45.+i*28.,-90.),Vector2.RIGHT));w.queue_free()
   for node in mission.projectiles.get_children():
    if node is GrenadeProjectile and node.catalog_id in ITEMS:items.append(node)
   assert(items.size()==4);at=now;step=2
  elif step==2 and now-at>320:
   var records:Array=[];var bad:=0
   for g in items:
    assert(is_instance_valid(g));g.set_physics_process(false)
    var art:=g.get_node("VisualRoot/Sprite2D") as Sprite2D
    var expected:="res://assets/weapons/held_hd/"+g.catalog_id+".png"
    if art.texture.resource_path!=expected:bad+=1
    records.append([int(g.get_meta("net_id",-1)),g.catalog_id,art.global_rotation,art.global_scale,art.texture.resource_path])
   mission.mission_state["qa_thrown_art"]=records;mission.mission_state["qa_thrown_bad"]=bad
   print("HOST_THROWN_ART assets_mismatch=",bad," count=",records.size()," rotations=",records.map(func(r):return r[2]));step=3
  elif step==3 and ack>=1:
   var ok:=int(mission.mission_state.qa_thrown_bad)==0
   get_tree().quit(0 if baseline or ok else 1)
 else:
  var records:Array=mission.mission_state.get("qa_thrown_art",[])
  if step!=1 or records.size()!=4:return
  var art_bad:=0;var angle_bad:=0;var missing:=0
  for record in records:
   var n:Node2D=mission._net_projectiles.get(int(record[0]))
   if not is_instance_valid(n):missing+=1;continue
   var sprite:=n.get_child(0) as Sprite2D
   if sprite.texture.resource_path!=str(record[4]) or not sprite.global_scale.is_equal_approx(record[3]):art_bad+=1
   if absf(angle_difference(sprite.global_rotation,float(record[2])))>.02:angle_bad+=1
  if missing>0:return
  print("CLIENT_THROWN_ART actual_sprites=",records.size()," asset_or_scale_mismatch=",art_bad," rotation_mismatch=",angle_bad)
  var ok:=art_bad==0 and angle_bad==0 and int(mission.mission_state.get("qa_thrown_bad",-1))==0
  step=2;nm.send_client_weapon_action("qa_thrown_art",1)
  await get_tree().create_timer(.6).timeout
  get_tree().quit(0 if baseline or ok else 1)
