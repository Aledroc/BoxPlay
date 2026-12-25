extends Node
## A real unready teammate leaves; remaining ready host may deploy alone.
const PORT:=17983
var host:=true
var capture:=false
var nm:Node
var lobby:LobbyWorld
var screen:LoadoutScreen
var t0:=0
var step:=0
var ping_at:=0
var client_ready:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 for a in OS.get_cmdline_user_args():
  if a=="--client":host=false
  if a=="--capture":capture=true
 nm=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,_value):
  if id=="qa_exit_ready":client_ready=true)
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>105000:push_error("ready exit timeout "+str(step));get_tree().quit(1);return
 if step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;lobby=load("res://world/lobby_world.tscn").instantiate()
  get_tree().root.add_child(lobby);get_tree().current_scene=lobby
  screen=lobby._loadout_screen
 if not host and step==1 and now-ping_at>600:
  ping_at=now;nm.send_client_weapon_action("qa_exit_ready")
 if host and step==1 and client_ready:
  step=2;nm.sync_operation_options([{"name":"ОПЕРАЦИЯ QA","seed":3,"stations":3,"modifiers":[],"difficulty":1,"difficulty_title":"КАПРАЛ"}])
  lobby._selected_operation=0;nm.sync_operation_selection(0);lobby._open_loadout_phase()
 if host and step==2 and screen.visible:
  step=3
  screen._ready_button.pressed.emit()
  assert(nm.operation_ready.get(1,false) and not nm.all_operation_ready() and screen._start_button.disabled)
  nm.start_operation(3,1,{})
  assert(get_tree().current_scene==lobby)
  print("HOST unready teammate blocks deployment")
  if capture:
   await RenderingServer.frame_post_draw
   get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/hd1v2-host-waiting.png")
 if not host and step==1 and is_instance_valid(screen) and screen.visible and bool(screen._roster.get(1,{}).get("ready",false)):
  step=2;nm.disconnect_network()
  print("CLIENT left while unready")
  get_tree().quit(0)
 if host and step==3 and nm.get_connected_peer_count()==0 and nm.all_operation_ready() and not screen._start_button.disabled:
  step=4
  assert(screen._cards[1].status.text=="ПУСТО")
  print("HOST departed slot no longer blocks deployment")
  if capture:
   await RenderingServer.frame_post_draw
   get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/hd1v2-host-ready.png")
   screen._open_stratagem(0);screen._inspect("artillery_105")
   var preview:Control=screen._strategy_preview
   preview.set_process(false)
   for i in 32:
    preview.elapsed=4.8*float(i)/32.;preview.queue_redraw()
    await RenderingServer.frame_post_draw
    var im:=get_viewport().get_texture().get_image()
    var rect:=preview.get_global_rect()
    var stretch:=Vector2(im.get_size())/get_viewport().get_visible_rect().size
    rect=Rect2(rect.position*stretch,rect.size*stretch)
    im.get_region(Rect2i(rect.position.round(),rect.size.round())).save_png("res://scratch/visual-qa/stratagem-loop/%02d.png"%i)
   screen._drawer.hide()
   get_window().size=Vector2i(800,600)
   for i in 3:await RenderingServer.frame_post_draw
   var bounds:=screen._content.get_global_rect()
   assert(bounds.end.x<=screen.size.x+1. and bounds.end.y<=screen.size.y+1.)
   get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/hd1v2-host-small.png")
  screen._start_button.pressed.emit()
 if host and step==4 and get_tree().current_scene is MissionWorld:
  var mission:=get_tree().current_scene as MissionWorld
  var ok:=mission.players.size()==1 and mission.reinforcements_max==5
  print("HOST_SOLO_RESULT players=",mission.players.size()," reserves=",mission.reinforcements_max," ok=",ok)
  get_tree().quit(0 if ok else 1)
