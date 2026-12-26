extends Node2D
const Lobby=preload("res://world/lobby_world.tscn")
const DATA=preload("res://scripts/camp_npc_data.gd")
var errors:=0
func ck(ok:bool,label:String)->void:
 if not ok:errors+=1;printerr("FAIL ",label)
func _ready()->void:call_deferred("run")
func run()->void:
 var lobby:=Lobby.instantiate() as LobbyWorld;add_child(lobby);await get_tree().process_frame
 var room:=lobby.current_room as LobbyVietnamRoom;var p:=lobby._get_local_player()
 ck(is_instance_valid(room) and is_instance_valid(p),"lobby and player ready")
 ck(room.camp_npcs.size()==3,"all three native outdoor NPCs present")
 var visited:Dictionary={};var queue:Array[Vector2i]=[];var step:=8.;var start:=Vector2i((p.global_position/step).round());queue.append(start);visited[start]=true
 var cursor:=0
 while cursor<queue.size():
  var at:=queue[cursor];cursor+=1
  for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
   var next:Vector2i=at+d
   if visited.has(next):continue
   var x:=Vector2(next)*step
   if room.get_playable_bounds().has_point(x) and room.is_point_clear_of_walls(x,12.5):visited[next]=true;queue.append(next)
 var count:=SaveData.get_oyster_mugs_used();var posed=[]
 for id in DATA.ACTORS:
  if not room.camp_npcs.has(id):continue
  var npc:Node2D=room.camp_npcs[id];var rig:Node2D=npc.rig
  ck(rig.part_count()==15,id+" complete rig")
  ck(rig._skin==id,id+" distinct atlas")
  var probe=preload("res://world/rooms/blue_oyster_npc_rig.gd").new();add_child(probe)
  ck(probe.configure_social(id),id+" independent directional rig")
  for d in 8:
   probe._set_direction(d)
   ck(probe.part_count()==15,id+" octant "+str(d)+" body present")
   for part in ["head","torso"]:
    var tex:AtlasTexture=probe.get_part(part).texture
    ck(tex!=null and Rect2(Vector2.ZERO,tex.atlas.get_size()).encloses(tex.region),id+" octant "+str(d)+" "+part+" in atlas")
  probe.queue_free()
  var previous:float=rig._bones["hand_right"].rotation
  npc._process(.63);ck(absf(rig._bones["hand_right"].rotation-previous)>.001,id+" living hand motion")
  ck(npc._item.get_parent()==rig._bones["hand_right"],id+" held prop anchored")
  if DATA.ACTORS[id].seated:
   ck(float(npc.seated_measurement.pelvis_error)<1.,id+" bench seat contact")
   for e in npc.seated_measurement.sole_errors:ck(float(e)<1.5,id+" seated foot contact")
   var face:Vector2=npc.seated_measurement.facing
   var fire:Vector2=room.get_node("Campfire").global_position
   ck(face.dot((fire-npc.global_position).normalized())>.92,id+" both knees aligned toward campfire, across bench")
  var spot:=Vector2(INF,INF)
  for cell in visited:
   var candidate:=Vector2(cell)*step
   if room.near_camp_npc(candidate)!=id:continue
   p.accept_lobby_portal_position(candidate);lobby._update_active_zone()
   if lobby._active_zone_id=="camp_npc:"+id:spot=candidate;break
  ck(spot.is_finite(),id+" physically reachable E interaction")
  if not spot.is_finite():continue
  var event:=InputEventKey.new();event.pressed=true;event.keycode=KEY_E;event.physical_keycode=KEY_E
  lobby._unhandled_input(event);var scene:=lobby._oyster.hub._tavern
  ck(scene.visible and scene.mode=="camp" and scene.npc_id==id,id+" actual E opens outdoor cinematic")
  ck(p.input_locked and scene._npc_portrait._skin==id,id+" local input lock and matching native portrait")
  ck(not scene._drink_btn.visible and scene._lines.size()==3,id+" no tavern drink prompt")
  var portrait_parts:Array=record_parts(scene._npc_portrait,scene._npc_portrait.global_transform.affine_inverse())
  while scene.visible:scene._advance()
  lobby._sync_local_player_input_lock()
  ck(not p.input_locked and SaveData.get_oyster_mugs_used()==count,id+" closes without affecting beer allowance")
  # Record the exact imported rig transforms for a static native-asset proof.
  var parts:Array=record_parts(rig,Transform2D(0.,-npc.global_position))
  var item_tr:Transform2D=npc._item.global_transform
  posed.append({"id":id,"position":[npc.position.x,npc.position.y],"direction":npc._direction,"parts":parts,"portrait_parts":portrait_parts,"item_transform":[item_tr.x.x,item_tr.x.y,item_tr.y.x,item_tr.y.y,item_tr.origin.x-npc.global_position.x,item_tr.origin.y-npc.global_position.y]})
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--pose-record="):var f:=FileAccess.open(arg.trim_prefix("--pose-record="),FileAccess.WRITE);f.store_string(JSON.stringify(posed))
 print("CAMP_NPC_RESULT actors=",room.camp_npcs.size()," reachable_cells=",visited.size()," failures=",errors)
 get_tree().quit(1 if errors else 0)

func record_parts(rig:Node2D,relative:Transform2D)->Array:
 var parts=[]
 for part in rig._parts:
  var sprite:Sprite2D=rig._parts[part]
  if not sprite.visible or not sprite.texture is AtlasTexture:continue
  var atlas:AtlasTexture=sprite.texture;var tr:=relative*sprite.global_transform
  parts.append({"part":part,"region":[atlas.region.position.x,atlas.region.position.y,atlas.region.size.x,atlas.region.size.y],"transform":[tr.x.x,tr.x.y,tr.y.x,tr.y.y,tr.origin.x,tr.origin.y],"offset":[sprite.offset.x,sprite.offset.y],"centered":sprite.centered,"z":sprite.z_index})
 return parts
