extends Node
## Two real peers enter the real lobby and select their OWN equipment,
## persist a favorite, confirm, then verify the actual mission's gear and
## personal upgrade level. Use separate XDG_DATA_HOME per test process.
const PORT:=17971
var role:="host"
var capture:=false
var nm:Node
var sd:Node
var lobby:LobbyWorld
var screen:LoadoutScreen
var mission:MissionWorld
var started:=0
var stage:=0
var ready_flag:=false
var last_ready_send:=0
var host_checked:=false
var preset_ok:=false
var local_choice:Array[String]=[]
var local_strats:Array[String]=[]
var peer_data_ok:=false
var finished_at:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 for a in OS.get_cmdline_user_args():
  if a=="--client":role="client"
  elif a=="--capture":capture=true
 nm=get_node("/root/NetworkManager");sd=get_node("/root/SaveData")
 get_tree().current_scene=null
 sd.progress["rank"]=8;sd.progress["xp"]=3850
 sd.set_upgrade_level("pistol",1 if role=="host" else 2,false)
 sd.set_upgrade_level("artillery_105",0 if role=="host" else 1,false)
 sd.save_data()
 nm.client_weapon_action_received.connect(func(_peer,id,_value):
  if id=="qa_hd1_ready":ready_flag=true
  elif id=="qa_hd1_done":finished_at=Time.get_ticks_msec())
 started=Time.get_ticks_msec()
 if role=="host":assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-started>85000:push_error("HD1 loadout timeout stage=%d"%stage);get_tree().quit(1);return
 if stage==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  stage=1
  lobby=load("res://world/lobby_world.tscn").instantiate() as LobbyWorld
  get_tree().root.add_child(lobby);get_tree().current_scene=lobby
  screen=lobby._loadout_screen;print(role," actual lobby ready slot=",nm.get_local_player_index())
 if role=="client" and stage==1 and now-last_ready_send>700:
  last_ready_send=now;nm.send_client_weapon_action("qa_hd1_ready")
 if role=="host" and stage==1 and ready_flag:
  stage=2
  nm.sync_operation_options([{"name":"ОПЕРАЦИЯ QA","seed":3,"stations":3,"modifiers":[],"difficulty":1,"difficulty_title":"КАПРАЛ"}])
  lobby._selected_operation=0;nm.sync_operation_selection(0);lobby._open_loadout_phase()
 if is_instance_valid(screen) and screen.visible and stage in [1,2]:
  stage=3
  var slot:int=nm.get_local_player_index()
  screen.select_preset(2 if role=="host" else 1)
  screen.set_weapon("primary","uzi" if role=="host" else "m16a1")
  screen.set_weapon("secondary","pistol")
  screen.set_weapon("grenade","grenade")
  screen.set_stratagem(0,"turret_m60" if role=="host" else "artillery_105")
  screen.save_preset()
  local_choice=screen.get_weapon_loadout();local_strats=screen.current_stratagems.duplicate()
  sd.load_data()
  var saved:Dictionary=sd.loadout_presets[screen.current_preset]
  preset_ok=saved.weapons==local_choice and saved.stratagems==local_strats and sd.selected_loadout_preset==screen.current_preset
  print(role," local saved=",preset_ok," weapons=",local_choice," strats=",local_strats," preset=",screen.current_preset)
  if not preset_ok:get_tree().quit(1);return
 if role=="client" and stage==3 and is_instance_valid(screen):
  var entry:Dictionary=screen._roster.get(1,{})
  if entry.get("weapons",[])==["uzi","pistol","grenade"]:
   peer_data_ok=true;stage=4
   if capture:
    for i in 2:await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/loadout-hd1-real-lan.png")
    screen._open_weapon(0)
    for i in 2:await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/loadout-hd1-real-weapon.png")
    screen._open_stratagem(0)
    for i in 2:await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/loadout-hd1-real-stratagem.png")
    screen._drawer.hide()
    get_window().size=Vector2i(800,600)
    for i in 3:await RenderingServer.frame_post_draw
    var bounds:=screen._content.get_global_rect()
    print("CLIENT small-window content=",bounds," viewport=",screen.get_viewport_rect().size)
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/loadout-hd1-real-small.png")
    get_window().size=Vector2i(1280,720)
   # The forged choice for slot 1 must not mutate the host's card.
   nm.rpc_loadout_ready.rpc_id(1,1,false,["shotgun"],["b52"],{"rank":25,"upgrades":{"pistol":4}})
   screen._ready_button.pressed.emit()
 if role=="host" and stage==3 and bool(nm.operation_ready.get(2,false)):
  var second:Array=nm.operation_loadouts.get(2,[])
  var second_strats:Array=nm.operation_stratagems.get(2,[])
  host_checked=second==["m16a1","pistol","grenade"] and second_strats.size()==4 and second_strats[0]=="artillery_105" and nm.operation_loadouts.get(1,[])==local_choice and nm.get_operation_upgrade_levels(2).get("pistol",0)==2 and nm.get_operation_upgrade_levels(1).get("pistol",0)==1
  peer_data_ok=screen._roster.get(2,{}).get("weapons",[])==second
  print("HOST accepted slot2 ",second," / ",second_strats," local unchanged ",nm.operation_loadouts.get(1,[])," roster_match=",peer_data_ok," profile_match=",host_checked)
  if not host_checked or not peer_data_ok:get_tree().quit(1);return
  # Host cannot start while its own card is unready, even by bypassing the button.
  nm.start_operation(3,1,{1:["barrel"],2:["rocket"]})
  assert(get_tree().current_scene==lobby and screen._start_button.disabled)
  stage=4;screen._ready_button.pressed.emit()
 if role=="host" and stage==4 and is_instance_valid(screen) and screen.visible and not screen._start_button.disabled:
  screen._start_button.pressed.emit()
 if stage>=4 and not is_instance_valid(mission) and get_tree().current_scene is MissionWorld:
  mission=get_tree().current_scene as MissionWorld;mission.set_process(false)
  var local:=mission._get_local_player()
  var p1:=mission._get_player_by_index(1)
  var p2:=mission._get_player_by_index(2)
  var w1:=find_weapon(p1,"pistol");var w2:=find_weapon(p2,"pistol")
  var own_ok:=is_instance_valid(local.active_weapon) and local.active_weapon.weapon_id==str(local_choice[0])
  var stats_ok:=is_instance_valid(w1) and is_instance_valid(w2) and is_equal_approx(w1.damage,24.) and is_equal_approx(w2.damage,30.)
  var ctr_ok:=true
  if role=="host":
   var controller:=mission._remote_stratagem_controller(2)
   ctr_ok=controller.slots.has("artillery_105") and is_equal_approx(float(controller._armory_modifiers("artillery_105").delay_mult),.8)
  else:ctr_ok=mission.stratagem_controller.slots.has("artillery_105") and is_equal_approx(float(mission.stratagem_controller._armory_modifiers("artillery_105").delay_mult),.8)
  var ok:=preset_ok and peer_data_ok and own_ok and stats_ok and ctr_ok
  print(role," MISSION_RESULT local_slot=",local.player_index," primary=",local.active_weapon.weapon_id," p1_pistol=",w1.damage if w1 else -1," p2_pistol=",w2.damage if w2 else -1," personal_upgrade=",stats_ok," stratagem_upgrade=",ctr_ok," ok=",ok)
  if role=="client":
   nm.send_client_weapon_action("qa_hd1_done");get_tree().quit(0 if ok else 1)
  else:
   if not ok:get_tree().quit(1);return
   stage=5;mission.set_meta("qa_pass",true)
 if role=="host" and stage==5 and finished_at>0 and now-finished_at>400:get_tree().quit(0)
func find_weapon(player:PlayerEntity,id:String)->WeaponBase:
 for weapon in player.weapons:
  if weapon.weapon_id==id:return weapon
 return null
