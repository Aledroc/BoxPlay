extends Node
## Real ENet personal editors, duplicate independent cards and fresh
## operation inventory. No item or strategy is used.
const PORT:=18003
const STRATEGY_CARD:="prc25"
const HOST_PRIMARY:="shotgun"
const CLIENT_PRIMARY:="uzi"
var nm:Node
var lobby:LobbyWorld
var mission:MissionWorld
var host:=true
var t0:=0
var step:=0
var ack:=0
var failures:=0
func check(ok:bool,label:String)->void:
 print("CAMP_LAN ", "host" if host else "client"," ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
 call_deferred("open_lobby")
func open_lobby()->void:
 lobby=load("res://world/lobby_world.tscn").instantiate()
 get_tree().root.add_child(lobby);get_tree().current_scene=lobby
func _process(_delta:float)->void:
 if not host and step==5:return
 if Time.get_ticks_msec()-t0>120000:push_error("camp loadout LAN timeout "+str(step));get_tree().quit(1);return
 if step<3 and is_instance_valid(lobby) and lobby.players.size()==2:
  var screen:=lobby._loadout_screen
  if step==0:
   var e:=InputEventKey.new();e.keycode=KEY_L;e.pressed=true;lobby._unhandled_input(e)
   check(screen.visible and screen.camp_mode and not screen._start_button.visible and not screen.is_ready,"personal camp editor via L")
   screen.set_weapon("primary",HOST_PRIMARY if host else CLIENT_PRIMARY)
   screen.set_stratagem(0,STRATEGY_CARD)
   check(screen.current_stratagems[0]==STRATEGY_CARD,"same strategy card can be independently chosen")
   screen._on_ready_pressed()
   step=1
  if host and step==1 and nm.operation_loadouts.has(1) and nm.operation_loadouts.has(2) and nm.operation_stratagems.has(1) and nm.operation_stratagems.has(2) and ack>=1:
   check(str(nm.operation_loadouts[1][0])==HOST_PRIMARY and str(nm.operation_loadouts[2][0])==CLIENT_PRIMARY,"distinct local cards stored by actual peer slot")
   check(STRATEGY_CARD in nm.operation_stratagems[1] and STRATEGY_CARD in nm.operation_stratagems[2],"both accepted same strategy card")
   check(not bool(nm.operation_ready.get(1,true)) and not bool(nm.operation_ready.get(2,true)) and not nm.operation_preparing,"neither applied card triggers ready or preparation")
   var p1:PlayerEntity=lobby.players_by_slot[1];var p2:PlayerEntity=lobby.players_by_slot[2]
   check(WeaponData.resolve_id(p1.active_weapon.weapon_id)==WeaponData.resolve_id(HOST_PRIMARY) and WeaponData.resolve_id(p2.active_weapon.weapon_id)==WeaponData.resolve_id(CLIENT_PRIMARY),"both actual lobby avatars display own selected primary")
   check(p1.active_weapon.ammo==WeaponBase.INFINITE_AMMO and p2.active_weapon.ammo==WeaponBase.INFINITE_AMMO,"both training inventory counts infinite")
   nm.open_loadout_phase(lobby._build_operation_roster());step=2
  elif not host and step==1:
   var p:=lobby._get_local_player()
   if is_instance_valid(p.active_weapon) and WeaponData.resolve_id(p.active_weapon.weapon_id)==WeaponData.resolve_id(CLIENT_PRIMARY):
    check(not screen.visible and not screen.is_ready and p.active_weapon.ammo==WeaponBase.INFINITE_AMMO,"client sees applied own avatar and training count")
    nm.send_client_ping(Vector2(-10000.,1.));step=2
  if step==2 and screen.visible and not screen.camp_mode and nm.operation_preparing:
   check(screen.current_weapons[0]==(HOST_PRIMARY if host else CLIENT_PRIMARY) and screen.current_stratagems[0]==STRATEGY_CARD and not screen.is_ready,"actual preparation opens saved cards, not automatically ready")
   screen._on_ready_pressed();step=3
   return
 if host and step==3 and nm.all_operation_ready():
  step=4;nm.start_operation(777,1,{})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission._end_intro();mission.phase="station"
  var own:=mission._get_local_player()
  var primary:WeaponBase=own.operation_slots.get(1)
  check(own.operation_slots_enabled and is_instance_valid(primary) and WeaponData.resolve_id(primary.weapon_id)==WeaponData.resolve_id(HOST_PRIMARY if host else CLIENT_PRIMARY),"operation created fresh own saved primary card")
  check(primary.max_ammo!=WeaponBase.INFINITE_AMMO and primary.ammo!=WeaponBase.INFINITE_AMMO,"ordinary operation inventory stays finite")
  if not host:
   nm.send_client_ping(Vector2(-10000.,2.));step=5
   await get_tree().create_timer(.6).timeout
   finish()
 if host and step==4 and ack>=2:finish()
func finish()->void:
 print("CAMP_LAN_RESULT host=",host," failures=",failures)
 get_tree().quit(1 if failures else 0)
