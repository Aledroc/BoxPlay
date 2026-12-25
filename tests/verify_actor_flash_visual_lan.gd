extends Node
## Real two-process ENet lobby: graphical client is required for the rendered-frame measurements. Only the host fires authoritative shots.
const PORT:=17989
var role:="host"
var nm:Node
var lobby:LobbyWorld
var local:PlayerEntity
var ready_time:=0
var phase:=0
var started:=0
var first_move:=-1
var initial_pos:Vector2
var slots:Dictionary={}
var sounds:=0
var confirmed:=0
var shots_sent:=false
var baseline:=false
var flashes:Dictionary={}
var saw_projectile:=false
var captured:=false
var pose_slots:Dictionary={}
var aligned_slots:Dictionary={}
var alignment_max:=0.0
var capture_fx:MuzzleFlashEffect
var host_shots:=0
var last_shot_at:=0
var debug_slots:Dictionary={}
func _ready()->void:
 for a in OS.get_cmdline_user_args():
  if a=="--client":role="client"
  if a=="--baseline":baseline=true
 nm=get_node("/root/NetworkManager");nm.auto_launch_world_on_start=false
 get_node("/root/SoundManager").sound_played.connect(func(cue:String,_p:Vector2):
  if cue.contains("Fire"):sounds+=1)
 nm.world_event_received.connect(func(id:String,payload:Dictionary):
  if id=="player_shot":confirmed+=1;slots[int(payload.get("slot",0))]=true)
 if role=="host":assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
 call_deferred("launch_lobby")
 if role=="client":RenderingServer.frame_post_draw.connect(sample_rendered_anchor)
 started=Time.get_ticks_msec()
func launch_lobby()->void:
 lobby=load("res://world/lobby_world.tscn").instantiate();get_tree().root.add_child(lobby);get_tree().current_scene=lobby
func _physics_process(_dt:float)->void:
 if not is_instance_valid(lobby) or not lobby.is_node_ready():return
 var now:=Time.get_ticks_msec()
 if lobby.players.size()<2 and ready_time==0:
  if now-started>15000:print("FAIL waiting for two lobby players");get_tree().quit(1)
  return
 if ready_time==0:
  ready_time=now;local=lobby._get_local_player();print(role," lobby slot=",local.player_index)
 if now-ready_time<2000:return
 if role=="client":
  if phase==0:
   phase=1;initial_pos=local.global_position;Input.action_press("p1_move_right");started=now
  if phase==1:
   if first_move<0 and local.global_position.distance_to(initial_pos)>.3:first_move=now-started
   if now-started>300:
    Input.action_release("p1_move_right");Input.action_press("p1_fire");phase=2
  if phase==2 and now-started>750:
   Input.action_release("p1_fire");phase=3
  for fx in lobby.get_children():
   if fx is MuzzleFlashEffect:
    var slot:=int(fx.get_meta("net_shot_slot",0));flashes[slot]=true
    if not debug_slots.has(slot):
     debug_slots[slot]=true
     print("CLIENT FX slot=",slot," attached=",fx._actor_aligned," tip=",fx._actor_tip_valid," id=",fx._actor_weapon_id," elapsed=",fx._elapsed)

  for proj in lobby.projectiles.get_children():
   if proj is BulletProjectile and proj.get_child_count()>0:saw_projectile=true
  for actor in lobby.players:
   if actor.confirmed_shot_pose>0.:pose_slots[actor.player_index]=true
  if phase==3 and now-started>5000:
   print("LOBBY CLIENT first_move_ms=",first_move," sounds=",sounds," confirmed=",confirmed," slots=",slots.keys()," flash_slots=",flashes.keys()," pose_slots=",pose_slots.keys()," projectile=",saw_projectile," aligned=",aligned_slots.keys()," max_error=",alignment_max)
   var pass_test:=first_move>=0 and (DisplayServer.get_name()!="headless" or first_move<150) and sounds>=2 and confirmed>=2 and slots.has(1) and slots.has(2) and flashes.has(1) and flashes.has(2) and pose_slots.has(1) and pose_slots.has(2) and saw_projectile and aligned_slots.has(1) and aligned_slots.has(2)
   print("PASS CLIENT LOBBY" if pass_test else "FAIL CLIENT LOBBY")
   get_tree().quit(0 if baseline or pass_test else 1)
 else:
  if host_shots<3 and now-ready_time>2700 and now-last_shot_at>550:
   last_shot_at=now;shots_sent=true;local.current_aim_direction=Vector2.RIGHT
   if local.fire_active_weapon():host_shots+=1
  if now-ready_time>8500:
   print("LOBBY HOST sounds=",sounds," sent=",shots_sent)
   get_tree().quit(0 if sounds>=2 else 1)

# Inspect the actual displayed frame, not the preceding physics step when
# a moving actor can already be at a new position before its visual pose runs.
func sample_rendered_anchor()->void:
 if not is_instance_valid(lobby):return
 for node in lobby.get_children():
  if not node is MuzzleFlashEffect:continue
  var fx:=node as MuzzleFlashEffect
  if not fx._actor_aligned or not fx._actor_tip_valid or fx._core_finished:continue
  var slot:=int(fx.get_meta("net_shot_slot",0))
  var operative:PlayerEntity=null
  for p in lobby.players:
   if is_instance_valid(p) and p.player_index==slot:operative=p;break
  if not is_instance_valid(operative):continue
  var pose:Dictionary=operative.visual_root.drawn_weapon_flash_pose(fx._actor_weapon_id)
  if pose.is_empty():continue
  var err:float=fx.global_position.distance_to(Vector2(pose.position))
  alignment_max=maxf(alignment_max,err)
  if err<1.0:
   aligned_slots[slot]=true
   if not captured and DisplayServer.get_name()!="headless" and slot==local.player_index:
    captured=true
    var im:=get_viewport().get_texture().get_image()
    im.save_png("res://scratch/visual-qa/actor-flash-lan.png")
    var stretch:=Vector2(im.get_size())/get_viewport().get_visible_rect().size
    var center:=operative.get_global_transform_with_canvas().origin*stretch
    var bounds:=Rect2i((center-Vector2(70,80)).round(),Vector2i(140,126))
    bounds=bounds.intersection(Rect2i(Vector2i.ZERO,im.get_size()))
    var close:=im.get_region(bounds)
    close.resize(close.get_width()*4,close.get_height()*4,Image.INTERPOLATE_NEAREST)
    close.save_png("res://scratch/visual-qa/actor-flash-lan-detail.png")
