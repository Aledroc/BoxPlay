class_name MissionWorld
extends WorldScene

## One operation: the squad lands on the left end of a long jungle strip,
## walks to the right through a series of tasks and is picked up by the
## helicopter at the far end. Every task, every modifier and the whole route
## are rolled from the seed of the run, so no two runs are the same.

const STRIP_ROOM_SCENE: PackedScene = preload("res://world/missions/mission_strip_room.tscn")
const HUD_SCENE: PackedScene = preload("res://world/missions/mission_hud.tscn")
const SpawnDirectorScript = preload("res://world/missions/spawn_director.gd")
const MISSION_LAUNCH_TRACE:=preload("res://world/missions/mission_launch_trace.gd")

const ZOMBIE_SCENE: PackedScene = preload("res://entities/zombie.tscn")
const RUNNER_SCENE: PackedScene = preload("res://entities/runner.tscn")
const SCREAMER_SCENE: PackedScene = preload("res://entities/screamer.tscn")
const SPITTER_SCENE: PackedScene = preload("res://entities/spitter.tscn")
const SWAMPER_SCENE: PackedScene = preload("res://entities/swamper.tscn")
const BOMBER_SCENE: PackedScene = preload("res://entities/bomber.tscn")
const TANK_SCENE: PackedScene = preload("res://entities/tank.tscn")
const QUEEN_SCENE: PackedScene = preload("res://entities/queen.tscn")
const DEVIL_SCENE: PackedScene = preload("res://entities/devil.tscn")
const BARREL_SCENE: PackedScene = preload("res://objects/barrel.tscn")
const MINE_SCENE: PackedScene = preload("res://objects/mine.tscn")
const PICKUP_SCENE: PackedScene = preload("res://objects/supply_pickup.tscn")
const EXPLOSION_SCENE: PackedScene = preload("res://effects/explosion_fx.tscn")
const MODIFIER_ZONE_VISUAL:=preload("res://effects/modifier_zone_visual.gd")
const REINFORCEMENT_FLIGHT_VISUAL:=preload("res://world/missions/reinforcement_airlift_visual.gd")
const HELI_ROTOR_VISUAL:=preload("res://assets/missions/heli_rotor_visual.gd")
const HELI_VIEWS:=preload("res://assets/missions/heli_views.gd")
const AIRLIFT_WIND_VISUAL:=preload("res://world/missions/airlift_wind_visual.gd")

const TEX_HELICOPTER: Texture2D = preload("res://assets/missions/op_helicopter.png")
const ESCORT_JEEP := preload("res://world/missions/escort_jeep.gd")
const TEX_FLAG: Texture2D = preload("res://assets/missions/banner.svg")
# Separate authored views keep the game's isometric projection intact.
const TEX_ARTILLERY_VIEWS:Array[Texture2D]=[
	preload("res://assets/missions/props/prop_artillery.png"),
	preload("res://assets/missions/props/prop_artillery_left.png"),
	preload("res://assets/missions/props/prop_artillery_front.png"),
	preload("res://assets/missions/props/prop_artillery_away.png"),
]
const TEX_SAMPLES: Texture2D = preload("res://assets/missions/op_samples.png")
const OUTLINE_SHADER: Shader = preload("res://assets/lobby/prop_outline.gdshader")
const TEX_LOBBY_ATLAS: Texture2D = preload("res://assets/lobby/vn12_atlas.png")
const RADIO_REGION := Rect2(209.0, 730.0, 253.0, 321.0)
const RADIO_WIDTH := 60.0

# 1024px textures replace 2048px originals; double scale keeps world sizes unchanged.
const HELI_SCALE := HELI_VIEWS.SCALE
const PROP_SCALE := 0.15
const LANDING_TIME := 5.8
const INSERTION_ROPE:=preload("res://world/missions/insertion_rope.gd")
const INTRO_APPROACH:=1.55
const INTRO_DESCENT:=1.65
const INTRO_STAGGER:=.32
const INTRO_HOVER:=144.
const INTRO_FEET:Array[Vector2]=[Vector2(-42,52),Vector2(42,52),Vector2(-27,-58),Vector2(27,-58)]
const STATION_TRIGGER := 165.0
## From this distance the squad gets the description of the task.
const STATION_HINT := 420.0

const EXTRACTION_RADIUS := 95.0
const EXTRACTION_HOLD_RADIUS:=140.0
const EXTRACTION_TOUCHDOWN_THRESHOLD:=3.0
const OPERATION_TIME_LIMIT := 2400.0
const RECALL_EXTRACTION_DURATION := 120.0

## Set by whoever starts the run, before the scene enters the tree.
var mission_seed: int = 0
var _soviet_air_timer:=95.
var _soviet_alarm_timer:=0.
func is_soviet_operation()->bool:return str(plan.get("faction","infected"))==SovietFaction.SOVIET
func is_vietnam_operation()->bool:return str(plan.get("faction","infected"))==VietnamFaction.ID
var late_join_loading:=false
var _limb_spawn_serial:int=0
var difficulty_index: int = 0
var local_loadout: Array = ["pistol", "shotgun", "barrel", "grenade"]
var local_stratagems: Array[String] = []

var mission_name: String = "ОПЕРАЦИЯ"
var plan: Dictionary = {}
var strict_operation_slots:=false
const SQUAD_PREPARATION:=preload("res://scripts/squad_preparation.gd")
var squad_support_ids:Array[String]=[]
var _squad_prep_announced:=false
var objectives: Array[MissionObjective] = []
const SIDE_JOB:=preload("res://world/missions/mission_side_objective.gd")
const SIDE_MIA:=preload("res://world/missions/mission_side_mia.gd")
const SIDE_TRANSCRIPT:=preload("res://world/missions/mission_side_transcript.gd")
const SIDE_FIELD:=preload("res://world/missions/mission_side_field.gd")
const SIDE_CAMP:=preload("res://world/missions/mission_side_camp.gd")
const SIDE_MEDICAL:=preload("res://world/missions/mission_side_medical.gd")
const SIDE_WAYPOST:=preload("res://world/missions/mission_side_waypost.gd")
const SIDE_POSTAL:=preload("res://world/missions/mission_side_postal.gd")
const SIDE_DELTA_DRYING:=preload("res://world/missions/mission_side_delta_drying.gd")
var side_jobs:Array[RefCounted]=[]
# Local map knowledge; no changes to the existing peer packets.
const SIDE_INTEL_GRID:=360.0
const SIDE_INTEL_AREA:=420.0
const SIDE_INTEL_DISCOVERY:=460.0
const SIDE_INTEL_SURVEY:=1500.0
var _side_intel_known:Dictionary={}
var _side_intel_areas:Dictionary={}
var _side_intel_surveyed_posts:Dictionary={}
var phase: String = "landing"
var station_index: int = -1
# Only a suggested first approach. The first actual started goal clears
# the preference and existing focus logic takes over.
var preferred_landing_site:=0
var _landing_site_fallback:=false
var preferred_first_station: int = -1
var _preferred_focus_pending:=false

var _landing_timer: float = 0.0
var _intro_elapsed:=0.
var _intro_started:=false
var _intro_slots:Array[int]=[]
var _intro_spots:Dictionary={}
var _intro_done_mask:=0
var _intro_rope_root:Node2D
var _intro_ropes:Dictionary={}
var _intro_host_time:=0.
var _intro_host_mask:=0
var _intro_ready_slots:Dictionary={}
var _intro_ready_retry:=.3
var _intro_wait_time:=0.
var _airlift_audio:Node
var _mission_cue_audio:Node
var _airlift_wind:Node2D
var _airlift_wind_amount:=0.
var _intro_heading:=3
var _intro_camera_active:=false
var _intro_camera_zoom:=Vector2.ONE
var _intro_bars:CanvasLayer
var _intro_top:ColorRect
var _intro_bottom:ColorRect
var _intro_weight:=0.
var _intro_hud_alpha:=0.
var _heli: Sprite2D = null
var _heli_target: Vector2 = Vector2.ZERO
var extraction_state: String = "idle"
var _extract_terminal:Node2D
var _extract_terminal_prompt:Label
var _reserve_extract_terminal:Node2D
var _reserve_extract_prompt:Label
var _reserve_extract_checked:=false
var _reserve_extract_selected:=false
const EXTRACT_TERMINAL_RADIUS:=44.
var extraction_timer: float = 0.0
var extraction_hold_duration: float = 120.0
var extraction_depart_duration: float = 30.0
var operation_time_remaining: float = OPERATION_TIME_LIMIT
var command_recall_triggered: bool = false
var _extraction_wave_timer: float = 0.0
var _extraction_hold_interrupted:=false
var _hud: MissionHud = null
var field_terminals_enabled:=true
var _field_terminal:Control
var _field_terminal_obj:RefCounted
var _field_terminal_actor:PlayerEntity
var _field_terminal_key:=""
var _dispatch_prompt:Label
var _delta_close_prompt:Label
var _rescue_prompt:Label
var _search_prompt:Label
const FIELD_TERMINAL_PANEL=preload("res://ui/field_terminal_panel.gd")
var _markers: Node2D = null
var _overlay: ColorRect = null
var _active_modifiers: Array[String] = []
var _active_modifier_ids: Array[String] = []
var _seen_modifier_reveals: Dictionary = {}
var station_modifier_states: Array[Dictionary] = []
var earned_modifier_xp_bonus: float = 0.0
var earned_modifier_samples: int = 0
var _chemical_clouds: Array[Dictionary] = []
var _dry_fires: Array[Dictionary] = []
var _fever_tick_timer: float = 30.0
var _dry_fire_timer: float = 12.0
var _status_timer: float = 0.0
var _ambient_spawn_timer: float = 2.0
var _wave_queue: Array[Dictionary] = []
var _wave_queue_timer: float = 0.0
var patrol_groups_spawned: int = 0
var _pending_alarm_waves: Array[Dictionary] = []
var alarm_waves_triggered: int = 0
var spawn_director = null
var hazards: MissionHazards = null
var stratagem_controller: StratagemController = null
var _finished: bool = false
## The colour the overlay of the station fades to.
var _target_tint: Color = Color(0, 0, 0, 0)
## The rightmost place the screen of the operation ever reached.
var _camera_floor: float = 0.0
var _minimap_timer: float = 0.0
var landing_pos: Vector2 = Vector2(560.0, 560.0)
var extract_pos: Vector2 = Vector2(3040.0, 3040.0)
var _trophies: Array[TrophyPickup] = []
var _trophy_ground_ready:=false
var _field_stashes:Array[SupplyPickup]=[]
var _field_stashes_spawned:=false
var _field_stashes_ready:=false
var _crew_logistics_delivered:=false
var _field_stash_prompt:Label
var _shared_supply_prompt:Label
var _aid_sessions:Dictionary={}
var _aid_prompt:Label
const FIELD_PACK_MANAGER=preload("res://world/missions/field_pack_manager.gd")
var field_packs:Node2D
const FIELD_DEVICE_MANAGER=preload("res://world/missions/field_device_manager.gd")
var field_devices:Node2D
const STRETCHER_MANAGER=preload("res://world/missions/field_stretcher_manager.gd")
var field_stretchers:Node2D
const RELAY_MANAGER=preload("res://world/missions/field_relay_manager.gd")
var field_relays:Node2D
const CROSSING_MANAGER=preload("res://world/missions/field_crossing_manager.gd")
var field_crossings:Node2D
const SIGNAL_MIST_MANAGER=preload("res://world/missions/field_signal_mist_manager.gd")
var field_signal_mists:Node2D
const MEDICAL_TRANSPORT_MANAGER=preload("res://world/missions/field_medical_transport.gd")
var field_medical_transport:Node2D
var shared_focus_ready:=0.
var shared_focus_cooldown:=0.
var coop_actions:int=0
var coop_action_counts:Dictionary={}
var _coop_unique:Dictionary={}
const COOP_KINDS:Array[String]=["aid","supply","repair","survey","cargo","shield","route","rescue","support"]
const ALLY_AID_DURATION:=1.5
const ALLY_AID_RADIUS:=32.
var _trophy_drop_serial:=0
var extracted_trophies: Dictionary = {"dogtag": 0, "intel": 0, "blackbox": 0}
var _evacuated_slots:Array[int]=[]
var _mission_elapsed: float = 0.0
var _mission_deaths: int = 0
var reinforcements_max: int = 20
var reinforcements_left: int = 20
const REINFORCEMENT_REGEN_SECONDS:=120.0
var reinforcements_regen_remaining:=0.0
var _auto_reinforce_timer: float = 0.0
var _remote_stratagem_controllers:Dictionary={}
var _escort_hold_until:Dictionary={}
var _escort_hold_sent:=false
var _escort_hold_sent_at:=0
var _reinforcement_initialized:bool=false
var _reinforcement_flight:Dictionary={}
var _reinforcement_visual:Node2D
var _reinforcement_flight_serial:=0
var _reinforcement_host_age:=0.
var active_pings: Array[Dictionary] = []
const QUICK_RADIO_WHEEL:=preload("res://ui/quick_radio_wheel.gd")
const QUICK_RADIO_HOLD:=.26
var _quick_radio_wheel:Control
var _quick_radio_held:=false
var _quick_radio_elapsed:=0.
var _quick_radio_screen:=Vector2.ZERO
var _quick_radio_world:=Vector2.ZERO
var _quick_radio_last:Dictionary={}
var _radio_requests:Dictionary={}
var _ping_layer: Node2D = null


var _day_elapsed: float = 0.0
var _day_host_phase_seen:=false
var _alarm_notice_cooldown: float = 0.0
var _wave_notice_cooldown: float = 0.0

var _replica_jeeps := {}
var _hazard_layout_reply_at:Dictionary={}
var _active_obj_modes: Dictionary = {}
var _network_props_cache: Array[Node] = []
var _network_props_last_count: int = -1
var _network_props_cache_ms: int = -1000
var _enemies_cache: Array[Node2D] = []
var _enemies_cache_frame: int = -1
var _enemies_cache_child_count: int = -1
var _walkable_query: PhysicsShapeQueryParameters2D = null
var _walkable_circle: CircleShape2D = null
var _station_mod_tick_timer: float = 0.0


func _on_jeep_action(peer_id: int, action: String, _value: int) -> void:
	if not _is_lan_host():
		return
	var nm := get_node("/root/NetworkManager")
	if action=="intro_ready":
		var slot:=int(nm.get_peer_slot(peer_id))
		if phase=="landing" and slot>1 and is_instance_valid(_get_player_by_index(slot)):_intro_ready_slots[slot]=true
		return
	if action=="hazard_layout":
		var now:=Time.get_ticks_msec()
		if is_instance_valid(hazards) and now-int(_hazard_layout_reply_at.get(peer_id,-10000))>1500:
			_hazard_layout_reply_at[peer_id]=now
			nm.send_world_event("hazard_layout",{"layout":hazards.base_layout()})
		return
	var actor := _get_player_by_index(nm.get_peer_slot(peer_id))
	if action=="shared_supply":
		_request_shared_supply(actor,_value==1)
		return
	if action=="field_medical_transport":
		if is_instance_valid(field_medical_transport):field_medical_transport.interact(actor,_value==1)
		return
	if action=="rescue_claim":
		_claim_nearest_rescue(actor)
		return
	if action=="delta_close_marker":
		var marker:Variant=_net_objects.get(_value)
		if marker is DeltaTrapEffect:_perform_delta_close(actor,marker)
		return
	if action=="medical_search":
		_perform_medical_search(actor,_value)
		return
	if action=="medical_stock":
		_perform_medical_stock(actor,_value)
		return
	if action=="archive_record":
		_perform_archive_action(actor,_value)
		return
	if action=="rescue_prepare":
		_perform_rescue_prepare(actor,_value)
		return
	if action=="capture_prepare":
		_perform_capture_prepare(actor,_value)
		return
	if action=="dispatch_record":
		_perform_dispatch_action(actor,_value)
		return
	if action=="field_signal_mist":
		if is_instance_valid(field_signal_mists):field_signal_mists.interact(actor)
		return
	if action=="field_crossing":
		if is_instance_valid(field_crossings):field_crossings.interact(actor,_value==1)
		return
	if action=="field_relay":
		if is_instance_valid(field_relays):field_relays.interact(actor,_value==1)
		return
	if action=="field_stretcher":
		if is_instance_valid(field_stretchers):field_stretchers.interact(actor)
		return
	if action=="field_device":
		if is_instance_valid(field_devices):field_devices.interact(actor,_value==1)
		return
	if action=="field_pack":
		if is_instance_valid(field_packs):field_packs.interact(actor,_value==1)
		return
	if action=="ally_aid":
		_request_ally_aid(actor,_value==1)
		return
	if action=="quick_radio":
		_confirm_quick_radio(actor,_value)
		return
	if action == "escort_hold":
		var slot := int(nm.get_peer_slot(peer_id))
		if _value != 1:
			_escort_hold_until.erase(slot)
		elif _escort_hold_eligible(actor) and _escort_near_obstacle(actor):
			_escort_hold_until[slot] = Time.get_ticks_msec()+500
		return
	if is_instance_valid(actor) and not actor.is_dead and not actor.airlift_active:
		if action=="cargo_drop":
			if actor.carrying_cargo and not actor.map_open and not actor.input_locked:
				for obj in objectives:
					obj.put_down(actor)
				_put_down_side_cargo(actor)
			return
		if action=="extract":
			_request_extraction_at(actor)
			return
		if action=="trophy":
			_collect_nearest_trophy(actor)
			return
		if action in ["jeep_radio_toggle","jeep_radio_next"]:
			var radio_jeep:=JeepM151.nearest_for(actor)
			if is_instance_valid(radio_jeep) and radio_jeep.driver==actor:radio_jeep.radio_action(actor,action=="jeep_radio_next")
			return
		if action=="jeep_lights":
			var occupied:=JeepM151.nearest_for(actor)
			if is_instance_valid(occupied) and occupied.driver==actor:occupied.toggle_headlights(actor)
			return
		if action!="jeep":return
		var vehicle := JeepM151.nearest_for(actor)
		if vehicle:
			vehicle.toggle_seat(actor)


func _classify_net_node(node: Node) -> String:
	if node.get_script()==MODIFIER_ZONE_VISUAL:return "zone_modifier"
	if node is TurretBase:
		return "strat_turret:"+node.turret_id if TurretBase.TURRET_CONFIGS.has(node.turret_id) else ""
	if node is StrikeEffect:
		return "strat_strike:"+node.strike_id if node.strike_id in StratagemData.get_strike_ids() and not node.is_finished else ""
	if node is JeepM151:
		return ""
	return super._classify_net_node(node)


func _build_world_snapshot() -> Dictionary:
	var packet := super._build_world_snapshot()
	var cars := []
	if is_instance_valid(entities):
		for child in entities.get_children():
			if child is JeepM151 and (not child.is_dead or child.ejection_pending()) and not child.is_queued_for_deletion():
				cars.append(child.network_state())
	packet["m151"] = cars
	if is_instance_valid(hazards):packet["hz"]=hazards.network_state()
	return packet


func _apply_world_snapshot(snap: Dictionary) -> void:
	super._apply_world_snapshot(snap)
	if is_instance_valid(hazards) and snap.has("hz"):hazards.apply_network_state(snap.hz)
	var fts: Variant = mission_state.get("fts", null)
	if fts is Array:
		for i in mini(fts.size(), objectives.size()):
			if fts[i] is Dictionary and objectives[i] != null:
				objectives[i].apply_field_terminal_snapshot(fts[i])
	_apply_jeep_snapshot(snap)
	# Leaving an M151 can restore the actor's old visibility. A pilot who
	# transferred directly into a mech in the same snapshot stays seated.
	_sync_net_vehicle_pilots()


func _apply_jeep_snapshot(snap: Dictionary) -> void:
	if not is_instance_valid(entities):
		return
	var seen := {}
	for data in snap.get("m151", []):
		seen[data[0]] = true
	for id in _replica_jeeps.keys():
		var old: JeepM151 = _replica_jeeps[id]
		if not is_instance_valid(old) or not seen.has(id):
			if is_instance_valid(old):
				old._empty()
				old.queue_free()
			_replica_jeeps.erase(id)
	# Release old seats first, including direct transfers between two cars.
	for data in snap.get("m151", []):
		var car: JeepM151 = _replica_jeeps.get(data[0])
		if car:
			for i in car.riders.size():
				if is_instance_valid(car.riders[i]) and car.riders[i].player_index != data[5][i]:
					car.leave(car.riders[i], true)
	for data in snap.get("m151", []):
		var car: JeepM151 = _replica_jeeps.get(data[0])
		if not car:
			car = JeepM151.new()
			car.replica = true
			entities.add_child(car)
			_replica_jeeps[data[0]] = car
		car.apply_replica(data, self)


func _send_local_client_input() -> void:
	var local := _get_local_player()
	if is_instance_valid(local) and local.input_locked:
		for vehicle in _replica_jeeps.values():
			if is_instance_valid(vehicle) and local in vehicle.riders:
				var controls := Vector2.ZERO
				if vehicle.driver == local and not local.map_open and not local.is_dead and not (is_instance_valid(hud) and hud.is_paused):
					controls = get_node("/root/InputManager").get_p1_move_vector()
				get_node("/root/NetworkManager").send_client_input({"move":controls, "aim":local.facing_direction, "fire":false})
				return
	super._send_local_client_input()


func _ready() -> void:
	preload("res://effects/actor_burn.gd").prewarm(self)
	var jeep_network := get_node_or_null("/root/NetworkManager")
	if jeep_network and not jeep_network.client_weapon_action_received.is_connected(_on_jeep_action):
		jeep_network.client_weapon_action_received.connect(_on_jeep_action)
	if strict_operation_slots and is_instance_valid(jeep_network):
		squad_support_ids=SQUAD_PREPARATION.active_from_profiles(jeep_network.operation_profiles)
	else:squad_support_ids.clear()
	MISSION_LAUNCH_TRACE.mark("plan_generation_started")
	plan = MissionGenerator.generate(mission_seed, difficulty_index)
	MISSION_LAUNCH_TRACE.mark("plan_generated")
	var selected_pad:=MissionGenerator.choose_landing(plan,preferred_landing_site)
	plan["landing_pos"]=selected_pad;plan["landing_x"]=selected_pad.x
	if preferred_first_station<0 or preferred_first_station>=plan.stations.size():preferred_first_station=-1
	_preferred_focus_pending=preferred_first_station>=0 and not late_join_loading
	GameManager.last_operation_biome = MapNoise.dominant_for(mission_seed)
	mission_name = str(plan.get("name", "ОПЕРАЦИЯ"))
	var lp = plan.get("landing_pos", null)
	if lp is Vector2:
		landing_pos = lp
	var ep = plan.get("extract_pos", null)
	if ep is Vector2:
		extract_pos = ep
	MISSION_LAUNCH_TRACE.mark("room_instantiation_started")
	current_room = STRIP_ROOM_SCENE.instantiate() as RoomBase
	if current_room:
		if current_room.has_method("configure_from_plan"):
			current_room.configure_from_plan(plan)
		add_child(current_room)
		move_child(current_room, 0)
		if preferred_landing_site!=0:
			var primary:=MissionGenerator.choose_landing(plan,0)
			var points:Array[Vector2]=[primary,landing_pos]
			for offset in INTRO_FEET:points.append(landing_pos+offset)
			if primary==landing_pos or not current_room.insertion_component_contains(points):
				_landing_site_fallback=true;preferred_landing_site=0
				landing_pos=primary;plan["landing_pos"]=primary;plan["landing_x"]=primary.x
				current_room.landing_pos=primary;current_room._build_pads()
	MISSION_LAUNCH_TRACE.mark("room_ready")
	spawn_director = SpawnDirectorScript.new()
	spawn_director.setup(plan, difficulty_index)
	super._ready()
	setup_world(null, 1)
	MISSION_LAUNCH_TRACE.mark("squad_ready")
	_build_mission_scene()
	MISSION_LAUNCH_TRACE.mark("mission_objects_ready")


# ==============================================================================
# SETUP
# ==============================================================================

const CAPTURE_FLAG_VISUAL := preload("res://world/missions/capture_flag_visual.gd")
const COMMANDER_ARCHIVE_VISUAL := preload("res://world/missions/commander_archive_visual.gd")
const WAREHOUSE_VISUAL := preload("res://world/missions/warehouse_visual.gd")
const ESCORT_OBSTACLE_VISUAL := preload("res://world/missions/escort_obstacle_visual.gd")
const ESCORT_UNLOAD_VISUAL := preload("res://world/missions/escort_unload_visual.gd")
const RESCUE_WALKER_VISUAL:=preload("res://world/missions/rescue_walker_visual.gd")
const RESCUE_GATE_VISUAL:=preload("res://world/missions/rescue_gate_visual.gd")
const SEARCH_BEACON_VISUAL:=preload("res://world/missions/search_beacon_visual.gd")
const UPLOAD_TERMINAL_VISUAL:=preload("res://world/missions/upload_terminal_visual.gd")
const PLANE_WRECK_VISUAL:=preload("res://world/missions/plane_wreck_visual.gd")
const NEST_SCENE_VISUAL:=preload("res://world/missions/nest_scene_visual.gd")
const SECTOR_SIGNAL_VISUAL:=preload("res://world/missions/sector_signal_visual.gd")
const TRAINING_BOARD_VISUAL:=preload("res://world/missions/training_board_visual.gd")
const ROUTE_MARKER_VISUAL:=preload("res://world/missions/route_marker_visual.gd")
const ARCHIVE_SEAL_VISUAL:=preload("res://world/missions/archive_seal_visual.gd")
const DISPATCH_DESK_VISUAL:=preload("res://world/missions/dispatch_desk_visual.gd")
const SUPPORT_READINESS_VISUAL:=preload("res://world/missions/support_readiness_visual.gd")

func _build_mission_scene() -> void:
	for p in players:
		if is_instance_valid(p):
			p.lobby_invulnerable = false
			p.grant_spawn_invulnerability(3.0)
	_equip_local_loadout()
	_build_hud()
	_set_intro_hud_alpha(0.)
	_build_markers()
	_build_overlay()
	MISSION_LAUNCH_TRACE.mark("objectives_begin")
	_preload_all_stations()
	if is_soviet_operation():_dress_soviet_sites()
	_setup_side_objectives()
	MISSION_LAUNCH_TRACE.mark("objectives_ready")
	hazards = MissionHazards.new()
	hazards.name = "MissionHazards"
	add_child(hazards)
	hazards.setup(self, plan, mission_seed)
	field_packs=FIELD_PACK_MANAGER.new();field_packs.name="FieldPacks";add_child(field_packs);field_packs.setup(self)
	field_devices=FIELD_DEVICE_MANAGER.new();field_devices.name="FieldDevices";add_child(field_devices);field_devices.setup(self)
	field_stretchers=STRETCHER_MANAGER.new();field_stretchers.name="FieldStretchers";add_child(field_stretchers);field_stretchers.setup(self)
	field_relays=RELAY_MANAGER.new();field_relays.name="FieldRelays";add_child(field_relays);field_relays.setup(self)
	field_crossings=CROSSING_MANAGER.new();field_crossings.name="FieldCrossings";add_child(field_crossings);field_crossings.setup(self)
	field_signal_mists=SIGNAL_MIST_MANAGER.new();field_signal_mists.name="FieldSignalMists";add_child(field_signal_mists);field_signal_mists.setup(self)
	field_medical_transport=MEDICAL_TRANSPORT_MANAGER.new();field_medical_transport.name="FieldMedicalTransport";add_child(field_medical_transport);field_medical_transport.setup(self)
	stratagem_controller = StratagemController.new()
	stratagem_controller.name = "StratagemController"
	if _is_lan_active():stratagem_controller.configure(local_stratagems,get_node("/root/NetworkManager").get_operation_upgrade_levels(_get_local_player().player_index),true,get_node("/root/NetworkManager").get_operation_pack_branches(_get_local_player().player_index))
	else:stratagem_controller.configure(local_stratagems)
	add_child(stratagem_controller)
	if _is_lan_host():
		stratagem_controller.beacon_thrown.connect(_announce_stratagem_beacon.bind(stratagem_controller,_get_local_player().player_index))
		var net:=get_node("/root/NetworkManager")
		net.client_stratagem_requested.connect(_on_client_stratagem_requested)
		net.client_ping_requested.connect(_on_client_ping_requested)
	if not _is_lan_client():
		spawn_initial_patrols()
		_spawn_trophies()
	else:_spawn_trophy_sites(false)
	if late_join_loading and _is_lan_client():
		phase="station"
		_prepare_late_join_actor(_get_local_player(),landing_pos)
		_set_intro_hud_alpha(1.)
		_notify("ПОДКЛЮЧЕНИЕ К ОПЕРАЦИИ — ОЖИДАНИЕ ВЫСАДКИ")
	else:_place_heli(landing_pos)
	_landing_timer = LANDING_TIME
	operation_time_remaining = OPERATION_TIME_LIMIT
	command_recall_triggered = false
	if not _reinforcement_initialized:
		# A loading newcomer has no local authority to create a budget.
		reinforcements_max=0 if late_join_loading else reinforcement_budget_for_players(players.size())
		reinforcements_left=reinforcements_max
		_reinforcement_initialized=true
	_auto_reinforce_timer=0.
	if _hud and is_instance_valid(_hud) and _hud.has_method("set_reinforcements"):
		_hud.set_reinforcements(reinforcements_left,reinforcements_max,reinforcements_regen_remaining)
	if _ping_layer == null:
		_ping_layer = Node2D.new()
		_ping_layer.name = "PingLayer"
		_ping_layer.z_index = 25
		add_child(_ping_layer)


## Builds every station right away at its 2D sector coordinates so the whole
## map is populated from the start and can be tackled in any order.
func _preload_all_stations() -> void:
	objectives.clear()
	_active_obj_modes.clear()
	station_modifier_states.clear()
	earned_modifier_xp_bonus = 0.0
	earned_modifier_samples = 0
	var is_client := _is_lan_client()
	var stations_list: Array = plan.get("stations", [])
	for i in stations_list.size():
		var st: Dictionary = stations_list[i]
		var params: Dictionary = st.get("params", {}).duplicate(true)
		var pos := Vector2(float(st.get("x", 0.0)), float(st.get("y", _ground_y())))
		var def:Dictionary=st.get("objective",{})
		var obj:MissionObjective=DELTA_TRAIL_OBJECTIVE.new() if str(def.get("mode",""))=="vn_trail" and is_vietnam_operation() else (SOVIET_POWER_OBJECTIVE.new() if str(def.get("mode",""))=="sov_power" and is_soviet_operation() else MissionObjective.new())
		obj.setup(self, i, def, params, pos)
		obj.state["started"] = false
		obj.state["spawn_enemies_on_start"] = false
		objectives.append(obj)
		_active_obj_modes[obj.mode] = true
		station_modifier_states.append({
			"station_index": i,
			"mods": st.get("modifiers", []),
			"state": "hidden",
			"revealed": false,
			"zone": pos,
		})
		if not is_client:
			obj.start()

func _setup_side_objectives()->void:
	side_jobs.clear()
	_side_intel_known.clear()
	_side_intel_areas.clear()
	_side_intel_surveyed_posts.clear()
	var rows:Array=[]
	for entry in plan.get("side_objectives",[]):
		var job:RefCounted
		match str(entry.get("id","")):
			"side_cache":job=SIDE_JOB.new()
			"side_mia":job=SIDE_MIA.new()
			"side_jammer":job=SIDE_TRANSCRIPT.new()
			"side_sam":job=SIDE_FIELD.new()
			"side_infected_camp":job=SIDE_CAMP.new()
			"side_medical_camp":job=SIDE_MEDICAL.new()
			"side_waypost":job=SIDE_WAYPOST.new()
			"side_postal":job=SIDE_POSTAL.new()
			"side_delta_drying":job=SIDE_DELTA_DRYING.new()
			_:continue
		job.setup(self,entry);side_jobs.append(job)
	# Identical initial chart on every peer; only the host subsequently
	# reveals new districts for the whole squad.
	var closest:=-1
	var distance:=INF
	for i in side_jobs.size():
		var job=side_jobs[i]
		var point:Vector2=job.zone
		_side_intel_areas[i]=(point/SIDE_INTEL_GRID).floor()*SIDE_INTEL_GRID+Vector2.ONE*SIDE_INTEL_GRID*.5
		if job.id=="side_waypost":_side_intel_known[i]=true
		var d:=point.distance_squared_to(landing_pos)
		if d<distance:distance=d;closest=i
	if closest>=0:_side_intel_known[closest]=true
	for i in side_jobs.size():
		var job=side_jobs[i]
		var known:=_side_intel_is_known(i)
		rows.append({"title":job.title if known else _side_intel_title(i),"desc":"Необязательно · +%d XP при эвакуации"%job.bonus_xp if known else "Разведданные неточны · осмотрите район"})
	if is_instance_valid(_hud):_hud.set_optional_stations(rows)

# Discovery is squad-owned. All peers have the deterministic approximate
# chart; only a host/offline mission can turn a district into exact intel.
func _side_intel_title(index:int)->String:
	return "РАЙОН %02d" % (index+1)

func _side_intel_is_known(index:int)->bool:
	return bool(_side_intel_known.get(index,false))

func _side_intel_mask()->int:
	var mask:=0
	for i in side_jobs.size():
		if _side_intel_is_known(i):mask|=1<<i
	return mask

func _apply_side_intel_mask(mask:int)->void:
	# A fresh scene receives the complete current set, not just deltas.
	_side_intel_known.clear()
	for i in side_jobs.size():
		if mask&(1<<i):_side_intel_known[i]=true

func _refresh_side_intel()->void:
	if _is_lan_client() or phase=="landing":return
	var radius:=SIDE_INTEL_DISCOVERY+(100. if "survey" in squad_support_ids else 0.)
	var observers:=get_alive_players()
	for i in side_jobs.size():
		if _side_intel_is_known(i):continue
		var job=side_jobs[i]
		# A job whose actual state changed must never be shown as unknown.
		if job.done or job.progress()>0.:
			_side_intel_known[i]=true
			continue
		for actor in observers:
			if actor.airlift_active:continue
			if actor.global_position.distance_to(Vector2(job.zone))<=radius or actor.global_position.distance_to(Vector2(job.pin()))<=radius:
				_side_intel_known[i]=true
				break
	# A finished civilian map record reveals nearby optional districts and
	# at least one still-unknown district when there is one to discover.
	for i in side_jobs.size():
		var post=side_jobs[i]
		if post.id!="side_waypost" or not post.done or _side_intel_surveyed_posts.has(i):continue
		_side_intel_surveyed_posts[i]=true
		var newly:=0
		var nearest:=-1
		var distance:=INF
		for j in side_jobs.size():
			if _side_intel_is_known(j):continue
			var d:=Vector2(side_jobs[j].zone).distance_squared_to(post.zone)
			if d<distance:distance=d;nearest=j
			if d<=SIDE_INTEL_SURVEY*SIDE_INTEL_SURVEY:_side_intel_known[j]=true;newly+=1
		if newly==0 and nearest>=0:_side_intel_known[nearest]=true
	# A decoded radio archive is a different kind of report: one useful
	# still unknown reachable objective, prioritising the current return route.
	for i in side_jobs.size():
		var archive=side_jobs[i]
		if archive.id!="side_jammer" or not archive.done or _side_intel_surveyed_posts.has(i):continue
		if not _trophy_drop_nav_available():continue
		_side_intel_surveyed_posts[i]=true
		var report:=_radio_archive_return_report(i)
		var revealed:int=report.index
		if revealed>=0:
			_side_intel_known[revealed]=true
			_notify("РАДИОАРХИВ · "+_radio_archive_route_hint(report.direct,report.via)+": "+str(side_jobs[revealed].title))


func _intel_route_length(nav:RID,from:Vector2,to:Vector2)->float:
	if from.distance_to(to)<2.:return 0.
	var path:=NavigationServer2D.map_get_path(nav,from,to,true)
	if path.size()<2 or path[0].distance_to(from)>40. or path[-1].distance_to(to)>40.:return INF
	var length:=from.distance_to(path[0])+to.distance_to(path[-1])
	for i in range(1,path.size()):length+=path[i-1].distance_to(path[i])
	return length


# Only advertise a convenient detour when the actual route is within 15%
# of direct walking distance, with at most 240 world units extra.
func _radio_archive_route_hint(direct:float,via:float)->String:
	if is_finite(direct) and is_finite(via) and direct>0. and via<=direct+minf(direct*.15,240.):
		return "ПО ПУТИ К ТЕКУЩЕМУ ВЫХОДУ"
	return "УТОЧНЁН РАЙОН"


func _radio_archive_return_report(archive_index:int)->Dictionary:
	var report:Dictionary={"index":-1,"direct":INF,"via":INF}
	if archive_index<0 or archive_index>=side_jobs.size() or not _trophy_drop_nav_available():return report
	var nav:=current_room.nav_region.get_navigation_map()
	var from:Vector2=side_jobs[archive_index].zone
	var destination:=_extraction_console_position() if extraction_state=="idle" else extract_pos
	report.direct=_intel_route_length(nav,from,destination)
	for i in side_jobs.size():
		if i==archive_index or _side_intel_is_known(i) or side_jobs[i].done:continue
		var point:Vector2=side_jobs[i].pin()
		var a:=_intel_route_length(nav,from,point)
		var b:=_intel_route_length(nav,point,destination)
		if a+b<report.via:
			report.via=a+b;report.index=i
	return report


func _radio_archive_return_index(archive_index:int)->int:
	return int(_radio_archive_return_report(archive_index).index)

func _tick_side_objectives(delta:float)->void:
	if _is_lan_client() or _finished or phase=="landing":return
	for job in side_jobs:
		var was_done:bool=job.done
		var before:float=job.progress()
		job.tick(delta)
		if not was_done and job.done:_emit_mission_cue("complete",job.pin())
		elif not was_done and before<=.001 and job.progress()>.001:_emit_mission_cue("progress",job.pin())

func _put_down_side_cargo(player:PlayerEntity)->void:
	for job in side_jobs:
		if job.has_method("put_down"):job.put_down(player)

# Per-side-task bits for accepted terminal stages. An authoritative
# snapshot must be sufficient even if the client missed the confirmation
# event or entered while the stage is already processing.
const SIDE_TERMINAL_KEYS:Dictionary={
	"side_sam":["field_terminal_started","field_terminal_received"],
	"side_mia":["mia_terminal_started","mia_terminal_received"],
	"side_jammer":["transcript_terminal_started","transcript_terminal_received"],
	"side_medical_camp":["record_sorted"]
}

func _side_terminal_mask()->int:
	var mask:=0
	for i in side_jobs.size():
		var job:Variant=side_jobs[i]
		var keys:Array=SIDE_TERMINAL_KEYS.get(str(job.id),[])
		for k in keys.size():
			if bool(job.state.get(keys[k],false)):mask|=1<<(i*2+k)
	return mask

func _apply_side_terminal_mask(mask:int)->void:
	for i in side_jobs.size():
		var job:Variant=side_jobs[i]
		var keys:Array=SIDE_TERMINAL_KEYS.get(str(job.id),[])
		for k in keys.size():job.state[keys[k]]=bool(mask&(1<<(i*2+k)))

func _side_bonus()->int:
	var total:=0
	for job in side_jobs:
		if job.done:total+=int(job.bonus_xp)
	return total

func _completed_side_ids()->Array[String]:
	var ids:Array[String]=[]
	for job in side_jobs:
		if job.done:ids.append(str(job.id))
	return ids

func _apply_side_rows()->void:
	if not is_instance_valid(_hud):return
	for i in side_jobs.size():
		var job=side_jobs[i]
		var known:=_side_intel_is_known(i)
		var benefit:String=job.benefit_description() if known and job.has_method("benefit_description") else ""
		_hud.set_optional_intel(i,job.title if known else _side_intel_title(i),job.bonus_xp if known else -1,benefit)
		_hud.set_optional_state(i,job.done,job.status() if known else "РАЗВЕДКА",job.progress() if known else 0.)

func _draw_side_rings()->void:
	var gold:=Color("#a99b6b")
	for i in side_jobs.size():
		if not _side_intel_is_known(i):continue
		var job=side_jobs[i]
		for ring in job.rings():
			var at:=Vector2(ring.x,ring.y)
			preload("res://ui/objective_zone_visual.gd").draw_world_zone(_markers,at,ring.z,ring.w,true,current_room)
			var label:String=job.ring_label(at)
			var start:=at+Vector2(-80.,-ring.z-6.)
			_markers.draw_string_outline(VietnamTheme.FONT_REGULAR,start,label,HORIZONTAL_ALIGNMENT_CENTER,160,11,3,Color("#1a1d13"))
			_markers.draw_string(VietnamTheme.FONT_REGULAR,start,label,HORIZONTAL_ALIGNMENT_CENTER,160,11,gold)


func _equip_local_loadout() -> void:
	var local:=_get_local_player()
	for p in players:_equip_operation_actor(p,local)

func _equip_operation_actor(p:PlayerEntity,local:PlayerEntity)->void:
	var nm:=get_node_or_null("/root/NetworkManager")
	if not is_instance_valid(p):return
	p.apply_squad_preparation(squad_support_ids)
	if strict_operation_slots:
		# The launch packet already contains every accepted player's cards.
		var picked:Array=(nm.operation_loadouts.get(p.player_index,["ithaca_37","m1911","m26"]) if nm else local_loadout).duplicate()
		# Migrate old saved operation IDs on both peers, not the legacy arcade factories.
		const OPERATION_ALIASES:Dictionary={"shotgun":"ithaca_37","pistol":"m1911","grenade":"m26"}
		for i in picked.size():
			picked[i]=str(OPERATION_ALIASES.get(str(picked[i]),picked[i]))
		p.configure_operation_slots(picked,_is_lan_client())
		return
	# Every host-owned operative gets their own accepted preparation list.
	# The client equips only its local replica; the host snapshots the rest.
	if _is_lan_client() and p!=local:return
	var selected:Array=local_loadout if p==local else ["pistol","shotgun","barrel","grenade"]
	if _is_lan_host() and nm and nm.operation_loadouts.has(p.player_index):
		var entry:Variant=nm.operation_loadouts[p.player_index]
		if entry is Array and not entry.is_empty():selected=entry
	var first_id:=""
	var seen:Dictionary={}
	for id in selected:
		var w:=_make_weapon(str(id))
		if not w:continue
		var uid:=w.weapon_id
		if seen.has(uid):w.queue_free();continue
		seen[uid]=true
		if first_id.is_empty():first_id=uid
		p.equip_weapon(w)
	# Show the actually selected primary on entry, rather than always
	# drawing the fallback pistol when a catalogue primary was chosen.
	for i in p.weapons.size():
		if _is_lan_client():p.weapons[i].set_physics_process(false)
		if p.weapons[i].weapon_id==first_id:p.select_weapon_index(i)


static func _make_weapon(id: String) -> WeaponBase:
	match id:
		"pistol":
			return WeaponPistol.new()
		"shotgun":
			return WeaponShotgun.new()
		"uzi":
			return WeaponUZI.new()
		"grenade":
			return WeaponGrenade.new()
		"barrel":
			return WeaponBarrelDeployer.new()
		"mine":
			return WeaponMine.new()
		"rocket":
			return WeaponRocket.new()
		"railgun":
			return WeaponRailgun.new()
		"m60":
			return WeaponM60.new()
		"flamethrower_m2a1":
			return WeaponFlamethrower.new()
		"m79":
			return WeaponM79.new()
		"m67":
			return WeaponM67.new()
	return WeaponData.create_weapon_instance(id) if WeaponData.has_weapon(id) else null


func _build_hud() -> void:
	var combat_hud := get_node_or_null("HUD")
	if combat_hud:
		var score_box := combat_hud.get_node_or_null("RootControl/ScoreTotalContainer")
		if score_box:
			score_box.visible = false
	_hud = HUD_SCENE.instantiate() as MissionHud
	if not _hud:
		return
	add_child(_hud)
	_hud.enable_command_surface(self,combat_hud as InGameHUD)
	_hud.set_squad_preparation(squad_support_ids)
	_hud.map_visibility_changed.connect(func(open: bool):
		var player := _get_local_player()
		if is_instance_valid(player):
			player.map_open = open
			if open:
				player.velocity = Vector2.ZERO
				player.move_velocity = Vector2.ZERO
				if is_instance_valid(stratagem_controller):
					stratagem_controller.input_buffer.clear()
					stratagem_controller.set_menu_open(false,self)
					player.stratagem_input_active=false
					_hud.update_stratagem_ui(stratagem_controller,self)
	)
	_hud.map_ping_requested.connect(_request_mission_ping)
	var diff := MissionTypes.difficulty_by_index(difficulty_index)
	_hud.set_operation(mission_name, str(diff.get("title", "")))
	var list: Array = []
	for st in plan.get("stations", []):
		list.append({
			"index": int(st.get("index", 0)),
			"title": str(st.get("codename", "")),
			"desc": str(st.get("objective", {}).get("desc", ""))
		})
	_hud.set_stations(list)
	_hud.set_map_terrain(
		str(plan.get("biome", "jungle")),
		plan.get("water_bodies", []),
		plan.get("trenches", []),
		plan.get("obstacles", []),
		plan.get("dirt_patches", []),
		landing_pos,
		plan.get("chunk_grid", []),
		str(plan.get("sector_tex", "")),
		{"height":plan.get("noise_data",{}).get("height",null),"rivers":plan.get("rivers",[]),"trails":plan.get("trails",[])+plan.get("site_trails",[]),"massifs":plan.get("jungle_massifs",[])}
	)


## No glow/highlight on stations: only the actual props mark each task.
func _build_markers() -> void:
	_markers = Node2D.new()
	_markers.name = "GroundObjectiveMarks"
	add_child(_markers)
	_markers.z_index = preload("res://ui/objective_zone_visual.gd").GROUND_Z
	# Draw after the actual room soil at -7, before every object at -6+.
	if is_instance_valid(current_room) and current_room.get_parent()==self:
		move_child(_markers,current_room.get_index()+1)
	_markers.draw.connect(_draw_objectives)


## Night, fog and swamp are painted over the strip so the player sees them.
func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.size = Vector2(MissionGenerator.MAP_WIDTH, MissionGenerator.MAP_HEIGHT)
	_overlay.position = Vector2.ZERO
	_overlay.color = Color(0, 0, 0, 0)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.z_index = 40
	add_child(_overlay)


func _place_heli(pos: Vector2) -> void:
	_heli = Sprite2D.new()
	_heli.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	HELI_VIEWS.apply_view(_heli,posmod(mission_seed,8))
	_heli.position = Vector2(pos.x, pos.y - 260.0)
	_heli.z_index = 5
	add_child(_heli)
	var rotor:=HELI_ROTOR_VISUAL.new();rotor.name="IllustratedRotor";_heli.add_child(rotor)
	_heli_target = pos
	var ground:=Sprite2D.new()
	ground.name="HelicopterGroundShadow"
	ground.texture=GameGroundShadow.CONTACT
	ground.z_index=-8
	_heli.add_child(ground)
	_update_heli_shadow()


func _update_heli_shadow()->void:
	if not is_instance_valid(_heli):return
	var ground:=_heli.get_node_or_null("HelicopterGroundShadow") as Sprite2D
	if not ground:return
	var altitude:=maxf(0.,_heli_target.y-_heli.position.y)
	var w:=lerpf(88.,142.,clampf(altitude/260.,0.,1.))
	var sky:=GameGroundShadow.current_sky()
	ground.position=(Vector2(0.,altitude+12.)+Vector2(sky.direction)*(8.+altitude*.18)*float(sky.length))/HELI_SCALE
	ground.scale=Vector2(w/144.,w*.28/56.)/HELI_SCALE
	ground.modulate.a=lerpf(.82,.34,altitude/260.)*float(sky.strength)


# ==============================================================================
# FLOW
# ==============================================================================

var _ridge_view := 0.0
var _low_zoom := Vector2.ONE
var _restricted_view := 0.0
var _visibility_zoom_factor := 1.0
const MONSOON_VIEW_FRACTION := 0.65


func _camera_logic_zoom() -> Vector2:
	return super._camera_logic_zoom() / _visibility_zoom_factor


func _update_elevation(delta: float) -> void:
	if not is_instance_valid(camera) or _intro_camera_active or phase == "landing":
		return
	# The original ridge zoom remains the logical world rectangle. The
	# confirmed Monsoon state narrows presentation only, without ratcheting
	# the baseline or feeding the crop into movement bounds or spawn layout.
	if _ridge_view == 0.0 and _restricted_view == 0.0:
		_low_zoom = _camera_logic_zoom()
	var level := 0.0
	var local := _get_local_player()
	if is_instance_valid(local) and not local.is_dead and current_room is MissionStripRoom:
		level = maxf(0.0, current_room.elevation_at(local.global_position))
	var desired_restriction := 1.0 if phase == "station" and not _finished and is_modifier_active("monsoon") else 0.0
	_ridge_view = lerpf(_ridge_view, level, 1.0 - exp(-delta * 7.0))
	if absf(level - _ridge_view) < 0.001:
		_ridge_view = level
	_restricted_view = lerpf(_restricted_view, desired_restriction, 1.0 - exp(-delta * 4.5))
	if absf(desired_restriction - _restricted_view) < 0.001:
		_restricted_view = desired_restriction
	_visibility_zoom_factor = 1.0 / lerpf(1.0, MONSOON_VIEW_FRACTION, _restricted_view)
	camera.zoom = _low_zoom / (1.0 + 0.20 * _ridge_view) * _visibility_zoom_factor
	_update_visibility_camera_offset(local)


func _update_visibility_camera_offset(local: PlayerEntity) -> void:
	if _visibility_zoom_factor <= 1.0 or not is_instance_valid(local) or local.is_dead:
		camera.offset = Vector2.ZERO
		return
	# A presentation offset keeps a player at a room boundary inside the
	# now smaller rendered view, without moving the logical camera node.
	var half_view := get_viewport().get_visible_rect().size / camera.zoom * 0.5
	var usable := (half_view - Vector2(34.0,34.0)/camera.zoom).max(Vector2.ZERO)
	var from_center := local.global_position - camera.global_position
	var center := camera.global_position + from_center - from_center.clamp(-usable,usable)
	if is_instance_valid(current_room):
		var bounds := current_room.get_room_bounds()
		var lo := bounds.position + half_view
		var hi := bounds.end - half_view
		center.x = bounds.get_center().x if lo.x > hi.x else clampf(center.x,lo.x,hi.x)
		center.y = bounds.get_center().y if lo.y > hi.y else clampf(center.y,lo.y,hi.y)
	camera.offset = center - camera.global_position


var _markers_redraw_timer: float = 0.0
var _game_throw_preview:Node2D
const GAME_THROW_PREVIEW:=preload("res://effects/game_throw_preview.gd")
var _stratagem_charge_id:=""
var _stratagem_charge:=0.
# Same arcade hold meter as the existing inventory throw. Retain the game's
# previous maximum marker distance and existing host confirmation.
const STRATAGEM_MARKER_REACH:=280.
func _stratagem_throw_allowed(actor:PlayerEntity)->bool:
	return is_instance_valid(actor) and not actor.is_dead and not actor.airlift_active and not actor.input_locked and not actor.is_fitting_backwear() and not actor.map_open and not actor.operation_grenade_selected and not stratagem_controller.menu_open and not stratagem_controller.armed_stratagem_id.is_empty() and not _finished and not (is_instance_valid(hud) and hud.is_paused)

func _stratagem_charge_destination(actor:PlayerEntity,pointer:Vector2)->Vector2:
	return actor.global_position+(pointer-actor.global_position).limit_length(STRATAGEM_MARKER_REACH*lerpf(.18,1.,_stratagem_charge))

func _cancel_stratagem_charge()->void:
	_stratagem_charge_id="";_stratagem_charge=0.
	if is_instance_valid(_game_throw_preview):_game_throw_preview.hide()

func _begin_stratagem_charge(actor:PlayerEntity)->void:
	if not _stratagem_throw_allowed(actor) or not _stratagem_charge_id.is_empty():return
	_stratagem_charge_id=stratagem_controller.armed_stratagem_id;_stratagem_charge=0.

func _release_stratagem_charge(actor:PlayerEntity,pointer:Vector2)->bool:
	if _stratagem_charge_id.is_empty():return false
	var id:=_stratagem_charge_id
	if not _stratagem_throw_allowed(actor) or id!=stratagem_controller.armed_stratagem_id:
		_cancel_stratagem_charge();return false
	var target:=_stratagem_charge_destination(actor,pointer)
	_cancel_stratagem_charge()
	var accepted:=false
	if _is_lan_client():
		get_node("/root/NetworkManager").send_client_stratagem(id,target)
		stratagem_controller.cancel_armed()
		actor.stratagem_holding=false;actor.play_stratagem_throw();accepted=true
	else:accepted=stratagem_controller.throw_beacon(target,actor,self)
	if is_instance_valid(_hud):_hud.update_stratagem_ui(stratagem_controller,self)
	return accepted

func _update_game_throw_preview(actor:PlayerEntity,dt:float)->void:
	if not _stratagem_charge_id.is_empty():
		if not _stratagem_throw_allowed(actor) or _stratagem_charge_id!=stratagem_controller.armed_stratagem_id:
			_cancel_stratagem_charge()
		else:
			_stratagem_charge=clampf(_stratagem_charge+maxf(0.,dt)/PlayerEntity.GAME_THROW_CHARGE_SECONDS,0.,1.)
			if not is_instance_valid(_game_throw_preview):
				_game_throw_preview=GAME_THROW_PREVIEW.new();add_child(_game_throw_preview)
			_game_throw_preview.show_path(actor.global_position,_stratagem_charge_destination(actor,get_global_mouse_position()),_stratagem_charge)
			return
	if not is_instance_valid(actor) or not actor.game_throw_charging or not actor.operation_grenade_selected or _is_lan_client():
		if is_instance_valid(_game_throw_preview):_game_throw_preview.hide()
		return
	actor.advance_game_throw_charge(dt)
	if not actor.game_throw_charging:
		if is_instance_valid(_game_throw_preview):_game_throw_preview.hide()
		return
	if not is_instance_valid(_game_throw_preview):
		_game_throw_preview=GAME_THROW_PREVIEW.new();add_child(_game_throw_preview)
	_game_throw_preview.show_path(actor.global_position,actor.game_throw_destination(get_global_mouse_position()),actor.game_throw_charge)


func _process(delta: float) -> void:
	super._process(delta)
	if _finished:
		return
	var inventory_actor:=_get_local_player()
	if is_instance_valid(inventory_actor) and inventory_actor.operation_grenade_selected and not inventory_actor.can_select_operation_grenade():
		_request_grenade_selection(inventory_actor,false)
	_tick_field_terminal()
	_update_dispatch_prompt(inventory_actor)
	_update_rescue_prompt(inventory_actor)
	_update_search_prompt(inventory_actor)
	_tick_ally_aid(delta)
	if is_instance_valid(field_packs):field_packs.tick(delta)
	if is_instance_valid(field_devices):field_devices.tick(delta)
	if is_instance_valid(field_stretchers):field_stretchers.tick(delta)
	if is_instance_valid(field_relays):field_relays.tick(delta)
	if is_instance_valid(field_crossings):field_crossings.tick(delta)
	if is_instance_valid(field_signal_mists):field_signal_mists.tick(delta)
	if is_instance_valid(field_medical_transport):field_medical_transport.tick(delta)
	if not _is_lan_client():
		shared_focus_ready=maxf(0.,shared_focus_ready-delta);shared_focus_cooldown=maxf(0.,shared_focus_cooldown-delta)
	_tick_radio_requests(delta)
	_tick_quick_radio(delta)
	_update_ally_aid_prompt(inventory_actor)
	_update_shared_supply_prompt(inventory_actor)
	_update_extraction_terminal(inventory_actor)
	_update_delta_close_prompt(inventory_actor)
	_update_game_throw_preview(inventory_actor,delta)
	if phase!="landing" and _intro_hud_alpha<1.:
		if _intro_hud_alpha<=.001 and _intro_started and not is_instance_valid(_intro_bars):_ensure_airlift_audio();_airlift_audio.cue_interface()
		_set_intro_hud_alpha(move_toward(_intro_hud_alpha,1.,delta*2.0))
	_day_elapsed = fposmod(_day_elapsed + delta, DayNightCycle.CYCLE_SECONDS)
	_alarm_notice_cooldown = maxf(0.0,_alarm_notice_cooldown-delta)
	_wave_notice_cooldown = maxf(0.0,_wave_notice_cooldown-delta)
	if is_instance_valid(current_room) and current_room.has_method("set_day_night"):
		current_room.set_day_night(_day_elapsed)
	if phase != "landing":
		_mission_elapsed += delta
	_tick_side_objectives(delta)
	match phase:
		"landing":
			_tick_landing(delta)
		"station":
			_tick_station(delta)
		"extraction":
			if _is_lan_client():_tick_client_extraction_visual(delta)
			else:_tick_extraction(delta)
	if phase=="extraction" or is_instance_valid(_mission_cue_audio):
		_ensure_mission_cue_audio();_mission_cue_audio.present_extraction(self,phase,extraction_state,extraction_timer,extract_pos)
	_tick_reinforcement_flight(delta)
	_update_elevation(delta)
	if not _is_lan_client():
		if phase!="landing":_tick_operation_timer(delta)
		_tick_reinforcements(delta)
	_tick_pings(delta)
	if not _is_lan_client() and phase == "station":
		_station_mod_tick_timer -= delta
		if _station_mod_tick_timer <= 0.0:
			_station_mod_tick_timer = 0.20
			tick_station_modifiers()
		tick_modifier_effects(delta)
	_update_hud(delta)
	_update_capture_flag_visuals()
	_update_commander_visuals()
	_update_warehouse_visuals()
	_update_escort_visuals()
	_update_rescue_visuals()
	_update_search_visuals()
	_update_upload_visuals()
	_update_plane_wreck_visuals()
	_tick_escort_client_hold()
	_update_minimap(delta)
	if stratagem_controller != null and is_instance_valid(stratagem_controller):
		stratagem_controller.tick(delta,self)
		if _is_lan_host():
			for ctrl in _remote_stratagem_controllers.values():
				if is_instance_valid(ctrl):ctrl.tick(delta,self)
		var lp := _get_local_player()
		if is_instance_valid(lp) and "stratagem_holding" in lp:
			lp.stratagem_holding = (stratagem_controller.armed_stratagem_id != "")
		if is_instance_valid(lp) and "stratagem_input_active" in lp:
			lp.stratagem_input_active = stratagem_controller.menu_open
		if _hud and is_instance_valid(_hud) and _hud.has_method("update_stratagem_ui"):
			_hud.update_stratagem_ui(stratagem_controller, self)
	_tick_ambient_spawner(delta)
	_tick_patrol_alarms(delta)
	_markers_redraw_timer -= delta
	if _markers_redraw_timer <= 0.0:
		_markers_redraw_timer = 0.06
		_markers.queue_redraw()
	_fade_overlay(delta)
	if is_instance_valid(current_room) and current_room.has_method("get_atmosphere"):
		var atmosphere: AtmosphereLayer = current_room.get_atmosphere()
		if is_instance_valid(atmosphere) and not atmosphere._fog_banks.is_empty():
			var viewer := _get_local_player()
			if is_instance_valid(viewer):
				atmosphere.fog_observer = viewer.global_position


## The callsign of a station. The name of the task stays hidden from the
## player, only the callsign is shown.
func _station_codename(index: int) -> String:
	var stations_list: Array = plan.get("stations", [])
	if index < 0 or index >= stations_list.size():
		return "ЗАДАНИЕ"
	return str(stations_list[index].get("codename", "ЗАДАНИЕ"))


## The screen of the operation only moves to the right: the squad can not
## walk the mission back. The character stops at the edge of the screen,
## the character itself is never slowed down.
func _lock_screen_forward() -> void:
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam == null or not is_instance_valid(cam):
		return
	if cam.global_position.x > _camera_floor:
		_camera_floor = cam.global_position.x
	else:
		cam.global_position.x = _camera_floor
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0:
		return
	var left_edge := _camera_floor - vp.x * 0.5 + 40.0
	for p in get_alive_players():
		if p.global_position.x < left_edge:
			p.global_position.x = left_edge
			if p.velocity.x < 0.0:
				p.velocity.x = 0.0


## The tint of the station fades in and out, it never jumps.
func _fade_overlay(delta: float) -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	_overlay.color = _overlay.color.lerp(_target_tint, clampf(delta * 1.8, 0.0, 1.0))


# Field terminals are available to both local and remote operatives.
func field_terminal_enabled()->bool:
	return field_terminals_enabled

# Clients do not run the authoritative objective tick. Counts, checkpoints
# and intermediate flags may therefore differ from the host. Send the actual
# available offer, including its world position, instead of guessing it.
func _available_field_terminal_offer(target:Variant)->Dictionary:
	if not is_instance_valid(target) or not target.has_method("field_terminal_offer"):return {}
	if _is_lan_client():
		var offers:Variant=mission_state.get("fto",null)
		if offers is Dictionary:
			var idx:=_field_terminal_target_index(target)
			return offers.get(idx,{})
	return target.field_terminal_offer()

# The existing map pin may become an interaction marker only when
# that very offer is currently available to this local operative.
# Carrying a real delivery or leaving the active phase takes priority.
func _navigation_terminal_offer(target:Variant,actor:PlayerEntity)->Dictionary:
	if not field_terminal_enabled() or phase not in ["station","extraction"] or not is_instance_valid(target) or target.done:return {}
	if target is MissionObjective and (phase!="station" or target.failed):return {}
	if is_instance_valid(actor) and actor.carrying_cargo:return {}
	return _available_field_terminal_offer(target)

func _terminal_map_caption(offer:Dictionary)->String:
	if offer.is_empty():return ""
	if str(offer.get("key","")) in ["search_receipt","rescue_receipt","rescue_manifest","escort_intake","sov_power_receipt"]:return "ПРИЁМКА"
	if str(offer.get("key",""))=="upload_note":return "КОНТРОЛЬНАЯ ЗАПИСЬ"
	if str(offer.get("key",""))=="upload_stamp":return "КОНТРОЛЬНЫЕ ПЕЧАТИ"
	match str(offer.get("kind","")):
		"match":return "СИМВОЛЫ"
		"rotate":return "ПОВОРОТЫ"
		"restore":return "ОЧИСТКА"
		"inspect":return "ОСМОТР"
		"audit":return "РЕВИЗИЯ"
		"pack","ledger":return "ВЕДОМОСТЬ"
		"stamps","roster","dispatch_receipts":return "РЕЕСТР"
		"arcade":return "ЛЕНТА"
		"timing":return "ПЕЧАТИ"
		"path","map","escort_route_chart":return "МАРШРУТ"
		"survey_chart":return "ПЛАНШЕТ"
		"search_bearings":return "СЕКТОРЫ"
		"chronicle":return "ХРОНОЛОГИЯ"
		"grid":return "СЕКТОРА"
		"sort":return "ПОРЯДОК"
		"lines":return "МОЗАИКА"
		"digits":return "НОМЕР"
		"echo":return "ПАМЯТЬ"
		_:return "ТЕРМИНАЛ"

func _nearest_field_terminal_offer(actor:PlayerEntity,radius:float)->Dictionary:
	var candidates:Array=[]
	if phase=="station":candidates.append_array(objectives)
	candidates.append_array(side_jobs)
	var nearest:Dictionary={}
	var best:=radius
	for obj in candidates:
		if not obj.has_method("field_terminal_offer"):continue
		var offer:Dictionary=_available_field_terminal_offer(obj)
		if offer.is_empty():continue
		var distance:=actor.global_position.distance_to(Vector2(offer.pos))
		if distance<=best:
			best=distance
			nearest={"obj":obj,"offer":offer,"distance":distance}
	return nearest

func _open_field_terminal(actor:PlayerEntity)->bool:
	if not field_terminal_enabled() or _finished or phase not in ["station","extraction"] or not is_instance_valid(actor) or actor.is_dead or actor.airlift_active or actor.map_open or actor.input_locked or actor.carrying_cargo or actor.stratagem_input_active or actor.stratagem_holding or actor.is_fitting_backwear():return false
	if is_instance_valid(_field_terminal) and _field_terminal.visible:return false
	var nearby:=_nearest_field_terminal_offer(actor,50.)
	if not nearby.is_empty():
		var obj:Variant=nearby.obj
		var offer:Dictionary=nearby.offer
		if not is_instance_valid(_field_terminal):
			var layer:=CanvasLayer.new();layer.layer=40;add_child(layer)
			_field_terminal=FIELD_TERMINAL_PANEL.new();layer.add_child(_field_terminal)
			_field_terminal.leave_requested.connect(_close_field_terminal)
			_field_terminal.solved.connect(_confirm_field_terminal)
		var saved:Dictionary=obj.state.get("field_terminal_puzzles",{})
		var key:=str(offer.key)
		var data:Dictionary=saved.get(key,{})
		# A rejected or superseded submission must not leave the local puzzle
		# permanently solved while the host still offers the task.
		var manifest:=str(offer.kind)=="rescue_manifest"
		var survey:=str(offer.kind)=="survey_chart"
		var bearings:=str(offer.kind)=="search_bearings"
		var chronicle:=str(offer.kind)=="chronicle"
		var intake:=str(offer.kind)=="escort_intake"
		var route_chart:=str(offer.kind)=="escort_route_chart"
		var dispatch:=str(offer.kind)=="dispatch_receipts"
		var inventory:=str(offer.kind)=="search_inventory"
		var power_receipt:=str(offer.kind)=="sov_power_receipt"
		if survey:_field_terminal.configure_survey_chart(plan,Vector2(offer.pos))
		if data.is_empty() or bool(data.get("solved",false)) or ((manifest or survey or intake or route_chart or dispatch or inventory or power_receipt) and data.get("target",[])!=offer.get("target",[])) or ((bearings or chronicle) and data.get("source",[])!=offer.get("target",[])):
			var terminal_index:int=obj.index if obj is MissionObjective else objectives.size()+side_jobs.find(obj)
			if manifest:data=FIELD_TERMINAL_PANEL.make_rescue_manifest(offer.get("target",[]))
			elif survey:data=FIELD_TERMINAL_PANEL.make_survey_chart(offer.get("target",[]))
			elif bearings:data=FIELD_TERMINAL_PANEL.make_search_bearings(offer.get("target",[]))
			elif chronicle:data=FIELD_TERMINAL_PANEL.make_chronicle(offer.get("target",[]))
			elif intake:data=FIELD_TERMINAL_PANEL.make_escort_intake(offer.get("target",[]))
			elif route_chart:data=FIELD_TERMINAL_PANEL.make_escort_route_chart(offer.road,offer.target)
			elif dispatch:data=FIELD_TERMINAL_PANEL.make_dispatch_receipts(offer.get("target",[]))
			elif inventory:data=FIELD_TERMINAL_PANEL.make_search_inventory(offer.get("target",[]))
			elif power_receipt:data=FIELD_TERMINAL_PANEL.make_sov_power_receipt(offer.get("target",[]))
			else:data=FIELD_TERMINAL_PANEL.make_puzzle(hash("%d:%d:%s"%[mission_seed,terminal_index,key]),str(offer.kind),str(offer.get("inspect_profile","")))
			if offer.has("target") and data.kind=="match":data.target=offer.target.duplicate()
			if offer.has("record") and data.kind=="restore":data.record=offer.record.duplicate()
			saved[key]=data
			obj.state["field_terminal_puzzles"]=saved
		_field_terminal_obj=obj
		_field_terminal_actor=actor
		_field_terminal_key=key
		actor.died.connect(_on_field_terminal_actor_died)
		actor.input_locked=true
		actor.velocity=Vector2.ZERO;actor.move_velocity=Vector2.ZERO
		_field_terminal.open_panel(data,obj.stage if obj is MissionObjective else int(offer.get("stage",0)),str(offer.title))
		return true
	return false

# Display-only priority: actionable mission interactions win even when
# their labels do not physically overlap. Non-action hints only win if
# the labels would collide. The V action itself is unchanged.
func brush_prompt_obscured(brush_rect:Rect2,actor:PlayerEntity=null)->bool:
	if _finished or (is_instance_valid(hud) and hud.is_paused):return true
	if is_instance_valid(_field_terminal) and _field_terminal.visible:return true
	for label in [_dispatch_prompt,_rescue_prompt,_search_prompt,_aid_prompt,_field_stash_prompt,_delta_close_prompt]:
		if not is_instance_valid(label) or not label.is_visible_in_tree():continue
		if label==_delta_close_prompt or label.text.begins_with("[E]") or label.get_global_rect().grow(12.).intersects(brush_rect):return true
	for label in [_extract_terminal_prompt,_reserve_extract_prompt]:
		if is_instance_valid(label) and label.is_visible_in_tree():return true
	return is_instance_valid(actor) and is_instance_valid(_nearest_trophy_for(actor))


# No new terminal for the infirmary: the two physical objects each
# provide a distinct, host-authoritative E action (reveal / take).
func _nearest_medical_search(actor:PlayerEntity,radius:float)->Dictionary:
	if not is_instance_valid(actor):return {}
	var result:Dictionary={};var best:=radius
	for j in side_jobs.size():
		var job:Variant=side_jobs[j]
		if job.id!="side_medical_camp" or job.done:continue
		for i in 2:
			var option:Dictionary=job.search_offer(i)
			if option.is_empty():continue
			var distance:=actor.global_position.distance_to(Vector2(option.pos))
			if distance>best:continue
			best=distance;result={"job":j,"offer":option,"distance":distance,"token":j*4+i*2+int(option.step)}
	return result

func _medical_search_eligible(actor:PlayerEntity)->bool:
	return _archive_actor_eligible(actor) and not actor.carrying_cargo

func _archive_actor_eligible(actor:PlayerEntity)->bool:
	return not _finished and _rescue_claim_eligible(actor) and not actor.stratagem_input_active and not actor.stratagem_holding and not actor.is_fitting_backwear() and not actor.is_aiding_ally() and not actor.is_diving and not actor.is_stunned() and not is_instance_valid(actor.network_mech)

func _perform_medical_search(actor:PlayerEntity,token:int)->bool:
	if _is_lan_client() or not _medical_search_eligible(actor) or token<0:return false
	# A delayed/repeated press must never advance a different cot or step.
	var job_index:=token>>2
	if job_index>=side_jobs.size():return false
	var job:Variant=side_jobs[job_index]
	if job.id!="side_medical_camp":return false
	var index:=(token>>1)&1;var expected_step:=token&1
	if not job.perform_search(index,expected_step,actor):return false
	_apply_side_rows()
	if is_instance_valid(_markers):_markers.queue_redraw()
	return true

func _request_medical_search(actor:PlayerEntity)->bool:
	if not _medical_search_eligible(actor):return false
	var nearby:=_nearest_medical_search(actor,36.)
	if nearby.is_empty():return false
	if _is_lan_client():
		get_node("/root/NetworkManager").send_client_context_action("medical_search",int(nearby.token))
		return true
	return _perform_medical_search(actor,int(nearby.token))

# A restored infirmary remains an optional finite source of ordinary
# medkits for the whole squad. No proximity-based grant or full-kit waste.
func _nearest_medical_stock(actor:PlayerEntity,radius:float)->Dictionary:
	if not is_instance_valid(actor) or phase not in ["station","extraction"]:return {}
	var result:Dictionary={};var best:=radius
	for j in side_jobs.size():
		var job:Variant=side_jobs[j]
		if job.id!="side_medical_camp" or not job.stock_available():continue
		var option:Dictionary=job.stock_offer()
		if option.is_empty():continue
		var distance:=actor.global_position.distance_to(Vector2(option.pos))
		if distance>best:continue
		best=distance;result={"job":j,"offer":option,"distance":distance,"token":j*4+int(option.stock),"stock_action":true}
	return result

func _medical_stock_eligible(actor:PlayerEntity)->bool:
	return _medical_search_eligible(actor) and actor.medkits<PlayerEntity.MAX_MEDKITS and not actor.is_healing

func _perform_medical_stock(actor:PlayerEntity,token:int)->bool:
	if _is_lan_client() or not _medical_stock_eligible(actor) or token<0:return false
	var j:=token>>2
	if j>=side_jobs.size():return false
	var job:Variant=side_jobs[j]
	if job.id!="side_medical_camp" or not job.take_stock(token&3,actor):return false
	_apply_side_rows()
	_update_minimap(1.)
	if is_instance_valid(_markers):_markers.queue_redraw()
	return true

func _request_medical_stock(actor:PlayerEntity)->bool:
	if not _medical_stock_eligible(actor):return false
	var nearby:=_nearest_medical_stock(actor,36.)
	if nearby.is_empty():return false
	if _is_lan_client():
		get_node("/root/NetworkManager").send_client_context_action("medical_stock",int(nearby.token))
		return true
	return _perform_medical_stock(actor,int(nearby.token))

# Separate field-record action: the desk starts discovery, then each
# actual record may be carried by a different grounded operative.
func _nearest_archive_action(actor:PlayerEntity,radius:float,local_range:=false)->Dictionary:
	if not is_instance_valid(actor):return {}
	var result:Dictionary={};var best:=radius
	for j in side_jobs.size():
		var job:Variant=side_jobs[j]
		if job.id not in ["side_jammer","side_cache","side_sam","side_postal","side_delta_drying"] or job.done:continue
		for i in 4:
			var option:Dictionary=job.physical_offer(i)
			if option.is_empty():continue
			var cargo_slot:=int(option.get("cargo_slot",0))
			if cargo_slot>0:
				if actor.player_index!=cargo_slot or (not actor.carrying_cargo and not bool(option.get("packed",false))):continue
			elif actor.carrying_cargo:continue
			var d:=actor.global_position.distance_to(Vector2(option.pos))
			if d>best or (local_range and d>float(option.radius)):continue
			best=d;result={"job":j,"offer":option,"distance":d,"token":j*4+i}
	return result

func _perform_archive_action(actor:PlayerEntity,token:int)->bool:
	if _is_lan_client() or not _archive_actor_eligible(actor) or token<0:return false
	var job_index:=token>>2
	if job_index>=side_jobs.size():return false
	var job:Variant=side_jobs[job_index]
	if job.id not in ["side_jammer","side_cache","side_sam","side_postal","side_delta_drying"]:return false
	var option:Dictionary=job.physical_offer(token&3)
	if option.is_empty():return false
	var cargo_slot:=int(option.get("cargo_slot",0))
	if cargo_slot>0:
		if actor.player_index!=cargo_slot or (not actor.carrying_cargo and not bool(option.get("packed",false))):return false
	elif actor.carrying_cargo:return false
	if not job.perform_physical(token&3,actor):return false
	_apply_side_rows()
	if is_instance_valid(_markers):_markers.queue_redraw()
	return true

func _request_archive_action(actor:PlayerEntity)->bool:
	if not _archive_actor_eligible(actor):return false
	var nearby:=_nearest_archive_action(actor,54.,true)
	if nearby.is_empty():return false
	if _is_lan_client():
		get_node("/root/NetworkManager").send_client_context_action("archive_record",int(nearby.token))
		return true
	return _perform_archive_action(actor,int(nearby.token))

# The two physical post components can be checked in either order. The
# guest derives availability from the replicated actual prop texture.
func _rescue_prepare_options(task:MissionObjective)->Array[Dictionary]:
	var options:Array[Dictionary]=[]
	if task==null or task.mode!="rescue" or task.done or task.failed or task.stage!=0 or not bool(task.state.get("started",false)):return options
	if _is_lan_client():
		for node in _get_network_props():
			if not is_instance_valid(node) or not node is Sprite2D or not node.visible or int(node.get_meta("mission_prop_objective",-1))!=task.index:continue
			var i:=int(node.get_meta("mission_prop_variant",0))-80
			if i<0 or i>=2 or node.texture!=MissionObjective.RESCUE_PREP_UNCHECKED[i]:continue
			options.append({"pos":node.global_position,"caption":MissionObjective.RESCUE_PREP_CAPTIONS[i],"radius":34.,"token":task.index*2+i})
	else:
		for i in 2:
			var offer:=task.rescue_prep_offer(i)
			if not offer.is_empty():
				offer["token"]=task.index*2+i;options.append(offer)
	return options

func _nearest_rescue_prepare(actor:PlayerEntity,radius:float,local_range:=false)->Dictionary:
	if not field_terminal_enabled() or phase!="station" or not is_instance_valid(actor):return {}
	var result:Dictionary={};var best:=radius
	for task in objectives:
		for offer in _rescue_prepare_options(task):
			var d:=actor.global_position.distance_to(Vector2(offer.pos))
			if d>best or (local_range and d>float(offer.radius)):continue
			best=d;result={"offer":offer,"distance":d,"token":int(offer.token)}
	return result

func _perform_rescue_prepare(actor:PlayerEntity,token:int)->bool:
	if _is_lan_client() or not field_terminal_enabled() or phase!="station" or not _medical_search_eligible(actor) or token<0:return false
	var j:=token>>1
	if j>=objectives.size():return false
	if not objectives[j].perform_rescue_prep(token&1,actor):return false
	_publish_mission_state(objectives[j])
	if is_instance_valid(_markers):_markers.queue_redraw()
	return true

func _request_rescue_prepare(actor:PlayerEntity)->bool:
	if not _medical_search_eligible(actor):return false
	var near:=_nearest_rescue_prepare(actor,34.,true)
	if near.is_empty():return false
	if _is_lan_client():
		get_node("/root/NetworkManager").send_client_context_action("rescue_prepare",int(near.token))
		return true
	return _perform_rescue_prepare(actor,int(near.token))

# Only one main task is active at a time; the existing authoritative
# role-0 packet already carries the actual post position on the guest.
func _capture_prepare_option(task:MissionObjective)->Dictionary:
	if not field_terminal_enabled() or phase!="station" or task==null or task.mode!="flag" or task.done or task.failed or task.stage>=2 or not bool(task.state.get("started",false)) or bool(task.state.get("capture_terminal_started",false)):return {}
	if _is_lan_client():
		for pin in _capture_role_pins():
			if int(pin.role)==0:return {"pos":Vector2(pin.pos),"caption":"ОТКРЫТЬ ЖУРНАЛ ПОСТА","radius":42.}
		return {}
	return task.capture_prepare_offer()

func _nearest_capture_prepare(actor:PlayerEntity,radius:float,local_range:=false)->Dictionary:
	if not is_instance_valid(actor):return {}
	var best:=radius;var result:Dictionary={}
	for task in objectives:
		var offer:=_capture_prepare_option(task)
		if offer.is_empty():continue
		var distance:=actor.global_position.distance_to(Vector2(offer.pos))
		if distance>best or (local_range and distance>float(offer.radius)):continue
		best=distance;result={"offer":offer,"distance":distance,"token":task.index}
	return result

func _perform_capture_prepare(actor:PlayerEntity,index:int)->bool:
	if _is_lan_client() or not field_terminal_enabled() or phase!="station" or not _medical_search_eligible(actor) or index<0 or index>=objectives.size():return false
	var task:=objectives[index]
	if not task.perform_capture_prepare(actor):return false
	_publish_mission_state(task)
	if is_instance_valid(_markers):_markers.queue_redraw()
	return true

func _request_capture_prepare(actor:PlayerEntity)->bool:
	if not _medical_search_eligible(actor):return false
	var nearby:=_nearest_capture_prepare(actor,42.,true)
	if nearby.is_empty():return false
	if _is_lan_client():
		get_node("/root/NetworkManager").send_client_context_action("capture_prepare",int(nearby.token))
		return true
	return _perform_capture_prepare(actor,int(nearby.token))

# Dispatch is physical, not a series of auto-triggered proximity markers.
# Each slot is an independent action. The existing prop packet already
# carries objective/variant identity, actual position and visibility.
func _dispatch_action_options(task:MissionObjective)->Array[Dictionary]:
	var options:Array[Dictionary]=[]
	if not field_terminal_enabled() or phase!="station" or task==null or task.mode!="deliver" or task.done or task.failed or not bool(task.state.get("started",false)):return options
	if _is_lan_client():
		for node in _get_network_props():
			if not is_instance_valid(node) or not node is Sprite2D or not node.visible or int(node.get_meta("mission_prop_objective",-1))!=task.index:continue
			var slot:=int(node.get_meta("mission_prop_variant",0))-90
			if slot==0:
				if not bool(task.state.get("dispatch_terminal_started",false)):
					options.append({"pos":node.global_position,"caption":"ОТКРЫТЬ ЖУРНАЛ ДОСТАВКИ","radius":42.,"slot":0,"token":task.index*4})
			elif slot>=1 and slot<=3 and node.texture==MissionObjective.DISPATCH_TICKET_ART[slot-1]:
				options.append({"pos":node.global_position,"caption":"ЗАБРАТЬ · "+MissionObjective.DISPATCH_TICKET_NAMES[slot-1],"radius":30.,"slot":slot,"token":task.index*4+slot})
	else:
		for slot in 4:
			var option:=task.dispatch_action_offer(slot)
			if not option.is_empty():
				option["token"]=task.index*4+slot;options.append(option)
	return options

func _nearest_dispatch_action(actor:PlayerEntity,radius:float,local_range:=false)->Dictionary:
	if not is_instance_valid(actor):return {}
	var result:Dictionary={};var best:=radius
	for task in objectives:
		for option in _dispatch_action_options(task):
			var d:=actor.global_position.distance_to(Vector2(option.pos))
			if d>best or (local_range and d>float(option.radius)):continue
			best=d;result={"offer":option,"distance":d,"token":int(option.token)}
	return result

func _perform_dispatch_action(actor:PlayerEntity,token:int)->bool:
	if _is_lan_client() or not field_terminal_enabled() or phase!="station" or not _medical_search_eligible(actor) or token<0:return false
	var index:=token>>2
	if index>=objectives.size() or not objectives[index].perform_dispatch_action(token&3,actor):return false
	_update_station_markers()
	_publish_mission_state(objectives[index])
	if is_instance_valid(_markers):_markers.queue_redraw()
	return true

func _request_dispatch_action(actor:PlayerEntity)->bool:
	if not _medical_search_eligible(actor):return false
	var nearby:=_nearest_dispatch_action(actor,42.,true)
	if nearby.is_empty():return false
	if _is_lan_client():
		get_node("/root/NetworkManager").send_client_context_action("dispatch_record",int(nearby.token))
		return true
	return _perform_dispatch_action(actor,int(nearby.token))

func dispatch_guidance(task:MissionObjective,actor:PlayerEntity)->Dictionary:
	if not is_instance_valid(actor):return {}
	var options:=_dispatch_action_options(task)
	if options.is_empty():return {}
	options.sort_custom(func(a,b):return Vector2(a.pos).distance_squared_to(actor.global_position)<Vector2(b.pos).distance_squared_to(actor.global_position))
	var selected:Dictionary=options[0]
	var slot:=int(selected.slot)
	return {"target":Vector2(selected.pos),"title":"ЖУРНАЛ" if slot==0 else MissionObjective.DISPATCH_TICKET_NAMES[slot-1],"pins":options}

# Same native matte field card as the mission HUD. Every prompt retains
# its existing caption and interaction priority; measure the actual text
# instead of leaving a wide invisible rectangle over other world labels.
func _make_field_action_prompt(prompt_name:String)->Label:
	var label:=Label.new();label.name=prompt_name;label.z_index=9
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	label.add_theme_font_size_override("font_size",12)
	label.add_theme_color_override("font_color",VietnamTheme.COL_CREAM)
	label.add_theme_color_override("font_outline_color",VietnamTheme.COL_DARK)
	label.add_theme_constant_override("outline_size",1)
	var style:=VietnamTheme.flat_style(Color(0.13,0.18,0.105,.94),VietnamTheme.COL_DARK,1,1,6,2)
	style.border_width_bottom=2;style.shadow_size=1;style.shadow_color=Color(0,0,0,.40)
	label.add_theme_stylebox_override("normal",style)
	add_child(label)
	return label

func _place_field_action_prompt(label:Label,caption:String,at:Vector2,offset_y:float)->void:
	if label.text!=caption:
		label.text=caption
		label.add_theme_color_override("font_color",VietnamTheme.COL_GOLD if caption.begins_with("[E]") else VietnamTheme.COL_CREAM)
		var width:=VietnamTheme.FONT_BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
		label.size=Vector2(ceilf(width)+16.,22.)
	label.global_position=at+Vector2(-label.size.x*.5,offset_y);label.show()

# Local-only readable interaction hint, separate from the ground rings.
func _update_dispatch_prompt(actor:PlayerEntity)->void:
	if is_instance_valid(_dispatch_prompt):_dispatch_prompt.hide()
	if phase not in ["station","extraction"] or not is_instance_valid(actor) or actor.is_dead or actor.airlift_active or actor.map_open:return
	if is_instance_valid(_field_terminal) and _field_terminal.visible:return
	var nearest:=_nearest_field_terminal_offer(actor,135.) if field_terminal_enabled() else {}
	var medical:=_nearest_medical_search(actor,135.)
	var archive:=_nearest_archive_action(actor,135.)
	var rescue_prep:=_nearest_rescue_prepare(actor,135.)
	var capture_prep:=_nearest_capture_prepare(actor,135.)
	var dispatch_action:=_nearest_dispatch_action(actor,135.)
	var medical_stock:=_nearest_medical_stock(actor,135.)
	var caption:=""
	var at:=Vector2.ZERO
	var physical:=medical
	var physical_radius:=36.
	if not archive.is_empty() and (physical.is_empty() or float(archive.distance)<float(physical.distance)):
		physical=archive
		physical_radius=float(archive.offer.radius)
	if not rescue_prep.is_empty() and (physical.is_empty() or float(rescue_prep.distance)<float(physical.distance)):
		physical=rescue_prep
		physical_radius=float(rescue_prep.offer.radius)
	if not capture_prep.is_empty() and (physical.is_empty() or float(capture_prep.distance)<float(physical.distance)):
		physical=capture_prep;physical_radius=float(capture_prep.offer.radius)
	if not dispatch_action.is_empty() and (physical.is_empty() or float(dispatch_action.distance)<float(physical.distance)):
		physical=dispatch_action;physical_radius=float(dispatch_action.offer.radius)
	if not medical_stock.is_empty() and (physical.is_empty() or float(medical_stock.distance)<float(physical.distance)):
		physical=medical_stock;physical_radius=float(medical_stock.offer.radius)
	var diary_handoff:=not archive.is_empty() and int(archive.offer.get("cargo_slot",0))==actor.player_index and (actor.carrying_cargo or bool(archive.offer.get("packed",false)))
	if diary_handoff:
		physical=archive;physical_radius=float(archive.offer.radius)
	var use_physical:bool=not physical.is_empty() and (diary_handoff or nearest.is_empty() or (float(nearest.distance)>50. and float(physical.distance)<float(nearest.distance)))
	if use_physical:
		var offer:Dictionary=physical.offer
		at=Vector2(offer.pos)
		var stock_action:=bool(physical.get("stock_action",false))
		var handoff:=int(offer.get("cargo_slot",0))==actor.player_index and (actor.carrying_cargo or bool(offer.get("packed",false)))
		var ready:bool=float(physical.distance)<=physical_radius and (_archive_actor_eligible(actor) if handoff else (_medical_stock_eligible(actor) if stock_action else _medical_search_eligible(actor)))
		caption=("[E] " if ready else "ПОДОЙДИТЕ · ")+str(offer.caption)
		if stock_action and float(physical.distance)<=physical_radius and actor.medkits>=PlayerEntity.MAX_MEDKITS:
			caption="АПТЕЧКИ ПОЛНЫ · ЗАПАС %d/3"%int(offer.stock)
		if actor.carrying_cargo and not handoff:caption="СНАЧАЛА ПОЛОЖИТЕ ГРУЗ"
	elif not nearest.is_empty():
		var offer:Dictionary=nearest.offer
		at=Vector2(offer.pos)
		var title:=str(offer.title).get_slice("/",1).strip_edges()
		if str(offer.kind)=="stamps":title="ПОДТВЕРДИТЬ ПЕЧАТИ"
		if title.is_empty():title="ПОЛЕВОЙ ТЕРМИНАЛ"
		var ready:bool=float(nearest.distance)<=50. and not actor.input_locked and not actor.carrying_cargo and not actor.stratagem_input_active and not actor.stratagem_holding and not actor.is_fitting_backwear()
		caption=("[E] " if ready else "ПОДОЙДИТЕ · ")+title
		if actor.carrying_cargo:caption="СНАЧАЛА ПОЛОЖИТЕ ГРУЗ"
	else:
		# A not-yet-started receipt task still has an entry point.
		for task in objectives:
			if task.mode!="deliver" or task.done or task.failed or task.stage!=0 or bool(task.state.get("started",false)):continue
			var base:Vector2=task.state.get("dispatch_base",task.zone)
			if actor.global_position.distance_to(base)>135.:continue
			if objectives.any(func(other):return other!=task and bool(other.state.get("started",false)) and not other.done and not other.failed):continue
			at=base;caption="ПОЛЕВОЙ СТОЛ · ПОДОЙДИТЕ";break
	if caption.is_empty():return
	if not is_instance_valid(_dispatch_prompt):_dispatch_prompt=_make_field_action_prompt("DispatchDeskPrompt")
	_place_field_action_prompt(_dispatch_prompt,caption,at,-61.)


func _close_field_terminal()->void:
	if is_instance_valid(_field_terminal):_field_terminal.hide()
	if is_instance_valid(_field_terminal_actor) and _field_terminal_actor.died.is_connected(_on_field_terminal_actor_died):_field_terminal_actor.died.disconnect(_on_field_terminal_actor_died)
	if is_instance_valid(_field_terminal_actor) and not _field_terminal_actor.airlift_active:
		_field_terminal_actor.input_locked=false
	_field_terminal_actor=null
	_field_terminal_obj=null
	_field_terminal_key=""

func _on_field_terminal_actor_died(_actor:CreatureBase)->void:
	_close_field_terminal()

# The offer is authoritative, not the snapshot taken when the panel opened.
# Validate immediately on submission as well as on the next world tick.
func _field_terminal_session_valid()->bool:
	if not field_terminal_enabled() or _finished or phase not in ["station","extraction"]:return false
	if not is_instance_valid(_field_terminal_actor) or _field_terminal_actor.is_queued_for_deletion() or _field_terminal_actor.is_dead or _field_terminal_actor.airlift_active or _field_terminal_actor.map_open:return false
	if not is_instance_valid(_field_terminal_obj) or _field_terminal_obj.done:return false
	if _field_terminal_obj is MissionObjective and (_field_terminal_obj.failed or phase!="station"):return false
	if _field_terminal_target_index(_field_terminal_obj)<0:return false
	var offer:Dictionary=_available_field_terminal_offer(_field_terminal_obj)
	return not offer.is_empty() and str(offer.get("key",""))==_field_terminal_key and _field_terminal_actor.global_position.distance_to(Vector2(offer.pos))<=60.

func _confirm_field_terminal()->void:
	if not _field_terminal_session_valid():
		_close_field_terminal()
		return
	var obj_index:int=_field_terminal_target_index(_field_terminal_obj)
	var key:=_field_terminal_key
	var evidence:Array=[]
	if key in ["rescue_manifest","survey_chart","search_bearings","commander_chronicle","escort_intake","escort_route_chart","dispatch_receipts","sov_power_receipt"]:
		evidence=_field_terminal.puzzle.get("values",[]).duplicate()
		if not _field_record_matches(_available_field_terminal_offer(_field_terminal_obj),evidence):
			_close_field_terminal();return
	if _is_lan_client():
		if obj_index>=0:_rpc_request_confirm_field_terminal.rpc_id(1,obj_index,key,evidence)
		_close_field_terminal()
	elif _is_lan_host():
		_host_confirm_field_terminal(obj_index,key,_field_terminal_actor,evidence)
		_close_field_terminal()
	else:
		_field_terminal_obj.confirm_field_terminal(key)
		_close_field_terminal()

@rpc("any_peer","reliable")
func _rpc_request_confirm_field_terminal(obj_index:int,key:String,evidence:Array=[])->void:
	if not _is_lan_host():return
	var nm:=get_node("/root/NetworkManager")
	var slot:int=nm.get_peer_slot(multiplayer.get_remote_sender_id())
	if slot<2 or slot>MAX_PLAYERS:return
	_host_confirm_field_terminal(obj_index,key,_get_player_by_index(slot),evidence)

func _field_terminal_target_index(target:Variant)->int:
	if target==null:return -1
	if target is MissionObjective:return target.index
	var side_idx:=side_jobs.find(target)
	return objectives.size()+side_idx if side_idx>=0 else -1

func _field_terminal_target_by_index(idx:int)->Variant:
	if idx>=0 and idx<objectives.size():return objectives[idx]
	var side_idx:=idx-objectives.size()
	if side_idx>=0 and side_idx<side_jobs.size():return side_jobs[side_idx]
	return null

func _field_record_matches(offer:Dictionary,evidence:Array)->bool:
	if str(offer.get("key","")) not in ["rescue_manifest","survey_chart","search_bearings","commander_chronicle","escort_intake","escort_route_chart","dispatch_receipts","sov_power_receipt"]:return false
	var actual:Array=offer.get("target",[])
	if str(offer.get("key",""))=="search_bearings":actual=MissionObjective.SEARCH_RECORD.answers(actual)
	if str(offer.get("key",""))=="commander_chronicle":actual=MissionObjective.CHRONICLE.chronological(actual)
	if actual.is_empty() or evidence.size()!=actual.size():return false
	for i in evidence.size():
		if not evidence[i] is int or int(evidence[i])!=int(actual[i]):return false
	return true

func _host_confirm_field_terminal(obj_index:int,key:String,actor:PlayerEntity,evidence:Array=[])->void:
	if _finished or not field_terminal_enabled() or phase not in ["station","extraction"]:return
	if not is_instance_valid(actor) or actor.is_queued_for_deletion() or actor.is_dead or actor.airlift_active or actor.carrying_cargo:return
	var target:Variant=_field_terminal_target_by_index(obj_index)
	if target==null or target.done or not target.has_method("field_terminal_offer"):return
	if target is MissionObjective and (target.failed or phase!="station"):return
	var offer:Dictionary=target.field_terminal_offer()
	if offer.is_empty() or str(offer.get("key",""))!=key or actor.global_position.distance_to(Vector2(offer.pos))>60.:return
	if key in ["rescue_manifest","survey_chart","search_bearings","commander_chronicle","escort_intake","escort_route_chart","dispatch_receipts","sov_power_receipt"] and not _field_record_matches(offer,evidence):return
	if not target.confirm_field_terminal(key):return
	_rpc_apply_field_terminal_confirm.rpc(obj_index,key)

@rpc("authority","call_local","reliable")
func _rpc_apply_field_terminal_confirm(obj_index:int,key:String)->void:
	var target:Variant=_field_terminal_target_by_index(obj_index)
	if _is_lan_client() and target!=null and not target.done and not (target is MissionObjective and target.failed):
		var offers:Variant=mission_state.get("fto",null)
		if offers is Dictionary and str(offers.get(obj_index,{}).get("key",""))==key:offers.erase(obj_index)
		if target.has_method("apply_remote_field_terminal_confirm"):
			target.apply_remote_field_terminal_confirm(key)
		elif target.has_method("confirm_field_terminal"):
			target.confirm_field_terminal(key)
	if _field_terminal_obj!=null and _field_terminal_target_index(_field_terminal_obj)==obj_index and _field_terminal_key==key:
		_close_field_terminal()

func _tick_field_terminal()->void:
	if not is_instance_valid(_field_terminal) or not _field_terminal.visible:return
	if not _field_terminal_session_valid():
		_close_field_terminal()


# The mission arbitrates E before child unhandled-input callbacks, so the
# nearest jeep or mech reacts once and only to the actual local operative.
func _input(event:InputEvent)->void:
	if _finished:return
	# Handle release before GUI dispatch so no press/hold can leak a ping
	# into a newly opened menu. The map keeps its existing own buttons.
	if event is InputEventMouseMotion and _quick_radio_held and is_instance_valid(_quick_radio_wheel) and _quick_radio_wheel.visible:
		_quick_radio_wheel.select_pointer(event.position)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE:
		var actor:=_get_local_player()
		if event.pressed and _quick_radio_eligible(actor):
			_begin_quick_radio(event.position,get_global_mouse_position())
			get_viewport().set_input_as_handled();return
		if not event.pressed and _quick_radio_held:
			_finish_quick_radio(event.position)
			get_viewport().set_input_as_handled();return
	if _quick_radio_held and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		_cancel_quick_radio();get_viewport().set_input_as_handled();return
	if not event is InputEventKey or not event.pressed or event.echo:return
	if event.keycode!=KEY_E and event.physical_keycode!=KEY_E:return
	if is_instance_valid(hud) and hud.is_paused:return
	var actor:=_get_local_player()
	if not is_instance_valid(actor) or actor.is_dead or actor.map_open or actor.airlift_active:return
	if is_instance_valid(_field_terminal) and _field_terminal.visible:
		_close_field_terminal();get_viewport().set_input_as_handled();return
	# Ordinary vehicle aid is a voluntary modifier action. Never let
	# Alt+E turn into an accidental dismount, including when no aid is due.
	var cabin_car:=_ordinary_jeep_for_rider(actor)
	if is_instance_valid(cabin_car):
		if event.alt_pressed and not event.shift_pressed:
			if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("ally_aid",1)
			else:_request_ally_aid(actor,true)
			get_viewport().set_input_as_handled();return
		if not event.alt_pressed and not event.shift_pressed:return # ordinary E belongs to the jeep
	if is_instance_valid(field_crossings) and (field_crossings.sessions.has(actor.player_index) or event.shift_pressed and not field_crossings.action_for(actor,true).is_empty()):
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_crossing",int(event.shift_pressed))
		else:field_crossings.interact(actor,event.shift_pressed)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(field_relays) and (field_relays.sessions.has(actor.player_index) or event.shift_pressed and not field_relays.action_for(actor,true).is_empty()):
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_relay",int(event.shift_pressed))
		else:field_relays.interact(actor,event.shift_pressed)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(field_medical_transport) and (event.alt_pressed or event.shift_pressed):
		var med_car:JeepM151=field_medical_transport.nearby(actor)
		var repair_priority:bool=event.shift_pressed and is_instance_valid(field_packs) and (field_packs.sessions.has(actor.player_index) or field_packs._request_for_driver(actor.player_index)>0)
		if is_instance_valid(med_car) and not repair_priority and (event.alt_pressed or not field_medical_transport.action_for(actor).is_empty()):
			if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_medical_transport",int(event.alt_pressed))
			else:field_medical_transport.interact(actor,event.alt_pressed)
			get_viewport().set_input_as_handled();return
	if event.shift_pressed and is_instance_valid(field_devices) and not field_devices.action_for(actor,true).is_empty() and not field_packs.sessions.has(actor.player_index) and not field_packs.repair_requests.has(actor.player_index):
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_device",1)
		else:field_devices.interact(actor,true)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(field_packs) and (field_packs.sessions.has(actor.player_index) or field_packs.repair_requests.has(actor.player_index) or event.shift_pressed):
		var pack_action:Dictionary=field_packs.action_for(actor,event.shift_pressed)
		if not pack_action.is_empty() and str(pack_action.action)!="none":
			if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_pack",int(event.shift_pressed))
			else:field_packs.interact(actor,event.shift_pressed)
			get_viewport().set_input_as_handled();return
	if actor.is_aiding_ally():
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("ally_aid")
		else:_request_ally_aid(actor)
		get_viewport().set_input_as_handled();return
	if _open_field_terminal(actor):
		get_viewport().set_input_as_handled();return
	if _request_medical_search(actor) or _request_archive_action(actor) or _request_rescue_prepare(actor) or _request_capture_prepare(actor) or _request_dispatch_action(actor) or _request_medical_stock(actor):
		get_viewport().set_input_as_handled();return
	# Neutral survivor interaction has priority only for an unclaimed
	# nearby NPC. It does not swallow another ordinary E action.
	if not _nearest_rescue_target(actor).is_empty():
		if _is_lan_client():get_node("/root/NetworkManager").send_client_context_action("rescue_claim")
		else:_claim_nearest_rescue(actor)
		get_viewport().set_input_as_handled()
		return
	if phase=="extraction" and extraction_state=="idle" and _near_extraction_terminal(actor) and not actor.input_locked:
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("extract")
		else:_request_extraction_at(actor)
		get_viewport().set_input_as_handled()
		return
	if _escort_near_obstacle(actor):
		get_viewport().set_input_as_handled()
		return
	# A repair operative gets the contextual action before boarding. Ordinary
	# E still exits/boards vehicles; Shift+E approves only an actual request.
	if is_instance_valid(field_packs):
		var repair_action:Dictionary=field_packs.action_for(actor)
		if str(repair_action.get("action",""))=="repair" or (str(repair_action.get("action",""))=="take" and field_packs.packs[int(repair_action.id)].kind=="pack_repair"):
			if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_pack",0)
			else:field_packs.interact(actor)
			get_viewport().set_input_as_handled();return
	var vehicle:=FurryMech.nearest_for(actor)
	var jeep:=JeepM151.nearest_for(actor)
	if event.shift_pressed and is_instance_valid(jeep) and jeep.medical_variant:
		get_viewport().set_input_as_handled();return
	if is_instance_valid(jeep) and (actor in jeep.riders or not is_instance_valid(vehicle) or (vehicle.driver!=actor and jeep.global_position.distance_to(actor.global_position)<=vehicle.global_position.distance_to(actor.global_position))):return
	if is_instance_valid(vehicle):
		if event.shift_pressed:
			get_viewport().set_input_as_handled();return
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("mech")
		else:vehicle.toggle_pilot(actor)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(_nearest_trophy_for(actor)):
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("trophy")
		else:_collect_nearest_trophy(actor)
		get_viewport().set_input_as_handled();return
	if not event.shift_pressed and is_instance_valid(_shared_supply_near(actor)):
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("shared_supply",int(event.alt_pressed))
		else:_request_shared_supply(actor,event.alt_pressed)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(field_crossings) and not event.shift_pressed and not field_crossings.action_for(actor).is_empty():
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_crossing",0)
		else:field_crossings.interact(actor)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(field_relays) and not event.shift_pressed and not field_relays.action_for(actor).is_empty():
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_relay",0)
		else:field_relays.interact(actor)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(field_stretchers) and not event.shift_pressed and not field_stretchers.action_for(actor).is_empty():
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_stretcher",0)
		else:field_stretchers.interact(actor)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(field_devices) and not field_devices.action_for(actor,event.shift_pressed).is_empty():
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_device",int(event.shift_pressed))
		else:field_devices.interact(actor,event.shift_pressed)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(field_signal_mists) and not event.shift_pressed and not field_signal_mists.action_for(actor).is_empty():
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_signal_mist",0)
		else:field_signal_mists.interact(actor)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(field_packs):
		var pack_action:Dictionary=field_packs.action_for(actor)
		if not pack_action.is_empty() and str(pack_action.action)!="none":
			if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("field_pack",0)
			else:field_packs.interact(actor)
			get_viewport().set_input_as_handled();return
	if is_instance_valid(_nearest_ally_patient(actor)):
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("ally_aid")
		else:_request_ally_aid(actor)
		get_viewport().set_input_as_handled();return
	if not event.shift_pressed and not event.alt_pressed and _request_delta_close(actor):
		get_viewport().set_input_as_handled();return


# Independent UI state: pressing G only selects/cancels its own card.
# The explicit confirmation calls the unchanged existing game action.
func _request_grenade_selection(actor:PlayerEntity,enabled:bool)->void:
	if not is_instance_valid(actor):return
	actor.operation_selection_seq+=1
	actor.set_operation_grenade_selection(enabled)
	if not actor.operation_grenade_selected and is_instance_valid(_game_throw_preview):_game_throw_preview.hide()
	if _is_lan_client():
		actor.operation_selection_pending=true
		get_node("/root/NetworkManager").send_client_weapon_action("inventory_select",(actor.operation_selection_seq<<1)|int(enabled))

func _confirm_grenade_selection(actor:PlayerEntity)->void:
	if not is_instance_valid(actor) or not actor.operation_grenade_selected:return
	var confirmed:=actor.can_select_operation_grenade()
	var point:Variant=actor.game_throw_destination(get_global_mouse_position()) if actor.game_throw_charging and not _is_lan_client() else null
	actor.operation_selection_seq+=1
	actor.operation_confirm_click_latch=true
	actor.set_operation_grenade_selection(false)
	if _is_lan_client():
		actor.operation_selection_pending=true
		get_node("/root/NetworkManager").send_client_weapon_action("grenade",actor.operation_selection_seq)
	elif confirmed:actor.throw_operation_grenade(point)
	if is_instance_valid(_game_throw_preview):_game_throw_preview.hide()


func _unhandled_input(event: InputEvent) -> void:
	if _finished or stratagem_controller == null or not is_instance_valid(stratagem_controller):
		return
	var intro_actor:=_get_local_player()
	if is_instance_valid(intro_actor) and intro_actor.airlift_active:return
	# This scene overrides the base handler. The dead local viewer must
	# actually reach the existing spectator camera route, exactly once.
	if is_spectating() and _spectator_cycle_direction(event)!=0:
		super._unhandled_input(event);return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if (ke.keycode==KEY_G or ke.physical_keycode==KEY_G) and ke.pressed and not ke.echo:
			var carrier := _get_local_player()
			if is_instance_valid(carrier) and carrier.carrying_cargo and not carrier.map_open:
				if carrier.operation_grenade_selected or carrier.operation_selection_pending:_request_grenade_selection(carrier,false)
				if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("cargo_drop")
				else:
					for obj in objectives:
						obj.put_down(carrier)
					_put_down_side_cargo(carrier)
				get_viewport().set_input_as_handled()
				return
			if strict_operation_slots and is_instance_valid(carrier) and not carrier.map_open and not stratagem_controller.menu_open and not stratagem_controller.armed_stratagem_id:
				_request_grenade_selection(carrier,not carrier.operation_grenade_selected)
				get_viewport().set_input_as_handled()
				return
		if ke.pressed and not ke.echo and is_instance_valid(intro_actor) and intro_actor.operation_grenade_selected and (ke.keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_TAB,KEY_ESCAPE,KEY_CTRL] or ke.physical_keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_TAB,KEY_ESCAPE,KEY_CTRL]):
			_request_grenade_selection(intro_actor,false)
		if ke.keycode == KEY_CTRL:
			var local:=_get_local_player()
			if is_instance_valid(local) and local.map_open:
				get_viewport().set_input_as_handled()
				return
			if not ke.echo:
				stratagem_controller.set_menu_open(ke.pressed, self)
				var player:=_get_local_player()
				if is_instance_valid(player):player.stratagem_input_active=stratagem_controller.menu_open
				if is_instance_valid(_hud):_hud.update_stratagem_ui(stratagem_controller,self)
			return
		if stratagem_controller.menu_open and ke.pressed and not ke.echo:
			var dir := ""
			match ke.keycode:
				KEY_UP, KEY_W:
					dir = StratagemData.DIR_UP
				KEY_DOWN, KEY_S:
					dir = StratagemData.DIR_DOWN
				KEY_LEFT, KEY_A:
					dir = StratagemData.DIR_LEFT
				KEY_RIGHT, KEY_D:
					dir = StratagemData.DIR_RIGHT
			if dir != "":
				stratagem_controller.push_direction(dir, self)
				var radio_player:=_get_local_player()
				if is_instance_valid(radio_player):
					radio_player.stratagem_input_active=stratagem_controller.menu_open
					radio_player.stratagem_holding=not stratagem_controller.armed_stratagem_id.is_empty()
				if is_instance_valid(_hud):_hud.update_stratagem_ui(stratagem_controller,self)
				var vp := get_viewport()
				if vp:
					vp.set_input_as_handled()
			return
	if event is InputEventMouseButton and is_instance_valid(intro_actor) and intro_actor.operation_grenade_selected:
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			_request_grenade_selection(intro_actor,false)
			get_viewport().set_input_as_handled()
			return
		if event.button_index==MOUSE_BUTTON_LEFT:
			if _is_lan_client():
				if event.pressed:_confirm_grenade_selection(intro_actor)
			elif event.pressed:intro_actor.begin_game_throw_charge()
			elif intro_actor.game_throw_charging:_confirm_grenade_selection(intro_actor)
			get_viewport().set_input_as_handled()
			return
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:_request_grenade_selection(intro_actor,false)
	if event is InputEventMouseButton and stratagem_controller.armed_stratagem_id != "":
		var local:=_get_local_player()
		var mb:=event as InputEventMouseButton
		if mb.button_index==MOUSE_BUTTON_RIGHT and mb.pressed:
			_cancel_stratagem_charge();stratagem_controller.cancel_armed()
			if is_instance_valid(local):local.stratagem_holding=false
			get_viewport().set_input_as_handled()
			return
		if mb.button_index==MOUSE_BUTTON_LEFT:
			if mb.pressed:_begin_stratagem_charge(local)
			else:_release_stratagem_charge(local,get_global_mouse_position())
			get_viewport().set_input_as_handled()
			return


static func reinforcement_budget_for_players(count:int)->int:
	return 5*clampi(count,1,4)

func has_fallen_operatives()->bool:
	for p in players:
		if is_instance_valid(p) and p.is_dead:return true
	return false

func _remote_stratagem_controller(slot:int)->StratagemController:
	if _remote_stratagem_controllers.has(slot):return _remote_stratagem_controllers[slot]
	var nm:=get_node("/root/NetworkManager")
	var extra:Array[String]=[]
	extra.assign(nm.operation_stratagems.get(slot,nm.DEFAULT_STRATAGEMS))
	var ctrl:=StratagemController.new();add_child(ctrl);ctrl.configure(extra,nm.get_operation_upgrade_levels(slot),true,nm.get_operation_pack_branches(slot))
	ctrl.beacon_thrown.connect(_announce_stratagem_beacon.bind(ctrl,slot))
	_remote_stratagem_controllers[slot]=ctrl
	return ctrl

func _on_client_stratagem_requested(peer_id:int,id:String,target:Vector2)->void:
	if not _is_lan_host() or _finished:return
	var nm:=get_node("/root/NetworkManager")
	var slot:int=nm.get_peer_slot(peer_id)
	var caller:=_get_player_by_index(slot)
	if not is_instance_valid(caller) or caller.is_dead or caller.input_locked or not target.is_finite():return
	var ctrl:=_remote_stratagem_controller(slot)
	if not ctrl.slots.has(id):return
	var avail:=ctrl.is_stratagem_available(id,self)
	if not bool(avail.get("ok",false)):
		nm.send_world_event("stratagem_reject",{"slot":slot,"reason":str(avail.get("reason","НЕДОСТУПНО"))})
		return
	var pos:=caller.global_position+(target-caller.global_position).limit_length(280.)
	ctrl.armed_stratagem_id=id
	ctrl.throw_beacon(pos,caller,self)

func _announce_stratagem_beacon(id:String,pos:Vector2,ctrl:StratagemController,slot:int)->void:
	if not _is_lan_host() or ctrl.active_beacons.is_empty():return
	var beacon:Dictionary=ctrl.active_beacons.back()
	get_node("/root/NetworkManager").send_world_event("stratagem_beacon",{"slot":slot,"id":id,"pos":pos,"origin":beacon.caller_pos,"delay":beacon.max_timer})

func _on_lobby_event_received(event_name:String,payload:Dictionary)->void:
	if event_name=="delta_action_sound":
		if _is_lan_client():preload("res://scripts/audio/vietnam_audio.gd").receive(self,payload)
		return
	if event_name=="delta_game_warning":
		if _is_lan_client():
			if str(payload.get("kind",""))=="cancel":_cancel_delta_warning_token(int(payload.get("token",0)))
			else:present_delta_warning(payload.get("point",Vector2.INF),float(payload.get("duration",0.)),str(payload.get("kind","")),true,int(payload.get("token",0)))
		return
	if event_name=="delta_game_burst":
		if _is_lan_client():present_delta_burst(payload.get("point",Vector2.INF),true)
		return
	if event_name=="jeep_emergency_exit":
		if _is_lan_client():
			var car:JeepM151=_replica_jeeps.get(int(payload.get("id",0)))
			var exits:Variant=payload.get("exits",[])
			if exits is Array and exits.size()<=4:
				if is_instance_valid(car):car.apply_emergency_exit_visual(exits,self)
				else:
					for entry in exits:
						if not entry is Dictionary:continue
						var actor:=_get_player_by_index(int(entry.get("slot",0)))
						if is_instance_valid(actor):actor.begin_jeep_eject(entry.get("origin",actor.global_position),entry.get("point",actor.global_position),entry.get("dir",Vector2.RIGHT))
		return
	if event_name=="ally_aid_state":
		if _is_lan_client():_apply_ally_aid_visual_event(payload)
		return
	if event_name=="mission_cue_audio":
		if _is_lan_client():
			_ensure_mission_cue_audio();_mission_cue_audio.accept_confirmed(self,payload)
		return
	# Keep current hazard/modifier delivery and the one compact operations notice area.
	if _is_lan_client() and event_name in ["mission_message","pickup_msg"] and is_instance_valid(_hud):
		var notice:=str(payload.get("text",""))
		if event_name=="pickup_msg":notice="P%d · %s"%[int(payload.get("slot",1)),notice]
		_hud.add_message(notice)
		if notice.begins_with("РАДИО · "):_play_quick_radio_ack()
		return
	if event_name=="hazard_layout":
		if _is_lan_client() and is_instance_valid(hazards):hazards.apply_base_layout(payload.get("layout"))
		return
	if event_name == "modifier_revealed":
		var revealed_mods: Array = []
		for id in payload.get("mod_ids", []):
			var mod := MissionModifiers.get_by_id(str(id))
			if not mod.is_empty():revealed_mods.append(mod)
		_show_confirmed_modifier_reveal(int(payload.get("station", -1)), revealed_mods)
		return
	super._on_lobby_event_received(event_name,payload)
	if not _is_lan_client():return
	if not is_instance_valid(stratagem_controller):return
	var actor:=_get_player_by_index(int(payload.get("slot",0)))
	if event_name=="stratagem_beacon":
		stratagem_controller.receive_confirmed_beacon(str(payload.get("id","")),payload.get("origin",Vector2.ZERO),payload.get("pos",Vector2.ZERO),float(payload.get("delay",3.)),actor,actor==_get_local_player(),self)
	elif event_name=="stratagem_reject" and actor==_get_local_player():
		_notify(str(payload.get("reason","НЕДОСТУПНО")))

func reinforcement_in_flight()->bool:
	return not _reinforcement_flight.is_empty()

# A delivered request and the existing arrival are a single squad resource.
# This is an ordinary game roster request; no additional time-based lockout.
func reinforcement_request_pending()->bool:
	var controllers:Array=[stratagem_controller]
	controllers.append_array(_remote_stratagem_controllers.values())
	for ctrl in controllers:
		if not is_instance_valid(ctrl):continue
		for request in ctrl.active_beacons:
			if str(request.get("id",""))=="reinforce":return true
	return false

func _sync_reinforcement_reserve()->void:
	if not _is_lan_client():
		mission_state["reinforcements_left"]=reinforcements_left
		mission_state["reinforcements_max"]=reinforcements_max
		mission_state["reserve_eta"]=reinforcements_regen_remaining
	if is_instance_valid(_hud):_hud.set_reinforcements(reinforcements_left,reinforcements_max,reinforcements_regen_remaining)


func _tick_reinforcement_regeneration(delta:float)->void:
	if _is_lan_client() or _finished or phase=="landing":return
	if reinforcements_left>0:
		if reinforcements_regen_remaining>0.:
			reinforcements_regen_remaining=0.;_sync_reinforcement_reserve()
		return
	# Full defeat retains its existing rule; at least one living teammate or
	# an already-reserved arrival keeps the operation and its timer active.
	if get_alive_players().is_empty() and not reinforcement_in_flight():return
	if reinforcements_regen_remaining<=0.:reinforcements_regen_remaining=REINFORCEMENT_REGEN_SECONDS
	reinforcements_regen_remaining=maxf(0.,reinforcements_regen_remaining-delta)
	if reinforcements_regen_remaining<=0. and reinforcements_max>0:
		reinforcements_left=1
		_notify("ПОДКРЕПЛЕНИЕ ВОССТАНОВЛЕНО: +1")
	_sync_reinforcement_reserve()


# Admission is a multiplayer lifecycle operation, independent of mission
# tasks. The roster/token are committed only after the new scene is ready.
func late_join_closed_reason()->String:
	if _finished:return "Операция завершена."
	if phase=="extraction" and extraction_state!="idle":return "Эвакуация уже началась."
	if phase not in ["landing","station","extraction"]:return "Операция недоступна."
	if reinforcements_left<=0:
		var wait:=ceili(reinforcements_regen_remaining)
		return "Подкрепления исчерпаны. Следующее через %d:%02d."%[wait/60,wait%60] if wait>0 else "Подкрепления исчерпаны."
	return ""

func late_join_spawn_position()->Vector2:
	if phase=="landing" or reinforcement_in_flight() or reinforcement_request_pending():return Vector2.INF
	var alive:=get_alive_players()
	var origin:=alive[0].global_position if not alive.is_empty() else landing_pos
	for i in range(32):
		var spot:=origin+Vector2.from_angle(float(i%8)*PI/4.)*(44.+float(i/8)*24.)
		var clear:=is_spawn_pos_walkable(spot,16.)
		for p in alive:
			if p.global_position.distance_to(spot)<35.:clear=false
		if clear:return spot.snapped(Vector2(.25,.25))
	return Vector2.INF

func _prepare_late_join_actor(p:PlayerEntity,spot:Vector2)->void:
	if not is_instance_valid(p):return
	# Waiting for arrival is not a death event. No corpse, casualty or reward.
	p.is_dead=true;p.health=0.
	if _is_lan_client():p.set_meta("late_join_arrival_pending",true)
	p.set_airlift_visual(spot,Vector2.ZERO,Vector2.DOWN,false)

func admit_late_join(slot:int,spot:Vector2)->bool:
	if not _is_lan_host() or not late_join_closed_reason().is_empty() or phase=="landing" or reinforcement_in_flight() or not spot.is_finite():return false
	if is_instance_valid(_get_player_by_index(slot)):return false
	var p:=_spawn_player_for_slot(slot)
	if not is_instance_valid(p):return false
	_equip_operation_actor(p,_get_local_player())
	_prepare_late_join_actor(p,spot)
	var slots:Array[int]=[slot]
	_begin_reinforcement_flight(slots,{slot:spot},spot,0)
	# Send the committed pool and currently authoritative objective rows in
	# the very first snapshot after admission, not a stale HUD update.
	var current:MissionObjective=objectives[station_index] if station_index>=0 and station_index<objectives.size() else null
	_publish_mission_state(current)
	return true

func accept_late_join_replica(slot:int,newcomer:bool)->void:
	if not _is_lan_client():return
	if newcomer:
		late_join_loading=false
		return
	var old:=_get_player_by_index(slot)
	if is_instance_valid(old):_remove_departed_player(old,false)
	var p:=_spawn_player_for_slot(slot)
	if is_instance_valid(p):
		_equip_operation_actor(p,_get_local_player())
		_prepare_late_join_actor(p,landing_pos)


# A call reserves exactly one existing team token per fallen slot. Recovery
# is confirmed only at touchdown; repeated requests cannot reserve it twice.
# Reinforcements prefer the casualty's actual death spot, not the initial
# landing or caller's cursor. Search only connected walkable dry ground and
# keep a visible safe gap from every living infected and other operatives.
const REINFORCE_CLEAR_RADIUS:=120.
const REINFORCE_SEARCH_RADIUS:=320.

func _reinforcement_ground_clear(point:Vector2,actor:PlayerEntity,reserved:Array,origin:Vector2)->bool:
	if not point.is_finite() or not is_spawn_pos_walkable(point,16.):return false
	for other in reserved:
		if point.distance_to(Vector2(other))<35.:return false
	for p in get_alive_players():
		if p!=actor and p.global_position.distance_to(point)<35.:return false
	if is_instance_valid(entities):
		for enemy in enemies():
			if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and not bool(enemy.get("is_dead")) and enemy.global_position.distance_to(point)<REINFORCE_CLEAR_RADIUS:return false
	return _reinforcement_route_clear(origin,point)

# A locally clear circle can still lie outside baked navigation or across
# an impassable grove. Confirm both the local approach and the connection
# to the operation's reachable landing component. A death in wading water
# can use the nearest projected navigation anchor, without moving the
# search origin or expanding the agreed search radius.
func _reinforcement_route_clear(origin:Vector2,point:Vector2)->bool:
	if not origin.is_finite() or not point.is_finite() or not _trophy_drop_nav_available():return false
	if not rescue_point_walkable(point):return false
	var nav:=current_room.nav_region.get_navigation_map()
	var anchor:=NavigationServer2D.map_get_closest_point(nav,origin)
	var local:=NavigationServer2D.map_get_path(nav,anchor,point,true)
	if anchor.distance_to(point)>2.:
		if local.is_empty() or local[0].distance_to(anchor)>2.5 or local[-1].distance_to(point)>2.5:return false
		var length:=0.
		for i in range(1,local.size()):length+=local[i-1].distance_to(local[i])
		if length>maxf(88.,origin.distance_to(point)*2.5)+anchor.distance_to(origin):return false
	var connected:=NavigationServer2D.map_get_path(nav,landing_pos,point,true)
	return point.distance_to(landing_pos)<=2. or (not connected.is_empty() and connected[-1].distance_to(point)<=2.5 and connected[0].distance_to(landing_pos)<=2.5)

func _find_reinforcement_ground(origin:Vector2,actor:PlayerEntity,reserved:Array)->Vector2:
	if not origin.is_finite() or not _trophy_drop_nav_available():return Vector2.INF
	# Validate the actual quantized touchdown position, not the nearby
	# unrounded sample. Rounding must not move inside the enemy gap.
	var direct:=origin.snapped(Vector2(.25,.25))
	if _reinforcement_ground_clear(direct,actor,reserved,origin):return direct
	# Rings ordered nearest first; no random teleport or unsafe fallback.
	for ring in range(1,9):
		var radius:=REINFORCE_SEARCH_RADIUS*float(ring)/8.
		var count:=maxi(8,ring*8)
		for i in count:
			var candidate:=(origin+Vector2.from_angle(float(i)*TAU/float(count))*radius).snapped(Vector2(.25,.25))
			if candidate.distance_to(origin)>REINFORCE_SEARCH_RADIUS+.01:continue
			if _reinforcement_ground_clear(candidate,actor,reserved,origin):return candidate
	return Vector2.INF

func revive_dead_players_at(pos:Vector2,medkit_bonus:int=0)->int:
	if _is_lan_client() or _finished or reinforcement_in_flight():return 0
	if reinforcements_left<=0:
		_notify("ПОДКРЕПЛЕНИЯ ИСЧЕРПАНЫ");return 0
	var slots:Array[int]=[]
	var spots:Dictionary={}
	for p in players:
		if not is_instance_valid(p) or not p.is_dead or reinforcements_left<=slots.size():continue
		var death:Vector2=p.get_meta("operation_death_pos",p.global_position)
		if not death.is_finite():death=pos
		if not p.has_meta("operation_death_pos"):p.set_meta("operation_death_pos",death)
		var selected:=_find_reinforcement_ground(death,p,spots.values())
		if not selected.is_finite():continue
		slots.append(p.player_index);spots[p.player_index]=selected
	if slots.is_empty():
		_notify("ПОДКРЕПЛЕНИЕ: НЕТ БЕЗОПАСНОЙ ПЛОЩАДКИ РЯДОМ");return 0
	slots.sort()
	var center:=Vector2.ZERO
	for spot in spots.values():center+=Vector2(spot)
	center/=float(spots.size())
	_begin_reinforcement_flight(slots,spots,center,medkit_bonus)
	return slots.size()


func _begin_reinforcement_flight(slots:Array[int],spots:Dictionary,pos:Vector2,medkit_bonus:int)->void:
	reinforcements_left-=slots.size()
	if reinforcements_left==0:reinforcements_regen_remaining=REINFORCEMENT_REGEN_SECONDS
	_reinforcement_flight_serial+=1
	_reinforcement_flight={"id":_reinforcement_flight_serial,"center":pos.clamp(Vector2.ZERO,Vector2(MissionGenerator.MAP_WIDTH, MissionGenerator.MAP_HEIGHT)).snapped(Vector2(.25,.25)),"age":0.,"slots":slots,"spots":spots,"landed":0,"bonus":medkit_bonus}
	_ensure_reinforcement_visual()
	_sync_reinforcement_reserve()
	_notify("ПОДКРЕПЛЕНИЕ В ПУТИ: %d (РЕЗЕРВ: %d)"%[slots.size(),reinforcements_left])

func _ensure_reinforcement_visual()->void:
	if is_instance_valid(_reinforcement_visual):return
	_reinforcement_visual=REINFORCEMENT_FLIGHT_VISUAL.new();_reinforcement_visual.name="ReinforcementFlight";add_child(_reinforcement_visual)

func _clear_reinforcement_visual()->void:
	if is_instance_valid(_airlift_audio):_airlift_audio.end_reinforcement()
	if not _reinforcement_flight.is_empty():present_airlift_wind(Vector2(_reinforcement_flight.center),0.)
	for slot in _reinforcement_flight.get("slots",[]):
		var player:=_get_player_by_index(int(slot))
		if is_instance_valid(player) and player.airlift_active:player.finish_airlift()
	if is_instance_valid(_reinforcement_visual):_reinforcement_visual.queue_free();_reinforcement_visual=null
	_reinforcement_flight.clear()

func _tick_reinforcement_flight(delta:float)->void:
	if not reinforcement_in_flight():return
	var flight:=_reinforcement_flight
	var slots:Array[int]=flight.slots
	var client:=_is_lan_client()
	var age:=float(flight.age)+delta
	if client:age=minf(age,_reinforcement_host_age+.12)
	flight.age=age
	if not client:
		for i in slots.size():
			var slot:=slots[i];var bit:=1<<(slot-1)
			if int(flight.landed)&bit:continue
			var p:=_get_player_by_index(slot)
			if not is_instance_valid(p):
				# A disconnected, never-delivered slot cannot consume a life.
				flight.landed=int(flight.landed)|bit;reinforcements_left=mini(reinforcements_max,reinforcements_left+1)
				if reinforcements_left>0:reinforcements_regen_remaining=0.
				_sync_reinforcement_reserve()
				continue
			if age<REINFORCEMENT_FLIGHT_VISUAL.touchdown_time(i):continue
			flight.landed=int(flight.landed)|bit
			if p.is_dead:
				if p.has_meta("operation_death_pos"):
					var death:Vector2=p.get_meta("operation_death_pos")
					var others:Array=[]
					for key in flight.spots:
						if int(key)!=slot:others.append(flight.spots[key])
					if not _reinforcement_ground_clear(Vector2(flight.spots[slot]),p,others,death):
						var alternative:=_find_reinforcement_ground(death,p,others)
						if not alternative.is_finite():
							# Enemies moved into the landing area; do not spend a
							# token on an unsafe arrival. Retry the ordinary call.
							p.finish_airlift();p.global_position=death
							if is_instance_valid(p.visual_root):p.visual_root.modulate.a=.35
							reinforcements_left=mini(reinforcements_max,reinforcements_left+1)
							reinforcements_regen_remaining=0.;_sync_reinforcement_reserve()
							_notify("ВЫСАДКА ОТМЕНЕНА — ЗОНА ЗАНЯТА")
							continue
						flight.spots[slot]=alternative
				p.resurrect(p.max_health,flight.spots[slot])
				p.remove_meta("operation_death_pos")
				p.finish_airlift()
				p.grant_spawn_invulnerability(2.)
				if int(flight.bonus)>0:p.refill_medkits(clampi(int(flight.bonus),0,PlayerEntity.MAX_MEDKITS))
				_notify("ПОДКРЕПЛЕНИЕ ВЫСАЖЕНО: %s"%p.player_name)
		if age>=REINFORCEMENT_FLIGHT_VISUAL.end_time(slots.size()):
			_clear_reinforcement_visual();return
	else:
		for slot in slots:
			if not (int(flight.landed)&(1<<(slot-1))):continue
			var p:=_get_player_by_index(slot)
			if is_instance_valid(p) and not p.is_dead:p.finish_airlift()
	_ensure_reinforcement_visual()
	_reinforcement_visual.present(flight.center,age,slots,flight.spots,int(flight.landed),self)
	_ensure_airlift_audio()
	var strength:=smoothstep(0.,REINFORCEMENT_FLIGHT_VISUAL.APPROACH,age)*(1.-smoothstep(REINFORCEMENT_FLIGHT_VISUAL.touchdown_time(maxi(0,slots.size()-1)),REINFORCEMENT_FLIGHT_VISUAL.end_time(slots.size()),age))
	_airlift_audio.present_reinforcement(self,int(flight.id),age,strength,Vector2(_reinforcement_visual.aircraft.position.x,Vector2(flight.center).y),int(flight.landed),slots,flight.spots)

func _pack_reinforcement_flight()->PackedByteArray:
	var out:=PackedByteArray()
	if not reinforcement_in_flight():return out
	var flight:=_reinforcement_flight
	out.resize(26);out.encode_u16(0,int(flight.id)%65536);out.encode_u16(2,roundi(float(flight.age)*100.))
	var mask:=0
	for slot in flight.slots:mask|=1<<(int(slot)-1)
	out[4]=mask;out[5]=int(flight.landed)
	var center:Vector2=flight.center
	out.encode_u16(6,roundi(center.x*4.));out.encode_u16(8,roundi(center.y*4.))
	for slot in flight.slots:
		var spot:Vector2=flight.spots[slot]
		out.encode_u16(10+(int(slot)-1)*4,roundi(spot.x*4.));out.encode_u16(12+(int(slot)-1)*4,roundi(spot.y*4.))
	return out

func _apply_reinforcement_flight(raw:Variant)->void:
	if not raw is PackedByteArray:return
	if raw.is_empty():
		if reinforcement_in_flight():_clear_reinforcement_visual()
		return
	if raw.size()!=26:return
	var data:PackedByteArray=raw
	var id:=data.decode_u16(0)
	if not reinforcement_in_flight() or id!=int(_reinforcement_flight.id):
		_clear_reinforcement_visual()
		var slots:Array[int]=[];var spots:Dictionary={}
		for slot in range(1,5):
			if not (int(data[4])&(1<<(slot-1))):continue
			slots.append(slot);spots[slot]=Vector2(data.decode_u16(10+(slot-1)*4),data.decode_u16(12+(slot-1)*4))*.25
		_reinforcement_flight={"id":id,"age":0.,"slots":slots,"spots":spots,"center":Vector2(data.decode_u16(6),data.decode_u16(8))*.25,"landed":int(data[5])}
	_reinforcement_host_age=float(data.decode_u16(2))*.01
	_reinforcement_flight.age=maxf(float(_reinforcement_flight.age),_reinforcement_host_age-.06)
	_reinforcement_flight.landed=int(data[5])

func _tick_reinforcements(delta:float)->void:
	if _finished or players.is_empty() or phase=="landing":return
	_tick_reinforcement_regeneration(delta)
	if not get_alive_players().is_empty():_auto_reinforce_timer=0.;return
	if reinforcement_in_flight() or reinforcement_request_pending():_auto_reinforce_timer=0.;return
	if reinforcements_left<=0:
		_notify("ОТРЯД УНИЧТОЖЕН — ПОДКРЕПЛЕНИЙ НЕТ");_finish_mission(false);return
	_auto_reinforce_timer+=delta
	if _auto_reinforce_timer>=2.5:
		_auto_reinforce_timer=0.
		revive_dead_players_at(landing_pos)


func _quick_radio_eligible(actor:PlayerEntity)->bool:
	return _rescue_claim_eligible(actor) and not _finished and not actor.is_aiding_ally() and not actor.stratagem_input_active and not actor.stratagem_holding and not actor.operation_grenade_selected and not (is_instance_valid(hud) and hud.is_paused) and not (is_instance_valid(_field_terminal) and _field_terminal.visible) and not (is_instance_valid(_hud) and is_instance_valid(_hud._tactical_panel) and _hud._tactical_panel.visible)


func _begin_quick_radio(screen_pos:Vector2,world_pos:Vector2)->void:
	_quick_radio_held=true;_quick_radio_elapsed=0.
	_quick_radio_screen=screen_pos;_quick_radio_world=world_pos


func _tick_quick_radio(delta:float)->void:
	if not _quick_radio_held:return
	if not _quick_radio_eligible(_get_local_player()):_cancel_quick_radio();return
	_quick_radio_elapsed+=delta
	if _quick_radio_elapsed<QUICK_RADIO_HOLD:return
	if not is_instance_valid(_quick_radio_wheel):
		var layer:=CanvasLayer.new();layer.layer=32;add_child(layer)
		_quick_radio_wheel=QUICK_RADIO_WHEEL.new();layer.add_child(_quick_radio_wheel)
	if not _quick_radio_wheel.visible:_quick_radio_wheel.open_at(_quick_radio_screen)
	_quick_radio_wheel.select_pointer(get_viewport().get_mouse_position())


func _finish_quick_radio(pointer:Vector2)->void:
	if not _quick_radio_held:return
	var actor:=_get_local_player()
	var valid:=_quick_radio_eligible(actor)
	var was_wheel:=_quick_radio_elapsed>=QUICK_RADIO_HOLD
	var selection:=-1
	if was_wheel and is_instance_valid(_quick_radio_wheel):
		_quick_radio_wheel.select_pointer(pointer)
		selection=_quick_radio_wheel.selected
	var point:=_quick_radio_world
	_cancel_quick_radio()
	if not valid:return
	if not was_wheel:_request_mission_ping(point)
	elif selection>=0:
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("quick_radio",selection)
		else:_confirm_quick_radio(actor,selection)


func _cancel_quick_radio()->void:
	_quick_radio_held=false;_quick_radio_elapsed=0.
	if is_instance_valid(_quick_radio_wheel):_quick_radio_wheel.close()


func _confirm_quick_radio(actor:PlayerEntity,index:int)->bool:
	if _is_lan_client() or _finished or not _rescue_claim_eligible(actor) or index<0 or index>=QUICK_RADIO_WHEEL.COMMANDS.size():return false
	var slot:=actor.player_index
	var now:=Time.get_ticks_msec()
	if now-int(_quick_radio_last.get(slot,-10000))<1000:return false
	_quick_radio_last[slot]=now
	var call_sign:=actor.player_name
	if call_sign=="Player":call_sign="Игрок"
	elif call_sign.begins_with("Player "):call_sign="Игрок "+call_sign.substr(7)
	_notify("РАДИО · %s: %s"%[call_sign,QUICK_RADIO_WHEEL.COMMANDS[index]])
	_play_quick_radio_ack()
	# Requests for attention use the already existing confirmed squad
	# ground mark. All other phrases are just short actual HUD messages.
	if index in [0,2,3]:
		var pg:=_append_confirmed_ping(actor.global_position,"ground",slot)
		if not pg.is_empty():_radio_requests[slot]=float(pg.ttl)
	return true


func _tick_radio_requests(delta:float)->void:
	for slot in _radio_requests.keys():
		_radio_requests[slot]=maxf(0.,float(_radio_requests[slot])-delta)
		if float(_radio_requests[slot])<=0. or not is_instance_valid(rescue_owner(int(slot))):_radio_requests.erase(slot)

func _apply_radio_requests(data:PackedFloat32Array)->void:
	if data.size()%2!=0:return
	_radio_requests.clear()
	for i in range(0,data.size(),2):
		var slot:=int(data[i]);var ttl:=data[i+1]
		if slot>=1 and slot<=4 and is_finite(ttl) and ttl>0.:_radio_requests[slot]=minf(ttl,14.)

func _play_quick_radio_ack()->void:
	var sm:=get_node_or_null("/root/SoundManager")
	if is_instance_valid(sm):sm.play_sound(sm.SOUND_CLICK,.8)


func _request_mission_ping(world_pos:Vector2)->void:
	var local:=_get_local_player()
	if not is_instance_valid(local) or local.is_dead or local.airlift_active or _finished:return
	place_ping(world_pos,local.player_index)

func _valid_ping_point(pos:Vector2)->bool:
	return pos.is_finite() and Rect2(Vector2.ZERO,Vector2(MissionGenerator.MAP_WIDTH,MissionGenerator.MAP_HEIGHT)).has_point(pos)

func _on_client_ping_requested(peer_id:int,target:Vector2)->void:
	if not _is_lan_host() or _finished or not _valid_ping_point(target):return
	var nm:=get_node("/root/NetworkManager")
	var actor:=_get_player_by_index(nm.get_peer_slot(peer_id))
	if not is_instance_valid(actor) or actor.is_dead or actor.airlift_active:return
	# The confirmed owner is never client-provided.
	place_ping(target,actor.player_index)

func place_ping(world_pos: Vector2, player_index: int = 1) -> Dictionary:
	if _finished or not _valid_ping_point(world_pos):return {}
	if _is_lan_client():
		get_node("/root/NetworkManager").send_client_ping(world_pos)
		return {}
	var kind := "ground"
	for e in enemies_in_radius(world_pos, 48.0):
		if is_instance_valid(e):
			kind = "enemy"
			world_pos = e.global_position
			break
	if kind == "ground":
		for t in _trophies:
			if is_instance_valid(t) and not t.is_collected and t.global_position.distance_to(world_pos) <= 48.0:
				kind = "trophy"
				world_pos = t.global_position
				break
	return _append_confirmed_ping(world_pos,kind,player_index)


func _append_confirmed_ping(world_pos:Vector2,kind:String,player_index:int)->Dictionary:
	if not _valid_ping_point(world_pos) or kind not in ["ground","enemy","trophy","signal"] or player_index<1 or player_index>MAX_PLAYERS:return {}
	var ping := {
		"pos": world_pos,
		"kind": kind,
		"player_index": player_index,
		"ttl": 14.0 if kind=="ground" and "link_route" in squad_support_ids and get_alive_players().size()>=2 else 8.0,
	}
	# Bound the replicated set, including longer shared route marks.
	# while bounding the replicated set even if a mouse is held/repeated.
	var owned:Array[int]=[]
	for i in active_pings.size():
		if int(active_pings[i].player_index)==player_index:owned.append(i)
	if owned.size()>=8:active_pings.remove_at(owned[0])
	active_pings.append(ping)
	_rebuild_ping_visuals()
	if _hud and is_instance_valid(_hud):
		_hud.set_pings(active_pings)
	return ping


const PING_KINDS:Array[String]=["ground","enemy","trophy","signal"]

func get_mission_state()->Dictionary:
	var state:=super.get_mission_state()
	if is_instance_valid(field_signal_mists) and not _is_lan_client() and not field_signal_mists.records.is_empty():state["fsm"]=field_signal_mists.state()
	if is_instance_valid(field_crossings) and not _is_lan_client() and not field_crossings.records.is_empty():state["fcr"]=field_crossings.state();state["fcs"]=field_crossings.session_state()
	if is_instance_valid(field_relays) and not _is_lan_client() and not field_relays.records.is_empty():state["fre"]=field_relays.state();state["frs"]=field_relays.session_state()
	if is_instance_valid(field_stretchers) and not _is_lan_client() and not field_stretchers.records.is_empty():state["scart"]=field_stretchers.state()
	if is_instance_valid(field_devices) and not _is_lan_client() and not field_devices.devices.is_empty():state["fd"]=field_devices.state()
	if is_instance_valid(field_packs) and not _is_lan_client() and not field_packs.packs.is_empty():
		state["fp"]=field_packs.pack_state();state["fa"]=field_packs.session_state()
		if not field_packs.repair_requests.is_empty():state["fr"]=field_packs.request_state()
		if not field_packs.survey.pending.is_empty():state["fs"]=field_packs.survey.pending_state()
		if not field_packs.survey.memories.is_empty():state["fm"]=field_packs.survey.memory_state()
		if not field_packs.screen.active.is_empty():state["fsc"]=field_packs.screen.state()
	# A single mask, no per-district coordinates or event history.
	if not _is_lan_client() and not side_jobs.is_empty():
		_refresh_side_intel()
		state["si"]=_side_intel_mask()
	# The choice and current extraction phase travel atomically. Both sites
	# already exist in the generated plan, so no coordinates are needed.
	if not _is_lan_client() and phase=="extraction":
		state["phase"]=phase
		state["extract_state"]=extraction_state
		state["extract_timer"]=extraction_timer
		var route_choice:=2 if _reserve_extract_selected else (1 if reserve_extraction_available() else 0)
		state["rx"]=route_choice
		var live_rings:=PackedFloat32Array()
		for ring in _collect_objective_rings():live_rings.append_array(PackedFloat32Array([ring.x,ring.y,ring.z,ring.w]))
		state["rings"]=live_rings
		if is_instance_valid(_heli):state["heli_pos"]=_heli.position
		else:state.erase("heli_pos")
	# Capture the live scene clock, not the HUD's 0.4-second cached sample.
	# Late join and every normal snapshot therefore use current time.
	state["day_elapsed"]=_day_elapsed
	# Optional peer-observable state; no countdown, no client scheduler.
	if spawn_director and spawn_director.ambient_rest_active():state["ar"]=true
	var archive:=_pack_archive_roles()
	if not archive.is_empty():state["apr"]=archive
	else:state.erase("apr")
	if phase=="landing" and _intro_started:
		# 19 bytes during insertion only. The map is smaller than the u16
		# quarter-pixel coordinate range; no dictionary per slot in snapshots.
		var packet:=PackedByteArray();packet.resize(19)
		packet.encode_u16(0,roundi(_intro_elapsed*100.));packet[2]=_intro_done_mask
		for slot in range(1,5):
			var spot:Vector2=_intro_spots.get(slot,Vector2.ZERO)
			packet.encode_u16(3+(slot-1)*4,roundi(spot.x*4.))
			packet.encode_u16(5+(slot-1)*4,roundi(spot.y*4.))
		state["intro"]=packet
	if reinforcement_in_flight():state["rl"]=_pack_reinforcement_flight()
	if not _radio_requests.is_empty():
		var requests:=PackedFloat32Array()
		for slot in _radio_requests:requests.append_array(PackedFloat32Array([slot,_radio_requests[slot]]))
		state["rq"]=requests
	if not active_pings.is_empty():
		var packed:=PackedFloat32Array()
		for p in active_pings:
			packed.append_array(PackedFloat32Array([p.pos.x,p.pos.y,PING_KINDS.find(p.kind),p.player_index,p.ttl]))
		state["pg"]=packed
	if not _is_lan_client() and not objectives.is_empty():
		var fts:Array=[]
		for obj in objectives:
			fts.append(obj.field_terminal_snapshot() if obj!=null else {})
		state["fts"]=fts
	if not _is_lan_client() and field_terminal_enabled():
		var terminal_offers:Dictionary={}
		var candidates:Array=[]
		if phase=="station":candidates.append_array(objectives)
		if phase in ["station","extraction"]:candidates.append_array(side_jobs)
		for target in candidates:
			if not target.has_method("field_terminal_offer"):continue
			var offer:Dictionary=target.field_terminal_offer()
			if not offer.is_empty():terminal_offers[_field_terminal_target_index(target)]=offer
		# An empty dictionary also authoritatively means there are no offers.
		state["fto"]=terminal_offers
		if not side_jobs.is_empty():state["ftb"]=_side_terminal_mask()
	return state

func _apply_confirmed_pings(raw:Variant)->void:
	if not raw is PackedFloat32Array or raw.size()%5!=0:return
	var next:Array[Dictionary]=[]
	for i in range(0,raw.size(),5):
		var pos:=Vector2(raw[i],raw[i+1])
		var kind:=int(raw[i+2]);var slot:=int(raw[i+3]);var ttl:=float(raw[i+4])
		if not _valid_ping_point(pos) or kind<0 or kind>=PING_KINDS.size() or slot<1 or slot>MAX_PLAYERS or ttl<=0.:continue
		next.append({"pos":pos,"kind":PING_KINDS[kind],"player_index":slot,"ttl":ttl})
	var changed:=next.size()!=active_pings.size()
	if not changed:
		for i in next.size():
			if next[i].pos!=active_pings[i].pos or next[i].kind!=active_pings[i].kind or next[i].player_index!=active_pings[i].player_index:
				changed=true;break
	active_pings=next
	if changed:
		_rebuild_ping_visuals()
		if is_instance_valid(_hud):_hud.set_pings(active_pings)


func _tick_pings(delta: float) -> void:
	if active_pings.is_empty():
		return
	var changed := false
	for i in range(active_pings.size() - 1, -1, -1):
		active_pings[i]["ttl"] = float(active_pings[i].get("ttl", 0.0)) - delta
		if float(active_pings[i]["ttl"]) <= 0.0:
			active_pings.remove_at(i)
			changed = true
	if changed:
		_rebuild_ping_visuals()
		if _hud and is_instance_valid(_hud) and _hud.has_method("set_pings"):
			_hud.set_pings(active_pings)


func _rebuild_ping_visuals() -> void:
	if _ping_layer == null or not is_instance_valid(_ping_layer):
		return
	for child in _ping_layer.get_children():
		_ping_layer.remove_child(child)
		child.queue_free()
	for pg in active_pings:
		var p_pos: Vector2 = pg.get("pos", Vector2.ZERO)
		var p_kind: String = str(pg.get("kind", "ground"))
		if p_kind=="signal":
			# Compact friendly map mark on the ground, never over the actor.
			var mark:=Line2D.new();mark.z_as_relative=false;mark.z_index=-1
			mark.width=1.6;mark.default_color=Color("#b9c9a0")
			mark.points=PackedVector2Array([p_pos+Vector2(-12,-2),p_pos+Vector2(-7,4),p_pos+Vector2(-3,4)])
			_ping_layer.add_child(mark)
			var other:=Line2D.new();other.z_as_relative=false;other.z_index=-1
			other.width=1.6;other.default_color=mark.default_color
			other.points=PackedVector2Array([p_pos+Vector2(3,4),p_pos+Vector2(7,4),p_pos+Vector2(12,-2)])
			_ping_layer.add_child(other)
			continue
		var col := Color.WHITE
		if p_kind == "enemy":
			col = Color(1.0, 0.25, 0.20, 0.92)
		elif p_kind == "trophy":
			col = Color.WHITE
		var ring := Line2D.new()
		ring.width = 2.5
		ring.default_color = col
		ring.closed = true
		var pts := PackedVector2Array()
		for k in range(16):
			var a := TAU * float(k) / 16.0
			pts.append(p_pos + Vector2(cos(a), sin(a)) * 18.0)
		ring.points = pts
		_ping_layer.add_child(ring)


# Host-owned dispatch for the fictional game effects. The accepted
# controller supplies its own game upgrade values with the beacon.
func execute_operation_stratagem(id:String,caller_pos:Vector2,pos:Vector2,mods:Dictionary,controller:StratagemController)->void:
	if _is_lan_client():return
	var category:=str(StratagemData.get_stratagem(id).get("category",""))
	match category:
		"turret":spawn_turret_stratagem(id,pos,mods)
		"strike":spawn_strike(id,caller_pos,pos,mods)
		"equipment":spawn_equipment_drop(id,pos,mods,controller)
		_:
			match id:
				"reinforce":revive_dead_players_at(pos,int(mods.get("revive_medkit_bonus",0)))
				"resupply":spawn_resupply_crate(pos,int(mods.get("resupply_bonus",0)),mods)
				"extraction":call_extraction_from_stratagem(pos,float(mods.get("extract_hold_mult",1.)))


func _supply_live_mask()->int:
	var mask:=0
	for actor in get_alive_players():
		if actor.player_index>=1 and actor.player_index<=4:mask|=1<<(actor.player_index-1)
	return mask

func spawn_resupply_crate(pos: Vector2,additional:int=0,mods:Dictionary={}) -> int:
	if _is_lan_client():return 0
	var pk := PICKUP_SCENE.instantiate() as SupplyPickup
	if pk==null:return 0
	var total:=4+clampi(additional,0,4)
	pk.configure_shared_supply(total,_supply_live_mask(),mods)
	var container:Node=entities if is_instance_valid(entities) else self
	container.add_child(pk);pk.global_position=_trophy_drop_anchor(pos)
	_notify("ЯЩИК СНАБЖЕНИЯ · %d ПОРЦИИ ДЛЯ ОТРЯДА"%total)
	return total

func _shared_supply_near(actor:PlayerEntity)->SupplyPickup:
	if not _rescue_claim_eligible(actor) or actor.is_aiding_ally() or actor.is_healing or actor.carrying_cargo or actor.is_diving or actor.is_stunned() or actor.stratagem_input_active or actor.stratagem_holding or actor.operation_grenade_selected or actor.is_fitting_backwear() or is_instance_valid(actor.network_mech):return null
	var best:SupplyPickup;var d:=65.
	for node in get_tree().get_nodes_in_group("shared_supply_depots"):
		if not node is SupplyPickup or node.shared_stock<=0 or not node.is_available or node.is_queued_for_deletion():continue
		var dis:float=actor.global_position.distance_to(node.global_position)
		if dis<d:d=dis;best=node
	if is_instance_valid(best) and is_instance_valid(field_packs) and not field_packs._context(actor):return null
	return best

func _shared_supply_partner(actor:PlayerEntity,box:SupplyPickup)->PlayerEntity:
	var best:PlayerEntity;var d:=box.shared_share_radius;var live:=_supply_live_mask()
	for q in get_alive_players():
		if q==actor or q.airlift_active or not q.visible or q.is_healing or q.is_aiding_ally() or not box.shared_needs(q) or not box.shared_can_take(q.player_index,live):continue
		var dis:=q.global_position.distance_to(box.global_position)
		if dis<d:d=dis;best=q
	return best

func _request_shared_supply(actor:PlayerEntity,share:bool=false)->bool:
	if _is_lan_client() or not is_instance_valid(actor):return false
	var box:=_shared_supply_near(actor)
	if not is_instance_valid(box):return false
	# The host resolves the actual nearby recipient; a peer cannot select a
	# distant actor, invent stock or consume another slot's reserved portion.
	var recipient:=_shared_supply_partner(actor,box) if share else actor
	if not is_instance_valid(recipient) or not box.claim_shared(recipient,_supply_live_mask()):return false
	if recipient!=actor:grant_shared_focus(actor,recipient,"supply");_notify("СНАБЖЕНИЕ · %s → %s"%[actor.player_name,recipient.player_name])
	else:_notify("СНАБЖЕНИЕ · %s · ОСТАТОК %d"%[actor.player_name,box.shared_stock])
	return true

func _update_shared_supply_prompt(actor:PlayerEntity)->void:
	if is_instance_valid(_shared_supply_prompt):_shared_supply_prompt.hide()
	if not is_instance_valid(actor) or actor.map_open:return
	var box:=_shared_supply_near(actor)
	if not is_instance_valid(box):return
	if not is_instance_valid(_shared_supply_prompt):
		_shared_supply_prompt=Label.new();_shared_supply_prompt.name="SharedSupplyPrompt";_shared_supply_prompt.z_index=9
		_shared_supply_prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE;_shared_supply_prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		_shared_supply_prompt.add_theme_font_override("font",VietnamTheme.FONT_BOLD);_shared_supply_prompt.add_theme_font_size_override("font_size",11);_shared_supply_prompt.add_theme_color_override("font_color",Color("#e0d4ac"));_shared_supply_prompt.add_theme_color_override("font_outline_color",Color("#171c16"));_shared_supply_prompt.add_theme_constant_override("outline_size",3);add_child(_shared_supply_prompt)
	var live:=_supply_live_mask();var reserved:=box.shared_unclaimed(live)
	var text:="СНАБЖЕНИЕ · %d/%d"%[box.shared_stock,box.shared_total]
	if box.shared_can_take(actor.player_index,live) and box.shared_needs(actor):text+=" · [E] ВЗЯТЬ"
	elif reserved!=0 and not box.shared_can_take(actor.player_index,live):text+=" · РЕЗЕРВ ОТРЯДА"
	else:text+=" · ЗАПАС ПОЛОН"
	var partner:=_shared_supply_partner(actor,box)
	if is_instance_valid(partner):text+="\n[ALT+E] ПЕРЕДАТЬ · "+partner.player_name
	_shared_supply_prompt.text=text;_shared_supply_prompt.size=Vector2(272,34);_shared_supply_prompt.global_position=box.global_position+Vector2(-136,-61);_shared_supply_prompt.show()


func call_extraction_from_stratagem(_pos: Vector2,hold_mult:float=1.) -> bool:
	if phase != "extraction" or extraction_state != "idle":
		return false
	extraction_state = "holding"
	extraction_timer = extraction_hold_duration * clampf(hold_mult,.7,1.)
	_extraction_wave_timer = 10.0
	_extraction_hold_interrupted=false
	_notify("ВЕРТОЛЁТ ВЫЗВАН — УДЕРЖИВАЙТЕ ЗОНУ %d СЕК" % ceili(extraction_timer))
	return true


func spawn_strike(strike_id: String, caller_pos: Vector2, target_pos: Vector2,mods:Dictionary={}) -> StrikeEffect:
	if strike_id == "flare":
		return add_flare(target_pos, StrikeEffect.FLARE_RADIUS, StrikeEffect.FLARE_DURATION,mods)
	var container: Node = entities if is_instance_valid(entities) else self
	var fx := StrikeEffect.new()
	fx.name = "Strike_%s" % strike_id
	container.add_child(fx)
	fx.setup(strike_id, caller_pos, target_pos,mods)
	var def := StratagemData.get_stratagem(strike_id)
	_notify("УДАР: %s" % str(def.get("name", strike_id)).to_upper())
	return fx


func add_flare(pos: Vector2, _radius: float, _duration: float,mods:Dictionary={}) -> StrikeEffect:
	var container: Node = entities if is_instance_valid(entities) else self
	var fx := StrikeEffect.new()
	fx.name = "Flare"
	container.add_child(fx)
	fx.setup("flare", pos, pos,mods)
	_notify("ОСВЕТИТЕЛЬНАЯ РАКЕТА ЗАПУЩЕНА")
	return fx


func reveal_area(pos: Vector2, radius: float) -> int:
	var revealed_count := 0
	for ms in station_modifier_states:
		var zone: Vector2 = ms.get("zone", Vector2.ZERO)
		if zone.distance_to(pos) <= radius and not bool(ms.get("revealed", false)):
			ms["revealed"] = true
			ms["state"] = "revealed"
			revealed_count += 1
	if revealed_count > 0:
		_notify("BIRD DOG: РАСКРЫТО ТОЧЕК — %d" % revealed_count)
	return revealed_count


# The operation has one wearable slot. Existing modifiers are retained while
# the item is worn, and replaced together with the visual on a new delivery.
func _equip_operation_backwear(actor:PlayerEntity,id:String)->void:
	var old:=str(actor.get_meta("operation_backwear",""))
	if old!=id and is_instance_valid(field_packs) and field_packs.is_pack(old) and field_packs._owned(actor.player_index)>0:field_packs.drop_for(actor)
	if old=="flak_m69" and id!="flak_m69":
		actor.remove_meta("damage_taken_mult")
		actor.remove_meta("speed_mult")
	if old=="prc25" and id!="prc25":
		var previous:Variant=actor.get_meta("operation_radio_controller",null)
		if is_instance_valid(previous):previous.cooldown_multiplier=1.
		actor.remove_meta("operation_radio_controller")
	actor.set_meta("operation_backwear",id)
	actor.set_meta("operation_backwear_animate",old!=id and not id.is_empty())
	if old!=id:actor.set_operation_grenade_selection(false)

func spawn_equipment_drop(equip_id: String, pos: Vector2,mods:Dictionary={},caller_controller:StratagemController=null) -> Node:
	var def := StratagemData.get_stratagem(equip_id)
	var equip_name := str(def.get("name", equip_id)).to_upper()
	if equip_id=="support_smoke" and is_instance_valid(field_signal_mists):
		if field_signal_mists.deliver(pos,mods)>0:_notify("ТУМАН СВЯЗИ · E ТОЧКА СБОРА")
		else:_notify("ТУМАН СВЯЗИ · УЧАСТОК НЕДОСТУПЕН ИЛИ УЖЕ ОТМЕЧЕН")
		return field_signal_mists
	if equip_id=="field_crossing" and is_instance_valid(field_crossings):
		if field_crossings.deliver(pos,mods)>0:_notify("ПЕРЕПРАВА · СВЕРЬТЕ ДВА БЕРЕГА А И Б")
		else:_notify("ПЕРЕПРАВА · НЕТ ДОСТУПНОГО УЧАСТКА РЯДОМ")
		return field_crossings
	if equip_id=="field_relay" and is_instance_valid(field_relays):
		if field_relays.deliver(pos,mods)>0:_notify("СНАРЯЖЕНИЕ: РЕТРАНСЛЯТОР · E СОБРАТЬ МАРШРУТ")
		return field_relays
	if equip_id=="field_stretcher" and is_instance_valid(field_stretchers):
		if field_stretchers.deliver(pos,mods)>0:_notify("СНАРЯЖЕНИЕ: НОСИЛКИ · E РЯДОМ С СОПРОВОЖДАЕМЫМ")
		return field_stretchers
	if is_instance_valid(field_devices) and field_devices.is_device(equip_id):
		if field_devices.deliver(equip_id,pos,mods)>0:_notify("СНАРЯЖЕНИЕ: %s · [E] ВКЛЮЧИТЬ"%equip_name)
		return field_devices
	if is_instance_valid(field_packs) and field_packs.is_pack(equip_id):
		if field_packs.deliver(equip_id,pos,mods)>0:_notify("СНАРЯЖЕНИЕ: %s · [E] ПОДОБРАТЬ"%equip_name)
		return field_packs
	if def.has("weapon"):
		var weapon_id := str(def.get("weapon", ""))
		var container: Node = entities if is_instance_valid(entities) else self
		var pk := PICKUP_SCENE.instantiate() as SupplyPickup
		if pk == null:
			_notify("СНАРЯЖЕНИЕ: %s" % equip_name)
			return null
		pk.position = pos
		pk.delete_on_pickup = true
		pk.set_delete_counter(120.0*clampf(float(mods.get("drop_lifetime_mult",1.)),1.,2.))
		pk.set_meta("equipment_id", equip_id)
		pk.set_meta("weapon_id", weapon_id)
		container.add_child(pk)
		_notify("СНАРЯЖЕНИЕ: %s" % equip_name)
		return pk
	match equip_id:
		"prc25":
			var owner_controller:=caller_controller if is_instance_valid(caller_controller) else stratagem_controller
			var mult:=.7*clampf(float(mods.get("radio_mult",1.)),.75,1.)
			var recipient:=_get_local_player()
			for slot in _remote_stratagem_controllers:
				if _remote_stratagem_controllers[slot]==owner_controller:
					recipient=_get_player_by_index(int(slot))
					break
			if is_instance_valid(recipient):
				_equip_operation_backwear(recipient,equip_id)
				recipient.set_meta("operation_radio_controller",owner_controller)
			if is_instance_valid(owner_controller):owner_controller.cooldown_multiplier=mult
			_notify("СНАРЯЖЕНИЕ: %s (−%d%% КД)" % [equip_name,roundi((1.-mult)*100.)])
			return owner_controller
		"flak_m69":
			var nearest: CreatureBase = null
			var best_dist := INF
			for p in get_alive_players():
				if not is_instance_valid(p):
					continue
				var d := p.global_position.distance_to(pos)
				if d < best_dist:
					best_dist = d
					nearest = p
			if nearest is PlayerEntity:
				_equip_operation_backwear(nearest,equip_id)
				nearest.set_meta("damage_taken_mult", 0.75*clampf(float(mods.get("armor_mult",1.)),.75,1.))
				nearest.set_meta("speed_mult", 0.9)
			_notify("СНАРЯЖЕНИЕ: %s" % equip_name)
			return nearest
		"transport_evacuator":
			var medical:=JeepM151.new()
			var safe:Vector2=field_medical_transport.placement_near(pos)
			if not safe.is_finite():
				medical.free();_notify("САНИТАРНЫЙ ТРАНСПОРТ · НЕТ ДОСТУПНОЙ ПЛОЩАДКИ");return null
			medical.configure_medical(mods);medical.position=safe
			var container:Node=entities if is_instance_valid(entities) else self
			container.add_child(medical);field_medical_transport.register_car(medical)
			_notify("САНИТАРНЫЙ ТРАНСПОРТ · E ПОСАДКА / SHIFT+E ВЫЖИВШИЙ / ALT+E ПОМОЩЬ")
			return medical
		"jeep_m151":
			var jeep := JeepM151.new()
			jeep.position = pos
			var j_container: Node = entities if is_instance_valid(entities) else self
			j_container.add_child(jeep)
			_notify("СНАРЯЖЕНИЕ: %s" % equip_name)
			return jeep
		"furry_mech":
			var mech := FurryMech.new()
			mech.position = pos
			var mech_container: Node = entities if is_instance_valid(entities) else self
			mech_container.add_child(mech)
			_notify("СНАРЯЖЕНИЕ: %s" % equip_name)
			return mech
	_notify("СНАРЯЖЕНИЕ: %s" % equip_name)
	return null


func _tick_operation_timer(delta: float) -> void:
	if command_recall_triggered or _finished:
		return
	# Retain this legacy wire field as informational only. Reaching zero
	# never recalls the squad; each active task owns its own deadline.
	operation_time_remaining=maxf(operation_time_remaining-delta,0.)


func trigger_command_recall() -> void:
	if command_recall_triggered or _finished:
		return
	command_recall_triggered = true
	operation_time_remaining = 0.0
	if phase == "extraction" and (extraction_state == "holding" or extraction_state == "landed"):
		_notify("КОМАНДОВАНИЕ ОТЗЫВАЕТ ОТРЯД — ПОСЛЕДНИЙ ВЕРТОЛЁТ УЖЕ В ПУТИ!")
		return
	if is_instance_valid(_heli):
		_heli.queue_free()
		_heli = null
	phase = "extraction"
	_heli_target = extract_pos
	extraction_state = "holding"
	extraction_timer = RECALL_EXTRACTION_DURATION
	_extraction_wave_timer = 10.0
	_extraction_hold_interrupted=false
	_notify("КОМАНДОВАНИЕ ОТЗЫВАЕТ ОТРЯД — ПОСЛЕДНИЙ ВЕРТОЛЁТ ПРИБУДЕТ ЧЕРЕЗ 2 МИН!")


func present_airlift_wind(center:Vector2,amount:float)->void:
	var strength:=clampf(amount,0.,1.)
	if not get_camera_world_rect().grow(220.).has_point(center):strength=0.
	if is_zero_approx(strength) and is_zero_approx(_airlift_wind_amount):return
	_airlift_wind_amount=strength
	if current_room and current_room.has_method("set_airlift_wind"):current_room.set_airlift_wind(center,strength)
	if not is_instance_valid(_airlift_wind):
		_airlift_wind=AIRLIFT_WIND_VISUAL.new();_airlift_wind.name="AirliftGroundAir";_airlift_wind.z_index=1;add_child(_airlift_wind)
	_airlift_wind.present(center,strength,DayNightCycle.darkness_at(_day_elapsed))

func _set_intro_hud_alpha(alpha:float)->void:
	_intro_hud_alpha=clampf(alpha,0.,1.)
	if is_instance_valid(_hud):_hud.set_insertion_hud_alpha(_intro_hud_alpha)
	if is_instance_valid(hud) and hud.has_method("set_insertion_hud_alpha"):hud.set_insertion_hud_alpha(_intro_hud_alpha)
	for p in players:
		if is_instance_valid(p):
			if is_instance_valid(p.name_label):p.name_label.modulate.a=smoothstep(.10,1.,_intro_hud_alpha)
			if is_instance_valid(p.color_indicator):p.color_indicator.modulate.a=smoothstep(.10,1.,_intro_hud_alpha)

func _update_intro_cinema(weight:float)->void:
	_intro_weight=clampf(weight,0.,1.)
	if not is_instance_valid(_intro_bars):
		_intro_bars=CanvasLayer.new();_intro_bars.layer=5;_intro_bars.name="InsertionLetterbox";add_child(_intro_bars)
		_intro_top=ColorRect.new();_intro_bottom=ColorRect.new()
		for bar in [_intro_top,_intro_bottom]:
			bar.color=Color.BLACK;bar.mouse_filter=Control.MOUSE_FILTER_IGNORE;_intro_bars.add_child(bar)
	var size:=get_viewport().get_visible_rect().size
	var h:=maxf(0.,(size.y-size.x*9./21.)*.5)*_intro_weight
	_intro_top.size=Vector2(size.x,h);_intro_top.position=Vector2.ZERO
	_intro_bottom.size=Vector2(size.x,h);_intro_bottom.position=Vector2(0,size.y-h)

func _update_camera(delta:float,snap:bool=false)->void:
	super._update_camera(delta,snap)
	if not is_instance_valid(camera) or not _intro_camera_active:return
	# Frame the landing pad and the descending silhouettes with no shake.
	var center:=landing_pos+Vector2(0,-40)
	camera.zoom=_intro_camera_zoom.lerp(_intro_camera_zoom*1.22,_intro_weight)
	camera.global_position=_clamp_camera_to_room(camera.global_position.lerp(center,_intro_weight*.92))

func _ensure_mission_cue_audio()->void:
	if is_instance_valid(_mission_cue_audio):return
	_mission_cue_audio=preload("res://world/missions/mission_cue_audio.gd").new()
	_mission_cue_audio.name="MissionCueAudio";add_child(_mission_cue_audio)

func _emit_mission_cue(kind:String,source:Vector2)->void:
	if _is_lan_client():return
	_ensure_mission_cue_audio();_mission_cue_audio.emit_confirmed(self,kind,source)

func _ensure_airlift_audio()->void:
	if is_instance_valid(_airlift_audio):return
	_airlift_audio=preload("res://world/missions/airlift_audio.gd").new()
	_airlift_audio.name="AirliftAudio";add_child(_airlift_audio)

func _start_intro()->void:
	if _intro_started:return
	_intro_started=true;_intro_heading=posmod(mission_seed,8)
	MISSION_LAUNCH_TRACE.mark("insertion_started")
	if is_instance_valid(camera):_intro_camera_active=true;_intro_camera_zoom=camera.zoom
	_intro_rope_root=Node2D.new();_intro_rope_root.name="InsertionRopes";_intro_rope_root.z_index=0;add_child(_intro_rope_root)
	if is_instance_valid(_heli):
		_heli.z_index=INSERTION_ROPE.CABIN_Z
		HELI_VIEWS.apply_view(_heli,_intro_heading)
		var rotor:=_heli.get_node_or_null("IllustratedRotor") as Node2D
		if rotor:rotor.z_index=INSERTION_ROPE.ROTOR_Z-INSERTION_ROPE.CABIN_Z
		var ground_shadow:=_heli.get_node_or_null("HelicopterGroundShadow") as Sprite2D
		if ground_shadow:ground_shadow.z_as_relative=false;ground_shadow.z_index=-3
	for p in players:
		if is_instance_valid(p):_intro_slots.append(p.player_index)
	_intro_slots.sort()
	var used:Array[Vector2]=[]
	for slot in _intro_slots:
		var desired:=landing_pos+INTRO_FEET[slot-1]
		var chosen:=desired
		var desired_clear:=is_spawn_pos_walkable(desired,16.)
		for prior in used:
			if desired.distance_to(prior)<36.:desired_clear=false
		if not desired_clear:
			# Preserve a genuinely walkable, separated landing around the pad.
			for n in range(24):
				var candidate:=landing_pos+INTRO_FEET[slot-1].rotated(float(n%8)*PI/4.).normalized()*(62.+float(n/8)*22.)
				var clear:=is_spawn_pos_walkable(candidate,16.)
				for prior in used:
					if candidate.distance_to(prior)<36.:clear=false
				if clear:chosen=candidate;break
		chosen=chosen.snapped(Vector2(.25,.25));_intro_spots[slot]=chosen;used.append(chosen)
		var actor:=_get_player_by_index(slot)
		var line:=INSERTION_ROPE.new()
		line.configure(actor,slot)
		_intro_rope_root.add_child(line);_intro_ropes[slot]=line
		if is_instance_valid(actor):actor.set_airlift_visual(chosen,Vector2.ZERO,Vector2.DOWN,false)

func _intro_ends_at()->float:
	return INTRO_APPROACH+INTRO_DESCENT+float(maxi(0,_intro_slots.size()-1))*INTRO_STAGGER+.95

func _tick_landing(delta: float) -> void:
	_start_intro()
	var client:=_is_lan_client()
	if client:
		# Give the actual client scene time to draw before it signals ready.
		# A slow load must not skip the helicopter sequence.
		if _intro_host_time<=.01:
			_intro_ready_retry-=delta
			if _intro_ready_retry<=0.:
				_intro_ready_retry=.6;get_node("/root/NetworkManager").send_client_weapon_action("intro_ready")
		_intro_elapsed=minf(_intro_elapsed+delta,_intro_host_time+.12) if _intro_host_time>0. else 0.
	else:
		var ready:=true
		for p in players:
			if is_instance_valid(p) and p.player_index!=1 and not _intro_ready_slots.has(p.player_index):ready=false
		_intro_wait_time+=delta
		if ready or not _is_lan_host() or _intro_wait_time>=30.:_intro_elapsed+=delta
	var hover:=landing_pos+Vector2(0,-INTRO_HOVER)
	var approach:=smoothstep(0.,INTRO_APPROACH,_intro_elapsed)
	var last_contact:=_intro_ends_at()-.95
	var depart:=smoothstep(last_contact,_intro_ends_at(),_intro_elapsed)
	var weight:=smoothstep(0.,1.0,_intro_elapsed)*(1.-depart)
	_update_intro_cinema(weight)
	_set_intro_hud_alpha(0.)
	if is_instance_valid(_heli):
		var flow:=Vector2.from_angle(float(_intro_heading)*PI/4.)
		var exit_heading:=posmod(_intro_heading+2,8)
		var exit_dir:=Vector2.from_angle(float(exit_heading)*PI/4.)
		HELI_VIEWS.apply_view(_heli,exit_heading if depart>.01 else _intro_heading)
		_heli.position=(hover-flow*200.+Vector2(0,-150)).lerp(hover,approach)+(exit_dir*220.+Vector2(0,-210))*depart
		_update_heli_shadow()
		present_airlift_wind(Vector2(_heli.position.x,landing_pos.y),approach*(1.-depart))
	for i in _intro_slots.size():
		var slot:=_intro_slots[i];var actor:=_get_player_by_index(slot)
		var line:INSERTION_ROPE=_intro_ropes[slot]
		var bit:=1<<(slot-1)
		if not is_instance_valid(actor):
			line.hide()
			if not client:_intro_done_mask|=bit
			continue
		var start:=INTRO_APPROACH+float(i)*INTRO_STAGGER
		var t:=clampf((_intro_elapsed-start)/INTRO_DESCENT,0.,1.)
		var released:=bool((_intro_host_mask if client else _intro_done_mask)&bit)
		var landed:=released or (not client and t>=1.)
		var ground:Vector2=_intro_spots[slot]
		var mount:=(_heli.position if is_instance_valid(_heli) else hover)+HELI_VIEWS.door_anchor(_intro_heading,slot,slot>=3)
		var payout:=smoothstep(start-INSERTION_ROPE.PAYOUT,start,_intro_elapsed)
		line.stage(mount,ground+Vector2(0,-1),_intro_elapsed,payout,t,landed)
		if landed:
			if not client:_intro_done_mask|=bit
			actor.finish_airlift()
			continue
		var facing:=Vector2(-.58 if ground.x<landing_pos.x else .58,.82).normalized()
		var shown:=_intro_elapsed>=start
		var grip:=line.local_grip(actor)
		var u:=smoothstep(0.,1.,t)
		var target_grip:=line.point_on_strand(mount,ground+grip,u)
		actor.set_airlift_visual(ground,target_grip-grip-ground,facing,shown)
		actor.z_index=INSERTION_ROPE.RIDER_Z[slot-1]
		# Local presentation clock only; the original server contact/locks
		# and the existing letterbox -> HUD handoff remain authoritative.
		if shown:
			_ensure_airlift_audio()
			_airlift_audio.cue_rope(self,slot,ground,_intro_slots.size(),t)

	if _intro_elapsed>.01:
		_ensure_airlift_audio()
		var audio_center:=Vector2(_heli.position.x,landing_pos.y) if is_instance_valid(_heli) else landing_pos
		_airlift_audio.present_intro(self,_intro_elapsed,approach*(1.-depart),audio_center,_intro_host_mask if client else _intro_done_mask,_intro_slots,_intro_spots)
	if not client and _intro_elapsed>=_intro_ends_at():
		_end_intro();phase="station";station_index=preferred_first_station if _preferred_focus_pending else 0
		MISSION_LAUNCH_TRACE.finish()
		_notify("ПЛОЩАДКА Б НЕДОСТУПНА · ВЫСАДКА НА А [TAB]" if _landing_site_fallback else "ВЫСАДКА ЗАВЕРШЕНА — ОТКРОЙТЕ КАРТУ [TAB]")

func _end_intro()->void:
	_intro_weight=0.
	if is_instance_valid(_airlift_audio):_airlift_audio.end_intro()
	if _intro_camera_active and is_instance_valid(camera):camera.zoom=_intro_camera_zoom;_intro_camera_active=false
	if is_instance_valid(_intro_bars):_intro_bars.queue_free();_intro_bars=null
	present_airlift_wind(landing_pos,0.)
	for p in players:
		if is_instance_valid(p):p.finish_airlift()
	if is_instance_valid(_intro_rope_root):_intro_rope_root.queue_free();_intro_rope_root=null
	if is_instance_valid(_heli) and _heli_target==landing_pos:_heli.queue_free();_heli=null
	if not _is_lan_client():
		_spawn_field_stashes_after_terrain.call_deferred()
		if not _squad_prep_announced and not squad_support_ids.is_empty():
			_squad_prep_announced=true
			var names:Array[String]=[]
			for id in squad_support_ids:names.append(str(SQUAD_PREPARATION.definition(id).short))
			_notify("ПОДГОТОВКА ОТРЯДА · "+" / ".join(names))


func _tick_station(delta: float) -> void:
	if _is_lan_client():
		return
	var players_alive := get_alive_players()
	if players_alive.is_empty():
		return
	var focus_pos := players_alive[0].global_position
	var any_remaining := false
	# Do not start a second countdown when a convoy crosses another station.
	var occupied := false
	for task in objectives:
		if task.state.get("started", false) and not task.done and not task.failed:
			occupied = true
			break

	for i in objectives.size():
		var obj := objectives[i]
		if obj.is_done() or obj.is_failed():
			continue
		any_remaining = true
		var trigger_pos := _station_entry_position(obj)
		var dispatch_entry:bool=obj.mode=="deliver" and obj.stage==0 and field_terminal_enabled()

		if not bool(obj.state.get("started", false)):
			if occupied:
				continue
			if not bool(obj.state.get("hinted", false)) and (_any_player_near_pos(trigger_pos, STATION_HINT) or (dispatch_entry and _any_player_near_pos(obj.zone,STATION_HINT))):
				obj.state["hinted"] = true
			if _any_player_near_pos(trigger_pos, STATION_TRIGGER) or (dispatch_entry and _any_player_near_pos(obj.zone,STATION_TRIGGER)):
				obj.state["started"] = true
				_preferred_focus_pending=false
				occupied = true
				station_index = i
				var st_list: Array = plan.get("stations", [])
				if i < st_list.size():
					var mods: Array = st_list[i].get("modifiers", [])
					_apply_modifiers(mods, obj.params)
				obj.state["spawn_enemies_on_start"] = true
				obj.trigger_initial_wave()
				if _hud and is_instance_valid(_hud):
					_hud.set_active_desc(str(obj.definition.get("desc", "")))
				_notify(_station_codename(i) + ": " + obj.instruction())
				_emit_mission_cue("open",obj.zone)
		else:
			obj.tick(delta)

	if not any_remaining:
		phase = "extraction"
		_open_extraction()
		return
	if phase=="station":
		_refresh_station_focus(focus_pos)


# The compass, map and proximity trigger agree on a dormant task's entry.
func _station_entry_position(obj:MissionObjective)->Vector2:
	if obj.mode=="deliver" and obj.stage==0 and field_terminal_enabled():
		return Vector2(obj.state.get("dispatch_base",obj.zone))
	if obj.mode=="escort":
		var jeep:Node2D=obj.state.get("jeep")
		if is_instance_valid(jeep):return jeep.global_position
	return obj.zone


# A task already in progress stays selected. Otherwise use actual distance,
# with a small buffer so walking along the boundary does not flicker.
func _refresh_station_focus(focus_pos:Vector2)->void:
	var best_idx:=-1
	var best_dist:=INF
	for i in objectives.size():
		var obj:=objectives[i]
		if obj.done or obj.failed:continue
		if bool(obj.state.get("started",false)):
			_preferred_focus_pending=false
			station_index=i
			return
		var dist:=focus_pos.distance_to(_station_entry_position(obj))
		if dist<best_dist:
			best_dist=dist
			best_idx=i
	if best_idx<0:return
	if _preferred_focus_pending:
		if preferred_first_station>=0 and preferred_first_station<objectives.size() and not objectives[preferred_first_station].done and not objectives[preferred_first_station].failed:
			station_index=preferred_first_station
			return
		_preferred_focus_pending=false
	if station_index>=0 and station_index<objectives.size():
		var current:=objectives[station_index]
		if not current.done and not current.failed and focus_pos.distance_to(_station_entry_position(current))<=best_dist+80.:
			return
	station_index=best_idx


func _tick_client_extraction_visual(delta:float)->void:
	# Only the server changes extraction state and awards the operation.
	# A first snapshot can already show a landed helicopter: replace the old
	# insertion helicopter instead of interpolating it across the whole map.
	if extraction_state=="landed":
		var confirmed:Vector2=mission_state.get("heli_pos",extract_pos)
		if not is_instance_valid(_heli) or _heli_target.distance_to(extract_pos)>1.:
			if is_instance_valid(_heli):_heli.queue_free();_heli=null
			_place_heli(extract_pos);_heli.position=confirmed
		else:_heli.position=_heli.position.lerp(confirmed,clampf(delta*7.,0.,1.))
		_update_heli_shadow()
	elif is_instance_valid(_heli):
		_heli.queue_free();_heli=null


# Gameplay-only extraction readiness. The host-selected site is applied
# before the client interprets the existing helicopter position.
func extraction_hold_has_squad()->bool:
	if command_recall_triggered:return true
	for p in get_alive_players():
		if not p.airlift_active and p.global_position.distance_squared_to(extract_pos)<=EXTRACTION_HOLD_RADIUS*EXTRACTION_HOLD_RADIUS:return true
	return false


func extraction_heli_touchdown()->bool:
	if extraction_state!="landed":return false
	if _is_lan_client():
		var confirmed:Variant=mission_state.get("heli_pos",null)
		return confirmed is Vector2 and Vector2(confirmed).distance_to(extract_pos)<=EXTRACTION_TOUCHDOWN_THRESHOLD
	return is_instance_valid(_heli) and _heli.position.distance_to(_heli_target)<=EXTRACTION_TOUCHDOWN_THRESHOLD


func extraction_order_text()->String:
	match extraction_state:
		"idle":return "Основная или резервная · E у терминала" if reserve_extraction_available() else "Терминал эвакуации · нажмите E рядом"
		"holding":return "Удерживайте площадку" if extraction_hold_has_squad() else "Вернитесь в зону · отсчёт приостановлен"
		"landed":return "Вертолёт на земле · к посадке" if extraction_heli_touchdown() else "Вертолёт снижается · ожидайте"
		"departed":return "Вертолёт покидает сектор"
	return "Эвакуация"


func _tick_extraction(delta: float) -> void:
	match extraction_state:
		"idle":
			# Only E at the physical terminal sets this confirmed action.
			# No anywhere-in-pad raw key polling (which used to collide with vehicles).
			var force_call := bool(mission_state.get("force_call_extraction", false))
			if force_call:
				mission_state["force_call_extraction"] = false
				extraction_state = "holding"
				extraction_timer = extraction_hold_duration
				_extraction_wave_timer = 10.0
				_extraction_hold_interrupted=false
				_notify("ВЕРТОЛЁТ ВЫЗВАН — УДЕРЖИВАЙТЕ ЗОНУ %d СЕК" % int(extraction_hold_duration))
				_emit_mission_cue("extract_call",extract_pos)
		"holding":
			if not extraction_hold_has_squad():
				if not _extraction_hold_interrupted:
					_extraction_hold_interrupted=true
					_notify("ПЛОЩАДКА ПУСТА · ВЕРНИТЕСЬ ДЛЯ ПРОДОЛЖЕНИЯ")
				return
			if _extraction_hold_interrupted:
				_extraction_hold_interrupted=false
				_notify("СВЯЗЬ ВОССТАНОВЛЕНА · ВЕРТОЛЁТ В ПУТИ")
			extraction_timer -= delta
			if _hud and is_instance_valid(_hud):
				_hud.set_timer(maxf(extraction_timer, 0.0))
			_extraction_wave_timer -= delta
			if _extraction_wave_timer <= 0.0:
				_extraction_wave_timer = 18.0
				for i in 4:
					queue_zombie_spawn_at(pick_wave_monster_id(difficulty_index),extract_pos)
			if extraction_timer <= 0.0:
				if is_instance_valid(_heli):
					_heli.queue_free()
					_heli = null
				_place_heli(extract_pos)
				extraction_state = "landed"
				extraction_timer = extraction_depart_duration
				_notify("ВЕРТОЛЁТ НАД ПЛОЩАДКОЙ · ОЖИДАЙТЕ ПОСАДКИ")
		"landed":
			if not is_instance_valid(_heli):_place_heli(extract_pos)
			if not extraction_heli_touchdown():
				# The helicopter descends before any player can evacuate.
				# Keep the entire boarding interval for the actual ground phase.
				_heli.position=_heli.position.lerp(_heli_target,1.-exp(-maxf(delta,0.)*2.35))
				if extraction_heli_touchdown():
					_heli.position=_heli_target
					_notify("ВЕРТОЛЁТ СЕЛ · ПОСАДКА %d СЕК" % ceili(extraction_depart_duration))
					_emit_mission_cue("land",extract_pos)
				_update_heli_shadow()
				return
			_heli.position=_heli_target
			_update_heli_shadow()
			extraction_timer -= delta
			if _hud and is_instance_valid(_hud):
				_hud.set_timer(maxf(extraction_timer, 0.0))
			var alive:=get_alive_players()
			var present:Array[PlayerEntity]=[]
			for p in alive:
				if p.global_position.distance_to(_heli_target) < EXTRACTION_RADIUS:
					present.append(p)
			# Wait for the living squad, or for the existing boarding deadline.
			# At departure, only the operatives actually in the zone take
			# their carried trophies. The confirmed reward is still shared.
			if not present.is_empty() and (present.size()==alive.size() or extraction_timer<=0.0):
				_evacuated_slots.clear()
				for p in present:_evacuated_slots.append(p.player_index)
				_emit_mission_cue("board",extract_pos)
				_emit_mission_cue("depart",extract_pos)
				_finish_mission(true)
				return
			if extraction_timer <= 0.0:
				extraction_state = "departed"
				_evacuated_slots.clear()
				_notify("ВЕРТОЛЁТ УЛЕТЕЛ — ЭВАКУАЦИЯ СОРВАНА")
				_emit_mission_cue("depart",extract_pos)
				_finish_mission(false)
		"departed":
			pass


func _activate_station(index: int) -> void:
	var stations_list: Array = plan.get("stations", [])
	if index < 0 or index >= stations_list.size():
		phase = "extraction"
		_open_extraction()
		return
	station_index = index
	if index < objectives.size():
		objectives[index].state["started"] = false
	_update_station_markers()
	if _is_lan_client():
		# The host opens the task and sends its state, the client must not
		# spawn a second set of enemies.
		return
	_notify("ЗАДАНИЕ: " + _station_codename(index))


func _complete_station() -> void:
	for obj in objectives:
		if not obj.is_done() and not obj.is_failed():
			_update_station_markers()
			return
	if phase=="extraction":return
	phase="extraction"
	_open_extraction()


func _console_at_pad(pad:Vector2)->Vector2:
	# Keep both consoles on the rim, clear of the ordinary helicopter arrival.
	return pad+Vector2(0.,112. if pad.y<180. else -112.)

func _extraction_console_position()->Vector2:
	return _console_at_pad(extract_pos)

func _create_extraction_console(point:Vector2,node_name:String,prompt_text:String)->Node2D:
	var root:=Node2D.new();root.name=node_name;root.position=point;root.z_index=2
	add_child(root)
	var tex:=preload("res://assets/missions/extraction_console.svg")
	var spr:=Sprite2D.new();spr.texture=tex;spr.scale=Vector2.ONE*(60./tex.get_width());spr.offset.y=-tex.get_height()*.5
	root.add_child(spr);GameGroundShadow.attach(root,spr,"radio",-2)
	var prompt:=Label.new();prompt.name="CallPrompt";prompt.text=prompt_text;prompt.position=Vector2(-110.,-86.)
	prompt.size=Vector2(220.,24.);prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size",12);prompt.add_theme_color_override("font_color",Color("#f3d9a3"));prompt.add_theme_color_override("font_outline_color",Color("#181910"));prompt.add_theme_constant_override("outline_size",4)
	prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(prompt);prompt.hide()
	return root

func _ensure_extraction_terminal()->void:
	if is_instance_valid(_extract_terminal):return
	_extract_terminal=_create_extraction_console(_extraction_console_position(),"ExtractionConsole","[E] ВЫЗВАТЬ ВЕРТОЛЁТ")
	_extract_terminal_prompt=_extract_terminal.get_node("CallPrompt") as Label

func reserve_extraction_available()->bool:
	return phase=="extraction" and extraction_state=="idle" and not bool(mission_state.get("force_call_extraction",false)) and not _reserve_extract_selected and is_instance_valid(_reserve_extract_terminal)

func _ensure_reserve_terminal()->void:
	if is_instance_valid(_reserve_extract_terminal):return
	_reserve_extract_terminal=_create_extraction_console(_console_at_pad(landing_pos),"ReserveExtractionConsole","[E] РЕЗЕРВНАЯ ЭВАКУАЦИЯ")
	_reserve_extract_prompt=_reserve_extract_terminal.get_node("CallPrompt") as Label

func _discard_reserve_terminal()->void:
	if is_instance_valid(_reserve_extract_terminal):
		_reserve_extract_terminal.hide();_reserve_extract_terminal.queue_free()
	_reserve_extract_terminal=null;_reserve_extract_prompt=null

func _commit_reserve_site()->void:
	if _reserve_extract_selected:return
	_ensure_reserve_terminal()
	if is_instance_valid(_extract_terminal):
		_extract_terminal.hide();_extract_terminal.queue_free()
	_extract_terminal=_reserve_extract_terminal;_extract_terminal_prompt=_reserve_extract_prompt
	_reserve_extract_terminal=null;_reserve_extract_prompt=null
	_reserve_extract_selected=true
	# A fresh client snapshot may arrive after the ordinary helicopter has
	# already landed. Never interpolate an old helicopter across the map.
	if is_instance_valid(_heli) and _heli_target.distance_to(landing_pos)>1.:
		_heli.queue_free();_heli=null
	extract_pos=landing_pos;_heli_target=extract_pos
	_extract_terminal.show()

func _apply_reserve_snapshot(choice:int)->void:
	if not _is_lan_client() or phase!="extraction":return
	if choice==2:
		_commit_reserve_site()
	elif choice==1 and extraction_state=="idle" and not _reserve_extract_selected:
		_ensure_reserve_terminal()
	else:
		_discard_reserve_terminal()

# The waypost reports the surveyed return route even before the primary
# goals are resolved. It never opens the console or a map pin early.
# 0 = navigation not yet ready, 1 = candidate confirmed, 2 = unavailable.
func reserve_route_report()->int:
	if _is_lan_client():return 0
	if phase=="extraction" and (extraction_state!="idle" or bool(mission_state.get("force_call_extraction",false))):return 2
	for obj in objectives:
		if obj.mode=="rescue":return 2
	if landing_pos.distance_to(extract_pos)<600.:return 2
	if not is_instance_valid(current_room) or not is_instance_valid(current_room.nav_region):return 0
	var nav:=current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)<=0:return 0
	var console:=_console_at_pad(landing_pos)
	if not rescue_point_walkable(landing_pos) or not rescue_point_walkable(console):return 2
	if not archive_relay_reachable(extract_pos,console) or not archive_relay_reachable(console,landing_pos):return 2
	return 1

func _refresh_reserve_extraction()->void:
	if _is_lan_client() or phase!="extraction" or extraction_state!="idle" or bool(mission_state.get("force_call_extraction",false)) or _reserve_extract_selected:return
	if _reserve_extract_checked:return
	# The host alone validates the real map and all resolved objectives.
	# Do not redirect an operation whose civilians reference the main pad.
	for obj in objectives:
		if obj.mode=="rescue" or (not obj.is_done() and not obj.is_failed()):return
	var post
	for job in side_jobs:
		if job.id=="side_waypost" and job.done:post=job;break
	if post==null:return
	# Revalidate at opening time, even if the earlier report was positive.
	var report:=reserve_route_report()
	if report==0:return
	_reserve_extract_checked=true
	post.reserve_report=report
	if report!=1:return
	_ensure_reserve_terminal()
	_notify("ПУТЕВОЙ ПОСТ: РЕЗЕРВНАЯ ПЛОЩАДКА ОТКРЫТА НА КАРТЕ")

func _near_reserve_terminal(actor:PlayerEntity)->bool:
	return reserve_extraction_available() and is_instance_valid(actor) and not actor.is_dead and actor.global_position.distance_to(_console_at_pad(landing_pos))<=EXTRACT_TERMINAL_RADIUS

func _near_extraction_terminal(actor:PlayerEntity)->bool:
	return is_instance_valid(actor) and not actor.is_dead and (actor.global_position.distance_to(_extraction_console_position())<=EXTRACT_TERMINAL_RADIUS or _near_reserve_terminal(actor))

func extraction_navigation_pos(actor:PlayerEntity)->Vector2:
	if extraction_state!="idle":return extract_pos
	var primary:=_extraction_console_position()
	var reserve:=_console_at_pad(landing_pos)
	if reserve_extraction_available() and is_instance_valid(actor) and actor.global_position.distance_squared_to(reserve)<actor.global_position.distance_squared_to(primary):return reserve
	return primary

func _request_extraction_at(actor:PlayerEntity)->bool:
	if _is_lan_client() or phase!="extraction" or extraction_state!="idle" or bool(mission_state.get("force_call_extraction",false)) or not _near_extraction_terminal(actor):return false
	if actor.input_locked or actor.map_open or actor.airlift_active:return false
	if _near_reserve_terminal(actor):
		_commit_reserve_site()
		_notify("РЕЗЕРВНАЯ ПЛОЩАДКА ВЫБРАНА")
	else:
		_discard_reserve_terminal()
	# This latch is set on the first successful host request, rejecting
	# even another request delivered before the next simulation tick.
	mission_state["force_call_extraction"]=true
	return true

func _update_extraction_terminal(actor:PlayerEntity)->void:
	if phase!="extraction":
		if is_instance_valid(_extract_terminal):_extract_terminal.hide()
		if is_instance_valid(_reserve_extract_terminal):_reserve_extract_terminal.hide()
		return
	_ensure_extraction_terminal();_extract_terminal.show()
	_refresh_reserve_extraction()
	var ready:=extraction_state=="idle" and not bool(mission_state.get("force_call_extraction",false)) and is_instance_valid(actor) and not actor.is_dead and not actor.map_open and not actor.input_locked
	_extract_terminal_prompt.visible=ready and actor.global_position.distance_to(_extraction_console_position())<=EXTRACT_TERMINAL_RADIUS
	if is_instance_valid(_reserve_extract_terminal):
		_reserve_extract_terminal.visible=reserve_extraction_available()
		_reserve_extract_prompt.visible=ready and _near_reserve_terminal(actor)

func _open_extraction() -> void:
	if is_instance_valid(_heli):
		_heli.queue_free()
		_heli = null
	_heli_target = extract_pos
	extraction_state = "idle"
	extraction_timer = 0.0
	_extraction_wave_timer = 0.0
	_extraction_hold_interrupted=false
	_ensure_extraction_terminal()
	_refresh_reserve_extraction()
	var resolved_with_failures:=objectives.any(func(obj):return obj.is_failed())
	_notify("ОСТАЛЬНЫЕ ЗАДАНИЯ ЗАКРЫТЫ — ТЕРМИНАЛ ЭВАКУАЦИИ [E]" if resolved_with_failures else "ЭВАКУАЦИЯ · ПОДОЙДИТЕ К ТЕРМИНАЛУ [E]")


func _finish_mission(success: bool) -> void:
	if _is_lan_client():return
	if _finished:
		return
	for slot in _aid_sessions.keys():_end_ally_aid(int(slot),false)
	_cancel_quick_radio()
	_finished = true
	if is_instance_valid(_mission_cue_audio):_mission_cue_audio.stop_rotor()
	for obj in objectives:
		obj.cleanup()
	for job in side_jobs:
		if job.has_method("cleanup"):job.cleanup()
	extracted_trophies = {"dogtag": 0, "intel": 0, "blackbox": 0}
	if success:
		_credit_extracted_trophies()
		var nm:=get_node_or_null("/root/NetworkManager")
		var local_slot:int=nm.get_local_player_index() if nm else 1
		get_node("/root/SaveData").record_oyster_operation_result(true,_evacuated_slots,local_slot,false)
		build_mission_summary(true)
		_trigger_game_over("ЭВАКУАЦИЯ ВЕРТОЛЁТОМ")
	else:
		_evacuated_slots.clear()
		build_mission_summary(false)
		_trigger_game_over("ОПЕРАЦИЯ ПРОВАЛЕНА")


func _main_rescued_count()->int:
	var count:=0
	for obj in objectives:
		if is_instance_valid(obj) and obj.mode=="rescue":
			count+=clampi(int(obj.state.get("rescued",0)),0,maxi(0,int(obj.params.get("count",2))))
	return count


# Presentation metadata inside the existing result dictionary. A closed
# rescue can be partial, and a failed goal differs from a task interrupted
# by recall. Preserve the existing completed count used for XP.
func _objective_report_rows()->Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	for i in objectives.size():
		var obj:=objectives[i]
		if not is_instance_valid(obj):continue
		var outcome:="failed" if obj.is_failed() else ("partial" if obj.is_done() and bool(obj.state.get("rescue_partial",false)) else "complete" if obj.is_done() else "unfinished")
		var r:Dictionary={"name":str(obj.definition.get("title","ЦЕЛЬ %d"%(i+1))),"codename":_station_codename(i),"outcome":outcome}
		if obj.mode=="rescue":
			r["rescued"]=clampi(int(obj.state.get("rescued",0)),0,maxi(0,int(obj.params.get("count",2))))
			r["rescue_total"]=maxi(0,int(obj.params.get("count",2)))
			# A rescue that brought somebody home but was interrupted is a
			# partial contribution, even if its entire objective was not closed.
			if int(r.rescued)>0 and outcome!="complete":
				r["outcome"]="partial"
				r["resolved"]=obj.is_done()
		rows.append(r)
	return rows


# Final optional-objective ledger. Completed jobs always count as discovered;
# unobserved districts retain their field-map code rather than revealing intel.
func _side_report_rows()->Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	for i in side_jobs.size():
		var job=side_jobs[i]
		var known:bool=job.done or _side_intel_is_known(i) or job.progress()>0.
		var title:String=str(job.title).strip_edges() if known else _side_intel_title(i)
		if title.is_empty():title=_side_intel_title(i)
		rows.append({"name":title,"outcome":"complete" if job.done else "unfinished" if known else "unknown","bonus":maxi(0,int(job.bonus_xp)) if job.done else 0})
	return rows


func build_mission_summary(success: bool, persist: bool = true) -> Dictionary:
	var rescued_count:=_main_rescued_count()
	var completed_objectives := 0
	for obj in objectives:
		if obj != null and obj.is_done():
			completed_objectives += 1
	# A revealed/active/dormant station alone has not earned its bonus.
	# Count only modifiers of goals that the host actually completed.
	var modifier_count := 0
	for i in mini(station_modifier_states.size(),objectives.size()):
		var st:Dictionary=station_modifier_states[i]
		if str(st.get("state","hidden"))=="cleared" and objectives[i].is_done():
			var mods:Array=st.get("mods",[])
			modifier_count+=mods.size()
	var nm:=get_node_or_null("/root/NetworkManager") if is_inside_tree() else null
	var random_loadout:=bool(nm.operation_profiles.get(nm.get_local_player_index(),{}).get("random",false)) if nm else false
	var local_slot:int=nm.get_local_player_index() if nm else 1
	var side_bonus:int=_side_bonus() if success else 0
	var xp_breakdown := ProgressionData.calculate_mission_xp({
		"difficulty_index": difficulty_index,
		"completed_objectives": completed_objectives,
		"rescued_count": rescued_count,
		"modifier_count": modifier_count,
		"deaths": _mission_deaths,
		"random_loadout":random_loadout,
		"side_bonus":side_bonus if _evacuated_slots.has(local_slot) else 0
	})
	var rank_result: Dictionary = {}
	if is_inside_tree():
		var sd := get_node_or_null("/root/SaveData")
		if sd != null and sd.has_method("add_xp"):
			rank_result = sd.add_xp(int(xp_breakdown.get("total_xp", 0)), persist)
	var summary := {
		"success": success,
		"time_elapsed": _mission_elapsed,
		"kills": run_kills,
		"deaths": _mission_deaths,
		"friendly_fire_kills": friendly_fire_kills,
		"coop_actions":coop_actions,
		"coop_action_counts":coop_action_counts.duplicate(),
		"extracted_trophies": extracted_trophies.duplicate(),
		"evacuated_slots":_evacuated_slots.duplicate(),
		"evacuation_squad_size":players.size(),
		"difficulty_index": difficulty_index,
		"completed_objectives": completed_objectives,
		"rescued_count": rescued_count,
		"total_objectives": objectives.size(),
		"objective_report":_objective_report_rows(),
		"side_total":side_jobs.size(),
		"modifier_count": modifier_count,
		"side_completed":_completed_side_ids(),
		"side_report":_side_report_rows(),
		"side_bonus_total":side_bonus,
		"xp_breakdown": xp_breakdown,
		"rank_result": rank_result
	}
	if is_inside_tree():
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and "last_mission_summary" in gm:
			gm.last_mission_summary = summary.duplicate(true)
	return summary


# No private save data is transmitted. The host resolves the final mission
# record and applies the immutable RANDOM selection independently per slot.
func network_mission_result()->Dictionary:
	var gm:=get_node_or_null("/root/GameManager")
	var nm:=get_node_or_null("/root/NetworkManager")
	if not gm or not nm:return {}
	var source:Dictionary=gm.last_mission_summary
	if source.is_empty():return {}
	var result:Dictionary={}
	for key in ["success","time_elapsed","kills","deaths","friendly_fire_kills","difficulty_index","completed_objectives","rescued_count","total_objectives","modifier_count","extracted_trophies","evacuated_slots","evacuation_squad_size","side_completed","side_bonus_total","objective_report","side_total","side_report"]:
		result[key]=source.get(key,0)
	result["coop_actions"]=int(source.get("coop_actions",0))
	result["coop_action_counts"]=source.get("coop_action_counts",{}).duplicate() if source.get("coop_action_counts",{}) is Dictionary else {}
	var xp_by_slot:Dictionary={}
	for entry in nm.get_sorted_roster():
		var slot:=int(entry.slot)
		var random_eligible:=bool(nm.operation_profiles.get(slot,{}).get("random",false))
		var side_bonus:int=int(result.side_bonus_total) if bool(result.success) and result.evacuated_slots.has(slot) else 0
		xp_by_slot[slot]=ProgressionData.calculate_mission_xp({"difficulty_index":difficulty_index,"completed_objectives":result.completed_objectives,"rescued_count":int(result.get("rescued_count",0)),"modifier_count":result.modifier_count,"deaths":result.deaths,"random_loadout":random_eligible,"side_bonus":side_bonus})
	result["xp_by_slot"]=xp_by_slot
	return result


func _on_match_ended_received(reason:String,p1_score:int,p2_score:int,winner_idx:int,total_kills:int,wave:int)->void:
	if _finished:return
	var nm:=get_node_or_null("/root/NetworkManager")
	var result:Dictionary=nm.operation_result if nm else {}
	if result.is_empty():
		super._on_match_ended_received(reason,p1_score,p2_score,winner_idx,total_kills,wave)
		return
	# Only the authority may cause a LAN operation to award XP and end.
	_finished=true;is_game_over=true
	if is_instance_valid(_mission_cue_audio):_mission_cue_audio.stop_rotor()
	var summary:=result.duplicate(true)
	var xp:Dictionary=summary.get("xp_by_slot",{}).get(nm.get_local_player_index(),{})
	summary.erase("xp_by_slot")
	summary["xp_breakdown"]=xp
	var sd:=get_node("/root/SaveData")
	sd.record_oyster_operation_result(bool(summary.get("success",false)),summary.get("evacuated_slots",[]),nm.get_local_player_index(),false)
	summary["rank_result"]=sd.add_xp(int(xp.get("total_xp",0)))
	if bool(summary.get("success",false)):
		var trophies:Dictionary=summary.get("extracted_trophies",{})
		get_node("/root/SaveData").add_trophies(trophies)
	var gm:=get_node_or_null("/root/GameManager")
	if gm:gm.last_mission_summary=summary
	_open_debrief(reason)


func _credit_extracted_trophies(persist: bool = true) -> Dictionary:
	extracted_trophies = {"dogtag": 0, "intel": 0, "blackbox": 0}
	var total := 0
	for p in players:
		if is_instance_valid(p) and p is PlayerEntity and not (p as PlayerEntity).is_dead and _evacuated_slots.has((p as PlayerEntity).player_index):
			var carried: Dictionary = (p as PlayerEntity).get_carried_trophies()
			for k in ["dogtag", "intel", "blackbox"]:
				var cnt := maxi(0, int(carried.get(k, 0)))
				extracted_trophies[k] = int(extracted_trophies[k]) + cnt
				total += cnt
	if total > 0 and is_inside_tree():
		var sd := get_node_or_null("/root/SaveData")
		if sd != null and sd.has_method("add_trophies"):
			sd.add_trophies(extracted_trophies, persist)
	return extracted_trophies.duplicate()


func spawn_trophy(trophy_type: String, pos: Vector2, trophy_id: String = "") -> TrophyPickup:
	var t := TrophyPickup.new()
	t.trophy_type = trophy_type
	if trophy_id.is_empty():
		_trophy_drop_serial+=1;t.trophy_id="trophy_drop_%d"%_trophy_drop_serial
	else:t.trophy_id=trophy_id
	t.global_position = pos
	var parent_node: Node = entities if is_instance_valid(entities) else self
	parent_node.add_child(t)
	t.collected.connect(_on_trophy_collected)
	_trophies.append(t)
	return t


func _spawn_trophies() -> void:
	for entry in plan.get("trophies", []):
		if entry is Dictionary:
			var pos: Vector2 = entry.get("pos", Vector2.ZERO)
			var t_type := String(entry.get("type", "dogtag"))
			var t_id := String(entry.get("id", ""))
			spawn_trophy(t_type, pos, t_id)
	_spawn_trophy_sites(true)
	_repair_runtime_trophy_ground.call_deferred()

# Static placement handles authored roofs. Final streamed terrain physics
# can still add a tiny collision; repair only loose generated tokens during
# insertion on the authoritative side, never discard or recreate a token.
func _repair_runtime_trophy_ground()->void:
	if _is_lan_client():return
	for attempt in 8:
		for i in 4:await get_tree().physics_frame
		await get_tree().process_frame
		if not is_inside_tree() or _finished:return
		if _trophy_drop_nav_available():break
	if not _trophy_drop_nav_available():
		_trophy_ground_ready=true;return
	var ground=preload("res://world/missions/trophy_ground_placement.gd")
	var exclusions:Array[Rect2]=[]
	exclusions.assign(plan.get("trophy_prop_exclusions",[]))
	var lookup:Dictionary={}
	for trophy in _trophies:
		if is_instance_valid(trophy):lookup[trophy.trophy_id]=trophy
	var reserved:Array[Vector2]=[]
	for entry in plan.trophies:
		var trophy:TrophyPickup=lookup.get(str(entry.id))
		if not is_instance_valid(trophy) or trophy.is_collected:continue
		var point:=trophy.global_position
		if not _trophy_reachable_ground(point):
			var angle:=float(posmod(hash(str(entry.id)+":ground"),360))*PI/180.
			var chosen:=Vector2.INF
			for r in [20.,36.,52.,76.,105.,145.,195.,260.,350.,480.]:
				for i in 16:
					var trial:Vector2=(point+Vector2.from_angle(angle+TAU*float(i)/16.)*float(r)).snapped(Vector2(.25,.25))
					if reserved.any(func(at):return at.distance_to(trial)<22.):continue
					if not ground.clear(plan,trial,exclusions) or not _trophy_reachable_ground(trial):continue
					chosen=trial;break
				if chosen.is_finite():break
			if chosen.is_finite():
				trophy.global_position=chosen
				trophy.reset_physics_interpolation()
		reserved.append(trophy.global_position)
	_trophy_ground_ready=true

func _trophy_reachable_ground(point:Vector2)->bool:
	if not is_spawn_pos_walkable(point,0.):return false
	var path:=NavigationServer2D.map_get_path(current_room.nav_region.get_navigation_map(),landing_pos,point,true)
	return path.size()>1 and Vector2(path[-1]).distance_to(point)<40.


func _spawn_trophy_sites(spawn_drops:bool)->void:
	for site in plan.get("trophy_sites", []):
		if site is Dictionary:
			var vis := TrophySites.build_site_visual(site)
			add_child(vis)
			if not spawn_drops:continue
			var s_pos: Vector2 = site.get("pos", Vector2.ZERO)
			var s_type: String = String(site.get("trophy_type", "dogtag"))
			var s_id: String = String(site.get("id", ""))
			var cnt: int = maxi(1, int(site.get("count", 1)))
			for k in range(cnt):
				var off := Vector2(float(k) * 18.0 - float(cnt - 1) * 9.0, 14.0)
				spawn_trophy(s_type, s_pos + off, "%s_%d" % [s_id, k])


# Optional finite supplies at a seeded subset of existing landmark sites.
# Wait for registered terrain collision/navigation, not just map generation.
func _spawn_field_stashes_after_terrain()->void:
	if _field_stashes_spawned or _is_lan_client():return
	_field_stashes_spawned=true
	var desired:=2+int(difficulty_index>=4)+int("logistics" in squad_support_ids)
	# The squad has landed; let the terrain map finish synchronizing.
	# Retry a small bounded number of times if an early iteration is incomplete.
	for attempt in 4:
		for i in 4:await get_tree().physics_frame
		await get_tree().process_frame
		if not is_inside_tree() or _finished:return
		_populate_field_stashes(desired)
		if _field_stashes.size()>=desired:break
	if "crew_logistics" in squad_support_ids:_spawn_crew_logistics_cache()
	_field_stashes_ready=true


# Exactly one finite, host-owned satchel near the landing zone. The
# normal supply code handles eligibility and inventory; late join sees it.
func _spawn_crew_logistics_cache()->bool:
	if _is_lan_client() or _crew_logistics_delivered:return false
	for radius in [68.,94.,126.,156.,196.]:
		for i in 12:
			var point:=landing_pos+Vector2.from_angle(TAU*float(i)/12.)*float(radius)
			if not is_spawn_pos_walkable(point,16.) or not archive_relay_reachable(landing_pos,point):continue
			if _field_stashes.any(func(c):return is_instance_valid(c) and c.global_position.distance_to(point)<45.):continue
			var crate:=spawn_supply(point)
			if not is_instance_valid(crate):continue
			_crew_logistics_delivered=true
			crate.set_meta("field_cache",true);crate.set_meta("field_cache_site","crew_logistics");crate.set_meta("field_discovered",true)
			crate.set_delete_counter(0.)
			_replace_field_cache_visual(crate);crate.picked_up.connect(_on_field_stash_collected);_register_field_stash(crate)
			_net_registry_dirty=true
			return true
	return false

func _populate_field_stashes(desired:int)->void:
	var sites:Array=plan.get("trophy_sites",[]).duplicate()
	var rng:=RandomNumberGenerator.new()
	rng.seed=mission_seed^0x37A419
	for i in range(sites.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var temp:Dictionary=sites[i];sites[i]=sites[j];sites[j]=temp
	for site in sites:
		if _field_stashes.size()>=desired:break
		if _field_stashes.any(func(crate):return is_instance_valid(crate) and str(crate.get_meta("field_cache_site",""))==str(site.id)):continue
		var center:=Vector2(site.pos)
		var angle:=rng.randf_range(0.,TAU)
		var point:=Vector2.ZERO
		var ranges:Array=[110.,142.,174.,205.] if str(site.kind) in ["huey_wreck","c123_wreck"] else [74.,104.,136.,170.]
		for radius in ranges:
			for i in 12:
				var candidate:=center+Vector2.from_angle(angle+TAU*float(i)/12.)*float(radius)
				if not is_spawn_pos_walkable(candidate,16.) or not archive_relay_reachable(landing_pos,candidate):continue
				if _trophies.any(func(t):return is_instance_valid(t) and t.global_position.distance_to(candidate)<45.):continue
				point=candidate;break
			if point!=Vector2.ZERO:break
		if point==Vector2.ZERO:continue
		var crate:=spawn_supply(point)
		if not is_instance_valid(crate):continue
		crate.set_meta("field_cache",true)
		crate.set_meta("field_cache_site",str(site.id))
		crate.set_delete_counter(0.)
		_replace_field_cache_visual(crate)
		crate.picked_up.connect(_on_field_stash_collected)
		_register_field_stash(crate)


# The existing side cache marks two discovered parcels. Each yields one
# real ordinary field cache, in its original confirmed accessible location.
# The same snapshot pickup type and finite inventory mechanism are reused.
func _unlock_side_cache_supply(site_index:int,parcel_index:int,pos:Vector2)->bool:
	if _is_lan_client() or site_index<0 or parcel_index not in [0,1]:return false
	var key:="side_cache:%d:%d"%[site_index,parcel_index]
	if _field_stashes.any(func(c):return is_instance_valid(c) and str(c.get_meta("field_cache_site",""))==key):return true
	var crate:=spawn_supply(pos)
	if not is_instance_valid(crate):return false
	crate.set_meta("field_cache",true)
	crate.set_meta("field_cache_site",key)
	crate.set_meta("field_discovered",true)
	crate.set_delete_counter(0.)
	_replace_field_cache_visual(crate)
	crate.picked_up.connect(_on_field_stash_collected)
	_register_field_stash(crate)
	_net_registry_dirty=true
	return true


func _replace_field_cache_visual(crate:SupplyPickup)->void:
	var art:=crate.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	var root:=crate.get_node_or_null("VisualRoot") as Node2D
	if not is_instance_valid(art) or not is_instance_valid(root):return
	var texture:=load("res://assets/missions/field_supply_satchel.svg") as Texture2D
	if not is_instance_valid(texture):return
	art.texture=texture;art.region_enabled=false
	art.scale=Vector2.ONE*(43./float(texture.get_width()))
	art.position=Vector2(0,-9);art.material=null
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	GameGroundShadow.clear(root)
	GameGroundShadow.attach(root,art,"supplies",-2)


func _register_field_stash(crate:SupplyPickup)->void:
	if not is_instance_valid(crate) or _field_stashes.has(crate):return
	_field_stashes.append(crate)
	crate.tree_exited.connect(func():_field_stashes.erase(crate))


func _on_field_stash_collected(_crate:SupplyPickup,actor:PlayerEntity,result:Dictionary)->void:
	if not bool(result.get("applied",false)):return
	var parts:Array[String]=[]
	if int(result.get("reserve",0))>0:parts.append("запас +%d"%int(result.reserve))
	if int(result.get("grenades",0))>0:parts.append("гранаты +%d"%int(result.grenades))
	if int(result.get("medkits",0))>0:parts.append("аптечки +%d"%int(result.medkits))
	if int(result.get("repair",0))>0:parts.append("Клёпка +1 порция")
	if not parts.is_empty():_notify("ПОЛЕВЫЕ ПРИПАСЫ · %s · %s"%[actor.player_name," / ".join(parts)])


func _update_field_stash_prompt(actor:PlayerEntity)->void:
	if is_instance_valid(_field_stash_prompt):_field_stash_prompt.hide()
	if not _rescue_claim_eligible(actor):return
	var closest:SupplyPickup
	var distance:=112.
	for crate in _field_stashes:
		if not is_instance_valid(crate) or not crate.is_available or not crate.visible or crate.is_queued_for_deletion():continue
		var d:=actor.global_position.distance_to(crate.global_position)
		if d<distance:closest=crate;distance=d
	if not is_instance_valid(closest):return
	if not is_instance_valid(_field_stash_prompt):
		_field_stash_prompt=Label.new();_field_stash_prompt.name="FieldCachePrompt";_field_stash_prompt.z_index=9
		_field_stash_prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE;_field_stash_prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		_field_stash_prompt.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
		_field_stash_prompt.add_theme_font_size_override("font_size",12);_field_stash_prompt.add_theme_color_override("font_color",Color("#c1d5bc"))
		_field_stash_prompt.add_theme_color_override("font_outline_color",Color("#141b11"));_field_stash_prompt.add_theme_constant_override("outline_size",4)
		add_child(_field_stash_prompt)
	_field_stash_prompt.text="ПОЛЕВЫЕ ПРИПАСЫ" if actor.field_supply_available() else "ПРИПАСЫ · ЗАПАС ПОЛОН"
	_field_stash_prompt.size=Vector2(210.,22.);_field_stash_prompt.global_position=closest.global_position+Vector2(-105.,-30.);_field_stash_prompt.show()


func _nearest_trophy_for(actor:PlayerEntity)->TrophyPickup:
	if not is_instance_valid(actor) or actor.is_dead or actor.input_locked or actor.map_open or actor.stratagem_input_active or actor.stratagem_holding:return null
	var best:TrophyPickup=null
	var distance:=INF
	for t in _trophies:
		if not is_instance_valid(t) or t.is_collected or t.is_queued_for_deletion():continue
		var d:=actor.global_position.distance_to(t.global_position)
		if d<=t.pickup_radius and d<distance:best=t;distance=d
	return best

func _collect_nearest_trophy(actor:PlayerEntity)->bool:
	if _is_lan_client():return false
	var nearest:=_nearest_trophy_for(actor)
	return nearest.collect_by(actor) if is_instance_valid(nearest) else false

func _on_trophy_collected(trophy:TrophyPickup,player:PlayerEntity) -> void:
	_trophies.erase(trophy)
	if is_inside_tree():
		_notify("ПОДОБРАНО: " + TrophyPickup.display_name(trophy.trophy_type))
		var nm := get_node_or_null("/root/NetworkManager")
		if nm != null and nm.is_network_active() and nm.is_host() and nm.has_method("send_world_event"):
			nm.send_world_event("trophy_collected", {"id":trophy.trophy_id,"type":trophy.trophy_type,"slot":player.player_index})
		if player==_get_local_player():
			var sm:=get_node_or_null("/root/SoundManager")
			if sm:sm.play_sound(sm.SOUND_PICKUP,1.0)


# Drop a real carried trophy on the same accessible piece of game
# terrain, not through the collision of a nearby log, rock or river edge.
func _trophy_drop_nav_available()->bool:
	return is_inside_tree() and is_instance_valid(current_room) and is_instance_valid(current_room.nav_region) and NavigationServer2D.map_get_iteration_id(current_room.nav_region.get_navigation_map())>0


func _trophy_drop_anchor(origin:Vector2)->Vector2:
	if not _trophy_drop_nav_available():return origin
	if is_spawn_pos_walkable(origin,0.) and rescue_point_walkable(origin):return origin
	var nav:=current_room.nav_region.get_navigation_map()
	var projected:=NavigationServer2D.map_get_closest_point(nav,origin)
	if projected.distance_to(origin)<=180. and is_spawn_pos_walkable(projected,0.) and rescue_point_walkable(projected):return projected
	for radius in [16.,32.,64.,96.,144.,180.]:
		for i in 16:
			var candidate:=origin+Vector2.from_angle(TAU*float(i)/16.)*float(radius)
			if is_spawn_pos_walkable(candidate,0.) and rescue_point_walkable(candidate):return candidate
	# Do not destroy inventory if unusual geometry has no nearby dry point.
	# Players can still approach their original position (including wading).
	return origin


func _trophy_drop_reachable(anchor:Vector2,point:Vector2)->bool:
	if not _trophy_drop_nav_available():return true
	if not is_spawn_pos_walkable(point,0.) or not rescue_point_walkable(point):return false
	if anchor.distance_to(point)<1.:return true
	var path:=NavigationServer2D.map_get_path(current_room.nav_region.get_navigation_map(),anchor,point,true)
	if path.is_empty() or path[-1].distance_to(point)>2.:return false
	var length:=0.
	for i in range(1,path.size()):length+=path[i-1].distance_to(path[i])
	return length<=maxf(88.,anchor.distance_to(point)*2.5)


# Main mission cargo uses the same terrain checks as recovered trophies.
# Update the last safe position only while a living operative carries it.
func mission_cargo_ground_valid(point:Vector2)->bool:
	return point.is_finite() and is_spawn_pos_walkable(point,0.) and (not _trophy_drop_nav_available() or rescue_point_walkable(point))

func mission_cargo_drop_position(desired:Vector2,last_safe:Vector2)->Vector2:
	if mission_cargo_ground_valid(desired):return desired
	if not desired.is_finite():return last_safe
	# On wet/blocked terrain prefer a nearby point connected to the last
	# confirmed position, not an inaccessible opposite bank or old pickup.
	var has_anchor:=mission_cargo_ground_valid(last_safe)
	var projected:=_trophy_drop_anchor(desired)
	if projected.distance_to(desired)<=180. and mission_cargo_ground_valid(projected) and (not has_anchor or _trophy_drop_reachable(last_safe,projected)):return projected
	for radius in [16.,32.,64.,96.,144.,180.]:
		for i in 16:
			var candidate:Vector2=desired+Vector2.from_angle(TAU*float(i)/16.)*float(radius)
			if mission_cargo_ground_valid(candidate) and (not has_anchor or _trophy_drop_reachable(last_safe,candidate)):return candidate
	return last_safe


func _trophy_scatter_pos(anchor:Vector2,rng:RandomNumberGenerator,occupied:Array[Vector2])->Vector2:
	for attempt in 14:
		var candidate:=anchor+Vector2.from_angle(rng.randf_range(0.,TAU))*rng.randf_range(18.,32.)
		if _trophy_drop_reachable(anchor,candidate) and not occupied.any(func(p):return p.distance_to(candidate)<9.):return candidate
	# On a narrow trail the clustered visible drops remain recoverable.
	for radius in [28.,18.,10.]:
		for i in 12:
			var candidate:=anchor+Vector2.from_angle(TAU*float(i)/12.)*float(radius)
			if _trophy_drop_reachable(anchor,candidate):return candidate
	return anchor


func drop_player_trophies(player: PlayerEntity) -> Array[TrophyPickup]:
	var dropped: Array[TrophyPickup] = []
	if not is_instance_valid(player) or not player.has_method("take_all_carried_trophies"):
		return dropped
	var taken: Dictionary = player.take_all_carried_trophies()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var anchor:=_trophy_drop_anchor(player.global_position)
	var placed:Array[Vector2]=[]
	for k in ["dogtag", "intel", "blackbox"]:
		var cnt := maxi(0, int(taken.get(k, 0)))
		for _i in range(cnt):
			var drop_pos:=_trophy_scatter_pos(anchor,rng,placed)
			placed.append(drop_pos)
			dropped.append(spawn_trophy(k, drop_pos))
	return dropped


func _on_departing_authoritative_player(player:PlayerEntity)->void:
	_radio_requests.erase(player.player_index)
	# Recover the existing carried mission items and loot. A connection
	# leaving is not a game death and does not change initial reinforcement
	# budget, mission casualty statistic, or the remaining player slots.
	for obj in objectives:
		if is_instance_valid(obj):obj.put_down(player)
	_put_down_side_cargo(player)
	drop_player_trophies(player)
	if is_instance_valid(field_medical_transport):field_medical_transport.release_for_player(player)
	if is_instance_valid(field_packs):
		field_packs.drop_for(player)
		field_packs.survey.memories.erase(player.player_index)
	if not _finished:_notify("Боец %s покинул операцию"%player.player_name)


func _on_player_died(dead_player:CreatureBase)->void:
	if not dead_player is PlayerEntity:
		super._on_player_died(dead_player);return
	if _is_lan_client():_update_spectator_state();return
	var dp:=dead_player as PlayerEntity
	_radio_requests.erase(dp.player_index)
	dp.set_meta("operation_death_pos",dp.global_position)
	_mission_deaths+=1
	if dp.last_attacker is PlayerEntity and dp.last_attacker!=dp:
		friendly_fire_kills+=1
		var gm:=get_node_or_null("/root/GameManager")
		if gm:gm.friendly_fire_kills+=1
		_notify("ОГОНЬ ПО СВОИМ! БОЕЦ ПОГИБ")
	for obj in objectives:obj.put_down(dp)
	_put_down_side_cargo(dp)
	drop_player_trophies(dp)
	if is_instance_valid(field_medical_transport):field_medical_transport.release_for_player(dp)
	if is_instance_valid(field_packs):field_packs.drop_for(dp)
	if is_instance_valid(hud):hud.set_player_health(dp.player_index,0.,dp.max_health)
	_update_spectator_state()
	if _finished:return
	if get_alive_players().is_empty():
		if reinforcements_left<=0 and not reinforcement_in_flight():_finish_mission(false)
		else:_notify("ОТРЯД ПОГИБ — ПОДКРЕПЛЕНИЕ ЧЕРЕЗ 2.5 С")
	elif reinforcements_left>0:_notify("БОЕЦ ПОГИБ — ПРИЗОВИТЕ ПОДКРЕПЛЕНИЕ [CTRL]")
	else:_notify("БОЕЦ ПОГИБ — ПОДКРЕПЛЕНИЙ НЕТ")


# ==============================================================================
# MODIFIERS
# ==============================================================================

func _apply_modifiers(modifiers: Array, params: Dictionary) -> void:
	var tint := Color(0, 0, 0, 0)
	var is_client := _is_lan_client()
	for m in modifiers:
		match str(m.get("id", "")):
			"night":
				# A soft blue night: the strip stays readable, it does not turn
				# into a black screen.
				tint = Color(0.06, 0.09, 0.20, 0.24)
			"fog":
				# Do not wash the strip with a flat milky veil.
				tint = Color(0, 0, 0, 0)
			"swamp":
				tint = Color(0.18, 0.32, 0.18, 0.22)
			"horde":
				if not is_client:
					params["enemy_mult"] = float(params.get("enemy_mult", 1.0)) * 3.0
			"slick":
				if not is_client:
					_set_player_motion(1.0, 0.3)
			"mines":
				if not is_client:
					_scatter_mines()
	# The tint fades in, it never pops up as a black screen.
	_target_tint = tint


func _set_player_motion(speed_mult: float, friction_mult: float) -> void:
	for p in players:
		if is_instance_valid(p):
			p.speed_multiplier = speed_mult
			p.friction_multiplier = friction_mult


func _scatter_mines() -> void:
	var x := 420.0
	while x < MissionGenerator.STRIP_LENGTH - 300.0:
		var m := MINE_SCENE.instantiate() as ProximityMine
		if not m:
			break
		m.position = Vector2(x, _ground_y() + randf_range(-90.0, 90.0))
		entities.add_child(m)
		x += randf_range(420.0, 700.0)


# ==============================================================================
# OBJECTIVE API (used by MissionObjective)
# ==============================================================================

func _seed_enemy_limbs(actor:CreatureBase)->void:
	_limb_spawn_serial+=1
	actor.configure_limb_seed(hash(str(mission_seed)+":"+str(_limb_spawn_serial)+":"+actor.monster_id))

# Existing spawn placement and virtual patrol lifetime remain authoritative.
# Only a newly born ground actor gets the reveal; a restored patrol does not.
func _maybe_start_ground_emerge(actor:CreatureBase,pos:Vector2,new_birth:bool)->void:
	if not is_instance_valid(actor):return
	# Immutable appearance habitat: do not recolor a moving runner at a
	# biome boundary. Host includes this small visual value in its snapshot.
	if not actor.has_meta("appearance_biome") and is_instance_valid(current_room) and current_room.has_method("get_biome_at"):
		actor.set_meta("appearance_biome",preload("res://assets/characters/enemy_reference_rig.gd").biome_code(current_room.get_biome_at(pos)))
	if not new_birth:return
	if not is_spawn_pos_walkable(pos,12.):return
	var source:="nest" if actor is QueenEntity else "ground"
	if is_instance_valid(current_room):
		var surface:=str(current_room.footstep_surface_at(pos)) if current_room.has_method("footstep_surface_at") else "grass"
		if surface=="water" and actor is SwamperEntity:
			# Walkable flooded ground only, never deep river or pond.
			actor.start_emerge("water");return
		if surface in ["water","wood"]:return
		if current_room.has_method("is_ground_mark_surface") and not current_room.is_ground_mark_surface(pos,6.):return
	actor.start_emerge(source)


func spawn_zombie(pos: Vector2, variant: String = "normal",new_birth:bool=true) -> ZombieEntity:
	var z := ZOMBIE_SCENE.instantiate() as ZombieEntity
	if not z:
		return null
	z.zombie_variant = variant
	z.position = entities.to_local(pos)
	entities.add_child(z)
	z.reset_physics_interpolation()
	_seed_enemy_limbs(z)
	z.apply_variant(variant)
	z.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index))
	_maybe_start_ground_emerge(z,pos,new_birth)
	return z


func spawn_runner(pos: Vector2,new_birth:bool=true) -> RunnerEntity:
	var r := RUNNER_SCENE.instantiate() as RunnerEntity
	if not r:
		return null
	r.position = entities.to_local(pos)
	entities.add_child(r)
	r.reset_physics_interpolation()
	_seed_enemy_limbs(r)
	r.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index))
	_maybe_start_ground_emerge(r,pos,new_birth)
	return r


func spawn_screamer(pos: Vector2,new_birth:bool=true) -> ScreamerEntity:
	var s := SCREAMER_SCENE.instantiate() as ScreamerEntity
	if not s:
		return null
	s.position = entities.to_local(pos)
	entities.add_child(s)
	s.reset_physics_interpolation()
	_seed_enemy_limbs(s)
	s.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index))
	s.scream_started.connect(_on_screamer_started)
	s.scream_completed.connect(_on_screamer_completed)
	_maybe_start_ground_emerge(s,pos,new_birth)
	return s


func _on_screamer_started(_s: Node2D) -> void:
	_notify("КРИКУН! Убейте его до конца крика!")


func _on_screamer_completed(_s: Node2D, _pos: Vector2) -> void:
	var diff := MissionTypes.difficulty_by_index(difficulty_index)
	var wave_size := int(diff.get("alarm_wave_size", 10))
	# Separate distant avatar groups may each have a fictional alarm;
	# nearby duplicate alarms share the already-pending regional event.
	if _pending_alarm_waves.any(func(entry):return Vector2(entry.get("origin",Vector2.INF)).distance_squared_to(_pos)<SpawnDirector.REGION_LINK*SpawnDirector.REGION_LINK):return
	_pending_alarm_waves.append({"timer":8.0,"count":wave_size,"origin":_pos})
	if spawn_director:
		spawn_director.trigger_alarm_peak(_pos)
	_notify("КРИКУН ВЫЗВАЛ ПОДКРЕПЛЕНИЕ!")


func spawn_spitter(pos: Vector2,new_birth:bool=true) -> SpitterEntity:
	var s := SPITTER_SCENE.instantiate() as SpitterEntity
	if not s:
		return null
	s.position = entities.to_local(pos)
	entities.add_child(s)
	s.reset_physics_interpolation()
	_seed_enemy_limbs(s)
	s.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index))
	_maybe_start_ground_emerge(s,pos,new_birth)
	return s


func spawn_swamper(pos: Vector2,new_birth:bool=true) -> SwamperEntity:
	var s := SWAMPER_SCENE.instantiate() as SwamperEntity
	if not s:
		return null
	s.position = entities.to_local(pos)
	entities.add_child(s)
	s.reset_physics_interpolation()
	_seed_enemy_limbs(s)
	s.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index))
	_maybe_start_ground_emerge(s,pos,new_birth)
	return s


func spawn_bomber(pos: Vector2,new_birth:bool=true) -> BomberEntity:
	var b := BOMBER_SCENE.instantiate() as BomberEntity
	if not b:
		return null
	b.position = entities.to_local(pos)
	entities.add_child(b)
	b.reset_physics_interpolation()
	_seed_enemy_limbs(b)
	b.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index))
	_maybe_start_ground_emerge(b,pos,new_birth)
	return b


func spawn_tank(pos: Vector2,new_birth:bool=true) -> TankEntity:
	var t := TANK_SCENE.instantiate() as TankEntity
	if not t:
		return null
	t.position = entities.to_local(pos)
	entities.add_child(t)
	t.reset_physics_interpolation()
	_seed_enemy_limbs(t)
	t.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index))
	_maybe_start_ground_emerge(t,pos,new_birth)
	return t


func spawn_queen(pos: Vector2,new_birth:bool=true) -> QueenEntity:
	var q := QUEEN_SCENE.instantiate() as QueenEntity
	if not q:
		return null
	q.position = entities.to_local(pos)
	entities.add_child(q)
	q.reset_physics_interpolation()
	q.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index))
	_maybe_start_ground_emerge(q,pos,new_birth)
	return q


func _dress_soviet_sites()->void:
	if not is_instance_valid(current_room):return
	var root:=Node2D.new();root.name="NorthernFrontDressing";current_room.add_child(root)
	var signs:Dictionary={
		"flag":preload("res://assets/factions/soviet/site_signs/flag.svg"),
		"boss":preload("res://assets/factions/soviet/site_signs/boss.svg"),
		"destroy":preload("res://assets/factions/soviet/site_signs/destroy.svg"),
		"escort":preload("res://assets/factions/soviet/site_signs/escort.svg"),
		"upload":preload("res://assets/factions/soviet/site_signs/upload.svg"),
		"breach":preload("res://assets/factions/soviet/site_signs/breach.svg"),
		"search":preload("res://assets/factions/soviet/site_signs/search.svg"),
		"rescue":preload("res://assets/factions/soviet/site_signs/rescue.svg"),
		"blackbox_hack":preload("res://assets/factions/soviet/site_signs/blackbox_hack.svg"),
		"sov_power":preload("res://assets/factions/soviet/site_signs/sov_power.svg"),
	}
	var crate:Texture2D=preload("res://assets/factions/soviet/field_crate.svg")
	var sites:Dictionary=plan.get("mission_sites",{})
	for st in plan.get("stations",[]):
		var center:Vector2=st.pos
		var mode:=str(st.objective.get("mode",""))
		var site:Dictionary=sites.get(int(st.index),{})
		var candidates:Array[Vector2]=[]
		var path:PackedVector2Array=site.get("access_path",PackedVector2Array())
		# Prefer a path-side sign before the site entrance; don't put a prop
		# on top of the route, quest point or another footprint.
		if path.size()>=2:
			var start:Vector2=path[0].lerp(path[1],.62)
			var side:Vector2=path[0].direction_to(path[1]).orthogonal()
			for offset in [54.,-54.,72.,-72.]:
				var p:=start+side*float(offset)
				if p.distance_to(center)>120.:candidates.append(p)
		for radius in [168.,216.,264.]:
			for n in 12:
				candidates.append(center+Vector2.from_angle(float(n)*TAU/12.+float(st.index))*float(radius))
		var art:Array[Texture2D]=[signs.get(mode,preload("res://assets/factions/soviet/field_sign.svg")),crate]
		var placed:Array[Vector2]=[]
		for p in candidates:
			if p.distance_to(center)<95. or not is_spawn_pos_walkable(p,22.):continue
			if placed.any(func(at):return Vector2(at).distance_to(p)<66.):continue
			var clear_art:=true
			# Building roofs can overhang far beyond their collision footprint.
			# Leave projected space above the board as well as beside it.
			for part in site.get("parts",[]):
				var at:Vector2=part.pos
				var half:=maxf(float(part.width)*.52,Vector2(part.foot).x*.5)
				if Rect2(at-Vector2(half+32.,float(part.width)*.74+14.),Vector2(half*2.+64.,float(part.width)*.74+74.)).has_point(p):
					clear_art=false;break
			if not clear_art:continue
			var prop:=Sprite2D.new();prop.texture=art[placed.size()];prop.centered=false
			prop.name=("StationSign_" if placed.is_empty() else "StationCrate_")+str(st.index)
			prop.set_meta("soviet_site_mode",mode)
			prop.scale=Vector2.ONE*(.50 if placed.is_empty() else .42)
			prop.offset=Vector2(-prop.texture.get_width()*.5,-prop.texture.get_height()+9.)
			root.add_child(prop);prop.global_position=p
			placed.append(p)
			if placed.size()>=art.size():break

func spawn_vietnam(pos:Vector2,role:String)->VietnamUnit:
	if not is_instance_valid(entities):return null
	var packed:=load("res://entities/vietnam_unit.tscn") as PackedScene
	if not packed or not packed.can_instantiate():return null
	var unit:=packed.instantiate() as VietnamUnit
	unit.role_id=role;unit.position=entities.to_local(pos)
	var biome:=1
	if is_instance_valid(current_room) and current_room.has_method("get_biome_at"):
		biome=preload("res://assets/characters/enemy_reference_rig.gd").biome_code(current_room.get_biome_at(pos))
	unit.set_meta("appearance_biome",clampi(biome,1,4))
	entities.add_child(unit);unit.reset_physics_interpolation()
	unit.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index));_connect_enemy_death(unit)
	return unit

# Local optional game marker interaction; all existing E interactions
# retain precedence. This is a virtual UI/state cancellation, not equipment.
func _delta_close_context(actor:PlayerEntity)->bool:
	if not _medical_search_eligible(actor) or actor.operation_grenade_selected or actor.is_healing:return false
	if field_terminal_enabled() and not _nearest_field_terminal_offer(actor,50.).is_empty():return false
	if not _nearest_medical_search(actor,36.).is_empty() or not _nearest_archive_action(actor,54.,true).is_empty() or not _nearest_rescue_prepare(actor,34.,true).is_empty() or not _nearest_capture_prepare(actor,42.,true).is_empty() or not _nearest_dispatch_action(actor,42.,true).is_empty() or (_medical_stock_eligible(actor) and not _nearest_medical_stock(actor,36.).is_empty()):return false
	if not _nearest_rescue_target(actor).is_empty() or _escort_near_obstacle(actor):return false
	if phase=="extraction" and extraction_state=="idle" and _near_extraction_terminal(actor):return false
	if is_instance_valid(JeepM151.nearest_for(actor)) or is_instance_valid(FurryMech.nearest_for(actor)) or is_instance_valid(_nearest_trophy_for(actor)) or is_instance_valid(_shared_supply_near(actor)):return false
	if is_instance_valid(field_crossings) and not field_crossings.action_for(actor).is_empty():return false
	if is_instance_valid(field_relays) and not field_relays.action_for(actor).is_empty():return false
	if is_instance_valid(field_stretchers) and not field_stretchers.action_for(actor).is_empty():return false
	if is_instance_valid(field_devices) and not field_devices.action_for(actor,false).is_empty():return false
	if is_instance_valid(field_signal_mists) and not field_signal_mists.action_for(actor).is_empty():return false
	if is_instance_valid(field_packs):
		var action:Dictionary=field_packs.action_for(actor)
		if not action.is_empty() and str(action.action)!="none":return false
	return not is_instance_valid(_nearest_ally_patient(actor))

func _nearest_delta_close(actor:PlayerEntity)->DeltaTrapEffect:
	if not is_instance_valid(actor):return null
	var best:DeltaTrapEffect
	var distance:=62.*62.
	for marker in get_tree().get_nodes_in_group("delta_game_traps"):
		if not marker is DeltaTrapEffect or marker.spent or marker.remaining<=0. or marker.is_queued_for_deletion():continue
		var candidate:float=actor.global_position.distance_squared_to(marker.global_position)
		if candidate<distance:
			best=marker;distance=candidate
	return best

func _perform_delta_close(actor:PlayerEntity,marker:DeltaTrapEffect)->bool:
	if _is_lan_client() or not is_instance_valid(marker) or marker!=_nearest_delta_close(actor) or not _delta_close_context(actor):return false
	return marker.close_game_marker()

func _request_delta_close(actor:PlayerEntity)->bool:
	var marker:=_nearest_delta_close(actor)
	if not is_instance_valid(marker) or not _delta_close_context(actor):return false
	if _is_lan_client():
		var net_id:Variant=_net_objects.find_key(marker)
		if net_id==null:return false
		get_node("/root/NetworkManager").send_client_context_action("delta_close_marker",int(net_id))
		return true
	var confirmed:=_perform_delta_close(actor,marker)
	if confirmed and is_instance_valid(_delta_close_prompt):_delta_close_prompt.hide()
	return confirmed

func _update_delta_close_prompt(actor:PlayerEntity)->void:
	if is_instance_valid(_delta_close_prompt):_delta_close_prompt.hide()
	if is_instance_valid(hud) and hud.is_paused:return
	if is_instance_valid(_field_terminal) and _field_terminal.visible:return
	var marker:=_nearest_delta_close(actor)
	if is_instance_valid(marker) and _delta_close_context(actor):
		if not is_instance_valid(_delta_close_prompt):_delta_close_prompt=_make_field_action_prompt("DeltaCloseMarkerPrompt")
		_place_field_action_prompt(_delta_close_prompt,"[E] ЗАКРЫТЬ ЗОНУ",marker.global_position,-51.)
		return
	if not is_instance_valid(actor) or actor.is_dead or actor.airlift_active or actor.map_open:return
	for item in get_tree().get_nodes_in_group("delta_game_traps"):
		if not item is DeltaTrapEffect or not item.closed or item.remaining<=0. or actor.global_position.distance_squared_to(item.global_position)>95.*95.:continue
		if not is_instance_valid(_delta_close_prompt):_delta_close_prompt=_make_field_action_prompt("DeltaCloseMarkerPrompt")
		_place_field_action_prompt(_delta_close_prompt,"ЗОНА ЗАКРЫТА",item.global_position,-51.)
		_delta_close_prompt.add_theme_color_override("font_color",Color("#a8c9a0"))
		return

func spawn_delta_trap(point:Vector2,owner:Node2D)->DeltaTrapEffect:
	if _is_lan_client() or not point.is_finite() or not is_instance_valid(entities):return null
	if get_tree().get_node_count_in_group("delta_game_traps")>=12:return null
	var trap:=DeltaTrapEffect.new();trap.source_owner=owner;entities.add_child(trap);trap.global_position=point
	return trap

func present_delta_burst(point:Vector2,replica:bool=false)->void:
	if not point.is_finite() or get_tree().get_node_count_in_group("delta_game_bursts")>=8:return
	var fx:=preload("res://effects/explosion_fx.tscn").instantiate() as Node2D
	if not fx:return
	fx.max_radius=50.;fx.particle_count=6;fx.spawn_scorch=true
	fx.position=entities.to_local(point);entities.add_child(fx);fx.add_to_group("delta_game_bursts")
	var nm:=get_node_or_null("/root/NetworkManager")
	if not replica and is_instance_valid(nm) and nm.is_host():nm.send_world_event("delta_game_burst",{"point":point})

func present_delta_warning(point:Vector2,duration:float,kind:String,replica:bool=false,token:int=0)->Node2D:
	if not point.is_finite() or not kind in ["action","tree","trap","gong","support","command"]:return null
	if get_tree().get_node_count_in_group("delta_game_warning")>=16:return null
	var marker:=preload("res://effects/delta_game_warning.gd").new()
	marker.configure(clampf(duration,.1,3.),kind);add_child(marker);marker.global_position=point;marker.add_to_group("delta_game_warning")
	marker.cue_token=token if replica else int(marker.get_instance_id())
	var nm:=get_node_or_null("/root/NetworkManager")
	if not replica and is_instance_valid(nm) and nm.is_host():nm.send_world_event("delta_game_warning",{"point":point,"duration":duration,"kind":kind,"token":marker.cue_token})
	return marker

func cancel_delta_warning(marker:Node2D)->void:
	if not is_instance_valid(marker) or not marker.is_in_group("delta_game_warning"):return
	marker.call("cancel")
	var nm:=get_node_or_null("/root/NetworkManager")
	if is_instance_valid(nm) and nm.is_host():nm.send_world_event("delta_game_warning",{"kind":"cancel","token":int(marker.get("cue_token"))})

func _cancel_delta_warning_token(token:int)->void:
	if token<=0:return
	for marker in get_tree().get_nodes_in_group("delta_game_warning"):
		if is_instance_valid(marker) and int(marker.get("cue_token"))==token:marker.call("cancel");return

func spawn_soviet(pos:Vector2,role:String)->SovietUnit:
	if not is_instance_valid(entities):return null
	var packed:=load("res://entities/soviet_unit.tscn") as PackedScene
	if not packed or not packed.can_instantiate():return null
	var unit:=packed.instantiate() as SovietUnit
	unit.role_id=role;unit.position=entities.to_local(pos)
	if role=="sov_air":unit.set_meta("director_transient",true)
	var biome:=1
	if is_instance_valid(current_room) and current_room.has_method("get_biome_at"):
		biome=preload("res://assets/characters/enemy_reference_rig.gd").biome_code(current_room.get_biome_at(pos))
	unit.set_meta("appearance_biome",clampi(biome,1,4))
	entities.add_child(unit);unit.reset_physics_interpolation()
	unit.apply_difficulty(MissionTypes.difficulty_by_index(difficulty_index))
	unit.faction_alarm.connect(_on_soviet_alarm)
	_connect_enemy_death(unit)
	return unit

func _on_soviet_alarm(at:Vector2)->void:
	if _is_lan_client() or _soviet_alarm_timer>0. or not spawn_director:return
	_soviet_alarm_timer=35.
	spawn_director.trigger_alarm_peak(at)
	_notify("СВЯЗИСТ ПОДНЯЛ ТРЕВОГУ!")

func spawn_monster(pos: Vector2, m_id: String, force_elite: int = -1,new_birth:bool=true) -> Node2D:
	var norm := m_id.strip_edges().to_lower()
	if is_soviet_operation():return spawn_soviet(pos,SovietFaction.convert(norm,difficulty_index+1))
	if is_vietnam_operation():return spawn_vietnam(pos,VietnamFaction.convert(norm,difficulty_index+1))
	var spawned: Node2D = null
	match norm:
		"runner":
			spawned = spawn_runner(pos,new_birth)
		"screamer":
			spawned = spawn_screamer(pos,new_birth)
		"spitter":
			spawned = spawn_spitter(pos,new_birth)
		"swamper":
			spawned = spawn_swamper(pos,new_birth)
		"bomber":
			spawned = spawn_bomber(pos,new_birth)
		"tank":
			spawned = spawn_tank(pos,new_birth)
		"queen":
			spawned = spawn_queen(pos,new_birth)
		"devil":
			spawned = spawn_devil(pos,new_birth)
		"brute":
			spawned = spawn_zombie(pos, "brute",new_birth)
		_:
			spawned = spawn_zombie(pos, "normal",new_birth)
	if spawned is CreatureBase:
		var level: int = difficulty_index + 1
		var make_elite: bool = (force_elite == 1) or (force_elite < 0 and level >= CreatureBase.ELITE_MIN_LEVEL and randf() < CreatureBase.ELITE_SPAWN_CHANCE)
		if make_elite:
			(spawned as CreatureBase).apply_elite()
	return spawned


func pick_wave_monster_id(diff_idx: int = -1) -> String:
	var idx := difficulty_index if diff_idx < 0 else diff_idx
	if is_vietnam_operation():
		var candidates:Array[String]=VietnamFaction.eligible(idx+1)
		return candidates[randi()%candidates.size()]
	if is_soviet_operation():
		var candidates:Array[String]=SovietFaction.eligible(idx+1)
		candidates.erase("sov_air")
		return candidates[randi()%candidates.size()]
	var diff := MissionTypes.difficulty_by_index(idx)
	var pool: Array = MissionTypes.enemy_pool_for_difficulty(idx)
	var mult := float(diff.get("enemy_mult", 1.0))
	var roll := randf()
	var cursor := 0.0
	if pool.has("queen"):
		cursor += 0.04
		if roll < cursor:
			return "queen"
	if pool.has("tank"):
		cursor += 0.08
		if roll < cursor:
			return "tank"
	if pool.has("bomber"):
		cursor += 0.12
		if roll < cursor:
			return "bomber"
	if pool.has("swamper"):
		cursor += 0.13
		if roll < cursor:
			return "swamper"
	if pool.has("screamer"):
		cursor += 0.11
		if roll < cursor:
			return "screamer"
	if pool.has("spitter"):
		cursor += 0.13
		if roll < cursor:
			return "spitter"
	if pool.has("runner"):
		cursor += 0.22
		if roll < cursor:
			return "runner"
	if mult >= 1.6:
		cursor += 0.12
		if roll < cursor:
			return "brute"
	return "zombie"


## Existing gameplay rectangle by default; opt into the actual rendered
## crop only for a screen-space indicator.
func get_camera_world_rect(fallback_x: float = 0.0, rendered_view: bool = false) -> Rect2:
	var cam := get_node_or_null("Camera2D") as Camera2D
	var vp := get_viewport().get_visible_rect().size
	var zoom := (cam.zoom if rendered_view else _camera_logic_zoom()) if is_instance_valid(cam) else Vector2.ONE
	var vis_w := (vp.x / maxf(zoom.x, 0.01)) if vp.x > 0.0 else 800.0
	var vis_h := (vp.y / maxf(zoom.y, 0.01)) if vp.y > 0.0 else 600.0
	var center := cam.global_position if (cam != null and is_instance_valid(cam)) else Vector2(fallback_x, MissionGenerator.MAP_HEIGHT * 0.5)
	if rendered_view and is_instance_valid(cam):
		center += cam.offset
	return Rect2(center - Vector2(vis_w * 0.5, vis_h * 0.5), Vector2(vis_w, vis_h))


## True if pos is inside a non-passable pond or deep river segment (excluding crossings).
func is_pos_in_water(pos: Vector2, pad: float = 24.0) -> bool:
	var water_list: Array = plan.get("water_bodies", [])
	for wb in water_list:
		if not (wb is Dictionary):
			continue
		if bool(wb.get("passable", false)):
			continue
		var wp: Vector2 = wb.get("pos", Vector2.ZERO)
		var wr: float = float(wb.get("radius", 90.0)) + pad
		if pos.distance_squared_to(wp) <= wr * wr:
			return true

	var rivers_list: Array = plan.get("rivers", [])
	if not RiverGenerator.is_in_ford(rivers_list,pos) and RiverGenerator.is_in_river_corridor(rivers_list,pos,pad):return true

	return false


## True if pos is inside map bounds, not in water, not inside an obstacle and not colliding with a StaticBody2D.
func is_spawn_pos_walkable(pos: Vector2, pad: float = 24.0) -> bool:
	var min_b := 60.0
	var max_x := MissionGenerator.MAP_WIDTH - 60.0
	var max_y := MissionGenerator.MAP_HEIGHT - 60.0
	if pos.x < min_b or pos.x > max_x or pos.y < min_b or pos.y > max_y:
		return false
	if is_pos_in_water(pos, pad):
		return false
	# Generated forest is a true obstacle from the first mission frame,
	# even before the physics server has synchronized all new bodies.
	for grove in plan.get("jungle_massifs",[]):
		if Rect2(grove.bounds).grow(pad).has_point(pos) and JungleMassifs.point_distance(pos,grove.poly)<=pad:return false
	var obstacles: Array = plan.get("obstacles", [])
	var cliff_pad_sq := (pad + 15.0) * (pad + 15.0)
	for ob in obstacles:
		if ob is Dictionary and ob.has("pos") and ob.has("radius"):
			var ob_pos: Vector2 = ob["pos"]
			if ob.get("kind") == "site_ward_wall":
				if Geometry2D.get_closest_point_to_segment(pos,ob.a,ob.b).distance_to(pos)<=pad+2.5:return false
				continue
			if ob.get("kind") == "cliff":
				if Geometry2D.get_closest_point_to_segment(pos,ob.a,ob.b).distance_squared_to(pos) <= cliff_pad_sq:
					return false
				continue
			var ob_rad: float = float(ob["radius"]) + pad
			if pos.distance_squared_to(ob_pos) <= ob_rad * ob_rad:
				return false
	if is_inside_tree() and get_world_2d() and get_world_2d().direct_space_state:
		if _walkable_query == null:
			_walkable_circle = CircleShape2D.new()
			_walkable_circle.radius = 16.0
			_walkable_query = PhysicsShapeQueryParameters2D.new()
			_walkable_query.shape = _walkable_circle
			_walkable_query.collision_mask = 1
		_walkable_query.transform = Transform2D(0.0, pos)
		var hits := get_world_2d().direct_space_state.intersect_shape(_walkable_query, 4)
		for h in hits:
			if h.get("collider") is StaticBody2D:
				return false
	return true


## Picks a walkable spawn position strictly outside the visible camera rectangle on
## any of the 4 sides of the open 2D map, avoiding water and obstacles.
func get_edge_spawn_pos(fallback_x: float = 0.0) -> Vector2:
	var cam_rect := get_camera_world_rect(fallback_x)
	var min_b := 60.0
	var max_x := MissionGenerator.MAP_WIDTH - 60.0
	var max_y := MissionGenerator.MAP_HEIGHT - 60.0

	for phase_idx in range(2):
		var attempts := 36 if phase_idx == 0 else 24
		var m_min := 64.0 if phase_idx == 0 else 160.0
		var m_max := 160.0 if phase_idx == 0 else 340.0
		for _i in range(attempts):
			var margin := randf_range(m_min, m_max)
			var sides: Array[Vector2] = []
			if cam_rect.position.x - margin >= min_b:
				sides.append(Vector2(cam_rect.position.x - margin, clampf(randf_range(cam_rect.position.y - margin, cam_rect.end.y + margin), min_b, max_y)))
			if cam_rect.end.x + margin <= max_x:
				sides.append(Vector2(cam_rect.end.x + margin, clampf(randf_range(cam_rect.position.y - margin, cam_rect.end.y + margin), min_b, max_y)))
			if cam_rect.position.y - margin >= min_b:
				sides.append(Vector2(clampf(randf_range(cam_rect.position.x - margin, cam_rect.end.x + margin), min_b, max_x), cam_rect.position.y - margin))
			if cam_rect.end.y + margin <= max_y:
				sides.append(Vector2(clampf(randf_range(cam_rect.position.x - margin, cam_rect.end.x + margin), min_b, max_x), cam_rect.end.y + margin))
			if sides.is_empty():
				continue
			var pt: Vector2 = sides[randi_range(0, sides.size() - 1)]
			if not cam_rect.has_point(pt) and is_spawn_pos_walkable(pt):
				return pt

	# Deterministic grid fallback outside camera rect
	var step := 160.0
	var gx := min_b
	while gx <= max_x:
		var gy := min_b
		while gy <= max_y:
			var pt := Vector2(gx, gy)
			if not cam_rect.has_point(pt) and is_spawn_pos_walkable(pt, 0.0):
				return pt
			gy += step
		gx += step
	return Vector2(clampf(cam_rect.end.x + 80.0, min_b, max_x), clampf(cam_rect.get_center().y, min_b, max_y))


func queue_zombie_spawn(variant:String="normal")->void:
	queue_zombie_spawn_at(variant,Vector2.INF)

func queue_zombie_spawn_at(variant:String,origin:Vector2)->void:
	_wave_queue.append({"variant":variant,"origin":origin})


func _connect_patrol_member(z: Node2D, trail: PackedVector2Array, wp_idx: int, is_leader: bool, group_id: int) -> void:
	if z is SovietUnit or z is VietnamUnit:z.setup_faction_patrol(trail,wp_idx,group_id);return
	if z is ZombieEntity:
		var ze := z as ZombieEntity
		if is_leader:
			if not ze.alarm_started.is_connected(_on_patrol_alarm_started):
				ze.alarm_started.connect(_on_patrol_alarm_started)
			if not ze.alarm_triggered.is_connected(_on_patrol_alarm_triggered):
				ze.alarm_triggered.connect(_on_patrol_alarm_triggered)
		ze.setup_patrol(trail, wp_idx, is_leader, group_id)


func spawn_initial_patrols() -> int:
	if spawn_director == null:
		spawn_director = SpawnDirectorScript.new()
		spawn_director.setup(plan, difficulty_index)
	var diff := MissionTypes.difficulty_by_index(difficulty_index)
	var patrol_count := int(diff.get("patrol_count", 10))
	var trails: Array = plan.get("trails", [])
	var patrol_defs: Array[Dictionary] = []
	var spawned_groups := 0
	for g in range(patrol_count):
		var trail: PackedVector2Array = PackedVector2Array()
		if not trails.is_empty():
			var candidate = trails[g % trails.size()]
			if candidate is PackedVector2Array and (candidate as PackedVector2Array).size() >= 2:
				trail = candidate
		if trail.size() < 2:
			var a := get_edge_spawn_pos(landing_pos.x)
			var b := Vector2(clampf(a.x + 240.0, 120.0, MissionGenerator.MAP_WIDTH - 120.0), a.y)
			trail = PackedVector2Array([a, b])
		var wp_idx := 0
		var best_dist := -1.0
		for i in range(trail.size()):
			var d := trail[i].distance_to(landing_pos)
			if d >= 450.0:
				wp_idx = i
				best_dist = d
				break
			if d > best_dist:
				best_dist = d
				wp_idx = i
		var base_pos := trail[wp_idx]
		if trail.size() > 2:
			var next := (wp_idx + floori(float(g) / float(maxi(1,trails.size())))) % trail.size()
			if trail[next].distance_to(landing_pos) >= 450.0:
				wp_idx = next
				base_pos = trail[wp_idx]
		var group_size := 2 + (g % 2)
		var members: Array[String] = ["normal"]
		for i in range(1, group_size):
			if difficulty_index >= 5 and i == group_size - 1 and (g % 4 == 0):
				members.append("screamer")
			elif difficulty_index >= 2 and i == group_size - 1 and (g % 3 == 0):
				members.append("runner")
			else:
				members.append("normal")
		if is_soviet_operation():members=SovietFaction.patrol_members(difficulty_index+1,g,mission_seed)
		if is_vietnam_operation():members=VietnamFaction.patrol_members(difficulty_index+1,g,mission_seed)
		patrol_defs.append({
			"trail": trail,
			"wp_idx": wp_idx,
			"pos": base_pos,
			"members": members,
			"group_id": g,
			"is_patrol": true,
		})
		spawned_groups += 1
	spawn_director.register_virtual_patrols(patrol_defs)
	patrol_groups_spawned = spawned_groups
	return spawned_groups


func report_noise(pos: Vector2, amount: float, radius: float = 450.0) -> void:
	if spawn_director:
		spawn_director.add_noise(pos, amount, radius)


func _on_patrol_alarm_started(_z: Node2D) -> void:
	if phase=="landing" and _intro_done_mask==0:return
	if _alarm_notice_cooldown <= 0.0:
		_alarm_notice_cooldown = 4.0
		_notify("ТРЕВОГА! Убейте лидера патруля!")


func _on_patrol_alarm_triggered(_z: Node2D, _pos: Vector2) -> void:
	if phase=="landing" and _intro_done_mask==0:return
	var diff := MissionTypes.difficulty_by_index(difficulty_index)
	var wave_size := int(diff.get("alarm_wave_size", 10))
	_pending_alarm_waves.append({"timer": 8.0, "count": wave_size})
	if spawn_director:
		spawn_director.trigger_alarm_peak(_pos)
	if _wave_notice_cooldown <= 0.0:
		_wave_notice_cooldown = 4.0
		_notify("ПОДКРЕПЛЕНИЕ ВРАГА В ПУТИ!")


func _tick_patrol_alarms(delta: float) -> void:
	if _pending_alarm_waves.is_empty():
		return
	var diff := MissionTypes.difficulty_by_index(difficulty_index)
	var mult := float(diff.get("enemy_mult", 1.0))
	for i in range(_pending_alarm_waves.size() - 1, -1, -1):
		var entry: Dictionary = _pending_alarm_waves[i]
		entry["timer"] = float(entry.get("timer", 0.0)) - delta
		if float(entry["timer"]) <= 0.0:
			var count := int(entry.get("count", 10))
			_pending_alarm_waves.remove_at(i)
			for _j in range(count):
				queue_zombie_spawn_at(pick_wave_monster_id(difficulty_index),Vector2(entry.get("origin",Vector2.INF)))
			alarm_waves_triggered += 1
		else:
			_pending_alarm_waves[i] = entry


# New ambient waves are the only layer that checks this reward. All
# members of that region must be within one still-active cleared camp.
func ambient_camp_rest_for_region(positions:Array)->bool:
	if _is_lan_client() or _finished or positions.is_empty() or phase not in ["station","extraction"]:return false
	if phase=="extraction" and extraction_state!="idle":return false
	for job in side_jobs:
		if job.id!="side_infected_camp" or not job.rest_available():continue
		if phase=="extraction" and Vector2(job.zone).distance_to(extract_pos)<720.+float(job.REST_RADIUS):continue
		if positions.all(func(point):return job.contains_rest_position(Vector2(point))):return true
	return false

func _tick_ambient_spawner(delta: float) -> void:
	if _is_lan_client():
		return
	if phase != "station" and phase != "extraction":
		return
	if not spawn_director:return
	# All ambient and scripted queued actors use the same local pressure,
	# live population cap and safe actual game positions. Failed placement
	# stays queued; no offscreen fallback can appear inside another camera.
	if not _wave_queue.is_empty():
		_wave_queue_timer-=delta
		if _wave_queue_timer<=0.:
			_wave_queue_timer=.75
			# A blocked region cannot permanently starve another queued one.
			var entry:Dictionary=_wave_queue[0]
			if spawn_director.spawn_queued_enemy(self,str(entry.variant),Vector2(entry.origin)):
				_wave_queue.pop_front()
			elif _wave_queue.size()>1:
				_wave_queue.push_back(_wave_queue.pop_front())
	spawn_director.tick(delta,self)
	if is_soviet_operation():
		_soviet_alarm_timer=maxf(0.,_soviet_alarm_timer-delta)
		if difficulty_index>=8:
			_soviet_air_timer-=delta
			if _soviet_air_timer<=0. and not enemies().any(func(e):return e is SovietUnit and e.role_id=="sov_air"):
				if spawn_director.spawn_queued_enemy(self,"sov_air",Vector2.INF):_soviet_air_timer=95.
				else:_soviet_air_timer=8.


# A commander used to be created at the archive's center even when that
# point lies inside the new site architecture. Choose an actual reachable
# open piece of terrain instead. Never spawn inside a static footprint.
func commander_spawn_point(zone:Vector2)->Vector2:
	if not is_instance_valid(current_room) or not is_instance_valid(current_room.nav_region):return Vector2.INF
	var nav:RID=current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)==0:return Vector2.INF
	var reference:=Vector2.INF
	var closest:=INF
	var occupied:Array[Vector2]=[]
	for actor in get_alive_players():
		var p:Vector2=actor.global_position
		occupied.append(p)
		var dist:=p.distance_squared_to(zone)
		if dist<closest:
			closest=dist;reference=NavigationServer2D.map_get_closest_point(nav,p)
	if not reference.is_finite():return Vector2.INF
	for actor in enemies():
		if is_instance_valid(actor) and not actor.is_dead:occupied.append(actor.global_position)
	var phase_offset:=fposmod(float(mission_seed%360),360.)*PI/180.
	for center in [zone,reference]:
		for radius in [86.,126.,180.,250.,340.,480.]:
			for i in 16:
				var point:Vector2=center+Vector2.from_angle(phase_offset+TAU*float(i)/16.)*float(radius)
				if not is_spawn_pos_walkable(point,24.):continue
				if NavigationServer2D.map_get_closest_point(nav,point).distance_to(point)>2.:continue
				if occupied.any(func(p):return p.distance_squared_to(point)<40.*40.):continue
				var path:=NavigationServer2D.map_get_path(nav,point,reference,true)
				if path.size()<2 or path[-1].distance_to(reference)>16.:continue
				return point
	return Vector2.INF


func spawn_devil(pos: Vector2,new_birth:bool=true) -> Devil:
	var d := DEVIL_SCENE.instantiate() as Devil
	if not d:
		return null
	d.position = entities.to_local(pos)
	entities.add_child(d)
	d.reset_physics_interpolation()
	_seed_enemy_limbs(d)
	_maybe_start_ground_emerge(d,pos,new_birth)
	return d


func spawn_barrel(pos: Vector2, owner_node: Node = null) -> Barrel:
	var b := BARREL_SCENE.instantiate() as Barrel
	if not b:
		return null
	entities.add_child(b)
	b.global_position = pos
	if owner_node == null:
		var drum := b.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
		if drum:
			drum.texture = preload("res://assets/missions/drum.svg")
			drum.scale = Vector2.ONE * 0.18
	if owner_node is Node2D:
		b.source_owner = owner_node as Node2D
	return b


func spawn_mine(pos: Vector2) -> ProximityMine:
	var m := MINE_SCENE.instantiate() as ProximityMine
	if not m:
		return null
	entities.add_child(m)
	m.global_position = pos
	if m.mine_sprite:
		m.catalog_art = "mission"
		m.mine_sprite.texture = preload("res://assets/missions/mine.svg")
		m.mine_sprite.scale = Vector2.ONE * 0.16
	return m


func spawn_turret_stratagem(turret_id: String, pos: Vector2,mods:Dictionary={}) -> TurretBase:
	var t := TurretBase.new()
	var parent: Node = entities if is_instance_valid(entities) else self
	parent.add_child(t)
	t.global_position = pos
	t.setup(turret_id)
	t.max_hp*=clampf(float(mods.get("object_hp_mult",1.)),1.,2.)
	t.hp=t.max_hp
	if t.max_ammo>0:
		t.max_ammo=roundi(t.max_ammo*clampf(float(mods.get("object_ammo_mult",1.)),1.,2.))
		t.ammo=t.max_ammo
	_notify("РАЗВЁРНУТО: %s" % t.turret_name)
	return t


func spawn_supply(pos: Vector2, amount: int = 1) -> SupplyPickup:
	var s := PICKUP_SCENE.instantiate() as SupplyPickup
	if not s:
		return null
	collectables.add_child(s)
	s.global_position = pos
	s.set_meta("supply_cache_visual",true)
	_replace_supply_visual_with_cache(s)
	return s


func _replace_supply_visual_with_cache(root: Node) -> void:
	for c in root.get_children():
		if c.has_meta("ground_shadow"):continue
		if c is Sprite2D:
			var spr := c as Sprite2D
			spr.texture = TEX_SAMPLES
			spr.region_enabled = false
			spr.scale = Vector2(PROP_SCALE * 0.65, PROP_SCALE * 0.65)
			spr.material = _make_cargo_outline_material(PROP_SCALE * 0.65)
		else:
			_replace_supply_visual_with_cache(c)

	var actual_art:=root.get_node_or_null("Sprite2D") as Sprite2D
	if actual_art and root is Node2D:
		GameGroundShadow.clear(root)
		GameGroundShadow.attach(root as Node2D,actual_art,"supplies",-2)

func _make_cargo_outline_material(sprite_scale: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	mat.set_shader_parameter("outline_color", Color(1, 1, 1, 0.65))
	mat.set_shader_parameter("outline_px", 3.0)
	mat.set_shader_parameter("sprite_scale", maxf(0.01, sprite_scale))
	mat.set_shader_parameter("enabled", 1.0)
	return mat


## Props that only the mission uses: the flag, the jeep, the radio, the gun, etc.
# Only the authored, purely visual mission-prop builders are recreated on
# clients. The host still owns all objective state, timers, damage and pickup.
const SOVIET_POWER_OBJECTIVE:=preload("res://world/missions/soviet_power_objective.gd")
const DELTA_TRAIL_OBJECTIVE:=preload("res://world/missions/delta_trail_objective.gd")
const NETWORK_MISSION_PROPS:=["flag","jeep","barricade","samples","radio","artillery","demolition_target","cage","prisoner","nest","plane_wreck"]
## Stable wire indices: append new art, and bump LAN protocol when changing
## existing indices or state layout.
const NETWORK_PROP_ART:=[
	"res://assets/missions/banner.svg","res://assets/missions/lowered.svg","res://assets/missions/empty_board.svg",
	"res://assets/missions/op_samples.png","res://assets/missions/radio.svg","res://assets/missions/orders.svg",
	"res://assets/missions/detonator.svg","res://assets/missions/scanner.svg","res://assets/missions/fuel.svg",
	"res://assets/missions/battery.svg","res://assets/missions/fuse.svg","res://assets/missions/sample.svg",
	"res://assets/missions/memory.svg","res://assets/missions/charge.svg","res://assets/missions/keys.svg",
	"res://assets/missions/heavy_shell.svg","res://assets/missions/capture_folded.svg",
	"res://assets/missions/warehouse_manifest.svg","res://assets/missions/warehouse_tag_open.svg","res://assets/missions/warehouse_tag_checked.svg",
	"res://assets/missions/search_cache.svg","res://assets/missions/blackbox_record.svg",
	"res://assets/missions/spore_trace.svg","res://assets/missions/spore_trace_checked.svg",
	"res://assets/missions/sector_post_idle.svg","res://assets/missions/sector_post_checked.svg",
	"res://assets/missions/training_board_0.svg","res://assets/missions/training_board_1.svg","res://assets/missions/training_board_2.svg","res://assets/missions/training_board_3.svg",
	"res://assets/missions/route_marker_idle.svg","res://assets/missions/route_marker_checked.svg","res://assets/missions/breach_route_sheet.svg",
	"res://assets/missions/depot_archive_closed.svg","res://assets/missions/depot_archive_open.svg","res://assets/missions/depot_archive_folio.svg","res://assets/missions/depot_receipt_idle.svg","res://assets/missions/depot_receipt_checked.svg",
	"res://assets/missions/dispatch_ticket.svg","res://assets/missions/dispatch_desk_0.svg","res://assets/missions/dispatch_desk_1.svg","res://assets/missions/dispatch_desk_2.svg","res://assets/missions/dispatch_desk_3.svg",
	"res://assets/missions/support_lantern_idle.svg","res://assets/missions/support_lantern_checked.svg","res://assets/missions/support_board_0.svg","res://assets/missions/support_board_1.svg","res://assets/missions/support_board_2.svg",
	"res://assets/missions/side_field_diary.svg","res://assets/missions/route_marker_recording.svg",
	"res://assets/missions/dispatch_desk_open.svg","res://assets/missions/dispatch_ticket_medical.svg","res://assets/missions/dispatch_ticket_water.svg","res://assets/missions/dispatch_ticket_rations.svg",
	"res://assets/missions/search_find_diary.svg","res://assets/missions/search_find_folio.svg","res://assets/missions/search_find_satchel.svg",
	"res://assets/missions/sites/postal_bag_ochre.svg","res://assets/missions/sites/postal_bag_blue.svg",
	"res://assets/factions/soviet/power/a_idle.svg","res://assets/factions/soviet/power/a_work.svg","res://assets/factions/soviet/power/a_ready.svg","res://assets/factions/soviet/power/b_idle.svg","res://assets/factions/soviet/power/b_work.svg","res://assets/factions/soviet/power/b_ready.svg","res://assets/factions/soviet/power/center_idle.svg","res://assets/factions/soviet/power/center_ready.svg",
	"res://assets/factions/vietnam/trail_marker.svg","res://assets/factions/vietnam/trail_marker_work.svg","res://assets/factions/vietnam/trail_marker_ready.svg","res://assets/factions/vietnam/trail_desk.svg"
]
func spawn_prop(kind: String, pos: Vector2, data: Dictionary = {}) -> Node2D:
	var prop:Node2D
	match kind:
		"flag":prop=_make_prop_sprite(TEX_FLAG,pos,.34)
		"jeep":
			prop=ESCORT_JEEP.new();prop.position=pos;add_child(prop)
		"barricade":prop=_make_barricade(pos)
		"samples":prop=_make_prop_sprite(TEX_SAMPLES,pos,PROP_SCALE*.7)
		"radio":prop=_make_radio(pos)
		"artillery":prop=_make_artillery(pos)
		"demolition_target":prop=_make_demolition_target(pos)
		"cage":prop=_make_cage(pos,maxi(1,int(data.get("count",2))))
		"prisoner":prop=_make_prisoner(pos,int(data.get("index",0)))
		"nest":prop=_make_nest(pos,int(data.get("index",0)))
		"plane_wreck":prop=_make_plane_wreck(pos)
		_:return Node2D.new()
	if is_instance_valid(prop):
		prop.set_meta("mission_prop_kind",kind)
		prop.set_meta("mission_prop_variant",int(data.get("count",2)) if kind=="cage" else int(data.get("index",0)))
		prop.add_to_group("mission_network_props")
	return prop

# Compact visual-only state; quantized transform precision is subpixel at
# game scale, and texture choices are restricted to reviewed local assets.
func _net_object_extra(node:Node2D,kind:String)->Variant:
	if kind=="trophy" and node is TrophyPickup:
		return maxi(0,TrophyPickup.TROPHY_TYPES.find(node.trophy_type))|int(node.map_discovered)*4
	if kind=="zone_modifier" and node.get_script()==MODIFIER_ZONE_VISUAL:return node.network_visual_state()
	if kind.begins_with("strat_turret:") and node is TurretBase:return node.network_visual_state()
	if kind.begins_with("strat_strike:") and node is StrikeEffect:return node.network_visual_state()
	if not kind.begins_with("mission_prop:"):return super._net_object_extra(node,kind)
	var prop_kind:=kind.trim_prefix("mission_prop:")
	var flags:=int(node.is_visible_in_tree())|int(bool(node.get_meta("escort_active",false)))*2|int(bool(node.get_meta("courier_candidate",false)))*4
	var data:=PackedInt32Array([int(node.get_meta("mission_prop_variant",0)),int(node.get_meta("mission_prop_objective",-1)),flags,node.z_index,roundi(node.global_rotation*1000.)])
	if prop_kind=="jeep":
		data.append(int(node.get("heading")));data.append(int(node.call("visual_phase")))
	elif node is Sprite2D:
		var spr:=node as Sprite2D
		data.append(NETWORK_PROP_ART.find(spr.texture.resource_path) if spr.texture else -1)
		data.append(roundi(spr.global_scale.x*10000.));data.append(roundi(spr.global_scale.y*10000.))
		data.append(roundi(spr.offset.x*10.));data.append(roundi(spr.offset.y*10.))
		data.append(int(spr.flip_h)|int(spr.flip_v)*2)
	elif prop_kind in ["barricade","cage"]:
		var bar_name:="BarricadeProgress" if prop_kind=="barricade" else "CageProgress"
		var bar:=node.get_node_or_null(bar_name) as ColorRect
		data.append(int(is_instance_valid(bar) and bar.visible));data.append(roundi(bar.size.x*10.) if bar else 0)
		if prop_kind=="cage":
			var gate:=node.get_node_or_null("Gate") as Sprite2D
			data.append(int(is_instance_valid(gate) and gate.texture and gate.texture.resource_path.ends_with("open_gate.svg")))
	elif prop_kind in ["prisoner","nest"]:
		var bar:=node.get_node_or_null("HpBar") as ColorRect
		data.append(roundi(bar.size.x*10.) if bar else 0)
		if prop_kind=="prisoner":
			data.append(clampi(int(node.get_meta("rescue_owner_slot",0)),0,4))
			data.append(int(bool(node.get_meta("rescue_running",false))))
	return data

func _create_net_object(kind:String,id:int,pos:Vector2,entry:Array=[])->Node2D:
	if kind=="zone_modifier":
		if entry.size()<5 or not entry[4] is PackedFloat32Array or entry[4].size()!=2:return null
		var data:PackedFloat32Array=entry[4]
		if not data[0] in [0.,1.] or not is_finite(data[1]) or data[1]<=0. or data[1]>200.:return null
		var visual:=MODIFIER_ZONE_VISUAL.new()
		visual.zone_kind=int(data[0]);visual.radius=data[1]
		add_child(visual);visual.global_position=pos
		return visual
	if kind=="trophy":
		if entry.size()<5 or not entry[4] is int:return null
		var extra:=int(entry[4])
		if extra<0 or extra>7 or (extra&3)>=TrophyPickup.TROPHY_TYPES.size():return null
		var trophy:=TrophyPickup.new();trophy.visual_replica=true;trophy.monitoring=false;trophy.monitorable=false
		trophy.trophy_type=TrophyPickup.TROPHY_TYPES[extra&3];trophy.trophy_id="net:%d"%id
		trophy.map_discovered=bool(extra&4)
		entities.add_child(trophy);trophy.global_position=pos;_trophies.append(trophy)
		trophy.tree_exited.connect(func():_trophies.erase(trophy))
		return trophy
	if kind=="pickup":
		var pickup:=super._create_net_object(kind,id,pos,entry)
		if is_instance_valid(pickup) and entry.size()>=5 and entry[4] is Array and entry[4].size()==3 and (int(entry[4][1])&2):
			pickup.set_meta("supply_cache_visual",true);_replace_supply_visual_with_cache(pickup)
			# The confirmed pickup flags already identify finite field caches.
			if (int(entry[4][1])&4) and str(entry[4][0]).is_empty():
				_replace_field_cache_visual(pickup as SupplyPickup)
				_register_field_stash(pickup as SupplyPickup)
		return pickup
	if kind.begins_with("strat_turret:"):
		var turret_id:=kind.trim_prefix("strat_turret:")
		if not TurretBase.TURRET_CONFIGS.has(turret_id) or entry.size()<5 or not entry[4] is PackedFloat32Array:return null
		var turret:=TurretBase.new();turret.visual_replica=true
		entities.add_child(turret);turret.global_position=pos;turret.setup(turret_id)
		return turret
	if kind.begins_with("strat_strike:"):
		var strike_id:=kind.trim_prefix("strat_strike:")
		if not strike_id in StratagemData.get_strike_ids() or entry.size()<5 or not entry[4] is Array:return null
		var data:Array=entry[4]
		if data.size()!=2 or not data[0] is PackedFloat32Array or data[0].size()!=5 or not data[1] is PackedInt32Array:return null
		var strike:=StrikeEffect.new();strike.visual_replica=true
		entities.add_child(strike);strike.setup_network_visual(strike_id,pos,data)
		return strike
	if not kind.begins_with("mission_prop:"):return super._create_net_object(kind,id,pos,entry)
	var prop_kind:=kind.trim_prefix("mission_prop:")
	if not NETWORK_MISSION_PROPS.has(prop_kind) or entry.size()<5 or not entry[4] is PackedInt32Array:return null
	var data:PackedInt32Array=entry[4]
	if data.size()<5:return null
	var prop:=spawn_prop(prop_kind,pos,{"count":clampi(data[0],1,16),"index":clampi(data[0],0,16)})
	if is_instance_valid(prop):prop.set_meta("network_visual_puppet",true);prop.set_physics_process(false)
	return prop

func _apply_net_object_state(node:Node2D,kind:String,pos:Vector2,entry:Array)->void:
	if kind=="trophy" and node is TrophyPickup:
		node.global_position=pos
		if entry.size()>=5 and entry[4] is int:
			var extra:=int(entry[4])
			if extra>=0 and extra<=7 and (extra&3)<TrophyPickup.TROPHY_TYPES.size():
				# Monotonic for the lifetime of this replica. A delayed older
				# snapshot cannot hide a known item; collection removes it.
				node.map_discovered=node.map_discovered or bool(extra&4)
		return
	if kind=="zone_modifier":
		node.global_position=pos
		return
	if node is TurretBase and kind.begins_with("strat_turret:"):
		node.global_position=pos
		if entry.size()>=5 and entry[4] is PackedFloat32Array:node.apply_network_visual(entry[4])
		return
	if node is StrikeEffect and kind.begins_with("strat_strike:"):
		if entry.size()>=5 and entry[4] is Array:node.apply_network_visual(pos,entry[4])
		return
	if not kind.begins_with("mission_prop:") or entry.size()<5 or not entry[4] is PackedInt32Array:
		super._apply_net_object_state(node,kind,pos,entry);return
	var data:PackedInt32Array=entry[4]
	if data.size()<5:return
	var prop_kind:=kind.trim_prefix("mission_prop:")
	if prop_kind in ["barricade","prisoner"]:
		node.set_meta("mission_prop_objective",data[1])
	var shown:=bool(data[2]&1)
	if node.visible!=shown:node.visible=shown
	if prop_kind=="samples":node.set_meta("courier_candidate",bool(data[2]&4))
	if node.z_index!=data[3]:node.z_index=clampi(data[3],-8,20)
	if prop_kind=="jeep" and data.size()>=7:
		node.call("apply_network_frame",pos,data[5],data[6])
		var station:=data[1]
		if station>=0 and station<objectives.size() and objectives[station].mode=="escort":
			objectives[station].station_prop=node
			if bool(data[2]&2):objectives[station].state["jeep"]=node
		return
	if prop_kind=="prisoner" and is_instance_valid(node.get_node_or_null("RescueWalkerVisual")):
		node.get_node("RescueWalkerVisual").apply_network_position(pos)
	else:
		node.global_position=pos
	var rot:=float(data[4])/1000.
	if not is_equal_approx(node.global_rotation,rot):node.global_rotation=rot
	var warehouse_station := data[1]
	if prop_kind == "demolition_target" and warehouse_station >= 0 and warehouse_station < objectives.size() and objectives[warehouse_station].mode == "destroy":
		objectives[warehouse_station].station_prop = node
	if prop_kind == "plane_wreck" and warehouse_station>=0 and warehouse_station<objectives.size() and objectives[warehouse_station].mode=="blackbox_hack":
		objectives[warehouse_station].station_prop=node
	if node is Sprite2D and data.size()>=11:
		var station := data[1]
		if data[0] in [80,81] and station>=0 and station<objectives.size() and objectives[station].mode=="rescue" and prop_kind in ["flag","samples"]:
			node.set_meta("mission_prop_objective",station)
			node.set_meta("mission_prop_variant",data[0])
		if data[0]>=90 and data[0]<=93 and station>=0 and station<objectives.size() and objectives[station].mode=="deliver" and prop_kind in ["flag","radio","samples"]:
			node.set_meta("mission_prop_objective",station)
			node.set_meta("mission_prop_variant",data[0])
		if station >= 0 and station < objectives.size() and ((prop_kind == "flag" and objectives[station].mode == "flag") or (prop_kind == "radio" and objectives[station].mode in ["boss","search","upload"])):
			objectives[station].station_prop = node
		var spr:=node as Sprite2D;var art_index:=data[5]
		if art_index>=0 and art_index<NETWORK_PROP_ART.size():
			var path:String=NETWORK_PROP_ART[art_index]
			if not spr.texture or spr.texture.resource_path!=path:spr.texture=load(path) as Texture2D
			if path.ends_with("sector_post_idle.svg") or path.ends_with("sector_post_checked.svg"):attach_sector_signal(spr)
			if path.begins_with("res://assets/missions/training_board_"):attach_training_visual(spr)
			if path.ends_with("route_marker_idle.svg") or path.ends_with("route_marker_checked.svg") or path.ends_with("route_marker_recording.svg"):attach_route_marker(spr)
			if path.ends_with("depot_archive_closed.svg") or path.ends_with("depot_archive_open.svg") or path.begins_with("res://assets/missions/depot_receipt_"):attach_archive_seal(spr)
			if path.begins_with("res://assets/missions/dispatch_desk_"):attach_dispatch_visual(spr)
			if path.begins_with("res://assets/missions/support_lantern_") or path.begins_with("res://assets/missions/support_board_"):attach_support_visual(spr)
		var scale_v:=Vector2(float(data[6]),float(data[7]))/10000.
		if scale_v.is_finite() and scale_v.length_squared()>.000001 and not spr.global_scale.is_equal_approx(scale_v):spr.global_scale=scale_v
		var offset_v:=Vector2(float(data[8]),float(data[9]))/10.
		if not spr.offset.is_equal_approx(offset_v):spr.offset=offset_v
		spr.flip_h=bool(data[10]&1);spr.flip_v=bool(data[10]&2)
		if spr.texture and spr.texture.resource_path.begins_with("res://assets/factions/vietnam/trail_"):DELTA_TRAIL_OBJECTIVE.refresh_marker_shadow(spr)
	elif prop_kind in ["barricade","cage"] and data.size()>=7:
		var station:=data[1]
		if prop_kind=="cage" and station>=0 and station<objectives.size() and objectives[station].mode=="rescue":
			objectives[station].station_prop=node
		var bar_name:="BarricadeProgress" if prop_kind=="barricade" else "CageProgress"
		var bar:=node.get_node_or_null(bar_name) as ColorRect
		var bg:=node.get_node_or_null(bar_name+"Bg") as ColorRect
		if bg:bg.visible=bool(data[5])
		if bar:bar.visible=bool(data[5]);bar.size.x=clampf(float(data[6])/10.,0.,56.)
		if prop_kind=="cage" and data.size()>=8 and bool(data[7]):
			var gate:=node.get_node_or_null("Gate") as Sprite2D
			if gate and not gate.texture.resource_path.ends_with("open_gate.svg"):gate.texture=preload("res://assets/missions/open_gate.svg")
			for i in clampi(data[0],1,16):
				var inside:=node.get_node_or_null("Inside%d"%i) as CanvasItem
				if inside:inside.hide()
	elif prop_kind in ["prisoner","nest"] and data.size()>=6:
		var bar:=node.get_node_or_null("HpBar") as ColorRect
		if bar:bar.size.x=clampf(float(data[5])/10.,0.,42.)
		if prop_kind=="prisoner" and data.size()>=8:
			node.set_meta("rescue_owner_slot",clampi(data[6],0,4))
			node.set_meta("rescue_running",bool(data[7]))


func set_objective_fog(_enabled: bool) -> void:
	_sync_station_fog()


# Stations already share their seeded positions. Transmit which ones have
# actual fog, including task-created fog, rather than trying to infer it
# from localized modifier names or simulating the task on the client.
func _station_fog_mask() -> int:
	var mask := 0
	for i in station_modifier_states.size():
		var ms: Dictionary = station_modifier_states[i]
		var hacking := i < objectives.size() and bool(objectives[i].state.get("fog_active", false))
		var foggy := false
		if ms.get("state") == "active":
			for modifier in ms.get("mods", []):
				if modifier.get("id") in ["rice_fog", "fog"]:
					foggy = true
					break
		if hacking or foggy:
			mask |= 1 << i
	return mask


func _sync_station_fog() -> void:
	_apply_station_fog_mask(_station_fog_mask())


func _apply_station_fog_mask(mask: int) -> void:
	if not is_instance_valid(current_room) or not current_room.has_method("get_atmosphere"):
		return
	var atmosphere: AtmosphereLayer = current_room.get_atmosphere()
	if not is_instance_valid(atmosphere):
		return
	var centers: Array[Vector2] = []
	for i in station_modifier_states.size():
		if mask & (1 << i):
			centers.append(station_modifier_states[i].zone)
	atmosphere.set_fog_zones(centers)


func _make_demolition_target(pos: Vector2) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.z_index = 2
	add_child(root)
	_art(root, preload("res://assets/missions/depot.svg"), 96, -22)
	GameGroundShadow.contact_only(root,Vector2(0,23.),104.,35.)
	return root


const CAPTIVES := [preload("res://assets/missions/captive0.svg"), preload("res://assets/missions/captive1.svg")]


func _art(root: Node2D, tex: Texture2D, width: float, y: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.scale = Vector2.ONE * (width / tex.get_width())
	sprite.position.y = y
	root.add_child(sprite)
	return sprite


func _make_cage(pos: Vector2, count: int) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.z_index = 2
	add_child(root)
	_art(root, preload("res://assets/missions/cell.svg"), 119, -25)
	for i in count:
		var captive := _art(root, CAPTIVES[i % 2], minf(32, 90.0 / count), -21)
		captive.name = "Inside%d" % i
		captive.position.x = (i - (count - 1) * 0.5) * 25.0 / maxi(1, count - 1) - 6.0
		captive.position.y = -27.0 + (i - (count - 1) * 0.5) * 7.0 / maxi(1, count - 1)
	_art(root, preload("res://assets/missions/bars.svg"), 119, -25).name = "Gate"
	var bg := ColorRect.new()
	bg.name = "CageProgressBg"
	bg.size = Vector2(56.0, 6.0)
	bg.position = Vector2(-28.0, -69.0)
	bg.color = Color(0.08, 0.08, 0.08, 0.85)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.visible = false
	root.add_child(bg)
	var prog := ColorRect.new()
	prog.name = "CageProgress"
	prog.size = Vector2(0.0, 4.0)
	prog.position = Vector2(-27.0, -68.0)
	prog.color = Color(0.45, 0.88, 0.65, 1.0)
	prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog.visible = false
	root.add_child(prog)
	GameGroundShadow.contact_only(root,Vector2(0,17.),64.,25.)
	var gate_visual:=RESCUE_GATE_VISUAL.new()
	gate_visual.name="RescueGateVisual"
	gate_visual.z_index=1
	root.add_child(gate_visual)
	return root


func _make_prisoner(pos: Vector2, index: int) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.z_index = 3
	add_child(root)
	_art(root, CAPTIVES[index % 2], 32, -18).name = "Portrait"
	var walker:=RESCUE_WALKER_VISUAL.new()
	walker.variant=index%2
	walker.name="RescueWalkerVisual"
	root.add_child(walker)
	var hp_bg := ColorRect.new()
	hp_bg.size = Vector2(24.0, 4.0)
	hp_bg.position = Vector2(-12.0, -48.0)
	hp_bg.color = Color(0.10, 0.10, 0.10, 0.85)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_bg)
	var hp_bar := ColorRect.new()
	hp_bar.name = "HpBar"
	hp_bar.size = Vector2(22.0, 2.0)
	hp_bar.position = Vector2(-11.0, -47.0)
	hp_bar.color = Color(0.45, 0.90, 0.55, 1.0)
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_bar)
	GameGroundShadow.contact_only(root,Vector2(0,9.),23.,10.)
	return root


func _make_nest(pos: Vector2,variant:int=0) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.z_index = 2
	add_child(root)
	var art:=NEST_SCENE_VISUAL.new()
	art.variant=posmod(variant,3)
	art.name="NestSceneVisual"
	root.add_child(art)
	var hp_bg := ColorRect.new()
	hp_bg.size = Vector2(44.0, 5.0)
	hp_bg.position = Vector2(-22.0, -47.0)
	hp_bg.color = Color(0.10, 0.10, 0.10, 0.85)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_bg)
	var hp_bar := ColorRect.new()
	hp_bar.name = "HpBar"
	hp_bar.size = Vector2(42.0, 3.0)
	hp_bar.position = Vector2(-21.0, -46.0)
	hp_bar.color = Color(0.88, 0.28, 0.34, 1.0)
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_bar)
	GameGroundShadow.contact_only(root,Vector2(0,14.),58.,25.)
	return root


func _make_plane_wreck(pos: Vector2) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.z_index = 2
	add_child(root)
	var art:=PLANE_WRECK_VISUAL.new()
	art.name="PlaneWreckVisual"
	root.add_child(art)
	GameGroundShadow.contact_only(root,Vector2(0,16.),144.,50.)
	return root


func _make_prop_sprite(tex: Texture2D, pos: Vector2, sc: float) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.scale = Vector2(sc, sc)
	spr.position = pos
	spr.z_index = 2
	add_child(spr)
	var kind:="flag" if tex==TEX_FLAG else "samples"
	GameGroundShadow.attach(spr,spr,kind,-2)
	return spr


func _make_barricade(pos: Vector2) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.z_index = 2
	add_child(root)
	_art(root, preload("res://assets/missions/block.svg"), 66, -6)
	var bg := ColorRect.new()
	bg.name = "BarricadeProgressBg"
	bg.size = Vector2(56.0, 6.0)
	bg.position = Vector2(-28.0, -28.0)
	bg.color = Color(0.08, 0.08, 0.08, 0.85)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.visible = false
	root.add_child(bg)
	var bar := ColorRect.new()
	bar.name = "BarricadeProgress"
	bar.size = Vector2(0.0, 4.0)
	bar.position = Vector2(-27.0, -27.0)
	bar.color = Color.WHITE
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.visible = false
	root.add_child(bar)
	GameGroundShadow.contact_only(root,Vector2(0,17.),70.,19.)
	return root


## Builds a deterministic A* route for the escort jeep to a far target (>= 2500 px).
## Water cells get a high weight so the route follows dry ground, bridges and fords.
func build_jeep_route(start_pos: Vector2) -> Dictionary:
	var min_x := MissionGenerator.MAP_MARGIN
	var max_x := MissionGenerator.MAP_WIDTH - MissionGenerator.MAP_MARGIN
	var min_y := MissionGenerator.MAP_MARGIN
	var max_y := MissionGenerator.MAP_HEIGHT - MissionGenerator.MAP_MARGIN
	var clamped_start := Vector2(
		clampf(start_pos.x, min_x, max_x),
		clampf(start_pos.y, min_y, max_y)
	)
	var target_pos := extract_pos
	if clamped_start.distance_to(target_pos) < 2500.0:
		var candidates: Array[Vector2] = [
			Vector2(min_x, min_y),
			Vector2(max_x, min_y),
			Vector2(min_x, max_y),
			Vector2(max_x, max_y),
			Vector2((min_x + max_x) * 0.5, min_y),
			Vector2((min_x + max_x) * 0.5, max_y),
			Vector2(min_x, (min_y + max_y) * 0.5),
			Vector2(max_x, (min_y + max_y) * 0.5),
		]
		var best_dist := -1.0
		for c in candidates:
			var d := clamped_start.distance_to(c)
			if d > best_dist:
				best_dist = d
				target_pos = c
	target_pos = Vector2(clampf(target_pos.x, min_x, max_x), clampf(target_pos.y, min_y, max_y))

	const GRID_N := 60
	const CELL_SZ := 80.0
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(0, 0, GRID_N, GRID_N)
	astar.cell_size = Vector2(CELL_SZ, CELL_SZ)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()

	# Penalise deep water ponds
	var water_list: Array = plan.get("water_bodies", [])
	for wb in water_list:
		if not (wb is Dictionary):
			continue
		if bool(wb.get("passable", false)):
			continue
		var wp: Vector2 = wb.get("pos", Vector2.ZERO)
		var wr: float = float(wb.get("radius", 90.0))
		var x0 := clampi(int((wp.x - wr) / CELL_SZ), 0, GRID_N - 1)
		var x1 := clampi(int((wp.x + wr) / CELL_SZ), 0, GRID_N - 1)
		var y0 := clampi(int((wp.y - wr) / CELL_SZ), 0, GRID_N - 1)
		var y1 := clampi(int((wp.y + wr) / CELL_SZ), 0, GRID_N - 1)
		for gy in range(y0, y1 + 1):
			for gx in range(x0, x1 + 1):
				var cc := Vector2((float(gx) + 0.5) * CELL_SZ, (float(gy) + 0.5) * CELL_SZ)
				if cc.distance_to(wp) <= wr:
					astar.set_point_weight_scale(Vector2i(gx, gy), 30.0)

	# Penalise river segments, leaving crossings (bridges/fords) at weight 1.0
	var rivers_list: Array = plan.get("rivers", [])
	var crossing_points: Array[Vector2] = []
	for rv in rivers_list:
		if not (rv is Dictionary):
			continue
		for cr in rv.get("crossings", []):
			if cr is Dictionary and cr.has("pos"):
				crossing_points.append(cr["pos"] as Vector2)
		var pts: PackedVector2Array = rv.get("points", PackedVector2Array())
		for i in range(pts.size() - 1):
			var rw:float=RiverGenerator.width_at(rv,i,.5)*.65
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var seg_len := a.distance_to(b)
			var steps := maxi(1, int(seg_len / (CELL_SZ * 0.5)))
			for si in range(steps + 1):
				var p := a.lerp(b, float(si) / float(steps))
				var x0 := clampi(int((p.x - rw) / CELL_SZ), 0, GRID_N - 1)
				var x1 := clampi(int((p.x + rw) / CELL_SZ), 0, GRID_N - 1)
				var y0 := clampi(int((p.y - rw) / CELL_SZ), 0, GRID_N - 1)
				var y1 := clampi(int((p.y + rw) / CELL_SZ), 0, GRID_N - 1)
				for gy in range(y0, y1 + 1):
					for gx in range(x0, x1 + 1):
						var cc := Vector2((float(gx) + 0.5) * CELL_SZ, (float(gy) + 0.5) * CELL_SZ)
						if cc.distance_to(p) <= rw:
							astar.set_point_weight_scale(Vector2i(gx, gy), 30.0)
	for cp in crossing_points:
		var x0 := clampi(int((cp.x - 100.0) / CELL_SZ), 0, GRID_N - 1)
		var x1 := clampi(int((cp.x + 100.0) / CELL_SZ), 0, GRID_N - 1)
		var y0 := clampi(int((cp.y - 100.0) / CELL_SZ), 0, GRID_N - 1)
		var y1 := clampi(int((cp.y + 100.0) / CELL_SZ), 0, GRID_N - 1)
		for gy in range(y0, y1 + 1):
			for gx in range(x0, x1 + 1):
				astar.set_point_weight_scale(Vector2i(gx, gy), 1.0)

	var start_cell := Vector2i(
		clampi(int(clamped_start.x / CELL_SZ), 0, GRID_N - 1),
		clampi(int(clamped_start.y / CELL_SZ), 0, GRID_N - 1)
	)
	var end_cell := Vector2i(
		clampi(int(target_pos.x / CELL_SZ), 0, GRID_N - 1),
		clampi(int(target_pos.y / CELL_SZ), 0, GRID_N - 1)
	)
	# The escort follows the open network instead of visually driving
	# through the new solid jungle groves. Keep a generous clearance at
	# sampled cells and preserve the original water/bridge weights.
	var forest:Array=plan.get("jungle_massifs",[])
	var structures:Array=plan.get("chunk_colliders",[]).filter(func(col):return col.get("kind","")=="site_structure" and col.has("size"))
	var loose:Array=[]
	if current_room is MissionStripRoom:loose=current_room._loose_tree_nav
	var best_path:=PackedVector2Array()
	var actual_end:=end_cell
	for margin in [53.,30.]:
		for gy in GRID_N:
			for gx in GRID_N:
				var cell:=Vector2i(gx,gy)
				var p:=Vector2((gx+.5)*CELL_SZ,(gy+.5)*CELL_SZ)
				var solid:=false
				for hill in plan.get("plateaus", []):
					var offset := (p - Vector2(hill.pos)).rotated(-float(hill.angle)).abs()
					if offset.x < hill.half.x + 65 and offset.y < hill.half.y + 65:
						solid = true
						break
				for grove in forest:
					if Rect2(grove.bounds).grow(margin).has_point(p) and JungleMassifs.point_distance(p,grove.poly)<=margin:solid=true;break
				if not solid:
					for tree in loose:
						if Vector2(tree.pos).distance_to(p)<float(tree.radius)+margin*.6:solid=true;break
				if not solid:
					for structure in structures:
						var size:Vector2=structure.size
						if Rect2(Vector2(structure.pos)-size*.5,size).grow(margin).has_point(p):solid=true;break
				astar.set_point_solid(cell,solid and cell!=start_cell)
		actual_end=end_cell
		if astar.is_point_solid(actual_end):
			var best:=INF
			for gy in GRID_N:
				for gx in GRID_N:
					var c:=Vector2i(gx,gy)
					if astar.is_point_solid(c):continue
					var center:=Vector2((gx+.5)*CELL_SZ,(gy+.5)*CELL_SZ)
					var score:=center.distance_squared_to(target_pos)
					if score<best and not is_pos_in_water(center,16.):best=score;actual_end=c
		best_path=astar.get_point_path(start_cell,actual_end)
		if best_path.size()>=2:break
	var raw_path:PackedVector2Array=best_path
	if actual_end!=end_cell and raw_path.size()>=2:target_pos=Vector2((actual_end.x+.5)*CELL_SZ,(actual_end.y+.5)*CELL_SZ)
	var waypoints := PackedVector2Array()
	if raw_path.size() >= 2:
		for i in range(raw_path.size()):
			waypoints.append(raw_path[i] + Vector2(CELL_SZ * 0.5, CELL_SZ * 0.5))
		waypoints[0] = clamped_start
		waypoints[waypoints.size() - 1] = target_pos
	else:
		waypoints.append(clamped_start)
		waypoints.append(target_pos)

	var total_length := 0.0
	for i in range(waypoints.size() - 1):
		total_length += waypoints[i].distance_to(waypoints[i + 1])

	return {
		"waypoints": waypoints,
		"target": target_pos,
		"total_length": maxf(total_length, 1.0),
	}


func _make_radio(pos: Vector2) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = preload("res://assets/missions/radio.svg")
	spr.scale = Vector2.ONE * (52.0 / spr.texture.get_width())
	spr.offset.y = -70
	spr.position = pos
	spr.z_index = 2
	add_child(spr)
	GameGroundShadow.attach(spr,spr,"radio",-2)
	return spr


func _artillery_art_variant(pos:Vector2)->int:
	# Presentation-only: stable between LAN peers, without consuming gameplay RNG.
	return posmod(hash(Vector3i(mission_seed,roundi(pos.x),roundi(pos.y))),TEX_ARTILLERY_VIEWS.size())


func _make_artillery(pos: Vector2) -> Node2D:
	var root := Node2D.new()
	var variant:=_artillery_art_variant(pos)
	var art:Texture2D=TEX_ARTILLERY_VIEWS[variant]
	root.set_meta("artillery_art_variant",variant)
	root.position = pos
	root.z_index = 2
	add_child(root)

	var sc:=142.0/maxf(1.,float(art.get_width()))
	var spr := Sprite2D.new()
	spr.name="ArtilleryReferenceArt"
	spr.texture = art
	spr.scale = Vector2.ONE*sc
	spr.position=Vector2(0,24.-float(art.get_height())*sc*.5)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(spr)
	GameGroundShadow.attach(root,spr,"artillery",-2,"ArtilleryCastShadow")
	return root


func enemies() -> Array[Node2D]:
	if not is_instance_valid(entities):
		return []
	var frame := Engine.get_process_frames()
	var ccount := entities.get_child_count()
	if frame == _enemies_cache_frame and ccount == _enemies_cache_child_count:
		return _enemies_cache
	_enemies_cache.clear()
	for c in entities.get_children():
		if c is ZombieEntity or c is Devil or c is SovietUnit or c is VietnamUnit:
			_enemies_cache.append(c as Node2D)
	_enemies_cache_frame = frame
	_enemies_cache_child_count = ccount
	return _enemies_cache


func enemies_in_radius(center: Vector2, radius: float) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var r_sq := radius * radius
	for e in enemies():
		if e.global_position.distance_squared_to(center) <= r_sq:
			out.append(e)
	return out


func alive_players() -> Array[PlayerEntity]:
	return get_alive_players()


func player_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in get_alive_players():
		out.append(p.global_position)
	return out


func any_player_in_radius(center: Vector2, radius: float) -> bool:
	return count_players_in_radius(center, radius) > 0


func count_players_in_radius(center: Vector2, radius: float) -> int:
	var n := 0
	for p in get_alive_players():
		if p.global_position.distance_to(center) <= radius:
			n += 1
	return n


func projectile_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c in projectiles.get_children():
		if c is Node2D:
			out.append((c as Node2D).global_position)
	return out


func set_carrying(player: PlayerEntity, carrying: bool) -> void:
	if is_instance_valid(player):
		player.carrying_cargo = carrying
		if not carrying:
			player.carrying_shell = false
			player.cargo_texture = null


func _ring(point: Vector2, radius: float, progress := 0.0) -> void:
	# Presentation only: the perimeter remains exactly at the host's
	# authoritative interaction radius; no widened hit/trigger region.
	preload("res://ui/objective_zone_visual.gd").draw_world_zone(_markers,point,radius,progress,false,current_room)


func _collect_objective_rings() -> Array[Vector4]:
	var rings: Array[Vector4] = []
	if phase == "extraction":
		# Calling/holding uses the existing approach zone. Once landed,
		# display exactly the radius used by the host to award evacuation.
		_add_objective_ring(rings, extract_pos, EXTRACTION_RADIUS if extraction_heli_touchdown() else EXTRACTION_HOLD_RADIUS)
		return rings
	for obj in objectives:
		if obj.done or obj.failed:
			continue
		if not obj.state.get("started", false):
			if station_index >= 0 and station_index < objectives.size() and objectives[station_index].state.get("started", false) and not objectives[station_index].done:
				continue
			_add_objective_ring(rings,Vector2(obj.state.get("dispatch_base",obj.zone)) if obj.mode=="deliver" and field_terminal_enabled() else obj.zone, STATION_TRIGGER)
			continue
		if obj.mode=="rescue" and obj.stage==0 and field_terminal_enabled() and not bool(obj.state.get("rescue_terminal_started",false)):
			for option in _rescue_prepare_options(obj):_add_objective_ring(rings,Vector2(option.pos),float(option.radius))
			continue
		if obj.mode=="flag" and obj.stage<2:
			if not bool(obj.state.get("capture_site_ready",false)):
				var radius:=42. if field_terminal_enabled() and not bool(obj.state.get("capture_terminal_started",false)) else 78.
				_add_objective_ring(rings,obj.state.get("capture_site",obj.checkpoint),radius,float(obj.state.get("capture_site_time",0.0))/float(obj.route[0][3]))
			if not bool(obj.state.get("capture_delivered",false)):
				_add_objective_ring(rings,obj.dropoff,obj.drop_radius)
				for item in obj.cargo:
					if not is_instance_valid(item.carrier):_add_objective_ring(rings,item.box.global_position,32.)
			continue
		if obj.mode=="blackbox_hack" and obj.stage<2:
			var points:Array=obj.state.get("plane_record_points",[])
			var times:Array=obj.state.get("plane_record_times",[])
			var per:=float(obj.route[1][3])/2.0
			for i in mini(points.size(),times.size()):
				if float(times[i])<per:_add_objective_ring(rings,points[i],44.0,float(times[i])/per)
			if not bool(obj.state.get("plane_module_ready",false)):
				_add_objective_ring(rings,obj.dropoff,obj.drop_radius)
				for item in obj.cargo:
					if not is_instance_valid(item.carrier):_add_objective_ring(rings,item.box.global_position,32.0)
			continue
		if obj.mode=="upload" and obj.stage<2:
			if not bool(obj.state.get("upload_record_ready",false)):
				_add_objective_ring(rings,obj.state.get("upload_record_pos",obj.checkpoint),78.0,float(obj.state.get("upload_record_time",0.0))/float(obj.route[1][3]))
			if not bool(obj.state.get("upload_cargo_ready",false)):
				_add_objective_ring(rings,obj.dropoff,obj.drop_radius)
				for item in obj.cargo:
					if not is_instance_valid(item.carrier):_add_objective_ring(rings,item.box.global_position,32.0)
			continue
		if obj.mode=="escort" and obj.stage<2:
			if not bool(obj.state.get("escort_check_ready",false)):
				_add_objective_ring(rings,obj.state.get("escort_check_pos",obj.zone),44.0,float(obj.state.get("escort_check_time",0.0))/float(obj.route[1][3]))
			if not bool(obj.state.get("escort_cargo_ready",false)):
				_add_objective_ring(rings,obj.dropoff,obj.drop_radius)
				for item in obj.cargo:
					if not is_instance_valid(item.carrier):_add_objective_ring(rings,item.box.global_position,32.0)
			continue
		if obj.mode=="demolition" and obj.stage<2:
			var cap:=float(obj.route[2][3])*2.0/3.0
			var prepared:=float(obj.state.get("receipt_prepared_time",0.0))
			if prepared<cap:_add_objective_ring(rings,obj.state.get("receipt_pos",obj.zone),78.0,prepared/cap)
		if obj.mode=="destroy" and obj.stage==0:
			var points:Array=obj.state.get("inventory_points",[])
			var times:Array=obj.state.get("inventory_times",[])
			var per:=float(obj.route[1][3])/3.0
			for i in mini(points.size(),times.size()):
				if float(times[i])<per:_add_objective_ring(rings,points[i],32.0,float(times[i])/per)
		if not obj.cargo.is_empty():
			_add_objective_ring(rings, obj.dropoff, obj.drop_radius, obj.load_progress)
			for item in obj.cargo:
				if is_instance_valid(item.carrier):continue
				if obj.mode=="search" and obj.stage>=obj.route.size() and not item.get("revealed",false):
					_add_objective_ring(rings,Vector2(item.get("sector_center",obj.zone)),MissionObjective.SEARCH_SECTOR_RADIUS)
				else:_add_objective_ring(rings,item.box.global_position,32.)
			continue
		if obj.stage < obj.route.size():
			var kind := str(obj.route[obj.stage][1])
			if kind=="support_relay":
				var points:Array=obj.state.get("support_points",[])
				var times:Array=obj.state.get("support_times",[])
				var acked:Array=obj.state.get("support_acked",[])
				if int(obj.state.get("support_count",0))<2:
					for i in points.size():
						if not acked[i]:_add_objective_ring(rings,points[i],44.0,float(times[i])/8.0)
				else:_add_objective_ring(rings,obj.checkpoint,45.0,float(obj.state.get("support_hold",0.0))/6.0)
				continue
			if kind=="dispatch":
				if field_terminal_enabled():
					var options:=_dispatch_action_options(obj)
					if not options.is_empty():
						for option in options:_add_objective_ring(rings,Vector2(option.pos),float(option.radius))
						continue
					# With all real papers and journal read, only the terminal remains.
				var points:Array=obj.state.get("dispatch_points",[])
				var found:Array=obj.state.get("dispatch_found",[])
				if int(obj.state.get("dispatch_count",0))<3:
					for i in points.size():
						if not found[i]:_add_objective_ring(rings,points[i],30.0)
				else:_add_objective_ring(rings,obj.checkpoint,45.0,float(obj.state.get("dispatch_hold",0.0))/maxf(.01,float(obj.route[obj.stage][3])*.4))
				continue
			if kind=="survey":
				if field_terminal_enabled() and (not bool(obj.state.get("survey_terminal_started",false)) or int(obj.state.get("survey_count",0))==3):
					_add_objective_ring(rings,obj.zone,50.0)
					continue
				var points:Array=obj.state.get("survey_points",[])
				var times:Array=obj.state.get("survey_times",[])
				var durations:Array=obj.state.get("survey_durations",[])
				var confirmed:Array=obj.state.get("survey_confirmed",[])
				for i in points.size():
					if not confirmed[i]:_add_objective_ring(rings,points[i],78.0,float(times[i])/float(durations[i]))
				continue
			if kind == "inventory":
				var points: Array = obj.state.get("inventory_points", [])
				var times: Array = obj.state.get("inventory_times", [])
				var per := float(obj.route[obj.stage][3])/3.0
				for i in mini(points.size(),times.size()):
					if float(times[i]) < per:
						_add_objective_ring(rings, points[i], 32.0, float(times[i])/per)
				continue
			if kind=="archive":
				if field_terminal_enabled() and obj.mode=="boss" and int(obj.state.get("archive_step",0))==3:
					_add_objective_ring(rings,obj.zone,50.0)
					continue
				var points:Array=obj.state.get("archive_points",[])
				var times:Array=obj.state.get("archive_times",[])
				var per:=float(obj.route[obj.stage][3])/3.0
				for i in mini(points.size(),times.size()):
					if float(times[i])<per:_add_objective_ring(rings,points[i],35.0,float(times[i])/per)
				continue
			if kind=="trace":
				var points:Array=obj.state.get("trace_points",[])
				var confirmed:Array=obj.state.get("trace_confirmed",[])
				for i in mini(points.size(),confirmed.size()):
					if not bool(confirmed[i]):_add_objective_ring(rings,points[i],34.0)
				continue
			if kind=="route_mark" and obj.mode=="breach":
				var points:Array=obj.state.get("route_points",[])
				var times:Array=obj.state.get("route_times",[])
				var checked:Array=obj.state.get("route_checked",[])
				for i in mini(points.size(),times.size()):
					if not bool(checked[i]):_add_objective_ring(rings,points[i],78.0,float(times[i])/float(obj.route[i][3]))
				continue
			if kind=="calibration":
				if field_terminal_enabled():
					var pos:Vector2=obj.state.get("training_terminal_pos",obj.checkpoint)
					_add_objective_ring(rings,pos,50.0,float(obj.state.get("training_terminal_elapsed",0.0))/maxf(.01,float(obj.route[obj.stage][3])))
					continue
				var points:Array=obj.state.get("training_points",[])
				var times:Array=obj.state.get("training_times",[])
				var per:=maxf(.01,float(obj.route[obj.stage][3])/3.0)
				for i in mini(points.size(),times.size()):
					if float(times[i])<per:_add_objective_ring(rings,points[i],32.0,float(times[i])/per)
				continue
			var extent := 32.0 if kind == "keys" else (34.0 if kind=="trace" else (35.0 if kind == "archive" else 78.0))
			var fraction := float(obj.state.get("archive_hold", 0.0)) / maxf(0.01, float(obj.route[obj.stage][3]) / 3.0) if kind == "archive" else obj.stage_time / float(obj.route[obj.stage][3])
			_add_objective_ring(rings, obj.checkpoint, extent, fraction)
			continue
		if field_terminal_enabled() and obj.mode=="search" and obj.cargo.is_empty():
			_add_objective_ring(rings,obj.zone,50.0)
			continue
		var st := obj.state
		var radius := float(obj.params.get("zone_radius", 0))
		match obj.mode:
			"destroy":
				# Only the existing game-object groups are shown for the final
				# task; the ledger and inspected decorations are not targets.
				for group in st.get("groups", []):
					for n in group:
						if is_instance_valid(n) and n is Node2D and n.visible:
							_add_objective_ring(rings, n.global_position, 22)
			"nests":
				for nest in st.get("nests",[]):
					var n:Node2D=nest.get("node")
					if not nest.get("destroyed",false) and is_instance_valid(n) and n.visible:
						_add_objective_ring(rings,n.global_position,22)
			"breach", "defuse":
				for n in obj._spawned:
					if not is_instance_valid(n) or not n is Node2D or not n.visible:continue
					# Only look up sprites in the typed marker arrays.
					if n is Sprite2D:
						if obj.mode=="defuse" and n in obj.state.get("training_boards",[]):continue
						if obj.mode=="breach" and n in obj.state.get("route_markers",[]):continue
					_add_objective_ring(rings, n.global_position, 22)
			"escort", "boss":
				var unit: Node2D = st.get("jeep" if obj.mode == "escort" else "boss")
				if is_instance_valid(unit):
					var unloading := obj.mode == "escort" and bool(st.get("unloading",false))
					_add_objective_ring(rings, unit.global_position, 70.0 if unloading else (95.0 if obj.mode == "escort" else 32.0),float(st.get("unload_progress",0.0)) if unloading else 0.0)
			"rescue":
				if st.cage_opened:
					if bool(st.get("rescue_receipt_pending",false)):
						# The survivors are already resolved; the desk has
						# its own real E radius and no stale NPC markers.
						if not bool(st.get("rescue_terminal_received",false)):_add_objective_ring(rings,extract_pos,50.)
						continue
					_add_objective_ring(rings, extract_pos, 140)
					for record in st.get("prisoners",[]):
						if bool(record.get("rescued",false)) or bool(record.get("dead",false)) or int(record.get("owner",0))>0:continue
						var survivor:Variant=record.get("node")
						if is_instance_valid(survivor) and survivor is Node2D:
							_add_objective_ring(rings,survivor.global_position,45.)
				else:
					_add_objective_ring(rings, obj.zone, 43, st.open_progress)
			_:
				if obj.mode in ["demolition", "clear"] or st.get("phase", 1) == 2:
					radius = float(obj.params.radius)
				_add_objective_ring(rings, obj.zone, radius, float(st.get("progress", 0.0)))

	return rings

func _add_objective_ring(rings: Array[Vector4], point: Vector2, radius: float, progress := 0.0) -> void:
	if radius > 0.0:
		rings.append(Vector4(point.x, point.y, radius, clampf(progress, 0.0, 1.0)))


func _draw_objectives() -> void:
	_draw_side_rings()
	if _is_lan_client():
		# Clients render actual host-side route/cargo/zone markers without
		# fabricating objective actors, progress or terrain collisions.
		var packet: PackedFloat32Array = mission_state.get("rings", PackedFloat32Array())
		for i in range(0, packet.size() - 3, 4):
			_ring(Vector2(packet[i], packet[i + 1]), packet[i + 2], packet[i + 3])
		return
	for ring in _collect_objective_rings():
		_ring(Vector2(ring.x, ring.y), ring.z, ring.w)


func tick_station_modifiers() -> void:
	var alive := get_alive_players()
	if alive.is_empty():
		return
	var changed := false
	for i in station_modifier_states.size():
		var ms: Dictionary = station_modifier_states[i]
		var st_name := str(ms.get("state", "hidden"))
		if st_name in ["cleared","failed"]:
			continue
		var zone_pos: Vector2 = ms.get("zone", Vector2.ZERO)
		if i < objectives.size() and objectives[i].mode == "escort":
			var jp: Node2D = objectives[i].state.get("jeep")
			if is_instance_valid(jp):
				zone_pos = jp.global_position
		var min_dist_sq := INF
		for p in alive:
			var d_sq := p.global_position.distance_squared_to(zone_pos)
			if d_sq < min_dist_sq:
				min_dist_sq = d_sq
		if st_name == "hidden" and min_dist_sq <= MissionModifiers.REVEAL_RADIUS * MissionModifiers.REVEAL_RADIUS:
			reveal_station_modifiers(i, true)
			changed = true
		elif st_name == "active" and min_dist_sq > MissionModifiers.SLEEP_RADIUS * MissionModifiers.SLEEP_RADIUS:
			ms["state"] = "dormant"
			changed = true
		elif st_name == "dormant" and min_dist_sq <= MissionModifiers.REVEAL_RADIUS * MissionModifiers.REVEAL_RADIUS:
			ms["state"] = "active"
			changed = true
	if changed:
		_refresh_active_modifiers()


func reveal_station_modifiers(index: int, show_banner: bool = true) -> void:
	if index < 0 or index >= station_modifier_states.size():
		return
	var ms: Dictionary = station_modifier_states[index]
	if str(ms.get("state","hidden")) in ["cleared","failed"]:
		return
	var was_revealed := bool(ms.get("revealed", false))
	ms["state"] = "active"
	ms["revealed"] = true
	var mods: Array = ms.get("mods", [])
	if not bool(ms.get("effects_applied", false)) and not mods.is_empty():
		ms["effects_applied"] = true
		_apply_station_modifier_spawns(index, ms)
	if show_banner and not was_revealed and not mods.is_empty():
		if _hud and is_instance_valid(_hud) and _hud.has_method("show_modifier_banner"):
			_hud.show_modifier_banner(mods)
		if has_node("/root/NetworkManager"):
			var nm := get_node("/root/NetworkManager")
			if nm.is_network_active():
				var mod_ids: Array[String] = []
				for m in mods:
					mod_ids.append(str(m.get("id", "")))
				nm.send_world_event("modifier_revealed", {"station": index, "mod_ids": mod_ids})
	_refresh_active_modifiers()


func is_modifier_active(mod_id: String) -> bool:
	return _active_modifier_ids.has(mod_id)


func is_stratagems_blocked() -> bool:
	return is_modifier_active("jammer")


func is_air_support_blocked() -> bool:
	return is_modifier_active("no_air_support") or is_modifier_active("jammer")


func get_horde_spawn_multipliers() -> Dictionary:
	if is_modifier_active("horde"):
		return {"interval_mult": 0.5, "max_alive_mult": 1.5}
	return {"interval_mult": 1.0, "max_alive_mult": 1.0}


func _apply_station_modifier_spawns(index: int, ms: Dictionary) -> void:
	var zone_pos: Vector2 = ms.get("zone", Vector2.ZERO)
	if index < objectives.size() and objectives[index].mode == "escort":
		var jp: Node2D = objectives[index].state.get("jeep")
		if is_instance_valid(jp):
			zone_pos = jp.global_position
	var rng := RandomNumberGenerator.new()
	rng.seed = (mission_seed ^ (index * 9187 + 1337))
	for m in ms.get("mods", []):
		var mod_id := str(m.get("id", ""))
		match mod_id:
			"mined_village":
				if is_instance_valid(hazards):
					for _i in 4:
						var p := zone_pos + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(110.0, 260.0)
						hazards.add_punji_trap(p, MissionHazards.PUNJI_TRIGGER_RADIUS)
					for _j in 3:
						var c := zone_pos + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(120.0, 280.0)
						var dir := Vector2.from_angle(rng.randf_range(0.0, TAU))
						hazards.add_tripwire(c - dir * 42.0, c + dir * 42.0)
			"lair":
				var qp := zone_pos + Vector2.from_angle(rng.randf_range(0.0, TAU)) * 220.0
				spawn_monster(qp, "queen")
			"vc_sniper":
				var sp := zone_pos + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(380.0, 450.0)
				spawn_monster(sp, "sniper")
			"rotten_mire":
				for _k in 2:
					var swp := zone_pos + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(160.0, 280.0)
					spawn_monster(swp, "swamper")
			"agent_purple":
				for _c in 2:
					var cp := zone_pos + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(60.0, 180.0)
					_chemical_clouds.append({"pos": cp, "radius": 95.0, "station": index})


# The existing game logic determines activity. These are only persistent
# visual companions; no client or effect node may apply damage.
func _ensure_modifier_zone_visual(area:Dictionary,kind:int)->void:
	if is_instance_valid(area.get("visual")):return
	var visual:=MODIFIER_ZONE_VISUAL.new()
	visual.zone_kind=kind;visual.radius=float(area.radius)
	add_child(visual);visual.global_position=area.pos
	area["visual"]=visual


func _remove_modifier_zone_visual(area:Dictionary)->void:
	var visual=area.get("visual")
	if is_instance_valid(visual):
		visual.hide()
		visual.queue_free()
	area.erase("visual")


func _sync_modifier_zone_visuals()->void:
	for cloud in _chemical_clouds:
		var i:=int(cloud.get("station",-1))
		if i>=0 and i<station_modifier_states.size() and str(station_modifier_states[i].state)=="active":
			_ensure_modifier_zone_visual(cloud,0)
		else:_remove_modifier_zone_visual(cloud)


func tick_modifier_effects(delta: float) -> void:
	if is_modifier_active("fever"):
		_fever_tick_timer -= delta
		if _fever_tick_timer <= 0.0:
			_fever_tick_timer = 30.0
			var alive := get_alive_players()
			if not alive.is_empty():
				var target := alive[randi() % alive.size()]
				if target.has_method("apply_fever"):
					target.apply_fever(6.0)
	for cloud in _chemical_clouds:
		var st_idx := int(cloud.get("station", -1))
		if st_idx < 0 or st_idx >= station_modifier_states.size():
			continue
		if str(station_modifier_states[st_idx].get("state", "hidden")) != "active":
			continue
		var cpos: Vector2 = cloud.get("pos", Vector2.ZERO)
		var crad: float = float(cloud.get("radius", 95.0))
		var crad_sq := crad * crad
		for p in get_alive_players():
			if p.global_position.distance_squared_to(cpos) <= crad_sq:
				p.take_damage(8.0 * delta, null, Vector2.ZERO)
	if is_modifier_active("dry_season"):
		_dry_fire_timer -= delta
		if _dry_fire_timer <= 0.0:
			_dry_fire_timer = 12.0
			for i in station_modifier_states.size():
				if str(station_modifier_states[i].get("state", "")) == "active":
					var zp: Vector2 = station_modifier_states[i].get("zone", Vector2.ZERO)
					var fp := zp + Vector2.from_angle(randf_range(0.0, TAU)) * randf_range(60.0, 220.0)
					_dry_fires.append({"pos": fp, "radius": 55.0, "ttl": 5.0, "station": i})
					break
	for i in range(_dry_fires.size() - 1, -1, -1):
		var fire: Dictionary = _dry_fires[i]
		fire["ttl"] = float(fire.get("ttl", 0.0)) - delta
		if float(fire["ttl"]) <= 0.0:
			_remove_modifier_zone_visual(fire)
			_dry_fires.remove_at(i)
			continue
		_ensure_modifier_zone_visual(fire,1)
		var fpos: Vector2 = fire.get("pos", Vector2.ZERO)
		var frad: float = float(fire.get("radius", 55.0))
		var frad_sq := frad * frad
		for p in get_alive_players():
			if p.global_position.distance_squared_to(fpos) <= frad_sq:
				p.take_damage(10.0 * delta, null, Vector2.ZERO)
		for e in enemies_in_radius(fpos, frad):
			if e is CreatureBase:
				(e as CreatureBase).take_damage(10.0 * delta, null, Vector2.ZERO)


func _refresh_active_modifiers() -> void:
	_active_modifiers.clear()
	_active_modifier_ids.clear()
	for ms in station_modifier_states:
		if str(ms.get("state", "hidden")) != "active":
			continue
		for m in ms.get("mods", []):
			var mod_id := str(m.get("id", ""))
			if not mod_id.is_empty() and not _active_modifier_ids.has(mod_id):
				_active_modifier_ids.append(mod_id)
			var title := str(m.get("title", ""))
			if not title.is_empty() and not _active_modifiers.has(title):
				_active_modifiers.append(title)
	if not is_modifier_active("fever"):
		_fever_tick_timer = 30.0
	if not is_modifier_active("dry_season"):
		for fire in _dry_fires:_remove_modifier_zone_visual(fire)
		_dry_fires.clear()
	_sync_modifier_zone_visuals()
	_sync_atmosphere_rain()
	_sync_station_fog()
	if _hud and is_instance_valid(_hud):
		_hud.set_modifiers(_active_modifiers)
		if _hud.has_method("set_comms_jammed"):
			_hud.set_comms_jammed(is_modifier_active("comms_intercept"))


func complete_objective(obj: MissionObjective) -> void:
	var idx := objectives.find(obj)
	if idx >= 0 and idx < station_modifier_states.size():
		var ms: Dictionary = station_modifier_states[idx]
		if str(ms.get("state", "")) != "cleared":
			ms["state"] = "cleared"
			var mods: Array = ms.get("mods", [])
			var bonus := MissionModifiers.compute_reward_bonus(mods)
			earned_modifier_xp_bonus += float(bonus["xp_mult"]) - 1.0
			earned_modifier_samples += int(bonus["bonus_samples"])
			_refresh_active_modifiers()
	_notify("ЗАДАНИЕ ВЫПОЛНЕНО: " + str(obj.definition.get("title", "")))
	_emit_mission_cue("complete",obj.zone)
	_update_station_markers()
	_complete_station()


func fail_objective(obj:MissionObjective,reason:String,timed_out:bool=false)->void:
	# A station is one task, not the whole operation. Non-timeout local
	# failures use the same ordinary resolution path as expired tasks.
	# Overall squad/operation outcomes keep their own existing lifecycle.
	if _is_lan_client() or _finished:return
	var idx:=objectives.find(obj)
	if idx<0:return
	# Resolve just that ordinary task. Its existing cleanup releases cargo
	# and removes its own props; other tasks and their rewards remain intact.
	obj.cleanup()
	if idx<station_modifier_states.size():
		station_modifier_states[idx]["state"]="failed"
		_refresh_active_modifiers()
	var detail:="ВРЕМЯ ВЫШЛО" if timed_out else reason
	_notify("ЗАДАНИЕ НЕ ВЫПОЛНЕНО: "+str(obj.definition.get("title",""))+(" · "+detail if not detail.is_empty() else ""))
	_emit_mission_cue("failure",obj.zone)
	if station_index==idx:
		for offset in range(1,objectives.size()+1):
			var next:=posmod(idx+offset,objectives.size())
			if not objectives[next].is_done() and not objectives[next].is_failed():
				station_index=next
				break
	_complete_station()
	_update_station_markers()
	if _is_lan_host():
		var current:MissionObjective=objectives[station_index] if station_index>=0 and station_index<objectives.size() else null
		_publish_mission_state(current)


func notify_objective_message(obj: MissionObjective, text: String) -> void:
	_notify(text)
	if is_instance_valid(obj) and not obj.done and not obj.failed:_emit_mission_cue("progress",obj.zone)


## The gun fires on the spot: everything in the radius dies.
func fire_loaded_shell(gun: Vector2, fallback: Vector2) -> void:
	var target := fallback
	var nearest := 900.0
	for enemy in enemies_in_radius(gun, nearest):
		var distance := gun.distance_to(enemy.global_position)
		if distance < nearest:
			target = enemy.global_position
			nearest = distance
	GameArtilleryImpact.spawn(self, target, 112.0)
	for enemy in enemies_in_radius(target, 112.0):
		if enemy is CreatureBase:
			enemy.take_damage(500.0, null, Vector2.ZERO)


func artillery_strike(target: Vector2, radius: float) -> void:
	for i in 7:
		var pos := target + Vector2(randf_range(-radius, radius), randf_range(-radius * 0.4, radius * 0.4))
		# Only cosmetic art changes; preserve original placement/count and
		# damage logic for the mission objective.
		GameArtilleryImpact.spawn(self,pos,64.0)
	for e in enemies_in_radius(target, radius):
		if e is CreatureBase:
			(e as CreatureBase).take_damage(500.0, null, Vector2.ZERO)


func ground_y() -> float:
	return _ground_y()


func _ground_y() -> float:
	return MissionGenerator.ROOM_HEIGHT * 0.5


# ==============================================================================
# HUD & NETWORK
# ==============================================================================

func _notify(text: String) -> void:
	if _hud and is_instance_valid(_hud):
		_hud.add_message(text)
	if is_inside_tree() and has_node("/root/NetworkManager"):
		var nm := get_node("/root/NetworkManager")
		if nm.is_network_active():
			nm.send_world_event("mission_message", {"text": text})


func _task_display_timer(obj:MissionObjective)->float:
	if phase=="extraction" and (extraction_state=="holding" or (extraction_state=="landed" and extraction_heli_touchdown())):
		return maxf(extraction_timer,0.)
	if phase=="station" and is_instance_valid(obj) and not obj.done and not obj.failed and bool(obj.state.get("started",false)) and obj.time_limit>0.:
		return maxf(obj.time_limit-obj.elapsed,0.)
	return -1.

func current_task_timer()->float:
	if _is_lan_client():return float(mission_state.get("display_timer",-1.))
	var current:MissionObjective=objectives[station_index] if station_index>=0 and station_index<objectives.size() else null
	return _task_display_timer(current)


func _update_hud(delta: float) -> void:
	_status_timer -= delta
	if _status_timer > 0.0:
		return
	_status_timer = 0.4
	if _is_lan_client():
		return
	if not _hud or not is_instance_valid(_hud):
		return
	var obj: MissionObjective = null
	if station_index >= 0 and station_index < objectives.size():
		obj = objectives[station_index]
	_hud.set_timer(_task_display_timer(obj))
	_apply_side_rows()
	_update_station_markers()
	if _is_lan_host():
		_publish_mission_state(obj)


## The host tells the clients how the run goes, the state rides along with
## the snapshots.
# Both peers draw exactly the same raising progress derived from the
# already authoritative route-wide fraction. Decorative wind is local.
func _get_network_props() -> Array[Node]:
	var tree := get_tree()
	if tree == null:
		return []
	var count := tree.get_node_count_in_group("mission_network_props")
	if count == 0:
		if not _network_props_cache.is_empty():
			_network_props_cache.clear()
		_network_props_last_count = 0
		return _network_props_cache
	var now := Time.get_ticks_msec()
	if count != _network_props_last_count or now - _network_props_cache_ms >= 200:
		_network_props_cache = tree.get_nodes_in_group("mission_network_props")
		_network_props_last_count = count
		_network_props_cache_ms = now
	return _network_props_cache


func _update_capture_flag_visuals() -> void:
	if not _active_obj_modes.has("flag"):
		return
	var client := _is_lan_client()
	var records: Array = mission_state.get("tasks", [])
	for i in objectives.size():
		var obj := objectives[i]
		if obj.mode != "flag" or not is_instance_valid(obj.station_prop):
			continue
		var art := obj.station_prop.get_node_or_null("CaptureFlagVisual")
		if not is_instance_valid(art):
			art = CAPTURE_FLAG_VISUAL.new()
			art.name = "CaptureFlagVisual"
			obj.station_prop.add_child(art)
		var total := float(MissionObjective.ROUTES["flag"].size() + 1)
		var fraction := obj.progress_ratio()
		if client:
			if i >= records.size() or records[i].size() != 5:
				continue
			fraction = float(records[i][1])
		var main_fraction := clampf(fraction * total - (total - 1.0), 0.0, 1.0)
		# Main phase reserves .6 of its existing progress for raising.
		var delivered := fraction >= (total - 1.0) / total - 0.0001
		var lift := clampf(main_fraction / 0.6, 0.0, 1.0)
		art.configure(lift, delivered, obj.done)

# Commander-specific archive and arrival readout use the same host-confirmed
# task records as the existing HUD. Clients never execute archive or boss logic.
func _update_commander_visuals() -> void:
	if not _active_obj_modes.has("boss"):
		return
	var client := _is_lan_client()
	var records: Array = mission_state.get("tasks", [])
	for i in objectives.size():
		var obj := objectives[i]
		if obj.mode != "boss" or not is_instance_valid(obj.station_prop):
			continue
		var art := obj.station_prop.get_node_or_null("CommanderArchiveVisual")
		if not is_instance_valid(art):
			art = COMMANDER_ARCHIVE_VISUAL.new()
			art.name = "CommanderArchiveVisual"
			obj.station_prop.add_child(art)
		var ratio := obj.progress_ratio()
		var pos: Vector2 = _objective_map_data(i, obj).pos
		if client:
			if i >= records.size() or records[i].size() != 5:
				continue
			ratio = float(records[i][1])
			pos = records[i][3]
		var step := ratio * 4.0
		var near := _any_player_near_pos(pos, 520.0)
		var marks:Array=[]
		if step>=2.0 and step<3.0:
			marks.resize(3);marks.fill(0.0)
			for record in _archive_role_records():
				if int(record.task)==i:marks[int(record.entry)]=float(record.progress)
		art.configure(clampf(step - 2.0, 0.0, 1.0), step >= 2.0 and step < 3.0, pos, near and step >= 3.0 and not obj.done and not obj.failed, 1.0-clampf(step - 3.0, 0.0, 1.0), obj.done,marks)


func _update_warehouse_visuals() -> void:
	if not _active_obj_modes.has("destroy"):
		return
	var client := _is_lan_client()
	var records: Array = mission_state.get("tasks", [])
	for i in objectives.size():
		var obj := objectives[i]
		if obj.mode != "destroy" or not is_instance_valid(obj.station_prop):
			continue
		var art := obj.station_prop.get_node_or_null("WarehouseVisual")
		if not is_instance_valid(art):
			art = WAREHOUSE_VISUAL.new()
			art.name = "WarehouseVisual"
			obj.station_prop.add_child(art)
		var ratio := obj.progress_ratio()
		if client:
			if i >= records.size() or records[i].size() != 5:
				continue
			ratio = float(records[i][1])
		var step := ratio*4.0
		var audit:=clampf(step-1.0,0.0,1.0)
		if not client and obj.stage<2:audit=clampf(float(obj.state.get("inventory_total",0.0))/float(obj.route[1][3]),0.0,1.0)
		art.configure(audit,(step>=1.0 and step<2.0) or (not client and obj.stage==0 and obj.state.get("started",false)),clampf(step-3.0,0.0,1.0),step>=3.0)


# Client keepalives apply only to the actual nearby game obstacle and their
# own living, unlocked operative. Expiry prevents a disconnected/stopped
# client from leaving a held action behind.
func _escort_hold_eligible(actor: PlayerEntity) -> bool:
	return is_instance_valid(actor) and not actor.is_dead and not actor.airlift_active and not actor.input_locked and not actor.map_open and phase == "station"

func _escort_near_obstacle(actor: PlayerEntity) -> bool:
	if not _escort_hold_eligible(actor):
		return false
	for node in _get_network_props():
		if not is_instance_valid(node) or not node is Node2D or node.is_queued_for_deletion() or node.get_meta("mission_prop_kind","") != "barricade":
			continue
		var idx:=int(node.get_meta("mission_prop_objective",-1))
		if idx<0 or idx>=objectives.size():
			continue
		var obj:=objectives[idx]
		if obj.mode!="escort" or not obj.state.get("started",false) or obj.done or actor.global_position.distance_to(node.global_position)>120.0:
			continue
		if _is_lan_client():
			var records:Array=mission_state.get("tasks",[])
			if idx>=records.size() or records[idx].size()!=5 or float(records[idx][1])<2.0/3.0-0.0001:
				continue
		elif obj.stage<obj.route.size() or obj.state.get("unloading",false):
			continue
		return true
	return false

func _tick_escort_client_hold() -> void:
	if not _is_lan_client():
		return
	var actor:=_get_local_player()
	var pressed:=Input.is_key_pressed(KEY_E) and not (is_instance_valid(hud) and hud.is_paused) and _escort_near_obstacle(actor)
	var now:=Time.get_ticks_msec()
	if (pressed and (not _escort_hold_sent or now-_escort_hold_sent_at>=150)) or (not pressed and _escort_hold_sent):
		get_node("/root/NetworkManager").send_client_weapon_action("escort_hold",int(pressed))
		_escort_hold_sent=pressed
		_escort_hold_sent_at=now

func escort_interactor_at(point:Vector2,radius:float)->bool:
	var local:=_get_local_player()
	var now:=Time.get_ticks_msec()
	for actor in get_alive_players():
		if not _escort_hold_eligible(actor) or actor.global_position.distance_to(point)>radius:
			continue
		if actor==local:
			if Input.is_key_pressed(KEY_E) and not (is_instance_valid(hud) and hud.is_paused):
				return true
		elif int(_escort_hold_until.get(actor.player_index,0))>=now:
			return true
	return false

func _update_escort_visuals()->void:
	if not _active_obj_modes.has("escort"):
		return
	var records:Array=mission_state.get("tasks",[])
	var client:=_is_lan_client()
	for i in objectives.size():
		var obj:=objectives[i]
		if obj.mode!="escort" or not is_instance_valid(obj.station_prop):
			continue
		var art:=obj.station_prop.get_node_or_null("EscortUnloadVisual")
		if not is_instance_valid(art):
			art=ESCORT_UNLOAD_VISUAL.new()
			art.name="EscortUnloadVisual"
			obj.station_prop.add_child(art)
		var ratio:=obj.progress_ratio()
		if client:
			if i>=records.size() or records[i].size()!=5:
				continue
			ratio=float(records[i][1])
		var fraction:=clampf(ratio*3.0-2.0,0.0,1.0)
		art.configure(clampf(fraction/.85,0.0,1.0),fraction>=.85-0.0001,clampf((fraction-.85)/.15,0.0,1.0))
	for node in _get_network_props():
		if not is_instance_valid(node) or node.get_meta("mission_prop_kind","")!="barricade":
			continue
		var i:=int(node.get_meta("mission_prop_objective",-1))
		if i<0 or i>=objectives.size() or objectives[i].mode!="escort":
			continue
		var art:=node.get_node_or_null("EscortObstacleVisual")
		if not is_instance_valid(art):
			art=ESCORT_OBSTACLE_VISUAL.new()
			art.name="EscortObstacleVisual"
			node.add_child(art)
		var bar:=node.get_node_or_null("BarricadeProgress") as ColorRect
		art.configure(clampf(bar.size.x/54.0,0.0,1.0) if is_instance_valid(bar) and bar.visible else 0.0)


# NPC feet are judged against the actual navigable terrain, not the
# much wider circle used to choose spawn locations. A nav path may touch
# the legal edge of a prop without the actor center entering its footprint.
func rescue_point_walkable(point:Vector2)->bool:
	if not is_instance_valid(current_room) or not is_instance_valid(current_room.nav_region):
		return false
	var nav:=current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)<=0:
		return false
	if NavigationServer2D.map_get_closest_point(nav,point).distance_to(point)>1.5 or is_pos_in_water(point,0.0):
		return false
	for grove in plan.get("jungle_massifs",[]):
		if Rect2(grove.bounds).has_point(point) and JungleMassifs.point_distance(point,grove.poly)<0.1:
			return false
	return true

# Civilian movement follows the same navigable game terrain as other NPCs.
# Cache per survivor so no path rebuild occurs every frame. When terrain
# blocks a step, wait/replan instead of visibly walking through a solid wall.
# Release the ordinary fictional NPC onto a genuine nearby walkable
# game point. Keep individual survivors separated where possible.
func rescue_spawn_point(desired:Vector2,zone:Vector2,occupied:Array[Vector2])->Vector2:
	if not is_instance_valid(current_room) or not is_instance_valid(current_room.nav_region):return desired
	var nav:=current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)==0:return desired
	for radius in [0.,12.,24.,40.,60.,90.]:
		for i in 8:
			var candidate:=desired+Vector2.RIGHT.rotated(TAU*float(i)/8.)*float(radius)
			var pos:=NavigationServer2D.map_get_closest_point(nav,candidate)
			if pos.distance_to(zone)>105. or not rescue_point_walkable(pos):continue
			var separated:=true
			for old in occupied:
				if pos.distance_to(old)<18.:separated=false;break
			if separated:return pos
	var fallback:=NavigationServer2D.map_get_closest_point(nav,zone)
	return fallback if rescue_point_walkable(fallback) else desired

func rescue_owner(slot:int,identity:int=0)->PlayerEntity:
	if slot<1 or slot>4:return null
	var actor:=_get_player_by_index(slot)
	if not is_instance_valid(actor) or not actor.is_inside_tree() or actor.is_dead:return null
	# A reused player slot is not the former responsible character.
	if identity>0 and actor.get_instance_id()!=identity:return null
	return actor

func _rescue_claim_eligible(actor:PlayerEntity)->bool:
	return is_instance_valid(actor) and not actor.is_dead and not actor.input_locked and not actor.map_open and not actor.airlift_active and phase in ["station","extraction"]

# Field aid is an optional E interaction, behind existing terminal,
# survivor, vehicle and trophy actions. No item is spent until completion.
func _aid_helper_available(actor:PlayerEntity)->bool:
	return _rescue_claim_eligible(actor) and actor.medkits>0 and not actor.is_healing and not actor.carrying_cargo and not actor.is_diving and not actor.is_stunned() and not actor.stratagem_input_active and not actor.stratagem_holding and not actor.operation_grenade_selected and actor.brush_clear_timer<=0. and not actor.is_fitting_backwear() and not is_instance_valid(actor.network_mech)


# Seated actors are intentionally invisible/locked, so only membership
# in the same live ordinary car can waive those two on-foot checks.
func _ordinary_jeep_for_rider(actor:PlayerEntity)->JeepM151:
	if not is_instance_valid(actor) or not actor.is_inside_tree() or actor.is_dead:return null
	var car:=JeepM151.nearest_for(actor)
	return car if is_instance_valid(car) and not car.medical_variant and actor in car.riders else null

func _cabin_stopped(car:JeepM151)->bool:
	return is_instance_valid(car) and not car.is_dead and not car.is_queued_for_deletion() and not car.medical_variant and car.velocity.length()<3. and absf(car._current_speed)<3.

func _cabin_aid_helper_available(actor:PlayerEntity,car:JeepM151)->bool:
	return _cabin_stopped(car) and is_instance_valid(actor) and actor in car.riders and not actor.is_dead and phase in ["station","extraction"] and not actor.map_open and not actor.airlift_active and not actor.jeep_eject_active and actor.medkits>0 and not actor.is_healing and not actor.carrying_cargo and not actor.is_diving and not actor.is_stunned() and not actor.stratagem_input_active and not actor.stratagem_holding and not actor.operation_grenade_selected and actor.brush_clear_timer<=0. and not actor.is_fitting_backwear() and not is_instance_valid(actor.network_mech)

func _aid_patient_needs(patient:PlayerEntity,car:JeepM151=null)->bool:
	if not is_instance_valid(patient) or patient.is_dead or patient.airlift_active or patient.jeep_eject_active or patient.is_healing:return false
	if is_instance_valid(car):
		if not _cabin_stopped(car) or not patient in car.riders:return false
	elif not patient.visible or patient.input_locked:return false
	return patient.health<patient.max_health-.01 or patient.is_burning() or patient.is_poisoned()

func _aid_participant_busy(actor:PlayerEntity)->bool:
	return _aid_sessions.values().any(func(record):return record.get("helper")==actor or record.get("target")==actor)

func _nearest_cabin_ally_patient(actor:PlayerEntity,car:JeepM151)->PlayerEntity:
	if not _cabin_aid_helper_available(actor,car) or actor.is_aiding_ally() or _aid_participant_busy(actor):return null
	var best:PlayerEntity
	var need:=-1.
	for patient in car.riders:
		if patient==actor or not _aid_patient_needs(patient,car) or patient.is_aiding_ally() or _aid_participant_busy(patient):continue
		# Prefer the lowest health fraction, with ongoing statuses breaking ties.
		var score:=1.-patient.health/maxf(1.,patient.max_health)+(.05 if patient.is_burning() or patient.is_poisoned() else 0.)
		if score>need:best=patient;need=score
	return best


func _aid_context_available(actor:PlayerEntity)->bool:
	if not _aid_helper_available(actor):return false
	if field_terminal_enabled() and not _nearest_field_terminal_offer(actor,50.).is_empty():return false
	if not _nearest_medical_search(actor,36.).is_empty() or not _nearest_archive_action(actor,54.,true).is_empty() or not _nearest_rescue_prepare(actor,34.,true).is_empty() or not _nearest_capture_prepare(actor,42.,true).is_empty() or not _nearest_dispatch_action(actor,42.,true).is_empty():return false
	if _medical_stock_eligible(actor) and not _nearest_medical_stock(actor,36.).is_empty():return false
	if not _nearest_rescue_target(actor).is_empty() or _escort_near_obstacle(actor):return false
	if phase=="extraction" and extraction_state=="idle" and _near_extraction_terminal(actor):return false
	if is_instance_valid(JeepM151.nearest_for(actor)) or is_instance_valid(FurryMech.nearest_for(actor)) or is_instance_valid(_nearest_trophy_for(actor)):return false
	return true


func _nearest_ally_patient(actor:PlayerEntity)->PlayerEntity:
	if players.size()<2 or not _aid_helper_available(actor) or actor.is_aiding_ally():return null
	var best:PlayerEntity
	var radius:=ALLY_AID_RADIUS
	for patient in players:
		if patient==actor or not _aid_patient_needs(patient) or patient.is_aiding_ally():continue
		if _aid_sessions.values().any(func(record):return record.get("target")==patient or record.get("target")==actor):continue
		var distance:=actor.global_position.distance_to(patient.global_position)
		if distance<radius:best=patient;radius=distance
	return best if is_instance_valid(best) and _aid_context_available(actor) else null


# One shared preparation charge, not a stacking per-player multiplier.
func record_coop_action(a:PlayerEntity,b:PlayerEntity,kind:String,unique:String="")->bool:
	if _is_lan_client() or _finished or not kind in COOP_KINDS or not is_instance_valid(a) or not is_instance_valid(b) or a==b or a.is_dead or b.is_dead or not a in players or not b in players:return false
	if not unique.is_empty():
		var key:=kind+":"+unique
		if _coop_unique.has(key):return false
		_coop_unique[key]=true
	coop_actions+=1;coop_action_counts[kind]=int(coop_action_counts.get(kind,0))+1
	return true

func grant_shared_focus(a:PlayerEntity,b:PlayerEntity,kind:String="",unique:String="")->bool:
	# Counting a completed transaction is independent of taking the booster.
	if not kind.is_empty():record_coop_action(a,b,kind,unique)
	if _is_lan_client() or not "shared_focus" in squad_support_ids or shared_focus_cooldown>0. or shared_focus_ready>0. or not is_instance_valid(a) or not is_instance_valid(b) or a==b or a.is_dead or b.is_dead:return false
	shared_focus_ready=20.;shared_focus_cooldown=32.
	_notify("ВЗАИМНАЯ ОРИЕНТИРОВКА · 20 С · СЛЕДУЮЩАЯ ПОМОЩЬ")
	return true


func take_shared_focus(a:PlayerEntity,b:PlayerEntity)->float:
	if _is_lan_client() or not "shared_focus" in squad_support_ids or shared_focus_ready<=0. or not is_instance_valid(a) or not is_instance_valid(b) or a==b or a.is_dead or b.is_dead:return 1.
	shared_focus_ready=0.
	_notify("ВЗАИМНАЯ ОРИЕНТИРОВКА · ПОМОЩЬ УСКОРЕНА")
	return .85


func _squad_ally_aid_duration()->float:
	var multiplier:=.8 if "medic" in squad_support_ids else 1.
	if "buddy_med" in squad_support_ids:multiplier*=.85
	return ALLY_AID_DURATION*maxf(.65,multiplier)

func _request_ally_aid(actor:PlayerEntity,in_cabin:bool=false)->bool:
	if _is_lan_client() or not is_instance_valid(actor) or actor.is_dead:return false
	var slot:=actor.player_index
	if _aid_sessions.has(slot):
		if _aid_sessions[slot].helper==actor and bool(_aid_sessions[slot].get("cabin",false))==in_cabin:_end_ally_aid(slot,false);return true
		return false
	var car:=_ordinary_jeep_for_rider(actor) if in_cabin else null
	var patient:=_nearest_cabin_ally_patient(actor,car) if in_cabin else _nearest_ally_patient(actor)
	if not is_instance_valid(patient):return false
	var duration:=_squad_ally_aid_duration()*take_shared_focus(actor,patient)
	_aid_sessions[slot]={"helper":actor,"target":patient,"remaining":duration,"duration":duration,"origin":actor.global_position,"health":actor.health,"cabin":in_cabin,"car":car}
	_update_ally_aid_pose(actor,patient,0.)
	if _is_lan_host():get_node("/root/NetworkManager").send_world_event("ally_aid_state",{"slot":slot,"patient":patient.player_index,"active":true,"duration":duration,"cabin":in_cabin})
	return true


func _update_ally_aid_pose(helper:PlayerEntity,patient:PlayerEntity,fraction:float)->void:
	if not is_instance_valid(helper) or not is_instance_valid(patient):return
	var direction:=helper.global_position.direction_to(patient.global_position)
	if direction.length_squared()<.01:direction=helper.facing_direction
	helper.set_meta("ally_aid_active",true);helper.set_meta("ally_aid_direction",direction);helper.set_meta("ally_aid_progress",clampf(fraction,0.,1.))


func _clear_ally_aid_pose(helper:PlayerEntity)->void:
	if not is_instance_valid(helper):return
	for key in ["ally_aid_active","ally_aid_direction","ally_aid_progress"]:
		if helper.has_meta(key):helper.remove_meta(key)


func _end_ally_aid(slot:int,complete:bool)->void:
	if not _aid_sessions.has(slot):return
	var record:Dictionary=_aid_sessions[slot]
	_aid_sessions.erase(slot)
	var helper:PlayerEntity=record.helper if is_instance_valid(record.helper) else null
	var patient:PlayerEntity=record.target if is_instance_valid(record.target) else null
	_clear_ally_aid_pose(helper)
	var cabin:bool=bool(record.get("cabin",false))
	var car:JeepM151=record.get("car") if is_instance_valid(record.get("car")) else null
	var valid_patient:=_aid_patient_needs(patient,car) and (not cabin or _cabin_aid_helper_available(helper,car))
	if not _is_lan_client() and complete and is_instance_valid(helper) and valid_patient and helper.medkits>0:
		helper.medkits-=1;helper.medkits_changed.emit(helper.medkits,PlayerEntity.MAX_MEDKITS)
		patient.health=patient.max_health
		patient.clear_status(DamageSystem.STATUS_BURN);patient.clear_status(DamageSystem.STATUS_POISON)
		patient.health_changed.emit(patient.health,patient.max_health)
		_notify("ПОЛЕВАЯ ПОМОЩЬ · %s → %s"%[helper.player_name,patient.player_name])
		grant_shared_focus(helper,patient,"aid")
	if _is_lan_host():get_node("/root/NetworkManager").send_world_event("ally_aid_state",{"slot":slot,"active":false})


func _apply_ally_aid_visual_event(data:Dictionary)->void:
	var slot:=int(data.get("slot",0))
	if not bool(data.get("active",false)):_end_ally_aid(slot,false);return
	var helper:=_get_player_by_index(slot)
	var patient:=_get_player_by_index(int(data.get("patient",0)))
	if not is_instance_valid(helper) or not is_instance_valid(patient) or helper==patient or _aid_sessions.has(slot):return
	# Existing reliable event carries presentation only. The client never
	# spends resources or modifies HP; normal snapshots show the result.
	var duration:=clampf(float(data.get("duration",_squad_ally_aid_duration())),.25,_squad_ally_aid_duration())
	_aid_sessions[slot]={"helper":helper,"target":patient,"remaining":duration,"duration":duration,"cabin":bool(data.get("cabin",false))}
	_update_ally_aid_pose(helper,patient,0.)


func _tick_ally_aid(delta:float)->void:
	for slot in _aid_sessions.keys():
		var rec:Dictionary=_aid_sessions[slot]
		var helper:PlayerEntity=rec.helper if is_instance_valid(rec.helper) else null
		var patient:PlayerEntity=rec.target if is_instance_valid(rec.target) else null
		if not is_instance_valid(helper) or not is_instance_valid(patient) or helper.is_dead or patient.is_dead:_end_ally_aid(int(slot),false);continue
		if not _is_lan_client():
			var valid:=false
			if bool(rec.get("cabin",false)):
				var car:JeepM151=rec.get("car") if is_instance_valid(rec.get("car")) else null
				valid=helper.is_aiding_ally() and _cabin_aid_helper_available(helper,car) and _aid_patient_needs(patient,car) and helper.global_position.distance_to(Vector2(rec.origin))<=13. and helper.health>=float(rec.health)-.01
			else:
				valid=helper.is_aiding_ally() and _aid_helper_available(helper) and _aid_patient_needs(patient) and helper.global_position.distance_to(patient.global_position)<=ALLY_AID_RADIUS+5. and helper.global_position.distance_to(Vector2(rec.origin))<=13. and helper.health>=float(rec.health)-.01
			if not valid:_end_ally_aid(int(slot),false);continue
		rec.remaining=maxf(0.,float(rec.remaining)-delta)
		_update_ally_aid_pose(helper,patient,1.-float(rec.remaining)/float(rec.get("duration",ALLY_AID_DURATION)))
		if rec.remaining<=0.:_end_ally_aid(int(slot),not _is_lan_client())


func _update_ally_aid_prompt(actor:PlayerEntity)->void:
	if is_instance_valid(_aid_prompt):_aid_prompt.hide()
	var car:=_ordinary_jeep_for_rider(actor)
	if is_instance_valid(car):
		if not _cabin_stopped(car) or actor.map_open:return
		for rec in _aid_sessions.values():
			if bool(rec.get("cabin",false)) and (rec.helper==actor or rec.target==actor):
				var caption:="ПОМОЩЬ В САЛОНЕ · %d%%"%roundi(100.*(1.-float(rec.remaining)/float(rec.get("duration",ALLY_AID_DURATION))))
				if rec.helper==actor:caption+=" · ALT+E ОТМЕНА"
				_show_ally_aid_prompt(caption,car.global_position+Vector2(0,-110.))
				return
		var candidate:=_nearest_cabin_ally_patient(actor,car)
		if is_instance_valid(candidate):_show_ally_aid_prompt("[ALT+E] ПОМОЧЬ · 1 АПТЕЧКА",car.global_position+Vector2(0,-110.))
		return
	if is_instance_valid(_shared_supply_near(actor)):return
	if is_instance_valid(field_signal_mists) and not field_signal_mists.action_for(actor).is_empty():return
	if is_instance_valid(field_crossings) and not field_crossings.action_for(actor).is_empty():return
	if is_instance_valid(field_relays) and not field_relays.action_for(actor).is_empty():return
	if is_instance_valid(field_stretchers) and not field_stretchers.action_for(actor).is_empty():return
	if is_instance_valid(field_devices) and not field_devices.action_for(actor).is_empty():return
	if is_instance_valid(field_packs) and is_instance_valid(actor):
		var pack_action:Dictionary=field_packs.action_for(actor)
		if not pack_action.is_empty() and str(pack_action.action)!="none":return
	if not _rescue_claim_eligible(actor):return
	var patient:PlayerEntity
	var caption:=""
	for rec in _aid_sessions.values():
		if rec.helper==actor or rec.target==actor:
			patient=rec.target
			caption="ПОМОЩЬ · %d%%"%roundi(100.*(1.-float(rec.remaining)/float(rec.get("duration",ALLY_AID_DURATION))))
			if rec.helper==actor:caption+=" · E ОТМЕНА"
			break
	if not is_instance_valid(patient):
		patient=_nearest_ally_patient(actor)
		if not is_instance_valid(patient):return
		caption="[E] ПОМОЧЬ · 1 АПТЕЧКА"
	_show_ally_aid_prompt(caption,patient.global_position+Vector2(0,-65.))

func _show_ally_aid_prompt(caption:String,anchor:Vector2)->void:
	if not is_instance_valid(_aid_prompt):
		_aid_prompt=Label.new();_aid_prompt.name="AllyAidPrompt";_aid_prompt.z_index=9
		_aid_prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE;_aid_prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		_aid_prompt.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
		_aid_prompt.add_theme_font_size_override("font_size",12);_aid_prompt.add_theme_color_override("font_color",Color("#b8d4a0"))
		_aid_prompt.add_theme_color_override("font_outline_color",Color("#141b11"));_aid_prompt.add_theme_constant_override("outline_size",4)
		add_child(_aid_prompt)
	_aid_prompt.text=caption;_aid_prompt.size=Vector2(230.,22.)
	_aid_prompt.global_position=anchor+Vector2(-115.,0.);_aid_prompt.show()


func _nearest_rescue_target(actor:PlayerEntity)->Dictionary:
	if not _rescue_claim_eligible(actor):return {}
	var nearest:Dictionary={};var best:=45.0
	if _is_lan_client():
		for node in _get_network_props():
			if not is_instance_valid(node) or not node is Node2D or not node.visible or node.is_queued_for_deletion() or node.get_meta("mission_prop_kind","")!="prisoner":continue
			if int(node.get_meta("rescue_owner_slot",0))>0:continue
			var distance:=actor.global_position.distance_to(node.global_position)
			if distance<best:nearest={"node":node};best=distance
	else:
		for task in objectives:
			if task.mode!="rescue" or task.done or task.failed or not bool(task.state.get("cage_opened",false)):continue
			for record in task.state.get("prisoners",[]):
				if bool(record.get("dead",false)) or bool(record.get("rescued",false)) or is_instance_valid(rescue_owner(int(record.get("owner",0)),int(record.get("owner_instance",0)))):continue
				var candidate:Variant=record.get("node")
				if not is_instance_valid(candidate) or not candidate is Node2D:continue
				var n:=candidate as Node2D
				if n.is_queued_for_deletion():continue
				var distance:=actor.global_position.distance_to(n.global_position)
				if distance<best:nearest={"record":record,"node":n,"task":task};best=distance
	for job in side_jobs:
		if job.get_script()!=SIDE_MIA or not job.claimable(actor):continue
		var distance:=actor.global_position.distance_to(job.scout.global_position)
		if distance<best:nearest={"job":job};best=distance
	return nearest

# Local route advice for the actual civilian rescue state. Once the cage
# opens, do not send an operative to extraction while the people are still
# waiting. A separated escort with its own follower can go to reception;
# an unassigned player is guided to a waiting survivor.
func rescue_guidance(task:MissionObjective,actor:PlayerEntity)->Dictionary:
	if task==null or task.mode!="rescue" or task.done or task.failed:return {}
	var offer:=_navigation_terminal_offer(task,actor)
	if str(offer.get("key","")) in ["rescue_receipt","rescue_manifest"]:
		return {"target":Vector2(offer.pos),"title":"Спасение · приёмка","waiting":[],"following":[],"owned":[],"receipt":true}
	if not bool(task.state.get("started",false)):return {}
	if task.stage==0 and field_terminal_enabled():
		var prep:=_rescue_prepare_options(task)
		if not prep.is_empty():
			var observer:=actor.global_position if is_instance_valid(actor) else task.zone
			prep.sort_custom(func(a,b):return Vector2(a.pos).distance_squared_to(observer)<Vector2(b.pos).distance_squared_to(observer))
			return {"target":Vector2(prep[0].pos),"title":"Спасение · "+("журнал" if (int(prep[0].token)&1)==0 else "отметка"),"waiting":[],"following":[],"owned":[],"receipt":false}
	var waiting:Array[Node2D]=[]
	var followed:Array[Node2D]=[]
	var owned:Array[Node2D]=[]
	if _is_lan_client():
		for node in _get_network_props():
			if not is_instance_valid(node) or not node is Node2D or node.is_queued_for_deletion():continue
			if node.get_meta("mission_prop_kind","")!="prisoner" or int(node.get_meta("mission_prop_objective",-1))!=task.index:continue
			var owner_slot:=int(node.get_meta("rescue_owner_slot",0))
			if owner_slot<=0:waiting.append(node)
			else:
				followed.append(node)
				if is_instance_valid(actor) and actor.player_index==owner_slot:owned.append(node)
	else:
		if not bool(task.state.get("cage_opened",false)):return {}
		for record in task.state.get("prisoners",[]):
			if bool(record.get("rescued",false)) or bool(record.get("dead",false)):continue
			var node:Variant=record.get("node")
			if not is_instance_valid(node) or not node is Node2D or node.is_queued_for_deletion():continue
			var owner:=rescue_owner(int(record.get("owner",0)),int(record.get("owner_instance",0)))
			if not is_instance_valid(owner):waiting.append(node)
			else:
				followed.append(node)
				if owner==actor:owned.append(node)
	var receipt:=bool(task.state.get("rescue_receipt_pending",false))
	if _is_lan_client() and waiting.is_empty() and followed.is_empty() and not receipt:return {}
	var point:=actor.global_position if is_instance_valid(actor) else task.zone
	waiting.sort_custom(func(a,b):return a.global_position.distance_squared_to(point)<b.global_position.distance_squared_to(point))
	# Gather everyone when alone or still near the cage. Two separated
	# players can independently lead their assigned civilians instead.
	var gather:=not waiting.is_empty() and (owned.is_empty() or get_alive_players().size()<=1 or point.distance_to(waiting[0].global_position)<160.)
	var target:Vector2=waiting[0].global_position if gather else extract_pos
	var title:="Спасение · выживший" if gather else ("Спасение · приёмка" if receipt else "Спасение · площадка")
	return {"target":target,"title":title,"waiting":waiting,"following":followed,"owned":owned,"receipt":receipt}

func _update_rescue_prompt(actor:PlayerEntity)->void:
	if is_instance_valid(_rescue_prompt):_rescue_prompt.hide()
	if not _rescue_claim_eligible(actor) or (is_instance_valid(_field_terminal) and _field_terminal.visible):return
	var target:=Vector2.ZERO
	var caption:=""
	# E's real priority is shared with the existing claim resolver,
	# including the optional search-for-a-survivor job.
	var claim:=_nearest_rescue_target(actor)
	if claim.is_empty() and is_instance_valid(field_signal_mists) and not field_signal_mists.action_for(actor).is_empty():return
	if claim.is_empty() and is_instance_valid(field_crossings) and not field_crossings.action_for(actor).is_empty():return
	if claim.is_empty() and is_instance_valid(field_relays) and not field_relays.action_for(actor).is_empty():return
	if claim.is_empty() and is_instance_valid(field_stretchers) and not field_stretchers.action_for(actor).is_empty():return
	if not claim.is_empty():
		var node:Node2D=claim.job.scout if claim.has("job") else claim.node
		if is_instance_valid(node):target=node.global_position;caption="[E] ВЕСТИ ЗА СОБОЙ"
	elif phase=="station":
		for task in objectives:
			if task.mode!="rescue" or task.done or task.failed or not bool(task.state.get("started",false)):continue
			var guidance:=rescue_guidance(task,actor)
			if not guidance.is_empty():
				var waiting:Array=guidance.waiting
				if not waiting.is_empty() and actor.global_position.distance_to(waiting[0].global_position)<155.:
					target=waiting[0].global_position;caption="ВЫЖИВШИЙ · ПОДОЙДИТЕ"
				elif not guidance.owned.is_empty():
					var owned:Node2D=guidance.owned[0]
					if actor.global_position.distance_to(owned.global_position)<155.:
						target=owned.global_position;caption="ИДЁТ ЗА ВАМИ"
				if not caption.is_empty():break
			elif not _is_lan_client() and task.stage>=task.route.size() and not bool(task.state.get("cage_opened",false)) and actor.global_position.distance_to(task.zone)<125.:
				target=task.zone;caption="ОТКРЫТИЕ · %d%%"%roundi(clampf(float(task.state.get("open_progress",0.)),0.,1.)*100.) if actor.global_position.distance_to(task.zone)<43. else "ПОДОЙДИТЕ К КЛЕТКЕ"
				break
	if caption.is_empty():return
	if not is_instance_valid(_rescue_prompt):_rescue_prompt=_make_field_action_prompt("RescueActionPrompt")
	_place_field_action_prompt(_rescue_prompt,caption,target,-57.)

func _claim_nearest_rescue(actor:PlayerEntity)->bool:
	if _is_lan_client():return false
	var chosen:=_nearest_rescue_target(actor)
	if chosen.is_empty():return false
	if chosen.has("job"):
		var claimed:bool=chosen.job.claim(actor)
		if claimed:_emit_mission_cue("progress",actor.global_position)
		return claimed
	var record:Dictionary=chosen.record
	record["owner"]=actor.player_index;record["owner_instance"]=actor.get_instance_id();record["nav_refresh"]=0.
	record["follow_speed"]=0.;record["running"]=false
	var node:Node2D=chosen.node;node.set_meta("rescue_owner_slot",actor.player_index);node.set_meta("rescue_running",false)
	notify_objective_message(chosen.task,"ВЫЖИВШИЙ ПОД СОПРОВОЖДЕНИЕМ")
	return true

# Ordinary visual travel uses the confirmed escort locomotion. The
# existing terrain navigation is unchanged; the follower cannot snap
# through a wall or run when the responsible operative is unavailable.
func rescue_follow_owner(record:Dictionary,from:Vector2,owner:PlayerEntity,delta:float,target:Vector2,stop_range:float,subject:Node2D=null)->Vector2:
	if is_instance_valid(field_medical_transport) and is_instance_valid(owner) and is_instance_valid(subject) and subject.has_meta("medical_transport_car"):
		var carried:Vector2=field_medical_transport.transport_position(subject,owner)
		if carried.is_finite():record["running"]=false;record["follow_speed"]=0.;return carried
	if not is_instance_valid(owner) or owner.input_locked or owner.airlift_active or owner.is_dead:
		record["running"]=false;record["follow_speed"]=0.;record["nav_refresh"]=0.;return from
	var distance:=from.distance_to(target)
	var run:bool=owner.is_sprinting and owner.velocity.length()>125.
	var desired:=clampf(owner.velocity.length(),145.,195.) if run else 110.
	var accel:=360.
	if is_instance_valid(field_stretchers):
		var cart_motion:Dictionary=field_stretchers.motion(subject,owner)
		if not cart_motion.is_empty():desired=float(cart_motion.speed);accel=float(cart_motion.acceleration);run=false
	if distance<=stop_range+1.:
		record["follow_speed"]=move_toward(float(record.get("follow_speed",0.)),0.,360.*delta)
		record["running"]=false;record["nav_refresh"]=0.;return from
	var speed:=move_toward(float(record.get("follow_speed",0.)),desired,accel*delta)
	record["follow_speed"]=speed
	var result:=rescue_follow_step(record,from,target,delta,speed,stop_range)
	record["running"]=run and result.distance_to(from)>delta*115.
	return result

func rescue_follow_step(record:Dictionary,from:Vector2,target:Vector2,delta:float,speed:float=110.,stop_range:float=0.)->Vector2:
	var timer:=float(record.get("nav_refresh",0.0))-delta
	var path:PackedVector2Array=record.get("nav_path",PackedVector2Array())
	var last_target:Vector2=record.get("nav_goal",Vector2.INF)
	if timer<=0.0 or path.is_empty() or last_target.distance_to(target)>70.0:
		path=PackedVector2Array()
		# A short, completely dry walkable segment needs no mesh detour.
		# Sample it before use; each actual walking step is still checked below.
		var prefer_direct:bool=bool(record.get("prefer_direct",false))
		var distance_to_goal:=from.distance_to(target)
		if prefer_direct and distance_to_goal<=260.:
			var samples:=maxi(1,ceili(distance_to_goal/8.))
			var direct:=true
			for j in samples+1:
				if not rescue_point_walkable(from.lerp(target,float(j)/samples)):direct=false;break
			if direct:path=PackedVector2Array([from,target])
		if path.is_empty() and is_instance_valid(current_room) and is_instance_valid(current_room.nav_region):
			var nav:=current_room.nav_region.get_navigation_map()
			if NavigationServer2D.map_get_iteration_id(nav)>0:
				path=NavigationServer2D.map_get_path(nav,from,target,prefer_direct)
		record["nav_path"]=path
		record["nav_index"]=1 if path.size()>1 else 0
		record["nav_goal"]=target
		timer=.55
	record["nav_refresh"]=timer
	if path.size()<2:
		return from
	var idx:=int(record.get("nav_index",1))
	var remaining:=minf(maxf(0.,speed)*delta,maxf(0.,from.distance_to(target)-stop_range))
	var pos:=from
	while remaining>0.0 and idx<path.size():
		var offset:=path[idx]-pos
		var distance:=offset.length()
		if distance<2.0:
			idx+=1
			continue
		var step:=minf(minf(remaining,distance),12.0)
		var next:=pos+offset/distance*step
		if not rescue_point_walkable(next):
			record["nav_refresh"]=0.0
			break
		pos=next
		remaining-=step
		if step>=distance-.01:
			idx+=1
	record["nav_index"]=idx
	return pos

func _update_rescue_visuals()->void:
	if not _active_obj_modes.has("rescue"):
		return
	for node in _get_network_props():
		if not is_instance_valid(node) or node.get_meta("mission_prop_kind","")!="cage":
			continue
		var art:=node.get_node_or_null("RescueGateVisual")
		var gate:=node.get_node_or_null("Gate") as Sprite2D
		var bar:=node.get_node_or_null("CageProgress") as ColorRect
		if is_instance_valid(art) and is_instance_valid(gate):
			var progress:=1.0 if gate.texture.resource_path.ends_with("open_gate.svg") else (clampf(bar.size.x/54.0,0.0,1.0) if is_instance_valid(bar) and bar.visible else 0.0)
			art.configure(progress)


func _update_search_visuals()->void:
	if not _active_obj_modes.has("search"):
		return
	var records:Array=mission_state.get("tasks",[])
	var client:=_is_lan_client()
	for i in objectives.size():
		var obj:=objectives[i]
		if obj.mode!="search" or not is_instance_valid(obj.station_prop):
			continue
		var art:=obj.station_prop.get_node_or_null("SearchBeaconVisual")
		if not is_instance_valid(art):
			art=SEARCH_BEACON_VISUAL.new()
			art.name="SearchBeaconVisual"
			obj.station_prop.add_child(art)
		var ratio:=obj.progress_ratio()
		if client:
			if i>=records.size() or records[i].size()!=5:
				continue
			ratio=float(records[i][1])
		art.configure(clampf((ratio-.30)/.65,0.,1.),bool(obj.state.get("started",false)) and not obj.done and not obj.failed)


# Presentation flags are separate from translated strings, so peers see
# the exact same powered, paused and packet-confirmation UI states.
func _update_upload_visuals()->void:
	if not _active_obj_modes.has("upload"):
		return
	var client:=_is_lan_client()
	var records:Array=mission_state.get("tasks",[])
	var flags:PackedByteArray=mission_state.get("upload_visual",PackedByteArray())
	for i in objectives.size():
		var obj:=objectives[i]
		if obj.mode!="upload" or not is_instance_valid(obj.station_prop):continue
		var art:=obj.station_prop.get_node_or_null("UploadTerminalVisual")
		if not is_instance_valid(art):
			art=UPLOAD_TERMINAL_VISUAL.new()
			art.name="UploadTerminalVisual"
			obj.station_prop.add_child(art)
		var ratio:=obj.progress_ratio()
		var value:=int(bool(obj.state.get("online",false)))|(int(bool(obj.state.get("jammed",false)))<<1)|(int(float(obj.state.get("ack_delay",0.0))>0.0)<<2)
		if client:
			if i>=records.size() or records[i].size()!=5:continue
			ratio=float(records[i][1])
			value=0
			for k in range(0,flags.size()-1,2):
				if int(flags[k])==i:
					value=int(flags[k+1]);break
		art.configure(ratio>=1.0/3.0-0.0001,clampf(ratio*3.0-2.0,0.0,1.0),bool(value&1) and not obj.done,bool(value&2) and not obj.done,bool(value&4) and not obj.done)


func archive_relay_reachable(origin:Vector2,destination:Vector2)->bool:
	if not rescue_point_walkable(destination):return false
	var nav:=current_room.nav_region.get_navigation_map()
	var path:=NavigationServer2D.map_get_path(nav,origin,destination,false)
	return path.size()>=2 and path[-1].distance_to(destination)<2.0


func attach_support_visual(sprite:Sprite2D)->void:
	if not is_instance_valid(sprite) or sprite.has_node("SupportReadinessVisual"):return
	var visual:=SUPPORT_READINESS_VISUAL.new()
	visual.name="SupportReadinessVisual"
	sprite.add_child(visual)


func attach_dispatch_visual(sprite:Sprite2D)->void:
	if not is_instance_valid(sprite) or sprite.has_node("DispatchDeskVisual"):return
	var visual:=DISPATCH_DESK_VISUAL.new()
	visual.name="DispatchDeskVisual"
	sprite.add_child(visual)


func attach_archive_seal(sprite:Sprite2D)->void:
	if not is_instance_valid(sprite) or sprite.has_node("ArchiveSealVisual"):return
	var visual:=ARCHIVE_SEAL_VISUAL.new()
	visual.name="ArchiveSealVisual"
	sprite.add_child(visual)


func attach_route_marker(sprite:Sprite2D)->void:
	if not is_instance_valid(sprite) or sprite.has_node("RouteMarkerVisual"):return
	var visual:=ROUTE_MARKER_VISUAL.new()
	visual.name="RouteMarkerVisual"
	sprite.add_child(visual)


func attach_training_visual(sprite:Sprite2D)->void:
	if not is_instance_valid(sprite) or sprite.has_node("TrainingBoardVisual"):return
	var visual:=TRAINING_BOARD_VISUAL.new()
	visual.name="TrainingBoardVisual"
	sprite.add_child(visual)


func attach_sector_signal(sprite:Sprite2D)->void:
	if not is_instance_valid(sprite) or sprite.has_node("SectorSignalVisual"):return
	var visual:=SECTOR_SIGNAL_VISUAL.new()
	visual.name="SectorSignalVisual"
	sprite.add_child(visual)


func _update_plane_wreck_visuals()->void:
	if not _active_obj_modes.has("blackbox_hack"):
		return
	var client:=_is_lan_client()
	var records:Array=mission_state.get("tasks",[])
	var flags:PackedByteArray=mission_state.get("blackbox_visual",PackedByteArray())
	for i in objectives.size():
		var obj:=objectives[i]
		if obj.mode!="blackbox_hack" or not is_instance_valid(obj.station_prop):continue
		var art:=obj.station_prop.get_node_or_null("PlaneWreckVisual")
		if not is_instance_valid(art):continue
		var fraction:=float(obj.state.get("progress",0.0))
		var value:=int(obj.stage>0)|(int(bool(obj.state.get("reading",false)))<<1)|(int(bool(obj.state.get("data_retrieved",false)))<<2)
		if client:
			if i>=records.size() or records[i].size()!=5:continue
			fraction=clampf((float(records[i][1])*3.0-2.0)/.8,0.0,1.0)
			value=0
			for k in range(0,flags.size()-1,2):
				if int(flags[k])==i:
					value=int(flags[k+1]);break
		art.configure(bool(value&1),fraction,bool(value&2) and not obj.done and not obj.failed,bool(value&4))


func _archive_role_label(task_idx:int,entry:int)->String:
	var records:=MissionObjective.CHRONICLE.records(mission_seed,task_idx)
	return MissionObjective.CHRONICLE.ENTRIES[int(records[entry])][0]

func _archive_role_records()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if phase!="station":return result
	if _is_lan_client():
		var packet:PackedByteArray=mission_state.get("apr",PackedByteArray())
		for off in range(0,packet.size()-6,7):
			var entry:=int(packet[off+1])
			if entry>=3:continue
			result.append({"task":int(packet[off]),"entry":entry,"pos":Vector2(packet.decode_u16(off+2),packet.decode_u16(off+4))*.25,"progress":float(packet[off+6])/255.})
		return result
	for task in objectives:
		if task.mode!="boss" or task.stage!=2 or task.done or task.failed or not bool(task.state.get("started",false)):continue
		var points:Array=task.state.get("archive_points",[])
		var times:Array=task.state.get("archive_times",[])
		var per:=float(task.route[task.stage][3])/3.
		for i in mini(points.size(),times.size()):
			result.append({"task":task.index,"entry":i,"pos":points[i],"progress":clampf(float(times[i])/per,0.,1.)})
	return result

func _pack_archive_roles()->PackedByteArray:
	var packet:=PackedByteArray()
	for record in _archive_role_records():
		var pos:Vector2=record.pos
		var off:=packet.size();packet.resize(off+7)
		packet[off]=int(record.task);packet[off+1]=int(record.entry)
		packet.encode_u16(off+2,roundi(pos.x*4.));packet.encode_u16(off+4,roundi(pos.y*4.))
		# Never present a fractional record as already complete.
		packet[off+6]=255 if float(record.progress)>=1. else clampi(roundi(float(record.progress)*255.),0,254)
	return packet

func _capture_role_pins()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if phase!="station":return result
	if _is_lan_client():
		var packet:PackedByteArray=mission_state.get("cpr",PackedByteArray())
		for i in range(0,packet.size()-4,5):
			var role:=int(packet[i])
			var pos:=Vector2(packet.decode_u16(i+1),packet.decode_u16(i+3))*.25
			result.append({"role":role,"pos":pos})
		return result
	for task in objectives:
		if task.mode!="flag" or task.stage>=2 or task.done or task.failed or not bool(task.state.get("started",false)):continue
		if not bool(task.state.get("capture_site_ready",false)):
			result.append({"role":0,"pos":task.state.get("capture_site",task.checkpoint)})
		if not bool(task.state.get("capture_delivered",false)):
			var point:=task.dropoff
			for item in task.cargo:
				if not is_instance_valid(item.carrier):point=item.box.global_position;break
			result.append({"role":1,"pos":point})
	return result

func _publish_mission_state(obj: MissionObjective) -> void:
	var roles:=PackedByteArray()
	for record in _capture_role_pins():
		var pos:Vector2=record.pos
		var off:=roles.size();roles.resize(off+5);roles[off]=int(record.role)
		roles.encode_u16(off+1,roundi(pos.x*4.));roles.encode_u16(off+3,roundi(pos.y*4.))
	if roles.is_empty():mission_state.erase("cpr")
	else:mission_state["cpr"]=roles
	var optional_packet:=PackedByteArray()
	for job in side_jobs:optional_packet.append_array(job.pack())
	if optional_packet.is_empty():mission_state.erase("opt")
	else:mission_state["opt"]=optional_packet
	var blackbox_visual:=PackedByteArray()
	for i in objectives.size():
		var task:=objectives[i]
		if task.mode!="blackbox_hack":continue
		var flags:=int(task.stage>0)|(int(bool(task.state.get("reading",false)))<<1)|(int(bool(task.state.get("data_retrieved",false)))<<2)
		blackbox_visual.append(i);blackbox_visual.append(flags)
	if blackbox_visual.is_empty():mission_state.erase("blackbox_visual")
	else:mission_state["blackbox_visual"]=blackbox_visual
	var upload_visual:=PackedByteArray()
	for i in objectives.size():
		var task:=objectives[i]
		if task.mode!="upload":continue
		var flags:=int(bool(task.state.get("online",false)))|(int(bool(task.state.get("jammed",false)))<<1)|(int(float(task.state.get("ack_delay",0.0))>0.0)<<2)
		upload_visual.append(i);upload_visual.append(flags)
	if upload_visual.is_empty():mission_state.erase("upload_visual")
	else:mission_state["upload_visual"]=upload_visual
	mission_state["phase"] = phase
	mission_state["station"] = station_index
	mission_state["status"] = obj.status_text() if obj != null else ""
	mission_state["progress"] = obj.progress_ratio() if obj != null else 0.0
	# Catalogue IDs, not translated names, are authoritative. Both optional
	# masks disappear as soon as the last relevant station becomes dormant.
	var modifier_mask := 0
	for i in MissionModifiers.MODIFIERS.size():
		if _active_modifier_ids.has(str(MissionModifiers.MODIFIERS[i].id)):
			modifier_mask |= 1 << i
	if modifier_mask != 0:mission_state["modifier_mask"] = modifier_mask
	else:mission_state.erase("modifier_mask")
	var fog_mask := _station_fog_mask()
	if fog_mask != 0:mission_state["fog_mask"] = fog_mask
	else:mission_state.erase("fog_mask")
	mission_state["done"] = obj.is_done() if obj != null else false
	mission_state["op_time"] = operation_time_remaining
	mission_state["day_elapsed"] = _day_elapsed
	mission_state["recall"] = command_recall_triggered
	mission_state["extract_state"] = extraction_state
	mission_state["extract_timer"] = extraction_timer
	if phase=="extraction" and is_instance_valid(_heli):mission_state["heli_pos"]=_heli.position
	else:mission_state.erase("heli_pos")
	mission_state["reinforcements_left"] = reinforcements_left
	mission_state["reinforcements_max"] = reinforcements_max
	mission_state["reserve_eta"]=reinforcements_regen_remaining
	# A station index is a focus, not a sequential completion counter.
	# Each task owns its lifecycle, exact progress, localized status and map pin.
	var tasks: Array = []
	for i in objectives.size():
		var task := objectives[i]
		var started := bool(task.state.get("started", false))
		var flags := int(task.done) | (int(started) << 1) | (int(task.failed) << 2)
		var pin := _objective_map_data(i, task)
		tasks.append([flags, task.progress_ratio(), _objective_row_status(i, task), pin.pos, pin.mod_badges])
	mission_state["tasks"] = tasks
	mission_state["active_desc"] = _active_objective_description()
	mission_state["display_timer"]=_task_display_timer(obj)
	var rings := PackedFloat32Array()
	for ring in _collect_objective_rings():
		rings.append_array(PackedFloat32Array([ring.x, ring.y, ring.z, ring.w]))
	mission_state["rings"] = rings


## The state of the run arrived from the host: the client shows it instead of
## running the task on its own.
func _on_mission_state_received(state: Dictionary) -> void:
	if _is_lan_host():
		return
	# Missing field is the old host presentation (all known). Modern hosts
	# always include the full mask while there are optional districts.
	if not side_jobs.is_empty():_apply_side_intel_mask(int(state.get("si",(1<<side_jobs.size())-1)))
	var optional_packet:PackedByteArray=state.get("opt",PackedByteArray())
	var expected_size:=0
	for job in side_jobs:expected_size+=int(job.wire_size())
	if optional_packet.size()==expected_size:
		var offset:=0
		for job in side_jobs:
			var next:int=offset+int(job.wire_size())
			job.unpack(optional_packet.slice(offset,next));offset=next
		if state.has("ftb"):_apply_side_terminal_mask(int(state.ftb))
		_apply_side_rows()
	_apply_confirmed_pings(state.get("pg",PackedFloat32Array()))
	_apply_radio_requests(state.get("rq",PackedFloat32Array()))
	if is_instance_valid(field_signal_mists):field_signal_mists.apply_state(state.get("fsm",PackedFloat32Array()))
	if is_instance_valid(field_crossings):field_crossings.apply_state(state.get("fcr",PackedFloat32Array()),state.get("fcs",PackedFloat32Array()))
	if is_instance_valid(field_relays):field_relays.apply_state(state.get("fre",PackedFloat32Array()),state.get("frs",PackedFloat32Array()))
	if is_instance_valid(field_stretchers):field_stretchers.apply_state(state.get("scart",PackedFloat32Array()))
	if is_instance_valid(field_devices):field_devices.apply_state(state.get("fd",PackedFloat32Array()))
	if is_instance_valid(field_packs):field_packs.apply_state(state.get("fp",PackedFloat32Array()),state.get("fa",PackedFloat32Array()),state.get("fr",PackedFloat32Array()),state.get("fs",PackedFloat32Array()),state.get("fm",PackedFloat32Array()),state.get("fsc",PackedInt32Array()))
	_apply_reinforcement_flight(state.get("rl",PackedByteArray()))
	# A reliable admission can be followed by a snapshot after the flight
	# has already ended. Do not leave an already alive new replica hidden
	# merely because presentation packets were dropped.
	for p in players:
		if is_instance_valid(p) and p.has_meta("late_join_arrival_pending") and not p.is_dead:
			p.finish_airlift()
			p.remove_meta("late_join_arrival_pending")
	var st := int(state.get("station", -1))
	var stations_list: Array = plan.get("stations", [])
	var total := stations_list.size()
	if st >= 0 and st < total and st != station_index:
		station_index = st
	if state.has("phase"):
		var previous_phase:=phase
		phase = str(state.get("phase", phase))
		if phase=="landing" and state.get("intro") is PackedByteArray and state.intro.size()==19:
			_start_intro()
			var packet:PackedByteArray=state.intro
			_intro_host_time=float(packet.decode_u16(0))*.01;_intro_host_mask=int(packet[2])
			_intro_elapsed=maxf(_intro_elapsed,_intro_host_time-.06)
			for slot in _intro_slots:
				var pos:=Vector2(packet.decode_u16(3+(slot-1)*4),packet.decode_u16(5+(slot-1)*4))*.25
				if pos!=Vector2.ZERO:_intro_spots[slot]=pos
		elif previous_phase=="landing" and phase!="landing":_end_intro()
	if state.has("day_elapsed"):
		var received:=DayNightCycle.phase(float(state["day_elapsed"]))
		var first:=not _day_host_phase_seen
		_day_host_phase_seen=true
		if first or absf(DayNightCycle.difference(received,_day_elapsed))>DayNightCycle.HOST_PHASE_TOLERANCE:
			_day_elapsed=received
			if is_instance_valid(current_room) and current_room.has_method("set_day_night"):
				current_room.set_day_night(_day_elapsed,first)
	if state.has("op_time"):
		operation_time_remaining = float(state.get("op_time", operation_time_remaining))
	if state.has("recall"):
		command_recall_triggered = bool(state.get("recall", command_recall_triggered))
	if state.has("extract_state"):
		extraction_state = str(state.get("extract_state", extraction_state))
	if state.has("extract_timer"):
		extraction_timer = float(state.get("extract_timer", extraction_timer))
	_apply_reserve_snapshot(int(state.get("rx",0)))
	if state.has("reinforcements_left"):
		reinforcements_left = int(state.get("reinforcements_left", reinforcements_left))
	if state.has("reinforcements_max"):
		reinforcements_max = int(state.get("reinforcements_max", reinforcements_max))
	reinforcements_regen_remaining=float(state.get("reserve_eta",0.))
	if _hud and is_instance_valid(_hud) and _hud.has_method("set_reinforcements"):
		_hud.set_reinforcements(reinforcements_left,reinforcements_max,reinforcements_regen_remaining)
	var modifier_mask := int(state.get("modifier_mask", 0))
	_active_modifier_ids.clear()
	_active_modifiers.clear()
	for i in MissionModifiers.MODIFIERS.size():
		if modifier_mask & (1 << i):
			var mod: Dictionary = MissionModifiers.MODIFIERS[i]
			_active_modifier_ids.append(str(mod.id))
			_active_modifiers.append(str(mod.title))
	_sync_atmosphere_rain()
	_apply_station_fog_mask(int(state.get("fog_mask", 0)))
	if is_instance_valid(_hud):
		_hud.set_comms_jammed(is_modifier_active("comms_intercept"))
	# The client owns presentation only. Completion flags are copied from the
	# host's snapshot; the local task scripts never execute their game logic.
	var tasks: Array = state.get("tasks", [])
	for i in mini(tasks.size(), objectives.size()):
		var task := objectives[i]
		var record: Array = tasks[i]
		if record.size() != 5:
			continue
		var flags := int(record[0])
		task.done = bool(flags & 1)
		task.state["started"] = bool(flags & 2)
		task.failed = bool(flags & 4)
		# The persistent map badges are also a fallback if the one-shot
		# presentation event arrived before the mission HUD was ready.
		var revealed_mods: Array = []
		for mod in MissionModifiers.MODIFIERS:
			if record[4].has(str(mod.badge)):
				revealed_mods.append(mod)
		_show_confirmed_modifier_reveal(i, revealed_mods)
		_apply_objective_row(i, task, str(record[2]), float(record[1]))
	if not _hud or not is_instance_valid(_hud):
		return
	_hud.set_active_desc(str(state.get("active_desc", "")))
	_hud.set_timer(float(state.get("display_timer",-1.)))


func _show_confirmed_modifier_reveal(index: int, mods: Array) -> void:
	if not _is_lan_client() or index < 0 or index >= objectives.size() or mods.is_empty():
		return
	if _seen_modifier_reveals.has(index) or not is_instance_valid(_hud):
		return
	_seen_modifier_reveals[index] = true
	_hud.show_modifier_banner(mods)


func _sync_atmosphere_rain() -> void:
	if not is_instance_valid(current_room) or not current_room.has_method("set_rain_enabled"):
		return
	var rain_on := str(plan.get("weather", "")) == "rain"
	for m in _active_modifiers:
		var low := m.to_lower()
		if low.contains("rain") or low.contains("monsoon") or low.contains("дожд") or low.contains("ливень"):
			rain_on = true
			break
	current_room.set_rain_enabled(rain_on)


func _objective_row_status(i: int, obj: MissionObjective) -> String:
	if obj.done:
		if obj.mode=="rescue" and bool(obj.state.get("rescue_partial",false)):
			return "Спасено %d/%d"%[int(obj.state.get("rescued",0)),int(obj.params.get("count",2))]
		return ""
	if obj.failed:return "Время вышло" if bool(obj.state.get("timed_out",false)) else "Не выполнено"
	if bool(obj.state.get("started", false)):
		return obj.status_text()
	return "Подойти" if i == station_index and phase == "station" else ""


func _active_objective_description() -> String:
	if phase == "extraction":
		return extraction_order_text()
	if phase == "station" and station_index >= 0 and station_index < objectives.size():
		var current := objectives[station_index]
		if not current.done and not current.failed:
			return current.instruction() if current.state.get("started", false) else ("Подойдите к полевому столу · " if current.mode=="deliver" and field_terminal_enabled() else "Подойдите к месту задания · ") + _station_codename(station_index)
	return ""


func _apply_objective_row(i: int, obj: MissionObjective, status: String, progress: float) -> void:
	if not is_instance_valid(_hud):
		return
	var st := "pending"
	if obj.done:
		st = "done"
	elif obj.failed:
		st="failed"
	elif phase == "station" and (i == station_index or bool(obj.state.get("started", false))):
		st = "active"
	_hud.set_station_state(i, st, status)
	if st == "active" and _hud.station_rows.has(i):
		_hud.set_station_progress(i, progress)


func _update_station_markers() -> void:
	if not is_instance_valid(_hud) or _is_lan_client():
		return
	for i in objectives.size():
		var obj := objectives[i]
		_apply_objective_row(i, obj, _objective_row_status(i, obj), obj.progress_ratio())
	_hud.set_active_desc(_active_objective_description())


# Confirmed coarse search rings use the existing objective-ring packet.
# Host and client never need a hidden document position in the map UI.
func search_guidance(obj:MissionObjective,actor:PlayerEntity)->Dictionary:
	if obj==null or obj.mode!="search" or obj.done or obj.failed:return {}
	var offer:=_navigation_terminal_offer(obj,actor)
	if str(offer.get("key",""))=="search_receipt":
		# Do not resurrect a stale cache pin after the final handoff.
		return {"target":Vector2(offer.pos),"title":"Тайники · приёмка","area":false,"pins":[],"carrying":false,"receipt":true}
	if not bool(obj.state.get("started",false)):return {}
	var center:=actor.global_position if is_instance_valid(actor) else obj.zone
	if _is_lan_client():
		var records:Array=mission_state.get("tasks",[])
		if obj.index<0 or obj.index>=records.size() or records[obj.index].size()!=5 or float(records[obj.index][1])<.30-.0001:return {}
		var confirmed:Vector2=records[obj.index][3]
		var areas:Array[Dictionary]=[]
		var packet:PackedFloat32Array=mission_state.get("rings",PackedFloat32Array())
		for i in range(0,packet.size()-3,4):
			var pos:=Vector2(packet[i],packet[i+1])
			if is_equal_approx(packet[i+2],MissionObjective.SEARCH_SECTOR_RADIUS) and pos.distance_to(obj.zone)<760.:areas.append({"pos":pos,"area":true,"label":"СЕКТОР"})
		# Visible confirmed data only; delivered packets have moved to beacon.
		for node in _get_network_props():
			if not is_instance_valid(node) or not node is Sprite2D or not node.visible or int(node.get_meta("mission_prop_objective",-1))!=obj.index:continue
			if not is_instance_valid(node.texture) or not MissionObjective.SEARCH_RECORD.is_find(node.texture.resource_path) or node.global_position.distance_to(obj.zone)<42.:continue
			areas.append({"pos":node.global_position,"area":false,"label":"НАЙДЕН"})
		var carrying:bool=is_instance_valid(actor) and actor.carrying_cargo and is_instance_valid(actor.cargo_texture) and MissionObjective.SEARCH_RECORD.is_find(actor.cargo_texture.resource_path)
		var coarse:=false
		var target:=obj.zone if carrying else confirmed
		if not carrying and not areas.is_empty():
			areas.sort_custom(func(a,b):return Vector2(a.pos).distance_squared_to(center)<Vector2(b.pos).distance_squared_to(center))
			target=areas[0].pos;coarse=bool(areas[0].area)
		return {"target":target,"title":"Тайники · маяк" if carrying or target.distance_to(obj.zone)<1. else "Тайники · сектор" if coarse else "Тайники · находка","area":coarse and not carrying,"pins":areas,"carrying":carrying,"receipt":false}
	if obj.stage<obj.route.size():return {}
	var pins:Array[Dictionary]=[]
	var owned:=false
	for item in obj.cargo:
		if not is_instance_valid(item.box):continue
		if is_instance_valid(item.carrier):
			if item.carrier==actor:owned=true
			continue
		var label:="СЕКТОР "+str(int(item.get("sector_index",0))+1)
		var revealed:=bool(item.get("revealed",false))
		pins.append({"pos":item.box.global_position if revealed else Vector2(item.sector_center),"area":not revealed,"label":"НАЙДЕН" if revealed else label})
	pins.sort_custom(func(a,b):return Vector2(a.pos).distance_squared_to(center)<Vector2(b.pos).distance_squared_to(center))
	var receipt:=obj.cargo.is_empty()
	var target:=obj.dropoff
	var title:="Тайники · приёмка" if receipt else "Тайники · маяк"
	var area:=false
	if not owned and not pins.is_empty():
		target=pins[0].pos;area=bool(pins[0].area)
		title="Тайники · "+str(pins[0].label).to_lower() if area else "Тайники · находка"
	return {"target":target,"title":title,"area":area,"pins":pins,"carrying":owned,"receipt":receipt}


func _update_search_prompt(actor:PlayerEntity)->void:
	if is_instance_valid(_search_prompt):_search_prompt.hide()
	if not _rescue_claim_eligible(actor) or (is_instance_valid(_field_terminal) and _field_terminal.visible) or phase!="station":return
	if station_index<0 or station_index>=objectives.size():return
	var obj:=objectives[station_index]
	var guide:=search_guidance(obj,actor)
	if guide.is_empty() or bool(guide.receipt):return
	var point:=Vector2(guide.target)
	var distance:=actor.global_position.distance_to(point)
	var caption:=""
	if bool(guide.carrying) and distance<175.:caption="МАЯК · СДАЙТЕ ПАКЕТ"
	elif not bool(guide.carrying) and distance<150.:
		if bool(guide.area):caption="СЕКТОР · ОСМОТРИТЕ МЕСТНОСТЬ"
		elif point.distance_to(obj.zone)>10.:caption="ПОДОЙДИТЕ · ВЗЯТЬ ПАКЕТ"
	if caption.is_empty():return
	if not is_instance_valid(_search_prompt):_search_prompt=_make_field_action_prompt("SearchActionPrompt")
	_place_field_action_prompt(_search_prompt,caption,point,-47.)


func capture_guidance(task:MissionObjective,actor:PlayerEntity)->Dictionary:
	if not field_terminal_enabled() or phase!="station" or task==null or task.mode!="flag" or task.stage>=2 or task.done or task.failed or not bool(task.state.get("started",false)):return {}
	var site:Dictionary={};var cloth:Dictionary={}
	for pin in _capture_role_pins():
		if int(pin.role)==0:site=pin
		elif int(pin.role)==1:cloth=pin
	var own:=is_instance_valid(actor) and actor.carrying_cargo and is_instance_valid(actor.cargo_texture) and actor.cargo_texture.resource_path.ends_with("capture_folded.svg")
	if own:return {"target":task.zone,"title":"МАЧТА"}
	if not site.is_empty() and not bool(task.state.get("capture_terminal_started",false)):return {"target":Vector2(site.pos),"title":"ЖУРНАЛ"}
	if not cloth.is_empty():
		var other:=false
		for p in get_alive_players():
			if p!=actor and p.carrying_cargo and is_instance_valid(p.cargo_texture) and p.cargo_texture.resource_path.ends_with("capture_folded.svg"):other=true;break
		if not other or site.is_empty():return {"target":Vector2(cloth.pos),"title":"ПОЛОТНО" if not other else "МАЧТА"}
	if not site.is_empty():return {"target":Vector2(site.pos),"title":"ПЛОЩАДКА"}
	return {}

func _objective_map_data(i: int, obj: MissionObjective) -> Dictionary:
	var pos := _station_entry_position(obj)
	if obj.state.get("started", false):
		if obj.mode in ["sov_power","vn_trail"] and obj.has_method("guidance_position"):pos=obj.guidance_position()
		if not obj.cargo.is_empty():
			pos = obj.dropoff
			if obj.mode=="search" and obj.stage>=obj.route.size():
				var guide:=search_guidance(obj,_get_local_player())
				pos=Vector2(guide.get("target",obj.dropoff))
			else:
				for item in obj.cargo:
					if is_instance_valid(item.carrier):
						pos = obj.dropoff
						break
					pos = item.box.global_position
		elif obj.stage < obj.route.size():
			pos = obj.checkpoint
			if obj.mode=="deliver" and field_terminal_enabled():
				var offer:Dictionary=obj.field_terminal_offer()
				if not offer.is_empty():pos=Vector2(offer.pos)
		if obj.mode=="deliver" and field_terminal_enabled():
			var dispatch_route:=dispatch_guidance(obj,_get_local_player())
			if not dispatch_route.is_empty():pos=Vector2(dispatch_route.target)
		if obj.mode=="flag" and obj.stage<2:
			var capture_route:=capture_guidance(obj,_get_local_player())
			if not capture_route.is_empty():pos=Vector2(capture_route.target)
			elif obj.cargo.is_empty():pos=Vector2(obj.state.get("capture_site",obj.checkpoint))
		if obj.mode == "escort":
			if obj.stage>=obj.route.size():
				var jp:Node2D=obj.state.get("jeep")
				if is_instance_valid(jp):pos=jp.global_position
			elif obj.cargo.is_empty() and bool(obj.state.get("escort_terminal_started",false)) and not bool(obj.state.get("escort_check_ready",false)) and float(obj.state.get("escort_check_time",0.0))>=float(obj.route[1][3]):
				pos=obj.zone
		elif obj.mode == "boss" and obj.stage >= obj.route.size():
			var commander: Node2D = obj.state.get("boss")
			if is_instance_valid(commander):
				pos = commander.global_position
		elif obj.mode=="rescue":
			var rescue:=rescue_guidance(obj,_get_local_player())
			if not rescue.is_empty():pos=Vector2(rescue.target)
			elif bool(obj.state.get("cage_opened",false)):pos=extract_pos
		if field_terminal_enabled():
			var offer:Dictionary=obj.field_terminal_offer()
			var carrying:=obj.cargo.any(func(item):return is_instance_valid(item.get("carrier")))
			if not offer.is_empty() and not carrying:pos=Vector2(offer.pos)
	var mod_badges: Array[String] = []
	if i < station_modifier_states.size():
		var ms: Dictionary = station_modifier_states[i]
		if bool(ms.get("revealed", false)):
			for m in ms.get("mods", []):
				mod_badges.append(str(m.get("badge", "")))
	return {"pos": pos, "mod_badges": mod_badges}


func _update_minimap(delta: float) -> void:
	_minimap_timer -= delta
	if _minimap_timer > 0.0:
		return
	_minimap_timer = 0.12
	if not _hud or not is_instance_valid(_hud):
		return
	var p_pos: Array[Vector2] = []
	var player_slots:Array[int]=[]
	var ground_scouts:Array[Vector2]=[]
	for p in get_alive_players():
		p_pos.append(p.global_position)
		player_slots.append(p.player_index)
		if not p.airlift_active:ground_scouts.append(p.global_position)
	var obj_data: Array[Dictionary] = []
	var local_observer:=_get_local_player()
	var tasks: Array = mission_state.get("tasks", []) if _is_lan_client() else []
	for i in objectives.size():
		var obj := objectives[i]
		var pin := {"pos": obj.zone, "mod_badges": []}
		if not _is_lan_client():
			pin = _objective_map_data(i, obj)
		elif i < tasks.size() and tasks[i] is Array and tasks[i].size() == 5:
			pin = {"pos": tasks[i][3], "mod_badges": tasks[i][4]}
		var code:=_station_codename(i)
		var search_area:=false
		if obj.mode=="search" and bool(obj.state.get("started",false)):
			var guide:=search_guidance(obj,_get_local_player())
			if not guide.is_empty():
				pin.pos=guide.target;search_area=bool(guide.area)
				code=str(guide.title).replace("Тайники · ","").to_upper()
		if obj.mode=="rescue" and bool(obj.state.get("started",false)):
			var guide:=rescue_guidance(obj,_get_local_player())
			if not guide.is_empty():
				pin.pos=guide.target
				code=str(guide.title).replace("Спасение · ","").to_upper()
		if obj.mode=="deliver":
			var dispatch_route:=dispatch_guidance(obj,local_observer)
			if not dispatch_route.is_empty():pin.pos=dispatch_route.target;code=str(dispatch_route.title)
		if obj.mode=="flag":
			var capture_route:=capture_guidance(obj,local_observer)
			if not capture_route.is_empty():pin.pos=capture_route.target;code=str(capture_route.title)
		# This is a replacement of the existing pin, never a new mark.
		var offer:=_navigation_terminal_offer(obj,local_observer)
		if not offer.is_empty():
			pin.pos=Vector2(offer.pos);search_area=false
		obj_data.append({
			"pos": pin.pos,
			"main_index": i if phase=="station" else -1,
			"codename": code,
			"terminal_ready":not offer.is_empty(),
			"terminal_caption":_terminal_map_caption(offer),
			"search_area":search_area,
			"done":obj.is_done(),
			"failed":obj.is_failed(),
			"active":phase=="station" and (i==station_index or bool(obj.state.get("started",false))) and not obj.is_done() and not obj.is_failed(),
			"mod_revealed": not pin.mod_badges.is_empty(),
			"mod_badges": pin.mod_badges,
		})
	if is_instance_valid(field_signal_mists):obj_data.append_array(field_signal_mists.map_rows())
	if is_instance_valid(field_crossings):obj_data.append_array(field_crossings.map_rows())
	if is_instance_valid(field_relays):obj_data.append_array(field_relays.map_rows())
	for task in objectives:
		if task.mode!="search" or task.done or task.failed:continue
		var guide:=search_guidance(task,_get_local_player())
		if guide.is_empty():continue
		for marker in guide.pins:
			if Vector2(marker.pos).distance_to(Vector2(guide.target))<10.:continue
			obj_data.append({"pos":marker.pos,"codename":marker.label,"done":false,"active":true,"search_area":bool(marker.area),"coop":not bool(marker.area),"mod_revealed":false,"mod_badges":[]})
	for task in objectives:
		if task.mode!="rescue" or task.done or task.failed:continue
		var guide:=rescue_guidance(task,_get_local_player())
		if guide.is_empty():continue
		for survivor in guide.waiting:
			if survivor.global_position.distance_to(Vector2(guide.target))<10.:continue
			obj_data.append({"pos":survivor.global_position,"codename":"ЖДЁТ","done":false,"active":true,"coop":true,"mod_revealed":false,"mod_badges":[]})
	for task in objectives:
		if task.mode!="deliver" or task.done or task.failed:continue
		var dispatch_route:=dispatch_guidance(task,local_observer)
		if dispatch_route.is_empty():continue
		for option in dispatch_route.pins:
			if Vector2(option.pos).distance_to(Vector2(dispatch_route.target))<10.:continue
			var slot:=int(option.slot)
			var label:String="ЖУРНАЛ" if slot==0 else MissionObjective.DISPATCH_TICKET_NAMES[slot-1]
			obj_data.append({"pos":option.pos,"codename":label,"done":false,"active":true,"coop":true,"mod_revealed":false,"mod_badges":[]})
	for pin in _archive_role_records():
		if float(pin.progress)<1.:
			obj_data.append({"pos":pin.pos,"codename":_archive_role_label(int(pin.task),int(pin.entry)),"done":false,"active":true,"coop":true,"mod_revealed":false,"mod_badges":[]})
	for pin in _capture_role_pins():
		obj_data.append({"pos":pin.pos,"codename":"ПЛОЩАДКА" if int(pin.role)==0 else "ПОЛОТНО","done":false,"active":true,"coop":true,"mod_revealed":false,"mod_badges":[]})
	_refresh_side_intel()
	for i in side_jobs.size():
		var job=side_jobs[i]
		if not _side_intel_is_known(i):
			var title:=_side_intel_title(i)
			obj_data.append({"pos":_side_intel_areas.get(i,Vector2(job.zone)),"codename":title,"done":false,"active":true,"optional":true,"side_index":i,"title":title,"status":"Осмотрите район","reward":-1,"progress":0.,"optional_area":true,"area_radius":SIDE_INTEL_AREA,"mod_revealed":false,"mod_badges":[]})
			continue
		var guide:Dictionary={"pos":job.pin(),"codename":job.map_label()}
		if job.has_method("map_guidance") and is_instance_valid(local_observer) and not local_observer.is_dead:
			guide=job.map_guidance(local_observer.global_position)
		var offer:=_navigation_terminal_offer(job,local_observer)
		if not offer.is_empty():guide.pos=Vector2(offer.pos)
		var stock_ready:bool=job.has_method("stock_available") and job.stock_available()
		var rest_ready:bool=job.has_method("rest_available") and job.rest_available() and (phase=="station" or (phase=="extraction" and extraction_state=="idle"))
		# A refuge overlapping evacuation cannot override the normal
		# extraction region. Do not promise shelter there even on the map.
		if rest_ready and phase=="extraction" and Vector2(job.zone).distance_to(extract_pos)<720.+float(job.REST_RADIUS):rest_ready=false
		var resource_ready:=stock_ready or rest_ready
		var benefit:String=job.benefit_description() if job.has_method("benefit_description") else ""
		if job.has_method("rest_available") and job.done and not rest_ready:guide={"pos":job.zone,"codename":job.map_label()}
		var resource_count:int=int(job.stock_left) if stock_ready else (job.rest_seconds() if rest_ready else 0)
		obj_data.append({"pos":guide.pos,"codename":guide.codename,"terminal_ready":not offer.is_empty(),"terminal_caption":_terminal_map_caption(offer),"done":job.done,"active":not job.done or resource_ready,"optional":true,"side_index":i,"title":"ОЧИЩЕННЫЙ ПРИВАЛ" if rest_ready else job.title,"status":"ГОТОВО" if job.has_method("rest_available") and job.done and not rest_ready else job.status(),"reward":job.bonus_xp,"progress":job.progress(),"resource_available":resource_ready,"resource_count":resource_count,"resource_kind":"rest" if rest_ready else "stock","resource_capacity":int(job.REST_DURATION) if rest_ready else (int(job.STOCK_CAPACITY) if stock_ready else 3),"benefit":benefit,"background_processing":job.has_method("background_processing") and job.background_processing(),"delivery_active":bool(guide.get("delivery_active",false)),"mod_revealed":false,"mod_badges":[]})
	_apply_side_rows()
	if reserve_extraction_available():
		obj_data.append({"pos":landing_pos,"codename":"РЕЗЕРВ","reserve_evac":true,"done":false,"active":true})
	if phase=="extraction" and extraction_state!="idle" and (_hud.tracked_side_index>=0 or not _hud.tracked_find_id.is_empty()):_hud.set_tracked_side(-1)
	var e_pos: Array[Vector2] = []
	for e in enemies():
		if is_instance_valid(e):
			e_pos.append(e.global_position)
	_hud.update_minimap(
		Vector2(MissionGenerator.MAP_WIDTH, MissionGenerator.MAP_HEIGHT),
		p_pos,
		obj_data,
		extract_pos,
		phase == "extraction",
		e_pos,
		player_slots,
		local_observer.player_index if is_instance_valid(local_observer) else 0
	)
	if _hud.has_method("set_trophies"):
		var t_list: Array = []
		var focus:TrophyPickup
		var viewer:=_get_local_player()
		var nearest:=INF
		var discover_radius:=420. if "survey" in squad_support_ids else 300.
		for t in _trophies:
			if is_instance_valid(t) and not t.is_collected:
				var surveyed:=is_trophy_surveyed(t.global_position)
				if not _is_lan_client() and phase!="landing" and not t.map_discovered:
					if surveyed or ground_scouts.any(func(at):return Vector2(at).distance_squared_to(t.global_position)<=discover_radius*discover_radius):
						t.map_discovered=true
				t_list.append({"pos": t.global_position, "type": t.trophy_type,"surveyed":surveyed,"discovered":t.map_discovered,"find_id":"trophy:"+t.trophy_id})
				if is_instance_valid(viewer) and not viewer.is_dead:
					var d:=viewer.global_position.distance_squared_to(t.global_position)
					if d<nearest and d<=t.hint_radius*t.hint_radius:focus=t;nearest=d
		for t in _trophies:
			if is_instance_valid(t):t.set_mission_hint_focus(t==focus)
		for crate in _field_stashes:
			if not is_instance_valid(crate) or not crate.is_available or not crate.visible or crate.is_queued_for_deletion():continue
			if not bool(crate.get_meta("field_discovered",false)) and (_any_player_near_pos(crate.global_position,420. if "survey" in squad_support_ids else 300.) or is_trophy_surveyed(crate.global_position)):
				crate.set_meta("field_discovered",true)
			if bool(crate.get_meta("field_discovered",false)):t_list.append({"pos":crate.global_position,"type":"field_cache","discovered":true,"find_id":"cache:%d"%crate.get_instance_id()})
		_hud.set_trophies(t_list)
		_update_field_stash_prompt(_get_local_player())
	if is_instance_valid(field_packs) and is_instance_valid(field_packs.survey):field_packs.survey.apply_map()
	if _hud.has_method("update_teammate_indicators"):
		var local_p := _get_local_player()
		var mates: Array[Dictionary] = []
		for p in get_alive_players():
			if p == local_p or not _radio_requests.has(p.player_index):
				continue
			var p_col: Color = PlayerEntity.PLAYER_COLORS.get(p.player_index, Color(0.3, 0.85, 1.0))
			mates.append({"pos": p.global_position, "color": p_col, "name": p.player_name})
		if phase == "station" and station_index >= 0 and station_index < obj_data.size() and objectives[station_index].state.get("started", false):
			mates.append({"pos": obj_data[station_index].pos, "name": "", "color": Color(1, 1, 1, 0.82)})
		var vp_sz := get_viewport().get_visible_rect().size
		_hud.update_teammate_indicators(mates, get_camera_world_rect(landing_pos.x,true), vp_sz)


# Only an actual completed side job reveals existing uncollected finds.
func is_trophy_surveyed(pos:Vector2)->bool:
	for job in side_jobs:
		if job.id=="side_waypost" and job.done and pos.distance_squared_to(job.zone)<=850.*850.:return true
	return false


func count_waypost_findings(center:Vector2)->int:
	var count:=0
	for t in _trophies:
		if is_instance_valid(t) and not t.is_collected and t.global_position.distance_squared_to(center)<=850.*850.:count+=1
	return count


func _any_player_near_pos(pos: Vector2, radius: float) -> bool:
	var r_sq := radius * radius
	for p in get_alive_players():
		if p.global_position.distance_squared_to(pos) <= r_sq:
			return true
	return false


func _any_player_near(x: float, radius: float) -> bool:
	for p in get_alive_players():
		if absf(p.global_position.x - x) <= radius:
			return true
	return false
