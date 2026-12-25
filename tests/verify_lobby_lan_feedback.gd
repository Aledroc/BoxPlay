extends Node
## Real two-process ENet lobby before/after; only the host fires authoritative shots.
const PORT:=17944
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
    if not captured and DisplayServer.get_name()!="headless":captured=true;call_deferred("capture")
  for proj in lobby.projectiles.get_children():
   if proj is BulletProjectile and proj.get_child_count()>0:saw_projectile=true
  for actor in lobby.players:
   if actor.confirmed_shot_pose>0.:pose_slots[actor.player_index]=true
  if phase==3 and now-started>3500:
   print("LOBBY CLIENT first_move_ms=",first_move," sounds=",sounds," confirmed=",confirmed," slots=",slots.keys()," flash_slots=",flashes.keys()," pose_slots=",pose_slots.keys()," projectile=",saw_projectile)
   var pass_test:=first_move>=0 and (DisplayServer.get_name()!="headless" or first_move<150) and sounds==2 and confirmed==2 and slots.has(1) and slots.has(2) and flashes.has(1) and flashes.has(2) and pose_slots.has(1) and pose_slots.has(2) and saw_projectile
   print("PASS CLIENT LOBBY" if pass_test else "FAIL CLIENT LOBBY")
   get_tree().quit(0 if baseline or pass_test else 1)
 else:
  if not shots_sent and now-ready_time>2800:
   shots_sent=true;local.current_aim_direction=Vector2.RIGHT;local.fire_active_weapon()
  if now-ready_time>6500:
   print("LOBBY HOST sounds=",sounds," sent=",shots_sent)
   get_tree().quit(0 if sounds>=2 else 1)

func capture()->void:
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/lobby-client-shot.png")
