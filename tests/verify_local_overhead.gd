extends Node
## Focused presentation check. No attack, damage or equipment actions.
const LOBBY:=preload("res://world/lobby_world.tscn")
const MISSION:=preload("res://world/missions/mission_world.tscn")
var n:=0
var bad:=0

func ck(ok:bool,label:String)->void:
	n+=1;print("SELF_OVERHEAD ",label," = ",ok)
	if not ok:bad+=1

func _ready()->void:call_deferred("run")
func frames()->void:
	for i in 5:await get_tree().process_frame

func hidden(p:PlayerEntity)->bool:
	return p.is_local_view_avatar() and not p.name_label.visible and not p.color_indicator.visible and p.name_label.text==p.player_name

func remote_visible(p:PlayerEntity)->bool:
	return not p.is_local_view_avatar() and p.name_label.visible and p.color_indicator.visible and p.name_label.text==p.player_name

func run()->void:
	var vp:=SubViewport.new();vp.size=Vector2i(800,600);add_child(vp)
	var lobby:=LOBBY.instantiate() as LobbyWorld;vp.add_child(lobby);await frames()
	lobby.set_process(false);lobby.set_physics_process(false)
	var local:=lobby._get_local_player()
	ck(hidden(local),"solo camp self has neither nickname nor colored stripe")
	local.health=67.;local._update_name_label()
	ck(hidden(local) and local.health==67.,"profile/health unchanged by visual policy")
	local.set_airlift_visual(local.global_position,Vector2(0,-40),Vector2.DOWN,true)
	local.finish_airlift()
	ck(hidden(local) and local.health==67.,"airlift end cannot restore local overhead")
	local.resurrect(64.,local.global_position)
	ck(hidden(local) and local.health==local.max_health,"camp resurrection preserves self visibility and existing camp heal")
	vp.queue_free();await frames()

	var world_vp:=SubViewport.new();world_vp.size=Vector2i(1280,720);add_child(world_vp)
	var mission:=MISSION.instantiate() as MissionWorld
	mission.mission_seed=777;world_vp.add_child(mission);await frames()
	mission.set_process(false);mission.set_physics_process(false);mission._end_intro();mission.phase="station"
	var own:=mission._get_local_player()
	ck(hidden(own),"solo operation self label and marker hidden")
	var remote:=mission._spawn_player_for_slot(2)
	remote.player_name="QA-OTHER"
	await frames()
	ck(remote_visible(remote),"other avatar still exposes correct nickname and color")
	# Preserve the legacy overhead data API even when its local view
	# is suppressed. Test only UI values using synthetic health input.
	mission.hud.use_command_surface=false
	mission.hud.set_2player_mode(true)
	own.health=63.;remote.health=71.
	mission.hud._update_overhead_players()
	ck(not mission.hud.p1_health_container.visible and mission.hud.p2_health_container.visible,"classic HP only hidden for self")
	ck(is_equal_approx(mission.hud.p1_health_bar.value,63.) and is_equal_approx(mission.hud.p2_health_bar.value,71.),"underlying HP widget values kept")
	mission.hud._sync_p1_tactical_hud()
	ck(is_equal_approx(mission.hud.operation_health_bar.value,63.) and mission.hud.operation_health_label.text=="HP 63","local HUD health display retains actual value")
	remote.set_airlift_visual(remote.global_position,Vector2(0,-35),Vector2.DOWN,true)
	ck(not remote.name_label.visible and not remote.color_indicator.visible,"other avatar's existing airlift hide maintained")
	remote.finish_airlift()
	ck(remote_visible(remote),"other nickname and marker restored after landing")
	own.resurrect(64.,own.global_position)
	ck(hidden(own) and own.health==64.,"mission resurrection retains actual HP and hidden self")
	own.reset_state(own.global_position)
	ck(hidden(own) and own.health==own.max_health,"ordinary reset never reveals self's overhead")
	mission.hud.use_command_surface=true;mission.hud._update_overhead_players()
	ck(not mission.hud.p1_health_container.visible and not mission.hud.p2_health_container.visible and remote_visible(remote),"operation's prior command HUD policy unchanged; other name still visible")
	world_vp.queue_free();await frames()
	print("SELF_OVERHEAD_RESULT ",n-bad,"/",n)
	get_tree().quit(1 if bad else 0)
