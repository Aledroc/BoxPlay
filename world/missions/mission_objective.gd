class_name MissionObjective
extends RefCounted

## One station of a run. The task itself is described by a plain dictionary
## from MissionTypes.OBJECTIVES; this class knows how to carry out the modes
## listed in `mode`:
##
##   flag     - stand in the zone until the flag is up, then clear the radius
##   boss     - kill the commander that keeps calling the horde
##   destroy  - blow up the barrels of the ammo dump
##   defuse   - shoot the mines before they go off
##   escort   - drive the jeep with the cargo to the right
##   clear    - wipe every enemy inside the marked sector
##   deliver  - carry the heavy shells to the gun
##   upload   - hold the radio position while the data is sent
##   breach   - blow a corridor through the barrel wall
##   search   - find the caches and carry them to the flag
##
## A new task that fits one of these modes needs nothing but a new entry in
## the registry. A task with its own behaviour adds a script and a "script"
## key to its registry entry.

var mission: Node = null
var index: int = 0
var definition: Dictionary = {}
var params: Dictionary = {}
var zone: Vector2 = Vector2.ZERO
var mode: String = ""

var done: bool = false
var failed: bool = false
var elapsed: float = 0.0
var time_limit: float = 60.0

var state: Dictionary = {}
var _spawned: Array[Node] = []


func setup(mission_ref: Node, station_index: int, def: Dictionary, station_params: Dictionary, zone_pos: Vector2) -> void:
	mission = mission_ref
	index = station_index
	definition = def
	params = station_params
	zone = zone_pos
	mode = str(def.get("mode", ""))
	time_limit = maxf(5.0, float(station_params.get("time", 60.0)))


## Builds the task in the world. Called when the station opens.
# Each stage lists the instruction, interaction, bearing and required seconds.
# Negative bearing means the station itself. Relays preserve partial progress.
const ROUTES := {
	"flag": [["Подготовьте площадку для флага", "secure", 4, 17], ["Заберите свёрнутый флаг и принесите его к мачте", "courier", 0, 8]],
	"boss": [["Изучите найденное сообщение", "hold", 6, 18], ["Заберите журнал наблюдений и принесите его в архив", "courier", 2, 8], ["Сопоставьте три записи архива", "archive", -1, 21]],
	"destroy": [["Заберите ведомость и принесите её к складу", "courier", 5, 9], ["Проверьте три партии в любом порядке", "inventory", -1, 15], ["Дождитесь учёта запасов", "hold", -1, 18]],
	"defuse": [["Доставьте учебную карточку", "courier", 7, 8], ["Сопоставьте символы первой панели", "calibration", 6, 18], ["Подтвердите символы второй панели", "calibration", 2, 18]],
	"escort": [["Доставьте груз к джипу", "courier", 3, 8], ["Подтвердите путевую ведомость", "secure", -1, 26]],
	"clear": [["Подтвердите три площадки в любом порядке", "survey", -1, 57]],
	"deliver": [["Соберите три лагерные квитанции и подтвердите реестр", "dispatch", 4, 15]],
	"artillery_battery": [["Подтвердите два лагерных сигнала и общий журнал", "support_relay", 2, 22]],
	"upload": [["Доставьте аккумулятор к станции", "courier", 2, 7], ["Подтвердите контрольную запись", "hold", 5, 18]],
	"breach": [["Подтвердите первую путевую отметку", "route_mark", 4, 18], ["Подтвердите вторую путевую отметку", "route_mark", 0, 18], ["Принесите собранную схему к игровой станции", "courier", 6, 9]],
	"search": [["Настройте поисковый маяк", "hold", -1, 18], ["Расшифруйте координаты схронов", "hold", 7, 18]],
	"demolition": [["Сохраните архивную ведомость", "depot_archive", 3, 19], ["Доставьте восстановленную ведомость", "courier", 3, 8], ["Подтвердите её получение", "depot_receipt", 7, 18]],
	"rescue": [["Зачистите путь к посту охраны", "secure", 1, 28], ["Снимите ключи со щитка охраны", "keys", 4, 1]],
	"nests": [["Отметьте три следа мутации", "trace", 5, 16], ["Доставьте образец к анализатору", "courier", 1, 7], ["Защитите анализатор", "secure", -1, 16]],
	"blackbox_hack": [["Верните модуль памяти к самолёту", "courier", 7, 10], ["Восстановите питание", "hold", -1, 23]],
}

const DELIVERY_HINTS := {
	"flag": "Принесите свёрнутый флаг к мачте",
	"boss": "Принесите журнал наблюдений в архив", "destroy": "Принесите ведомость на склад",
	"defuse": "Принесите учебную карточку", "escort": "Заправьте джип",
	"upload": "Подключите аккумулятор к радио", "breach": "Принесите игровую схему",
	"nests": "Передайте образец на анализ", "blackbox_hack": "Вставьте модуль в бортовой компьютер",
}

const ITEM_ART := {
	"flag": preload("res://assets/missions/capture_folded.svg"),
	"boss": preload("res://assets/missions/orders.svg"),
	"destroy": preload("res://assets/missions/warehouse_manifest.svg"),
	"defuse": preload("res://assets/missions/scanner.svg"),
	"escort": preload("res://assets/missions/fuel.svg"),
	"upload": preload("res://assets/missions/battery.svg"),
	"breach": preload("res://assets/missions/breach_route_sheet.svg"),
	"nests": preload("res://assets/missions/sample.svg"),
	"blackbox_hack": preload("res://assets/missions/memory.svg"),
	"search": preload("res://assets/missions/search_cache.svg"),
	"demolition": preload("res://assets/missions/charge.svg"),
	"rescue": preload("res://assets/missions/keys.svg"),
}

var stage := 0
var stage_time := 0.0
var checkpoint := Vector2.ZERO
var route: Array = []
var cargo: Array[Dictionary] = []
var dropoff := Vector2.ZERO
var drop_radius := 60.0
var load_progress := 0.0
const SHELL_LOAD_TIME := 3.0
const SEARCH_SECTOR_RADIUS:=116.0
const CHRONICLE:=preload("res://world/missions/commander_chronicle.gd")
const SEARCH_RECORD:=preload("res://world/missions/search_sector_record.gd")
const SEARCH_DISCOVERY_RADIUS:=130.0
const SHELL_TEXTURE := preload("res://assets/missions/heavy_shell.svg")
var station_prop: Node2D
var checkpoint_prop: Node2D
var _stage_points: Array[Vector2] = []
var _stage_props: Array[Node2D] = []
var _main_cargo_boxes: Array[Sprite2D] = []
var _main_prespawned: bool = false

const STATION_PROPS := {
	"flag": "flag", "boss": "radio", "destroy": "demolition_target",
	"defuse": "radio", "escort": "jeep", "clear": "flag", "deliver": "radio", "artillery_battery": "radio",
	"upload": "radio", "breach": "barricade",
	"search": "radio", "demolition": "demolition_target", "rescue": "cage",
	"nests": "radio", "blackbox_hack": "plane_wreck",
}


func start() -> void:
	route = ROUTES.get(mode, [])
	if mission.has_method("is_soviet_operation") and mission.is_soviet_operation() and mode=="boss":
		route=[["Изучите сообщение штаба С-7", "hold", 6, 18], ["Верните журнал полевого штаба в архив", "courier", 2, 8], ["Подтвердите три записи о командире", "archive", -1, 21]]
	if mission.has_method("is_vietnam_operation") and mission.is_vietnam_operation() and mode=="boss":
		route=[["Проверьте журнал маяка Р-3", "hold", 6, 18], ["Верните найденную запись в архив", "courier", 2, 8], ["Подтвердите три записи о Старшем", "archive", -1, 21]]
	_stage_points.clear()
	_stage_props.clear()
	_main_cargo_boxes.clear()
	_main_prespawned = false
	if not route.is_empty():
		if mode != "breach":
			station_prop = mission.spawn_prop(STATION_PROPS[mode], zone, params)
			if is_instance_valid(station_prop):
				station_prop.set_meta("mission_prop_objective", index)
			_spawned.append(station_prop)
			if mode == "flag":
				(station_prop as Sprite2D).texture = preload("res://assets/missions/lowered.svg")
		for i in route.size():
			var task: Array = route[i]
			var pt := zone if task[2] == -1 else _spot(float(task[2]) * PI / 4, 310)
			if mode=="deliver" and i==0:
				var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
				if not site.is_empty() and mission.is_spawn_pos_walkable(Vector2(site.anchor)):pt=Vector2(site.anchor)
			if mode in ["flag","boss","rescue","upload","search"] and i<2:
				var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
				var points:Array=site.get("stage_points",[])
				if points.size()==2 and mission.is_spawn_pos_walkable(Vector2(points[i])):pt=Vector2(points[i])
			if mode in ["blackbox_hack","destroy","escort","artillery_battery"] and i==0:
				var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
				var points:Array=site.get("stage_points",[])
				if points.size()==1 and mission.is_spawn_pos_walkable(Vector2(points[0])):pt=Vector2(points[0])
			if mode in ["defuse","breach","demolition"]:
				var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
				var points:Array=site.get("stage_points",[])
				if points.size()==3 and mission.is_spawn_pos_walkable(Vector2(points[i])):pt=Vector2(points[i])
			_stage_points.append(pt)
			if task[1] == "courier" or task[1] == "keys":
				var item:=_make_cargo_box(pt)
				if mode in ["breach","demolition"]:item.hide()
				if mode=="demolition":
					item.texture=preload("res://assets/missions/depot_archive_folio.svg")
					item.scale=Vector2.ONE*(31.0/item.texture.get_width())
					item.offset.y=-item.texture.get_height()*.4
				_stage_props.append(item)
			elif pt == zone and is_instance_valid(station_prop):
				_stage_props.append(station_prop)
			else:
				var prop: Node2D = mission.spawn_prop("radio" if task[1] == "hold" else "flag", pt)
				_spawned.append(prop)
				_stage_props.append(prop)
	_prespawn_main_objects()
	time_limit = maxf(time_limit + 135.0, 240.0 if mode in ["escort", "rescue", "artillery_battery"] else 180.0)
	_begin_stage()


func _prespawn_main_objects() -> void:
	match mode:
		"destroy":
			var count := int(params.get("count", 3))
			var groups: Array = []
			for i in count:
				var spot := _spot(TAU * i / count, 235)
				var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
				if not site.is_empty():
					# Fictional game targets must not overlap new visible architecture.
					var found:=false
					for radius in [235.,195.,280.,155.]:
						for offset in 24:
							var candidate:Vector2=zone+Vector2.from_angle(TAU*float(i)/float(count)+TAU*float(offset)/24.)*float(radius)
							var clear:=true
							for dx in [-26.,0.,26.]:
								var point:Vector2=candidate+Vector2(float(dx),0.)
								if not mission.is_spawn_pos_walkable(point,0.) or site.inventory_points.any(func(p):return point.distance_to(Vector2(p))<45.):clear=false;break
								for previous in groups:
									if previous.any(func(b):return is_instance_valid(b) and point.distance_to(b.global_position)<40.):clear=false;break
								if not clear:break
							if clear:spot=candidate;found=true;break
						if found:break
				var group: Array = []
				for j in 3:
					var b: Barrel = mission.spawn_barrel(spot + Vector2(float(j) * 26.0 - 26.0, 0.0))
					b.exploded.connect(_on_barrel_exploded.bind(group))
					group.append(b)
					_spawned.append(b)
				groups.append(group)
			state["groups"] = groups
		"defuse":
			var count := int(params.get("count", 4))
			var mines: Array = []
			for i in count:
				var m: ProximityMine = mission.spawn_mine(_spot(TAU * i / count, 180))
				mines.append(m)
				_spawned.append(m)
			state["mines"] = mines
		"breach":
			var wall: Array = []
			for i in 8:
				var b: Barrel = mission.spawn_barrel(zone + Vector2(float(i) * 28.0 - 98.0, 0.0))
				b.exploded.connect(_on_breach_barrel_exploded.bind(b))
				wall.append(b)
				_spawned.append(b)
			state["wall"] = wall
		"nests":
			var count := clampi(int(params.get("count", 4)), 3, 5)
			var nests: Array = []
			for i in count:
				var ang := TAU * float(i) / float(count)
				var pos := _spot(ang, 225)
				var n_node: Node2D = mission.spawn_prop("nest", pos, {"index":i})
				_spawned.append(n_node)
				nests.append({
					"node": n_node,
					"pos": pos,
					"hp": 180.0,
					"max_hp": 180.0,
					"destroyed": false,
					"spawn_timer": randf_range(4.0, 7.0),
				})
			state["nests"] = nests
		"escort":
			var jeep_route: Dictionary = {}
			if mission.has_method("build_jeep_route"):
				jeep_route = mission.build_jeep_route(zone)
			var waypoints: PackedVector2Array = jeep_route.get("waypoints", PackedVector2Array([zone, zone + Vector2(2600.0, 0.0)]))
			if waypoints.size() < 2:
				waypoints = PackedVector2Array([zone, zone + Vector2(2600.0, 0.0)])
			var total_length := float(jeep_route.get("total_length", 0.0))
			if total_length <= 0.0:
				for i in range(waypoints.size() - 1):
					total_length += waypoints[i].distance_to(waypoints[i + 1])
				total_length = maxf(total_length, 1.0)
			var start_pos: Vector2 = waypoints[0]
			var target_pos: Vector2 = jeep_route.get("target", waypoints[waypoints.size() - 1])
			var jeep := station_prop as Sprite2D
			if is_instance_valid(jeep):
				jeep.global_position = start_pos
				var first_dir := waypoints[1] - waypoints[0]
				if first_dir.length_squared() > 0.001:
					jeep.call("drive", first_dir, 0.0)
			var barricades: Array = []
			for frac in [0.35, 0.70]:
				var b_pos := _point_along_route(waypoints, total_length * float(frac))
				var b_node: Node2D = mission.spawn_prop("barricade", b_pos, {})
				if is_instance_valid(b_node):
					b_node.set_meta("mission_prop_objective", index)
					_spawned.append(b_node)
				barricades.append({
					"node": b_node,
					"pos": b_pos,
					"progress": 0.0,
					"cleared": false,
				})
			state["jeep"] = jeep
			state["waypoints"] = waypoints
			state["target_pos"] = target_pos
			state["total_length"] = total_length
			state["barricades"] = barricades
		"search":
			for point in _search_cache_positions():
				var cache:=_make_cargo_box(point)
				cache.hide()
				_main_cargo_boxes.append(cache)
		"demolition":
			var count := maxi(1, int(params.get("count", 2)))
			for i in count:
				var ang := TAU * float(i) / float(count)
				_main_cargo_boxes.append(_make_cargo_box(_spot(ang, 285)))
	_main_prespawned = true


func _spot(angle: float, distance: float) -> Vector2:
	for radius in [distance, distance * 0.75, distance * 0.55]:
		for step in 24:
			var offset := ceilf(step / 2.0) * (1 if step % 2 else -1)
			var point := zone + Vector2.from_angle(angle + offset * TAU / 24) * float(radius)
			if mission.is_spawn_pos_walkable(point):
				return point
	return zone


# The same mission seed produces the same distinct document locations.
# Use an isolated RNG; do not perturb enemy, weather or encounter randomness.
func _search_cache_positions()->Array[Vector2]:
	var count:=maxi(1,int(params.get("count",3)))
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(mission.mission_seed)*1009+index*7919+373
	var phase:=rng.randf_range(0.,TAU)
	var result:Array[Vector2]=[]
	for i in count:
		var angle:=phase+TAU*float(i)/float(count)+rng.randf_range(-.20,.20)
		var distance:=rng.randf_range(320.,430.)
		var point:=_spot(angle,distance)
		for j in 24:
			if point.distance_to(zone)>=170. and not result.any(func(p):return p.distance_to(point)<140.):break
			point=_spot(angle+TAU*float(j+1)/24.,distance+float(j%3)*36.)
		result.append(point)
	return result

# Archive gives a coarse sector, never the exact hidden document position.
# Entering its vicinity triggers the existing real discovery radius.
func _search_sector_center(point:Vector2,slot:int)->Vector2:
	var angle:=fposmod(float(int(mission.mission_seed)%360+slot*137+index*53),360.)
	for radius in [82.,60.,36.]:
		for i in 12:
			var candidate:=point+Vector2.from_angle(deg_to_rad(angle)+TAU*float(i)/12.)*float(radius)
			if mission.is_spawn_pos_walkable(candidate,8.):return candidate
	return point+Vector2(12.,0.)


func _begin_stage() -> void:
	stage_time = 0.0
	checkpoint_prop = null
	if stage >= route.size():
		if mode == "destroy":
			for tag in state.get("inventory_props", []):
				if is_instance_valid(tag):
					_spawned.erase(tag)
					tag.queue_free()
		if is_instance_valid(station_prop) and mode in ["defuse", "breach", "nests", "deliver", "artillery_battery"]:
			_spawned.erase(station_prop)
			station_prop.queue_free()
		_start_main()
		return
	var task: Array = route[stage]
	checkpoint = _stage_points[stage] if stage < _stage_points.size() else (zone if task[2] == -1 else _spot(float(task[2]) * PI / 4, 310))
	var prop: Node2D = _stage_props[stage] if stage < _stage_props.size() else null
	if mode=="flag" and stage==0:
		# Two independent ordinary game tasks. Either may finish first;
		# the original raising phase starts only when both are confirmed.
		checkpoint_prop=prop
		state["capture_site"]=checkpoint
		state["capture_site_time"]=0.0
		state["capture_site_ready"]=false
		state["capture_delivered"]=false
		state["capture_terminal_started"]=false
		state["capture_terminal_verified"]=false
		if is_instance_valid(checkpoint_prop) and checkpoint_prop is Sprite2D:
			checkpoint_prop.texture=preload("res://assets/missions/route_marker_idle.svg")
			checkpoint_prop.scale=Vector2.ONE*(59.0/checkpoint_prop.texture.get_width())
			checkpoint_prop.offset.y=-checkpoint_prop.texture.get_height()*.28
			mission.attach_route_marker(checkpoint_prop)
			state["capture_site_marker"]=checkpoint_prop
		var folded:Sprite2D=_stage_props[1] as Sprite2D if _stage_props.size()>1 else null
		if is_instance_valid(folded):
			dropoff=zone;drop_radius=42.0
			cargo.append({"box":folded,"carrier":null})
		else:_add_cargo(_stage_points[1],zone)
		return
	if mode=="destroy" and stage==0:
		state["warehouse_terminal_started"]=false
		state["warehouse_terminal_reading"]=false
	if mode=="boss" and stage==0:
		state["commander_terminal_started"]=false
		state["commander_terminal_verified"]=false
	if mode=="rescue" and stage==0:
		state["rescue_terminal_started"]=false
		state["rescue_terminal_received"]=false
		state["rescue_receipt_pending"]=false
		if mission.field_terminal_enabled():
			_begin_rescue_preparation(prop)
	if mode=="search" and stage<2:
		state["search_terminal_running"]=false
		state["search_terminal_elapsed"]=0.0
		if stage==1 and mission.field_terminal_enabled():_prepare_search_record()
	if mode=="breach" and stage==0:
		# Two independent fictional paper waypoints; the original courier
		# and final game state are unchanged.
		var points:Array[Vector2]=[]
		var markers:Array[Sprite2D]=[]
		for i in 2:
			var mark:=_stage_props[i] as Sprite2D
			points.append(_stage_points[i])
			markers.append(mark)
			if is_instance_valid(mark):
				mark.texture=preload("res://assets/missions/route_marker_idle.svg")
				mark.scale=Vector2.ONE*(59.0/mark.texture.get_width())
				mark.offset.y=-mark.texture.get_height()*.28
				mission.attach_route_marker(mark)
		state["route_points"]=points
		state["route_markers"]=markers
		state["route_times"]=[0.0,0.0]
		state["route_checked"]=[false,false]
		state["route_confirmed"]=0
		state["route_pending"]=0
		state["route_terminal_started"]=false
		state["route_sheet_delivered"]=false
		state["route_terminal_received"]=false
		checkpoint=points[0]
		checkpoint_prop=markers[0]
		_spawn_wave(5)
		return
	if task[1] == "courier":
		if is_instance_valid(prop):
			if mode in ["breach","demolition"]:prop.show()
			if mode=="demolition" and mission.is_spawn_pos_walkable(checkpoint+Vector2(26,12),0.0):prop.global_position=checkpoint+Vector2(26,12)
			dropoff = zone
			drop_radius = 42.0
			cargo.append({"box": prop, "carrier": null})
		else:
			_add_cargo(checkpoint, zone)
		if mode=="destroy" and stage==0:_ensure_inventory_points()
		if mode=="escort" and stage==0:_begin_escort_check()
		if mode=="upload" and stage==0:_begin_upload_record()
		if mode=="blackbox_hack" and stage==0:_begin_plane_records()
	else:
		checkpoint_prop = prop
		if task[1]=="support_relay":
			var board:=checkpoint_prop as Sprite2D
			var base:=checkpoint
			if is_instance_valid(board):
				board.texture=preload("res://assets/missions/support_board_0.svg")
				board.scale=Vector2.ONE*(73.0/board.texture.get_width())
				board.offset.y=-board.texture.get_height()*.28
				mission.attach_support_visual(board)
			state["support_board"]=board
			state["support_base"]=base
			var points:Array[Vector2]=[]
			var posts:Array[Sprite2D]=[]
			for i in 2:
				var pos:=base
				for k in 8:
					var candidate:=base+Vector2.from_angle(float(i)*PI+PI*.25+float(k)*PI/8.0)*112.0
					if mission.is_spawn_pos_walkable(candidate):pos=candidate;break
				var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
				var authored:Array=site.get("support_points",[])
				if authored.size()==2 and mission.is_spawn_pos_walkable(Vector2(authored[i])):pos=Vector2(authored[i])
				points.append(pos)
				var post:Sprite2D=mission.spawn_prop("samples",pos)
				post.texture=preload("res://assets/missions/support_lantern_idle.svg")
				post.scale=Vector2.ONE*(55.0/post.texture.get_width())
				post.offset.y=-post.texture.get_height()*.28
				mission.attach_support_visual(post)
				posts.append(post);_spawned.append(post)
			state["support_points"]=points
			state["support_posts"]=posts
			state["support_times"]=[0.0,0.0]
			state["support_acked"]=[false,false]
			state["support_count"]=0
			state["support_hold"]=0.0
			state["support_terminal_started"]=false
			state["support_terminal_received"]=false
			checkpoint=points[0]
			return
		elif task[1]=="dispatch":
			var desk:=checkpoint_prop as Sprite2D
			var base:=checkpoint
			if is_instance_valid(desk):
				desk.texture=preload("res://assets/missions/dispatch_desk_0.svg")
				desk.scale=Vector2.ONE*(80.0/desk.texture.get_width())
				desk.offset.y=-desk.texture.get_height()*.28
				mission.attach_dispatch_visual(desk)
				desk.set_meta("mission_prop_objective",index)
				desk.set_meta("mission_prop_variant",90)
			state["dispatch_desk"]=desk
			state["dispatch_base"]=base
			var points:Array[Vector2]=[]
			var papers:Array[Sprite2D]=[]
			var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
			var site_points:Array=site.get("receipt_points",[]) if Vector2(site.get("anchor",Vector2.INF)).distance_to(base)<1. else []
			for i in 3:
				var pos:=base
				if i<site_points.size() and mission.is_spawn_pos_walkable(Vector2(site_points[i])) and points.all(func(p):return Vector2(p).distance_to(Vector2(site_points[i]))>=58.):
					pos=Vector2(site_points[i])
				else:
					for k in 8:
						var candidate:=base+Vector2.from_angle(float(i)*TAU/3.0+float(k)*PI/8.0)*100.0
						if mission.is_spawn_pos_walkable(candidate) and points.all(func(p):return Vector2(p).distance_to(candidate)>=58.):pos=candidate;break
				points.append(pos)
				var paper:Sprite2D=mission.spawn_prop("samples",pos)
				paper.texture=DISPATCH_TICKET_ART[i] if mission.field_terminal_enabled() else preload("res://assets/missions/dispatch_ticket.svg")
				paper.set_meta("mission_prop_objective",index)
				paper.set_meta("mission_prop_variant",91+i)
				if mission.field_terminal_enabled():paper.z_index=-6
				paper.scale=Vector2.ONE*(37.0/paper.texture.get_width())
				paper.offset.y=-paper.texture.get_height()*.3
				papers.append(paper);_spawned.append(paper)
			state["dispatch_points"]=points
			state["dispatch_papers"]=papers
			state["dispatch_found"]=[false,false,false]
			state["dispatch_count"]=0
			state["dispatch_hold"]=0.0
			state["dispatch_terminal_started"]=false
			state["dispatch_terminal_verified"]=false
			# The first map marker is the actual desk, not a locked receipt.
			checkpoint=base if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() else points[0]
			return
		elif task[1] in ["depot_archive","depot_receipt"]:
			var art:=checkpoint_prop as Sprite2D
			if is_instance_valid(art):
				art.texture=preload("res://assets/missions/depot_archive_closed.svg") if task[1]=="depot_archive" else preload("res://assets/missions/depot_receipt_idle.svg")
				art.scale=Vector2.ONE*((72.0 if task[1]=="depot_archive" else 64.0)/art.texture.get_width())
				art.offset.y=-art.texture.get_height()*.26
				mission.attach_archive_seal(art)
				var prep:Array=state.get("depot_prep_props",[])
				prep.append(art)
				state["depot_prep_props"]=prep
			if mode=="demolition" and task[1]=="depot_archive":
				var desk:=_stage_props[2] as Sprite2D
				state["receipt_desk"]=desk
				state["receipt_pos"]=_stage_points[2]
				state["receipt_prepared_time"]=0.0
				state["depot_terminal_started"]=false
				state["depot_terminal_received"]=false
				if is_instance_valid(desk):
					desk.texture=preload("res://assets/missions/depot_receipt_idle.svg")
					desk.scale=Vector2.ONE*(64.0/desk.texture.get_width())
					desk.offset.y=-desk.texture.get_height()*.26
					mission.attach_archive_seal(desk)
			elif mode=="demolition" and task[1]=="depot_receipt":
				stage_time=float(state.get("receipt_prepared_time",0.0))
		elif task[1]=="route_mark":
			var mark:=checkpoint_prop as Sprite2D
			if is_instance_valid(mark):
				mark.texture=preload("res://assets/missions/route_marker_idle.svg")
				mark.scale=Vector2.ONE*(59.0/mark.texture.get_width())
				mark.offset.y=-mark.texture.get_height()*.28
				mission.attach_route_marker(mark)
				var marks:Array=state.get("route_markers",[])
				marks.append(mark)
				state["route_markers"]=marks
		elif task[1]=="calibration":
			var board:=checkpoint_prop as Sprite2D
			if is_instance_valid(board):
				board.texture=preload("res://assets/missions/training_board_0.svg")
				board.scale=Vector2.ONE*(72.0/board.texture.get_width())
				board.offset.y=-board.texture.get_height()*.26
				mission.attach_training_visual(board)
				var boards:Array=state.get("training_boards",[])
				boards.append(board)
				state["training_boards"]=boards
			var base:=checkpoint
			var points:Array[Vector2]=[]
			# Abstract three-symbol trail around the painted board, independent
			# of any hazard locations. Fallback stays at the game marker.
			for i in 3:
				var pos:=base
				for k in 6:
					var candidate:=base+Vector2.from_angle(float(i)*TAU/3.0+float(stage)*.6+float(k)*PI/6.0)*62.0
					if mission.is_spawn_pos_walkable(candidate) and (not mission.has_method("archive_relay_reachable") or mission.archive_relay_reachable(base,candidate)):
						pos=candidate
						break
				points.append(pos)
			state["training_points"]=points
			state["training_step"]=0
			state["training_hold"]=0.0
			state["training_times"]=[0.0,0.0,0.0]
			state["training_terminal_data"]={}
			state["training_terminal_running"]=false
			state["training_terminal_pos"]=base
			state["training_terminal_elapsed"]=0.0
			checkpoint=points[0]
		elif task[1]=="survey":
			var points:Array[Vector2]=[_spot(6.0*PI/4.0,310.0),_spot(4.0*PI/4.0,310.0),zone]
			if points[0].distance_to(points[1])<120.0 or points[0].distance_to(zone)<120.0:points[0]=_spot(0.0,310.0)
			if points[1].distance_to(zone)<120.0 or points[1].distance_to(points[0])<120.0:points[1]=_spot(PI,240.0)
			var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
			var authored:Array=site.get("survey_points",[])
			if authored.size()==3 and authored.all(func(point):return mission.is_spawn_pos_walkable(Vector2(point))):points.assign(authored)
			var posts:Array[Sprite2D]=[]
			for i in 3:
				var node:Sprite2D=station_prop as Sprite2D if i==2 else mission.spawn_prop("samples",points[i])
				node.texture=preload("res://assets/missions/sector_post_idle.svg")
				node.scale=Vector2.ONE*(52.0/node.texture.get_width())
				node.offset.y=-node.texture.get_height()*.28
				mission.attach_sector_signal(node)
				posts.append(node)
				if i!=2:_spawned.append(node)
			state["survey_points"]=points
			state["survey_posts"]=posts
			state["survey_durations"]=[17.0,18.0,22.0]
			state["survey_times"]=[0.0,0.0,0.0]
			state["survey_confirmed"]=[false,false,false]
			state["survey_entered"]=[false,false,false]
			state["survey_count"]=0
			state["survey_terminal_started"]=false
			state["survey_terminal_verified"]=false
			state["survey_pending"]=0
			checkpoint=points[0]
			return
		elif task[1] == "trace":
			if is_instance_valid(checkpoint_prop):
				_spawned.erase(checkpoint_prop)
				checkpoint_prop.queue_free()
				checkpoint_prop=null
			var points:Array[Vector2]=[]
			var marks:Array[Sprite2D]=[]
			var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
			var authored:Array=site.get("trace_points",[])
			for i in 3:
				var p:=_spot((float(i)*2.0+1.0)*TAU/6.0,135.0+float(i)*25.0)
				if authored.size()==3 and mission.is_spawn_pos_walkable(Vector2(authored[i])):p=Vector2(authored[i])
				points.append(p)
				var mark:Sprite2D=mission.spawn_prop("samples",p)
				mark.texture=preload("res://assets/missions/spore_trace.svg")
				mark.scale=Vector2.ONE*(37.0/mark.texture.get_width())
				mark.offset.y=-mark.texture.get_height()*.28
				marks.append(mark)
				_spawned.append(mark)
			state["trace_points"]=points
			state["trace_props"]=marks
			state["trace_confirmed"]=[false,false,false]
			state["traces"]=0
			state["trace_terminal_started"]=false
			state["trace_analysis_ready"]=false
			state["trace_terminal_verified"]=false
			checkpoint=points[0]
		elif task[1] == "archive":
			var points: Array[Vector2] = []
			var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
			var authored:Array=site.get("archive_points",[])
			if authored.size()==3 and authored.all(func(point):return mission.is_spawn_pos_walkable(Vector2(point))):
				points.assign(authored)
			else:
				for i in 3:points.append(_spot(float(i) * TAU / 3.0, 70.0))
			state["archive_points"] = points
			state["archive_times"] = [0.0, 0.0, 0.0]
			state["archive_step"] = 0
			state["archive_record_ids"] = CHRONICLE.records(int(mission.mission_seed),index)
			state["archive_hold"] = 0.0
			checkpoint = points[0]
		elif task[1] == "inventory":
			_ensure_inventory_points()
			stage_time=float(state.get("inventory_total",0.0))
			var points:Array=state.inventory_points
			var times:Array=state.inventory_times
			var per:=float(task[3])/3.0
			for i in points.size():
				if float(times[i])<per:
					checkpoint=points[i]
					break
	_spawn_wave(5 if task[1] in ["secure", "archive", "route_mark", "depot_archive"] else 3)


func instruction() -> String:
	if mode=="artillery_battery" and not route.is_empty() and stage<route.size():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if not bool(state.get("support_terminal_started",false)):return "1/2 · E — сверка лагерных знаков"
			if int(state.get("support_count",0))==2:return "1/2 · Обработка журнала · %dс · можно отойти" % maxi(0,ceili(6.0-float(state.get("support_hold",0.0)))) if bool(state.get("support_terminal_received",false)) else "1/2 · E — подпишите журнал лагеря"
		return "1/2 · Подтвердите два лагерных сигнала в любом порядке · %d/2" % int(state.get("support_count",0)) if int(state.get("support_count",0))<2 else "1/2 · Подтвердите общий журнал у доски"
	if mode=="deliver" and not route.is_empty() and stage<route.size():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			var collected:=int(state.get("dispatch_count",0))
			var opened:=bool(state.get("dispatch_terminal_started",false))
			if not opened:return "1/2 · E — журнал стола и квитанции независимо · %d/3"%collected if collected<3 else "1/2 · E — откройте журнал стола"
			if collected==3:return "1/2 · Реестр %dс · можно отойти"%maxi(0,ceili(float(route[0][3])*.4-float(state.get("dispatch_hold",0.)))) if bool(state.get("dispatch_terminal_verified",false)) else "1/2 · Полевой стол [E] — подтвердите реестр"
			return "1/2 · E — заберите квитанции в любом порядке · %d/3"%collected
		return "1/2 · Подойдите к трём отмеченным квитанциям · %d/3" % int(state.get("dispatch_count",0)) if int(state.get("dispatch_count",0))<3 else "1/2 · Подтвердите реестр у стола"
	if mode=="demolition" and not route.is_empty() and stage<route.size():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage==0:
				if not bool(state.get("depot_terminal_started",false)):return "1/4 · E — восстановите порядок страниц"
				var remaining:=maxi(0,ceili(float(route[0][3])-stage_time))
				return "1/4 · Обработка ведомости · %dс · можно отойти" % remaining if remaining>0 else "1/4 · Освободите площадку архива"
			if stage==2:return "3/4 · Обработка приёмки · %dс · можно отойти"%maxi(0,ceili(float(route[2][3])-stage_time)) if bool(state.get("depot_terminal_received",false)) else "3/4 · E — подпишите приём ведомости"
		if stage==0:return "1/4 · Сохраните ведомость; бланк у стола готовится независимо · %d%%" % roundi(100.0*float(state.get("receipt_prepared_time",0.0))/(float(route[2][3])*2.0/3.0))
		if stage==1:return ("2/4 · Отнесите ведомость на пост учета · G — положить" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "2/4 · Заберите сохраненную ведомость")+" · бланк %d%%" % roundi(100.0*float(state.get("receipt_prepared_time",0.0))/(float(route[2][3])*2.0/3.0))
		if stage==2:return "3/4 · Подтвердите получение архива у стола"
	if mode=="breach" and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2 and not bool(state.get("route_terminal_started",false)):return "E — сверка путевого листа у первой отметки"
			if stage==2 and bool(state.get("route_sheet_delivered",false)):return "3/4 · Лист принят · завершение" if bool(state.get("route_terminal_received",false)) else "3/4 · E — печати приёмки листа"
		if stage<2:return "Путевые отметки · %d/2 · ожидают подтверждения: %d" % [int(state.get("route_confirmed",0)),int(state.get("route_pending",0))] if int(state.get("route_pending",0))>0 else "Подтвердите две путевые отметки в любом порядке · %d/2" % int(state.get("route_confirmed",0))
		if stage==2:return "3/4 · Принесите схему прохода · G — положить" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "3/4 · Заберите собранную игровую схему"
		return "4/4 · Завершите проверку пропускного пункта" if mission.has_method("is_soviet_operation") and mission.is_soviet_operation() else "4/4 · Завершите исходную игровую проверку прохода"
	if mode=="defuse" and not route.is_empty():
		if stage==0:return "1/4 · Принесите учебную карточку к панели · G — положить" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "1/4 · Подберите учебную карточку"
		if stage in [1,2]:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
				return "%d/4 · Обработка · %dс · можно отойти" % [stage+1,maxi(0,ceili(float(route[stage][3])-stage_time))] if bool(state.get("training_terminal_running",false)) else "%d/4 · E — учебный терминал" % (stage+1)
			return "%d/4 · Сопоставьте символы в любом порядке · %d/3" % [stage+1,int(state.get("training_step",0))]
		return "4/4 · Завершите игровую проверку зоны"
	if mode=="clear" and not route.is_empty():
		if stage==0:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
				if not bool(state.get("survey_terminal_started",false)):return "1/2 · E — полевой планшет площадок"
				if int(state.get("survey_count",0))==3:return "1/2 · 3/3 · E — согласуйте печати реестра"
			var pending:=int(state.get("survey_pending",0))
			return "1/2 · Подтверждено %d/3 · ждут: %d · освободите площадки" % [int(state.get("survey_count",0)),pending] if pending>0 else "1/2 · Подтвердите три отмеченные площадки в любом порядке · %d/3" % int(state.get("survey_count",0))
		return "2/2 · Вернитесь к центральному сигналу и завершите задачу"
	if mode=="nests" and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage==0 and not bool(state.get("trace_terminal_started",false)):return "1/4 · E — планшет условных образцов"
			if stage==2:
				if bool(state.get("trace_analysis_ready",false)):return "3/4 · E — поставьте контрольные печати"
				var remaining:=maxi(0,ceili(float(route[2][3])-stage_time))
				return "3/4 · Анализ образца · %dс · оставайтесь в круге" % remaining if remaining>0 else "3/4 · Освободите площадку и вернитесь к анализатору"
		if stage==0:return "1/4 · Отметьте независимые следы в любом порядке · %d/3" % int(state.get("traces",0))
		if stage==1:return "2/4 · Отнесите игровой образец к анализатору · G — положить" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "2/4 · Подберите образец"
		if stage==2:return "3/4 · Дождитесь результата анализа рядом с маяком"
		return "4/4 · Завершите игровую задачу · %d/%d" % [_destroyed_nests_count(),_total_nests_count()]
	if mode == "blackbox_hack" and not route.is_empty():
		var count:=int(state.get("plane_record_count",0))
		var carried:=not cargo.is_empty() and is_instance_valid(cargo[0].carrier)
		if stage == 0:
			if carried:return "1–2/4 · Отнесите модуль к самолёту · записи %d/2 · G — положить" % count
			if count==2:return "1/4 · Записи сверены · заберите модуль памяти"
			return "1–2/4 · Заберите модуль или осмотрите две записи · %d/2" % count
		if stage == 1:
			return "2/4 · Подойдите к оставшимся записям и дождитесь сверки · %d/2" % count
		if state.get("data_retrieved",false):
			return "4/4 · Отнесите архив к маяку · G — положить" if carried else "4/4 · Подберите архив; затем доставьте его к маяку"
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if not bool(state.get("plane_terminal_started",false)):return "3/4 · Подойдите к самолёту [E] — очистите бортовой журнал"
			if bool(state.get("plane_terminal_read_complete",false)):return "3/4 · Чтение окончено · E — проведите ленту записи"
			return "3/4 · Чтение · %dс · можно отойти, затем вернитесь к ленте"%_plane_read_seconds()
		return "3/4 · Читается запись · оставайтесь в круге" if state.get("reading",false) else "3/4 · Чтение ждёт · вернитесь к самолёту"
	if mode == "upload" and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2:
				var recording:=bool(state.get("upload_terminal_started",false))
				var ready:=bool(state.get("upload_record_ready",false))
				var carrying:=cargo.any(func(item):return is_instance_valid(item.get("carrier")))
				if carrying:
					if not recording:return "1/3 · Принесите груз к станции · затем запись [E]"
					return "1/3 · Принесите груз к станции · запись готова" if ready else "1/3 · Принесите груз к станции · запись %dс"%_upload_record_seconds()
				if not recording:
					return "2/3 · E — контрольная запись" if stage==1 else "1–2/3 · E — контрольная запись; груз можно доставить отдельно"
				if ready:return "1/3 · Запись готова · подберите груз"
				return "2/3 · Запись %dс · можно отойти"%_upload_record_seconds() if stage==1 else "1–2/3 · Запись %dс · можно отойти за грузом"%_upload_record_seconds()
			if int(state.get("packets",0))>=3:
				return "3/3 · Печати приняты · завершение" if bool(state.get("upload_terminal_verified",false)) else "3/3 · Все пакеты приняты · E — поставьте контрольные печати"
		if stage == 0:
			for item in cargo:
				if is_instance_valid(item.carrier):
					return "1–2/3 · Принесите груз к станции · G — положить"
			return "1–2/3 · Груз или контрольная запись" if not bool(state.get("upload_record_ready",false)) else "1/3 · Подберите аккумулятор"
		if stage == 1:
			return "2/3 · Подтвердите запись у архивной отметки"
		if state.get("jammed",false):
			return "3/3 · Пауза передачи · восстановите игровую зону"
		if not state.get("online",false):
			return "3/3 · Передача ждёт · вернитесь к станции"
		if float(state.get("ack_delay",0.0))>0.0:
			return "3/3 · Пакет принят · ожидание подтверждения"
		return "3/3 · Передаётся пакет %d/3 · оставайтесь в круге" % mini(3,int(state.get("packets",0))+1)
	if mode == "search" and not route.is_empty():
		if stage<2 and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			var label:="Настройка маяка" if stage==0 else "Расшифровка секторов"
			if stage==1 and state.get("search_bearing_records",[]).is_empty():return "2/3 · Уточняются поисковые секторы"
			return "%d/3 · %s · %dс · можно отойти"%[stage+1,label,maxi(0,ceili(float(route[stage][3])-stage_time))] if bool(state.get("search_terminal_running",false)) else ("%d/3 · E — очистите поисковую запись"%[stage+1] if stage==0 else "%d/3 · E — %s"%[stage+1,label.to_lower()])
		if stage == 0:
			return "1/3 · Настройте поисковый маяк"
		if stage == 1:
			return "2/3 · Изучите найденную подсказку"
		if cargo.is_empty() and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if bool(state.get("search_terminal_accepted",false)):return "3/3 · Учёт принят · завершение"
			return "3/3 · Сдано %d/%d · E — подпишите реестр находок"%[int(state.get("delivered",0)),int(params.get("count",3))]
		var count:=int(params.get("count",3))
		var found:=int(state.get("found",0))
		var delivered:=int(state.get("delivered",0))
		return "3/3 · Найдено %d/%d · сдано %d/%d · сектора на карте; донесите к маяку" % [found,count,delivered,count]
	if mode == "rescue" and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage==0 and not bool(state.get("rescue_terminal_started",false)):return "1/4 · E — журнал и путевая отметка · %d/2"%int(state.get("rescue_prep_count",0))
			if stage==0:
				var seconds:=maxi(0,ceili(float(route[0][3])-stage_time))
				return "1/4 · Подготовка поста · %dс · можно отойти"%seconds if seconds>0 else "1/4 · Подготовка завершена · освободите пост"
			if bool(state.get("rescue_receipt_pending",false)):
				if bool(state.get("rescue_terminal_received",false)):return "4/4 · Учёт принят · завершение"
				return "4/4 · спасено %d/%d · E — подтвердите учёт"%[int(state.get("rescued",0)),int(params.get("count",2))]
		if stage == 0:
			return "1/4 · Подготовьте путь к месту спасения"
		if stage == 1:
			return "2/4 · Заберите ключи у отмеченного поста"
		if not state.get("cage_opened",false):
			return "3/4 · Подойдите к клетке · открытие %d%%"%roundi(clampf(float(state.get("open_progress",0.)),0.,1.)*100.)
		var waiting:=0;var following:=0
		for survivor in state.get("prisoners",[]):
			if bool(survivor.get("rescued",false)) or bool(survivor.get("dead",false)):continue
			if int(survivor.get("owner",0))<=0:waiting+=1
			else:following+=1
		var rescued:=int(state.get("rescued",0));var total:=int(params.get("count",2))
		if waiting>0:return "4/4 · E — возьмите выживших: ждут %d, идут %d · спасено %d/%d"%[waiting,following,rescued,total]
		return "4/4 · Ведите выживших к площадке · спасено %d/%d"%[rescued,total]
	if mode == "escort" and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2:
				var recording:=bool(state.get("escort_terminal_started",false))
				var ready:=bool(state.get("escort_check_ready",false))
				var carrying:=cargo.any(func(item):return is_instance_valid(item.get("carrier")))
				var seconds:=_escort_check_seconds()
				if carrying:
					if not recording:return "1/4 · Донесите груз к джипу · затем лист [E]"
					return "1/4 · Донесите груз к джипу · G — положить"
				if not recording:return "2/4 · E — путевой лист" if stage==1 else "1–2/4 · E — путевой лист; доставьте груз независимо"
				if ready:return "1/4 · Ведомость готова · подберите груз"
				if seconds==0:return "2/4 · Ведомость готовится · освободите площадку" if stage==1 else "1–2/4 · Подберите груз; освободите площадку"
				return "2/4 · Ведомость %dс · можно отойти"%seconds if stage==1 else "1–2/4 · Ведомость %dс · можно отойти за грузом"%seconds
			if bool(state.get("unloading",false)) and float(state.get("unload_progress",0.0))>=1.0:
				return "4/4 · Приёмка подтверждена · завершение" if bool(state.get("escort_terminal_received",false)) else "4/4 · E — подтвердите приёмку груза"
		if stage == 0:
			for item in cargo:
				if is_instance_valid(item.carrier):
					return "1–2/4 · Донесите груз к джипу · G — положить"
			return "1–2/4 · Груз или путевая ведомость" if not bool(state.get("escort_check_ready",false)) else "1/4 · Подберите груз для колонны"
		if stage == 1:
			return "2/4 · Подтвердите ведомость у путевой отметки"
		if state.get("unloading", false):
			return "4/4 · Примите груз рядом с остановившимся джипом"
		if state.get("blocked_by_barricade", false):
			return "3/4 · Удерживайте E у упавших веток"
		if state.get("escort_waiting", false):
			return "3/4 · Колонна ждёт сопровождающих"
		return "3/4 · Сопровождайте джип по маршруту"
	if mode == "destroy" and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2:
				var recording:=bool(state.get("warehouse_terminal_started",false))
				var count:=int(state.get("inventory_confirmed",0))
				var carrying:=cargo.any(func(item):return is_instance_valid(item.get("carrier")))
				if carrying:return "1/4 · Донесите ведомость · затем раскладка [E]" if not recording else "1/4 · Донесите ведомость · партии %d/3 · G — положить"%count
				if not recording:return "2/4 · E — распределите листы ведомости" if stage==1 else "1–2/4 · E — распределите листы ведомости, ведомость можно принести независимо"
				if stage==0:return "1/4 · Партии 3/3 · подберите ведомость" if count>=3 else "1–2/4 · Подберите ведомость или проверьте партии · %d/3"%count
				return "2/4 · Проверьте партии в любом порядке · %d/3"%count
			if stage==2:return "3/4 · Учёт ведомости · %dс · можно отойти"%maxi(0,ceili(float(route[2][3])-stage_time)) if bool(state.get("warehouse_terminal_reading",false)) else "3/4 · E — осмотрите учётные предметы"
		if stage == 0:
			for item in cargo:
				if is_instance_valid(item.carrier):
					return "1–2/4 · Донесите ведомость · партии %d/3 · G — положить" % int(state.get("inventory_confirmed",0))
			return "1–2/4 · Ведомость или осмотр партий · %d/3" % int(state.get("inventory_confirmed",0))
		if stage == 1:
			return "2/4 · Проверьте отмеченные партии · %d/3" % int(state.get("inventory_confirmed",0))
		if stage == 2:
			return "3/4 · Дождитесь учёта ведомости у склада"
		return "4/4 · Завершите задачу склада"
	if mode == "boss" and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage==0:return "1/4 · Обработка донесения · %dс · можно отойти"%maxi(0,ceili(float(route[0][3])-stage_time)) if bool(state.get("commander_terminal_started",false)) else "1/4 · E — осмотрите найденные материалы"
			if stage==2 and int(state.get("archive_step",0))==3:return "3/4 · E — подтвердите хронологию записей"
		if stage == 0:
			return "1/4 · Изучите найденное сообщение у отметки"
		if stage == 1:
			for item in cargo:
				if is_instance_valid(item.carrier):
					return "2/4 · Принесите журнал в архив · G — положить"
			return "2/4 · Подберите журнал наблюдений"
		if stage == 2:
			return "3/4 · Архив %d/3 · сверяйте записи в любом порядке" % int(state.get("archive_step", 0))
		return "4/4 · Старший появился" if mission.has_method("is_vietnam_operation") and mission.is_vietnam_operation() else ("4/4 · Командир С-7 появился" if mission.has_method("is_soviet_operation") and mission.is_soviet_operation() else "4/4 · Заражённый командир появился")
	if mode == "flag":
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2:
				var recording:=bool(state.get("capture_terminal_started",false))
				var ready:=bool(state.get("capture_site_ready",false))
				var carrying:=cargo.any(func(item):return is_instance_valid(item.get("carrier")))
				var seconds:=_capture_site_seconds()
				if carrying:return "1/4 · Полотно в пути · E — журнал поста" if not recording else "2/4 · Полотно в пути · несите к мачте (G — положить)"
				if not recording:return "1/4 · E — открыть журнал поста" if bool(state.get("capture_delivered",false)) else "1/4 · E — журнал поста; полотно можно доставить отдельно"
				if ready:return "2/4 · Площадка готова · подберите свёрнутый флаг"
				if seconds==0:return "1/4 · Освободите площадку" if bool(state.get("capture_delivered",false)) else "1/4 · Подберите полотно; освободите площадку"
				return "1/4 · Площадка %dс · можно отойти"%seconds if bool(state.get("capture_delivered",false)) else "1/4 · Площадка %dс · можно отойти за полотном"%seconds
			if stage>=2 and int(state.get("phase",1))==1 and not bool(state.get("capture_terminal_verified",false)):return "3/4 · E — зарегистрируйте пост у мачты"
		if stage<2:
			var site_ready:=bool(state.get("capture_site_ready",false))
			var delivered:=bool(state.get("capture_delivered",false))
			var site_pct:=roundi(clampf(float(state.get("capture_site_time",0.0))/float(route[0][3]),0.,1.)*100.0)
			if not site_ready and not delivered:return "1/4 · Две роли: площадка %d%%, принести полотно к мачте" % site_pct
			if not site_ready:return "1/4 · Полотно доставлено; завершите площадку %d%%" % site_pct
			for item in cargo:
				if is_instance_valid(item.carrier):return "2/4 · Площадка готова · несите полотно к мачте (G — положить)"
			return "2/4 · Площадка готова · подберите свёрнутый флаг"
		if int(state.get("phase", 1)) == 1:
			if state.get("contested", false):
				return "3/4 · Подъём флага приостановлен"
			if state.get("raising", false):
				return "3/4 · Подъём флага · оставайтесь в круге"
			return "3/4 · Войдите в круг, чтобы поднять флаг"
		return "4/4 · Флаг поднят · дождитесь закрепления зоны"
	if mode in ["deliver", "artillery_battery"] and not cargo.is_empty():
		if load_progress > 0.0:
			return "Заряжание · оставайтесь у пушки %.1f с" % ((1.0 - load_progress) * SHELL_LOAD_TIME)
		for item in cargo:
			if is_instance_valid(item.carrier):
				return "Несите снаряд к пушке · G — положить"
		return "Подойдите к снаряду, чтобы поднять его"
	if not cargo.is_empty():
		if stage < route.size():
			if is_instance_valid(cargo[0].carrier):
				return DELIVERY_HINTS[mode] + " · G — положить"
			return str(route[stage][0]) + " · подбор на ходу"
		for item in cargo:
			if is_instance_valid(item.carrier):
				return "Несите заряд к складу · G — положить" if mode == "demolition" else "Несите документы к маяку · G — положить"
		return "Подберите заряд для подрыва склада" if mode == "demolition" else "Заберите документы из тайника"
	if stage < route.size():
		var task: Array = route[stage]
		if task[1] == "keys":
			return task[0]
		if task[1] == "secure" and stage_time >= task[3]:
			return "Уничтожьте врагов внутри круга"
		return str(task[0]) + " · оставайтесь в круге"
	if mode == "escort" and state.get("blocked_by_barricade", false):
		return "Удерживайте E у завала 3 секунды"
	if mode == "demolition" and state.get("armed", false):
		return "Отойдите за пределы круга!"
	if mode == "upload":
		if state.get("jammed", false):
			return "Связь прервана · зачистите круг и вернитесь к радио"
		if state.get("online", false):
			return "Передача идёт · не подпускайте противников к радио" if mission.has_method("is_soviet_operation") and mission.is_soviet_operation() else "Передача идёт · не подпускайте зомби к радио"
		return "Войдите в круг, чтобы запустить передачу"
	if mode == "flag" and state.get("contested", false):
		return "Захват остановлен · выбейте противников из круга" if mission.has_method("is_soviet_operation") and mission.is_soviet_operation() else "Захват остановлен · выбейте зомби из круга"
	if mode == "flag" and state.get("phase", 1) == 2:
		return "Оставайтесь у флага и отбейте контратаку"
	if mode == "defuse":
		return "Расстреляйте обнаруженные мины с расстояния"
	if mode in ["destroy", "breach"]:
		return "Стреляйте по бочкам с безопасного расстояния"
	if mode == "nests":
		return "Стреляйте по гнёздам, пока они не разрушены"
	if mode == "rescue" and not state.get("cage_opened", false):
		return "Ключи у вас · подойдите к замку клетки"
	if mode == "rescue" and state.get("cage_opened", false):
		return "E — возьмите выжившего под сопровождение · ведите к эвакуации"
	return str(definition.get("desc", ""))


func _tick_stage(delta: float) -> void:
	if mode=="flag" and stage<2:
		_tick_capture_preparation(delta)
		return
	if mode=="escort" and stage<2:
		_tick_escort_preparation(delta)
		return
	if mode=="upload" and stage<2:
		_tick_upload_record(delta)
		return
	if mode=="blackbox_hack" and stage<2:
		_tick_plane_records(delta)
		return
	if mode=="destroy" and stage==2 and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
		_tick_warehouse_terminal_processing(delta)
		return
	if mode=="boss" and stage==0 and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
		_tick_commander_terminal_preparation(delta)
		return
	if mode=="rescue" and stage==0 and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
		_tick_rescue_terminal_preparation(delta)
		return
	if mode=="search" and stage<2 and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
		_tick_search_terminal(delta)
		return
	if mode=="breach" and stage<2:
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("route_terminal_started",false)):return
		_tick_paper_route(delta)
		return
	if mode=="breach" and stage==2 and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
		if not bool(state.get("route_sheet_delivered",false)):
			if cargo.is_empty():return
			_tick_cargo()
			if cargo.is_empty():
				state["route_sheet_delivered"]=true
				mission.notify_objective_message(self,instruction())
			return
		if not bool(state.get("route_terminal_received",false)):return
		stage+=1
		_begin_stage()
		mission.notify_objective_message(self,instruction())
		return
	var task: Array = route[stage]
	if mode=="demolition" and stage<2:
		_advance_receipt_preparation(delta)
	var paper_terminal:bool=mode=="demolition" and stage in [0,2] and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled()
	if paper_terminal and not bool(state.get("depot_terminal_started" if stage==0 else "depot_terminal_received",false)):return
	if mode=="destroy" and stage==0:
		# Independent stock inspection is available while another player carries the ledger.
		_advance_inventory(delta,float(route[1][3]))
	if task[1]=="support_relay":
		_tick_support_relay(delta,float(task[3]))
		return
	if task[1]=="dispatch":
		_tick_dispatch(delta,float(task[3]))
		return
	if task[1]=="calibration":
		_tick_calibration(delta,float(task[3]))
		return
	if task[1]=="survey":
		_tick_survey(delta)
		return
	if task[1]=="trace":
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("trace_terminal_started",false)):return
		_tick_trace(float(task[3]))
		return
	if task[1] == "archive":
		_tick_archive(delta, float(task[3]))
		return
	if task[1] == "inventory":
		_tick_inventory(delta, float(task[3]))
		return
	if not cargo.is_empty():
		_tick_cargo()
		if not cargo.is_empty():
			return
	elif task[1] == "keys":
		if not mission.any_player_in_radius(checkpoint, 32.0):
			return
		(checkpoint_prop as Sprite2D).texture = preload("res://assets/missions/empty_board.svg")
		checkpoint_prop = null
		_spawn_wave(4)
	else:
		if not paper_terminal and not mission.any_player_in_radius(checkpoint, 78.0):
			return
		var duration := float(task[3])
		if stage_time < duration * 0.5 and stage_time + delta >= duration * 0.5:
			_spawn_wave(4)
		stage_time = minf(duration, stage_time + delta)
		if stage_time < duration:
			return
		if task[1] in ["secure","route_mark","depot_archive"] and not mission.enemies_in_radius(checkpoint, 78.0).is_empty():
			return
		if mode=="nests" and stage==2 and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if not bool(state.get("trace_analysis_ready",false)):
				state["trace_analysis_ready"]=true
				mission.notify_objective_message(self,"АНАЛИЗ ГОТОВ · E — ПОСТАВЬТЕ ПЕЧАТИ")
			if not bool(state.get("trace_terminal_verified",false)):return
		if task[1]=="depot_archive":
			state["archive_secured"]=true
			if is_instance_valid(checkpoint_prop) and checkpoint_prop is Sprite2D:checkpoint_prop.texture=preload("res://assets/missions/depot_archive_open.svg")
			mission.notify_objective_message(self,"АРХИВ СОХРАНЕН")
		if task[1]=="depot_receipt":
			state["archive_verified"]=true
			if is_instance_valid(checkpoint_prop) and checkpoint_prop is Sprite2D:
				checkpoint_prop.self_modulate=Color.WHITE
				checkpoint_prop.texture=preload("res://assets/missions/depot_receipt_checked.svg")
			mission.notify_objective_message(self,"ПОЛУЧЕНИЕ АРХИВА ПОДТВЕРЖДЕНО")
		if task[1]=="route_mark":
			state["route_confirmed"]=int(state.get("route_confirmed",0))+1
			if is_instance_valid(checkpoint_prop) and checkpoint_prop is Sprite2D:
				checkpoint_prop.texture=preload("res://assets/missions/route_marker_checked.svg")
			mission.notify_objective_message(self,"ОТМЕТКА ПРИНЯТА · %d/2" % int(state["route_confirmed"]))
	stage += 1
	_begin_stage()
	mission.notify_objective_message(self, instruction())


# Preparing an ordinary blank ledger can happen while someone else
# preserves/carries the fictional archive. The last third of the original
# receipt timer must still be completed after the document is received.
func _advance_receipt_preparation(delta:float)->void:
	var desk:Sprite2D=state.get("receipt_desk")
	if not is_instance_valid(desk):return
	var duration:=float(route[2][3])
	var cap:=duration*2.0/3.0
	var old:=float(state.get("receipt_prepared_time",0.0))
	if old>=cap:return
	var pos:Vector2=state.get("receipt_pos",zone)
	var active:=false
	for actor in mission.alive_players():
		var d:float=actor.global_position.distance_to(pos)
		if d>78.0 or actor.carrying_cargo:continue
		if stage==0 and actor.global_position.distance_to(checkpoint)<=d:continue
		active=true
		break
	if not active:return
	var value:=minf(cap,old+delta)
	state["receipt_prepared_time"]=value
	if old<duration*.5 and value>=duration*.5:_spawn_wave(4)
	if value>=cap:
		desk.self_modulate=Color(1.12,1.08,.90)
		mission.notify_objective_message(self,"БЛАНК ПОДГОТОВЛЕН · ОЖИДАЕТ ВЕДОМОСТЬ")


# Two ordinary fictional waypoints retain separate timers.
func _tick_paper_route(delta:float)->void:
	var points:Array=state.get("route_points",[])
	var markers:Array=state.get("route_markers",[])
	var times:Array=state.get("route_times",[])
	var checked:Array=state.get("route_checked",[])
	if points.size()!=2 or times.size()!=2:return
	var occupied:Dictionary={}
	for p in mission.alive_players():
		var nearest:=-1
		var distance:=78.0
		for i in 2:
			var d:float=p.global_position.distance_to(points[i])
			if not bool(checked[i]) and d<=distance:
				distance=d
				nearest=i
		if nearest>=0:occupied[nearest]=true
	var count:=0
	var pending:=0
	var next:=-1
	for i in 2:
		var duration:=float(route[i][3])
		if not bool(checked[i]) and occupied.has(i):
			var before:=float(times[i])
			times[i]=minf(duration,before+delta)
			if before<duration*.5 and float(times[i])>=duration*.5:_spawn_wave(4)
			if float(times[i])>=duration and mission.enemies_in_radius(points[i],78.0).is_empty():
				checked[i]=true
				if is_instance_valid(markers[i]):
					markers[i].texture=preload("res://assets/missions/route_marker_checked.svg")
				mission.notify_objective_message(self,"ПУТЕВАЯ ОТМЕТКА %d ПРИНЯТА"%(i+1))
		if bool(checked[i]):count+=1
		else:
			if next<0:next=i
			if float(times[i])>=duration:pending+=1
	if int(state.get("route_confirmed",0))==0 and count>=1:_spawn_wave(5)
	state["route_confirmed"]=count
	state["route_pending"]=pending
	stage=count
	if next>=0:
		checkpoint=points[next]
		checkpoint_prop=markers[next]
		stage_time=float(times[next])
		return
	_begin_stage()
	mission.notify_objective_message(self,instruction())


# Fictional logistics receipt: the paper waypoint and ordinary carry role
# are independent. Retain the previous total preparation time.
func _begin_escort_check()->void:
	var spot:=zone
	for angle in [PI*1.25,PI*.25,PI*.75,PI*1.75]:
		var candidate:=_spot(float(angle),110.0)
		if candidate.distance_to(zone)>86.0 and mission.is_spawn_pos_walkable(candidate):
			spot=candidate
			break
	var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
	var authored:Vector2=site.get("escort_check",Vector2.INF)
	if authored!=Vector2.INF and mission.is_spawn_pos_walkable(authored):spot=authored
	var marker:Sprite2D=mission.spawn_prop("samples",spot)
	marker.texture=preload("res://assets/missions/route_marker_idle.svg")
	marker.scale=Vector2.ONE*(59.0/marker.texture.get_width())
	marker.offset.y=-marker.texture.get_height()*.28
	mission.attach_route_marker(marker)
	_spawned.append(marker)
	state["escort_check_pos"]=spot
	state["escort_check_marker"]=marker
	state["escort_check_time"]=0.0
	state["escort_check_ready"]=false
	state["escort_cargo_ready"]=false
	state["escort_loaded_lots"]=0
	state["escort_terminal_started"]=false
	state["escort_terminal_received"]=false

func _escort_check_seconds()->int:
	return maxi(0,ceili(float(route[1][3])-float(state.get("escort_check_time",0.0))))

func _tick_escort_preparation(delta:float)->void:
	var duration:=float(route[1][3])
	var pos:Vector2=state.get("escort_check_pos",zone)
	var terminal:bool=mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled()
	var prep_active:bool=bool(state.get("escort_terminal_started",false)) if terminal else mission.any_player_in_radius(pos,44.0)
	if not bool(state.get("escort_check_ready",false)) and prep_active:
		var before:=float(state.get("escort_check_time",0.0))
		var after:=minf(duration,before+delta)
		if before<duration*.5 and after>=duration*.5:_spawn_wave(4)
		state["escort_check_time"]=after
		if after>=duration and mission.enemies_in_radius(zone,78.0).is_empty():
			state["escort_check_ready"]=true
			var marker:Sprite2D=state.get("escort_check_marker")
			if is_instance_valid(marker):marker.texture=preload("res://assets/missions/route_marker_checked.svg")
			mission.notify_objective_message(self,"ПУТЕВАЯ ВЕДОМОСТЬ ПОДТВЕРЖДЕНА")
	if not bool(state.get("escort_cargo_ready",false)):
		if not cargo.is_empty():_tick_cargo()
		if cargo.is_empty():
			state["escort_cargo_ready"]=true
			mission.notify_objective_message(self,"ГРУЗ ПРИНЯТ К ОТПРАВЛЕНИЮ")
	if bool(state.get("escort_check_ready",false)) and bool(state.get("escort_cargo_ready",false)):
		var marker:Sprite2D=state.get("escort_check_marker")
		if is_instance_valid(marker):
			_spawned.erase(marker)
			marker.queue_free()
		stage=2
		_begin_stage()
		mission.notify_objective_message(self,instruction())
	elif bool(state.get("escort_cargo_ready",false)):
		stage=1
		checkpoint=pos
		stage_time=float(state.get("escort_check_time",0.0))
	else:
		stage=0
		stage_time=0.0


# Independent fictional archive paperwork. This is only the existing
# game timer and ordinary carried prop; no real communications logic.
func _begin_upload_record()->void:
	var pos:Vector2=_stage_points[1]
	var mark:Sprite2D=_stage_props[1] as Sprite2D
	if is_instance_valid(mark):
		mark.texture=preload("res://assets/missions/route_marker_idle.svg")
		mark.scale=Vector2.ONE*(59.0/mark.texture.get_width())
		mark.offset.y=-mark.texture.get_height()*.28
		mission.attach_route_marker(mark)
	state["upload_record_pos"]=pos
	state["upload_record_marker"]=mark
	state["upload_record_time"]=0.0
	state["upload_record_ready"]=false
	state["upload_cargo_ready"]=false
	state["upload_terminal_started"]=false
	state["upload_terminal_verified"]=false

func _upload_record_seconds()->int:
	return maxi(0,ceili(float(route[1][3])-float(state.get("upload_record_time",0.0))))

func _tick_upload_record(delta:float)->void:
	var pos:Vector2=state.get("upload_record_pos",zone)
	var duration:=float(route[1][3])
	var terminal:bool=mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled()
	var prep_active:bool=bool(state.get("upload_terminal_started",false)) if terminal else mission.any_player_in_radius(pos,78.0)
	if not bool(state.get("upload_record_ready",false)) and prep_active:
		var before:=float(state.get("upload_record_time",0.0))
		var after:=minf(duration,before+delta)
		if before<duration*.5 and after>=duration*.5:_spawn_wave(4)
		state["upload_record_time"]=after
		if after>=duration:
			state["upload_record_ready"]=true
			var mark:Sprite2D=state.get("upload_record_marker")
			if is_instance_valid(mark):mark.texture=preload("res://assets/missions/route_marker_checked.svg")
			mission.notify_objective_message(self,"КОНТРОЛЬНАЯ ЗАПИСЬ ПОДТВЕРЖДЕНА")
	if not bool(state.get("upload_cargo_ready",false)):
		if not cargo.is_empty():_tick_cargo()
		if cargo.is_empty():
			state["upload_cargo_ready"]=true
			mission.notify_objective_message(self,"ГРУЗ У СТАНЦИИ ПРИНЯТ")
	if bool(state.get("upload_record_ready",false)) and bool(state.get("upload_cargo_ready",false)):
		stage=2
		_begin_stage()
		mission.notify_objective_message(self,instruction())
	elif bool(state.get("upload_cargo_ready",false)):
		stage=1
		checkpoint=pos
		stage_time=float(state.get("upload_record_time",0.0))
	else:
		stage=0
		stage_time=0.0


# Two fictional paper records around the wreck; each is independently
# assigned to the nearest operative. Existing module delivery stays separate.
func _begin_plane_records()->void:
	var points:Array[Vector2]=[]
	var notes:Array[Sprite2D]=[]
	var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
	var authored:Array=site.get("plane_record_points",[])
	var valid:=authored.size()==2 and authored.all(func(point):return mission.is_spawn_pos_walkable(Vector2(point)))
	for i in 2:
		var pos:=zone
		if valid:pos=Vector2(authored[i])
		else:
			for k in 8:
				var candidate:=_spot(PI*.25+float(i)*PI+float(k)*PI/4.0,145.0)
				if candidate.distance_to(zone)<85.0 or not mission.is_spawn_pos_walkable(candidate):continue
				if not points.is_empty() and candidate.distance_to(points[0])<92.0:continue
				if not cargo.is_empty() and candidate.distance_to(cargo[0].box.global_position)<90.0:continue
				pos=candidate
				break
		points.append(pos)
		var note:Sprite2D=mission.spawn_prop("samples",pos)
		note.texture=preload("res://assets/missions/depot_receipt_idle.svg")
		note.scale=Vector2.ONE*(50.0/note.texture.get_width())
		note.offset.y=-note.texture.get_height()*.28
		mission.attach_archive_seal(note)
		notes.append(note)
		_spawned.append(note)
	state["plane_record_points"]=points
	state["plane_record_notes"]=notes
	state["plane_record_times"]=[0.0,0.0]
	state["plane_record_total"]=0.0
	state["plane_record_count"]=0
	state["plane_module_ready"]=false

func _tick_plane_records(delta:float)->void:
	var points:Array=state.get("plane_record_points",[])
	var notes:Array=state.get("plane_record_notes",[])
	var times:Array=state.get("plane_record_times",[])
	var total:=float(route[1][3])
	var per:=total/2.0
	var occupied:Dictionary={}
	for p in mission.alive_players():
		var nearest:=-1
		var distance:=44.0
		for i in points.size():
			var d:float=p.global_position.distance_to(points[i])
			if float(times[i])<per and d<=distance:
				distance=d
				nearest=i
		if nearest>=0:occupied[nearest]=true
	var before:=float(state.get("plane_record_total",0.0))
	var progress:=0.0
	var count:=0
	var next:=-1
	for i in points.size():
		var old:=float(times[i])
		if old<per and occupied.has(i):times[i]=minf(per,old+delta)
		var value:=float(times[i])
		progress+=value
		if value>=per:
			count+=1
			if old<per:
				if is_instance_valid(notes[i]):notes[i].texture=preload("res://assets/missions/depot_receipt_checked.svg")
				mission.notify_objective_message(self,"ЗАПИСЬ %d ПОДТВЕРЖДЕНА"%(i+1))
		elif next<0:next=i
	state["plane_record_total"]=progress
	state["plane_record_count"]=count
	if before<total*.5 and progress>=total*.5:_spawn_wave(4)
	if not bool(state.get("plane_module_ready",false)):
		if not cargo.is_empty():_tick_cargo()
		if cargo.is_empty():
			state["plane_module_ready"]=true
			mission.notify_objective_message(self,"МОДУЛЬ ПРИНЯТ")
	if count==2 and bool(state.get("plane_module_ready",false)):
		stage=2
		_begin_stage()
		mission.notify_objective_message(self,instruction())
	elif bool(state.get("plane_module_ready",false)):
		stage=1
		stage_time=progress
		if next>=0:checkpoint=points[next]
	else:
		stage=0
		stage_time=0.0


func _capture_site_seconds()->int:
	return maxi(0,ceili(float(route[0][3])-float(state.get("capture_site_time",0.0))))

# Opening the actual paper log at the existing route board is the
# initial action. The carried item remains entirely independent.
func capture_prepare_offer()->Dictionary:
	if mode!="flag" or done or failed or stage>=2 or not bool(state.get("started",false)) or bool(state.get("capture_terminal_started",false)):return {}
	var marker:Variant=state.get("capture_site_marker")
	if not is_instance_valid(marker) or not marker.visible:return {}
	return {"pos":marker.global_position,"caption":"ОТКРЫТЬ ЖУРНАЛ ПОСТА","radius":42.}

func perform_capture_prepare(actor:PlayerEntity)->bool:
	var offer:=capture_prepare_offer()
	if offer.is_empty() or not is_instance_valid(actor) or actor.global_position.distance_to(Vector2(offer.pos))>float(offer.radius):return false
	state["capture_terminal_started"]=true
	var marker:Sprite2D=state.capture_site_marker
	marker.texture=preload("res://assets/missions/route_marker_recording.svg")
	mission.notify_objective_message(self,"ЖУРНАЛ ОТКРЫТ · ПОДГОТОВКА ПОСТА, МОЖНО ОТОЙТИ")
	return true

func _tick_capture_preparation(delta:float)->void:
	var base:Vector2=state.get("capture_site",checkpoint)
	var duration:=float(route[0][3])
	var terminal:bool=mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled()
	var preparation_active:bool=bool(state.get("capture_terminal_started",false)) if terminal else mission.any_player_in_radius(base,78.)
	if not bool(state.get("capture_site_ready",false)) and preparation_active:
		var before:=float(state.get("capture_site_time",0.0))
		var after:=minf(duration,before+delta)
		if before<duration*.5 and after>=duration*.5:_spawn_wave(4)
		state["capture_site_time"]=after
		if after>=duration and mission.enemies_in_radius(base,78.0).is_empty():
			state["capture_site_ready"]=true
			var mark:Sprite2D=state.get("capture_site_marker")
			if is_instance_valid(mark):mark.texture=preload("res://assets/missions/route_marker_checked.svg")
			mission.notify_objective_message(self,"ПЛОЩАДКА ГОТОВА")
	if not bool(state.get("capture_delivered",false)):
		if not cargo.is_empty():_tick_cargo()
		if cargo.is_empty():
			state["capture_delivered"]=true
			mission.notify_objective_message(self,"ПОЛОТНО ДОСТАВЛЕНО")
	if bool(state.get("capture_site_ready",false)) and bool(state.get("capture_delivered",false)):
		stage=2;_begin_stage();mission.notify_objective_message(self,instruction())
	elif bool(state.get("capture_site_ready",false)):
		stage=1;stage_time=0.
	else:
		stage=0;stage_time=float(state.get("capture_site_time",0.0))


const SUPPORT_BOARD_ART:=[preload("res://assets/missions/support_board_0.svg"),preload("res://assets/missions/support_board_1.svg"),preload("res://assets/missions/support_board_2.svg")]

# Fictional camp acknowledgement, independent of all weapon/device systems.
# Each player may help at one marker; a lone player completes the same two sequentially.
func _tick_support_relay(delta:float,duration:float)->void:
	var terminal:bool=mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled()
	if terminal and not bool(state.get("support_terminal_started",false)):
		checkpoint=state.get("support_base",zone)
		return
	var points:Array=state.get("support_points",[])
	var posts:Array=state.get("support_posts",[])
	var times:Array=state.get("support_times",[])
	var acked:Array=state.get("support_acked",[])
	if points.size()!=2:return
	var count:=0
	var old_count:=int(state.get("support_count",0))
	var per:=8.0
	stage_time=0.0
	var next:=-1
	# Each participant confirms one nearby unfinished fictional marker.
	var occupied:Dictionary={}
	for p in mission.alive_players():
		var nearest:=-1
		var distance:=44.0
		for i in points.size():
			var d:float=p.global_position.distance_to(points[i])
			if not bool(acked[i]) and d<=distance:
				distance=d
				nearest=i
		if nearest>=0:occupied[nearest]=true
	for i in 2:
		if not bool(acked[i]) and occupied.has(i):
			times[i]=minf(per,float(times[i])+delta)
			if float(times[i])>=per:
				acked[i]=true
				if is_instance_valid(posts[i]):posts[i].texture=preload("res://assets/missions/support_lantern_checked.svg")
				mission.notify_objective_message(self,"ЛАГЕРНЫЙ СИГНАЛ ПОДТВЕРЖДЕН")
		stage_time+=float(times[i])
		if bool(acked[i]):count+=1
		elif next<0:next=i
	state["support_count"]=count
	var board:Sprite2D=state.get("support_board")
	if is_instance_valid(board) and count!=old_count:board.texture=SUPPORT_BOARD_ART[count]
	if next>=0:
		checkpoint=points[next]
		return
	checkpoint=state.get("support_base",zone)
	if terminal and not bool(state.get("support_terminal_received",false)):return
	if not terminal and not mission.any_player_in_radius(checkpoint,45.0):
		stage_time+=float(state.get("support_hold",0.0))
		return
	var final_duration:=duration-2.0*per
	var hold:=minf(final_duration,float(state.get("support_hold",0.0))+delta)
	state["support_hold"]=hold
	stage_time+=hold
	if hold<final_duration:return
	state["support_verified"]=true
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,"ОБЩИЙ ЖУРНАЛ ПОДТВЕРЖДЕН")


const DISPATCH_DESK_ART:=[preload("res://assets/missions/dispatch_desk_0.svg"),preload("res://assets/missions/dispatch_desk_1.svg"),preload("res://assets/missions/dispatch_desk_2.svg"),preload("res://assets/missions/dispatch_desk_3.svg")]
const DISPATCH_OPEN_ART:=preload("res://assets/missions/dispatch_desk_open.svg")
const DISPATCH_TICKET_ART:=[preload("res://assets/missions/dispatch_ticket_medical.svg"),preload("res://assets/missions/dispatch_ticket_water.svg"),preload("res://assets/missions/dispatch_ticket_rations.svg")]
const DISPATCH_TICKET_NAMES:=["МЕДПУНКТ","ВОДА","ПАЙКИ"]

func dispatch_action_offer(slot:int)->Dictionary:
	if mode!="deliver" or stage!=0 or done or failed or not bool(state.get("started",false)):return {}
	if slot==0:
		var desk:Variant=state.get("dispatch_desk")
		if bool(state.get("dispatch_terminal_started",false)) or not is_instance_valid(desk) or not desk.visible:return {}
		return {"pos":desk.global_position,"caption":"ОТКРЫТЬ ЖУРНАЛ ДОСТАВКИ","radius":42.,"slot":0}
	var i:=slot-1
	var papers:Array=state.get("dispatch_papers",[])
	var found:Array=state.get("dispatch_found",[])
	if i<0 or i>=3 or papers.size()!=3 or found.size()!=3 or bool(found[i]):return {}
	var paper:Variant=papers[i]
	if not is_instance_valid(paper) or not paper.visible:return {}
	return {"pos":paper.global_position,"caption":"ЗАБРАТЬ · "+DISPATCH_TICKET_NAMES[i],"radius":30.,"slot":slot}

func _refresh_dispatch_desk()->void:
	var desk:Variant=state.get("dispatch_desk")
	if not is_instance_valid(desk):return
	var count:=int(state.get("dispatch_count",0))
	desk.texture=DISPATCH_OPEN_ART if count==0 and bool(state.get("dispatch_terminal_started",false)) else DISPATCH_DESK_ART[clampi(count,0,3)]

func _refresh_dispatch_checkpoint()->void:
	var points:Array=state.get("dispatch_points",[])
	var found:Array=state.get("dispatch_found",[])
	for i in mini(points.size(),found.size()):
		if not bool(found[i]):
			checkpoint=points[i];return
	checkpoint=state.get("dispatch_base",zone)

func perform_dispatch_action(slot:int,actor:PlayerEntity)->bool:
	var offer:=dispatch_action_offer(slot)
	if offer.is_empty() or not is_instance_valid(actor) or actor.global_position.distance_to(Vector2(offer.pos))>float(offer.radius):return false
	if slot==0:
		state["dispatch_terminal_started"]=true
		mission.notify_objective_message(self,"ЖУРНАЛ ОТКРЫТ · КВИТАНЦИИ МОЖНО СОБИРАТЬ НЕЗАВИСИМО")
	else:
		var i:=slot-1
		state.dispatch_found[i]=true
		state.dispatch_count=int(state.dispatch_count)+1
		state.dispatch_papers[i].hide()
		mission.notify_objective_message(self,"КВИТАНЦИЯ · "+DISPATCH_TICKET_NAMES[i]+" · %d/3"%int(state.dispatch_count))
	_refresh_dispatch_desk()
	_refresh_dispatch_checkpoint()
	stage_time=float(route[0][3])*.2*float(state.dispatch_count)
	return true


# Three harmless fictional camp receipts can be collected in any order.
# This record-keeping quest does not configure or control any weapon.
func _tick_dispatch(delta:float,duration:float)->void:
	var terminal:bool=mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled()
	if terminal:
		_refresh_dispatch_checkpoint()
		if int(state.get("dispatch_count",0))<3 or not bool(state.get("dispatch_terminal_started",false)) or not bool(state.get("dispatch_terminal_verified",false)):return
		var processing:=minf(duration*.4,float(state.get("dispatch_hold",0.0))+delta)
		state["dispatch_hold"]=processing
		stage_time=duration*.6+processing
		if processing<duration*.4:return
		state["dispatch_verified"]=true
		stage+=1
		_begin_stage()
		mission.notify_objective_message(self,"ЛАГЕРНЫЙ РЕЕСТР ПОДТВЕРЖДЕН")
		return
	var points:Array=state.get("dispatch_points",[])
	var papers:Array=state.get("dispatch_papers",[])
	var found:Array=state.get("dispatch_found",[])
	var count:=int(state.get("dispatch_count",0))
	var old_count:=count
	if points.size()!=3:return
	# Assign one receipt per operative; overlapping fallback positions
	# cannot be counted twice by one actor in the same update.
	var occupied:Dictionary={}
	for p in mission.alive_players():
		var nearest:=-1
		var distance:=30.0
		for i in points.size():
			var d:float=p.global_position.distance_to(points[i])
			if not bool(found[i]) and d<=distance:
				distance=d
				nearest=i
		if nearest>=0:occupied[nearest]=true
	for i in 3:
		if not bool(found[i]) and occupied.has(i):
			found[i]=true;count+=1
			if is_instance_valid(papers[i]):papers[i].hide()
			mission.notify_objective_message(self,"КВИТАНЦИЯ ПРИНЯТА · %d/3" % count)
	state["dispatch_count"]=count
	var desk:Sprite2D=state.get("dispatch_desk")
	if is_instance_valid(desk) and count!=old_count:desk.texture=DISPATCH_DESK_ART[count]
	stage_time=duration*.2*float(count)+float(state.get("dispatch_hold",0.0))
	if count<3:
		for i in 3:
			if not bool(found[i]):checkpoint=points[i];break
		return
	checkpoint=state.get("dispatch_base",zone)
	if terminal and not bool(state.get("dispatch_terminal_verified",false)):return
	if not terminal and not mission.any_player_in_radius(checkpoint,45.0):return
	var hold:=minf(duration*.4,float(state.get("dispatch_hold",0.0))+delta)
	state["dispatch_hold"]=hold
	stage_time=duration*.6+hold
	if hold<duration*.4:return
	state["dispatch_verified"]=true
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,"ЛАГЕРНЫЙ РЕЕСТР ПОДТВЕРЖДЕН")


const TRAINING_BOARD_ART:=[preload("res://assets/missions/training_board_0.svg"),preload("res://assets/missions/training_board_1.svg"),preload("res://assets/missions/training_board_2.svg"),preload("res://assets/missions/training_board_3.svg")]

# A simple fictional symbol-matching exercise; no information about, or
# simulation of, real detection/disarming equipment.
func _tick_calibration(delta:float,duration:float)->void:
	if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
		_tick_training_terminal(delta,duration)
		return
	var points:Array=state.get("training_points",[])
	var times:Array=state.get("training_times",[])
	if points.size()!=3 or times.size()!=3:return
	var per:=duration/3.0
	var occupied:Dictionary={}
	for p in mission.alive_players():
		var nearest:=-1
		var distance:=32.0
		for i in points.size():
			var d:float=p.global_position.distance_to(points[i])
			if float(times[i])<per and d<=distance:
				distance=d
				nearest=i
		if nearest>=0:occupied[nearest]=true
	var before:=stage_time
	var previous:=int(state.get("training_step",0))
	stage_time=0.0
	var count:=0
	var next:=-1
	for i in points.size():
		if occupied.has(i):times[i]=minf(per,float(times[i])+delta)
		stage_time+=float(times[i])
		if float(times[i])>=per:count+=1
		elif next<0:next=i
	state["training_step"]=count
	state["training_times"]=times
	state["training_hold"]=float(times[next]) if next>=0 else 0.0
	if before<duration*.5 and stage_time>=duration*.5:_spawn_wave(4)
	if count>previous:
		if is_instance_valid(checkpoint_prop) and checkpoint_prop is Sprite2D:checkpoint_prop.texture=TRAINING_BOARD_ART[count]
		mission.notify_objective_message(self,"СИМВОЛЫ ПОДТВЕРЖДЕНЫ · %d/3" % count)
	if next>=0:
		checkpoint=points[next]
		return
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


# Only an original fictional board's processing animation. This is
# independent of the legacy final objective and all weapon mechanics.
# 9 × 9 relative squares. Only the coarse cells of the existing
# three survey posts are transmitted, never a new destination.
static func survey_chart_cell(point:Vector2,origin:Vector2)->int:
	var grid:Vector2i=Vector2i(((point-origin+Vector2.ONE*450.)/100.).floor())
	return clampi(grid.x,0,8)+clampi(grid.y,0,8)*9

func field_terminal_offer()->Dictionary:
	var offer:=_field_terminal_offer_raw()
	if is_instance_valid(mission) and mission.has_method("is_soviet_operation") and mission.is_soviet_operation():
		return SovietFaction.regional_terminal_offer(offer)
	if is_instance_valid(mission) and mission.has_method("is_vietnam_operation") and mission.is_vietnam_operation():return VietnamFaction.regional_terminal_offer(offer)
	return offer

func _field_terminal_offer_raw()->Dictionary:
	if done or failed or not bool(state.get("started",false)):return {}
	if mode=="defuse" and stage in [1,2] and not bool(state.get("training_terminal_running",false)):
		return {"key":"training_%d"%stage,"kind":"match" if stage==1 else "rotate","pos":state.get("training_terminal_pos",checkpoint),"title":"ЛАБОРАТОРИЯ-4  /  УЧЕБНАЯ ПАНЕЛЬ %d"%stage}
	if mode=="blackbox_hack" and stage>=route.size() and not bool(state.get("data_retrieved",false)):
		if not bool(state.get("plane_terminal_started",false)):
			return {"key":"plane_start","kind":"restore","pos":zone,"title":"РАНЧ ХЭНД  /  ОЧИСТКА БОРТОВОГО ЖУРНАЛА","record":["БОРТОВОЙ ЖУРНАЛ · ЛОТОС","АРХИВНАЯ ЗАПИСЬ СОХРАНЕНА","ПЕРЕДАТЬ ЛИСТ НА ЧТЕНИЕ"]}
		if bool(state.get("plane_terminal_read_complete",false)) and not bool(state.get("plane_terminal_verified",false)):
			return {"key":"plane_record","kind":"arcade","pos":zone,"title":"ДЕЛЬТА-9  /  ЛЕНТА БОРТОВОЙ ЗАПИСИ"}
	if mode=="artillery_battery" and stage==0:
		if not bool(state.get("support_terminal_started",false)):
			return {"key":"support_camp_signs","kind":"match","pos":state.get("support_base",zone),"title":"ЛОТОС-СЕВЕР  /  ЛАГЕРНЫЕ ЗНАКИ"}
		if int(state.get("support_count",0))==2 and not bool(state.get("support_terminal_received",false)):
			return {"key":"support_camp_journal","kind":"roster","pos":state.get("support_base",zone),"title":"ЛОТОС-СЕВЕР  /  ЖУРНАЛ ЛАГЕРЯ"}
	if mode=="nests":
		if stage==0 and not bool(state.get("trace_terminal_started",false)):
			return {"key":"trace_mosaic","kind":"lines","pos":zone,"title":"ЛАБОРАТОРИЯ-4  /  УСЛОВНЫЕ ОБРАЗЦЫ"}
		if stage==2 and bool(state.get("trace_analysis_ready",false)) and not bool(state.get("trace_terminal_verified",false)):
			return {"key":"trace_registry","kind":"timing","pos":checkpoint,"title":"ЛАБОРАТОРИЯ-4  /  ПЕЧАТИ РЕЗУЛЬТАТА"}
	if mode=="demolition":
		if stage==0 and not bool(state.get("depot_terminal_started",false)):
			return {"key":"depot_archive_pages","kind":"digits","pos":checkpoint,"title":"АРХИВ  /  ПОРЯДОК СТРАНИЦ"}
		if stage==2 and bool(state.get("archive_received",false)) and not bool(state.get("depot_terminal_received",false)):
			return {"key":"depot_archive_receipt","kind":"roster","pos":checkpoint,"title":"АРХИВ  /  ПРИЁМ ВЕДОМОСТИ"}
	if mode=="breach":
		if stage<2 and not bool(state.get("route_terminal_started",false)):
			return {"key":"route_waybill","kind":"path","pos":checkpoint,"title":"КАРТОТЕКА  /  ПУТЕВЫЕ ОТМЕТКИ"}
		if stage==2 and bool(state.get("route_sheet_delivered",false)) and not bool(state.get("route_terminal_received",false)):
			return {"key":"route_receipt","kind":"stamps","pos":zone,"title":"КАРТОТЕКА  /  ПРИЁМ ЛИСТА"}
	if mode=="upload":
		if stage<2 and not bool(state.get("upload_terminal_started",false)):
			return {"key":"upload_note","kind":"shape","pos":state.get("upload_record_pos",zone),"title":"АРХИВ  /  КОНТРОЛЬНАЯ ЗАПИСЬ"}
		if stage>=route.size() and int(state.get("packets",0))==3 and not bool(state.get("upload_terminal_verified",false)):
			return {"key":"upload_stamp","kind":"timing","pos":zone,"title":"АРХИВ  /  КОНТРОЛЬНЫЕ ПЕЧАТИ"}
	if mode=="deliver" and stage==0:
		if bool(state.get("dispatch_terminal_started",false)) and int(state.get("dispatch_count",0))==3 and not bool(state.get("dispatch_terminal_verified",false)):
			var actual:Array=[]
			var found:Array=state.get("dispatch_found",[])
			for i in mini(found.size(),DISPATCH_TICKET_ART.size()):
				if bool(found[i]):actual.append(i)
			if actual.size()==3:
				return {"key":"dispatch_receipts","kind":"dispatch_receipts","pos":state.get("dispatch_base",zone),"title":"ПОЛЕВОЙ СТОЛ  /  РЕЕСТР СНАБЖЕНИЯ","target":actual}
	if mode=="clear" and stage==0:
		if not bool(state.get("survey_terminal_started",false)):
			var cells:Array=[]
			for point in state.get("survey_points",[]):cells.append(survey_chart_cell(Vector2(point),zone))
			if cells.size()!=3:return {}
			return {"key":"survey_chart","kind":"survey_chart","pos":zone,"title":"КАРТОТЕКА  /  ПОЛЕВОЙ ПЛАНШЕТ","target":cells}
		if int(state.get("survey_count",0))==3 and not bool(state.get("survey_terminal_verified",false)):
			return {"key":"survey_register","kind":"stamps","pos":zone,"title":"КАРТОТЕКА  /  РЕЕСТР ПЛОЩАДОК"}
	if mode=="destroy":
		var warehouse_name:="СКЛАД Р-3" if is_instance_valid(mission) and mission.has_method("is_vietnam_operation") and mission.is_vietnam_operation() else ("ПОЛЕВОЙ СКЛАД С-7" if is_instance_valid(mission) and mission.has_method("is_soviet_operation") and mission.is_soviet_operation() else "СКЛАД РАНЧ ХЭНД")
		if stage<2 and not bool(state.get("warehouse_terminal_started",false)):
			return {"key":"warehouse_stock","kind":"pack","pos":zone,"title":warehouse_name+"  /  РАСКЛАДКА ВЕДОМОСТИ"}
		if stage==2 and not bool(state.get("warehouse_terminal_reading",false)):
			return {"key":"warehouse_register","kind":"inspect","pos":zone,"title":warehouse_name+"  /  ОСМОТР ПРЕДМЕТОВ","inspect_profile":"stock"}
	if mode=="boss":
		if stage==0 and not bool(state.get("commander_terminal_started",false)):
			return {"key":"commander_message","kind":"inspect","pos":checkpoint,"title":"АРХИВ  /  ОСМОТР НАЙДЕННЫХ ВЕЩЕЙ","inspect_profile":"archive"}
		if stage==2 and int(state.get("archive_step",0))==3 and not bool(state.get("commander_terminal_verified",false)):
			var records:Array=state.get("archive_record_ids",[])
			if CHRONICLE.chronological(records).is_empty():return {}
			return {"key":"commander_chronicle","kind":"chronicle","pos":zone,"title":"АРХИВ  /  ХРОНОЛОГИЯ ЗАПИСЕЙ","target":records.duplicate()}
	if mode=="rescue":
		if bool(state.get("rescue_receipt_pending",false)) and not bool(state.get("rescue_terminal_received",false)):
			# One row per real prisoner, in their original spawn/portrait order.
			# Never substitute a generic puzzle or create a missing survivor.
			var records:Array=state.get("prisoners",[])
			var disposition:Array=[]
			for record in records:
				if bool(record.get("rescued",false)):disposition.append(1)
				elif bool(record.get("dead",false)):disposition.append(0)
				else:return {}
			if disposition.size()!=int(params.get("count",2)) or disposition.count(1)<=0 or disposition.count(1)!=int(state.get("rescued",0)):return {}
			return {"key":"rescue_manifest","kind":"rescue_manifest","pos":mission.extract_pos,"title":"ПОСТ СПАСЕНИЯ  /  ВЕДОМОСТЬ ВОЗВРАТА","target":disposition}
	if mode=="escort":
		if stage<2 and not bool(state.get("escort_terminal_started",false)):
			var waypoints:PackedVector2Array=state.get("waypoints",PackedVector2Array())
			if waypoints.size()>=2:
				return {"key":"escort_route_chart","kind":"escort_route_chart","pos":state.get("escort_check_pos",zone),"title":"ЛОТОС-СЕВЕР  /  ПУТЕВОЙ ЛИСТ","road":waypoints,"target":[hash(waypoints),0,1]}
		if stage>=route.size() and bool(state.get("unloading",false)) and float(state.get("unload_progress",0.0))>=1.0 and not bool(state.get("escort_terminal_received",false)):
			var jeep:Node2D=state.get("jeep")
			var lots:=int(state.get("escort_loaded_lots",0))
			if is_instance_valid(jeep) and bool(state.get("escort_cargo_ready",false)) and lots>0:
				return {"key":"escort_intake","kind":"escort_intake","pos":jeep.global_position,"title":"ЛОТОС-СЕВЕР  /  ПРИЁМКА ГРУЗА","target":[lots]}
	if mode=="flag":
		if stage>=route.size() and int(state.get("phase",1))==1 and not bool(state.get("capture_terminal_verified",false)):
			return {"key":"capture_register","kind":"echo","pos":zone,"title":"ЛОТОС-СЕВЕР  /  РЕГИСТРАЦИЯ ПОСТА"}
	if mode=="search":
		if stage==0 and not bool(state.get("search_terminal_running",false)):
			return {"key":"search_0","kind":"restore","pos":checkpoint,"title":"АРХИВ  /  ОЧИСТКА ПОИСКОВОЙ ЗАПИСИ","record":["ПОЛЕВАЯ ВЫПИСКА · ДЕЛЬТА-9","ОТМЕТКИ ПОИСКА СОХРАНЕНЫ","ДАЛЕЕ — РАСШИФРОВКА СЕКТОРОВ"]}
		if stage==1 and not bool(state.get("search_terminal_running",false)):
			var records:Array=state.get("search_bearing_records",[])
			if records.is_empty():return {}
			return {"key":"search_bearings","kind":"search_bearings","pos":checkpoint,"title":"АРХИВ  /  НАПРАВЛЕНИЯ ПОИСКА","target":records}
		if stage>=route.size() and cargo.is_empty() and not bool(state.get("search_terminal_accepted",false)):
			var delivered:Array=state.get("search_received_ids",[])
			if not SEARCH_RECORD.receipt_valid(delivered,int(params.get("count",3))):return {}
			return {"key":"search_receipt","kind":"search_inventory","pos":zone,"title":"АРХИВ  /  РЕЕСТР НАХОДОК","target":delivered.duplicate()}
	return {}


func confirm_field_terminal(key:String)->bool:
	var offer:=field_terminal_offer()
	if offer.is_empty() or str(offer.get("key",""))!=key:return false
	if mode=="defuse":
		state["training_terminal_running"]=true
		mission.notify_objective_message(self,"УЧЕБНАЯ ПАНЕЛЬ · ОБРАБОТКА")
	elif key=="plane_start":
		state["plane_terminal_started"]=true
		mission.notify_objective_message(self,"ЧТЕНИЕ БОРТОВОГО ЖУРНАЛА НАЧАТО")
	elif key=="plane_record":
		state["plane_terminal_verified"]=true
		mission.notify_objective_message(self,"АРХИВНАЯ ЗАПИСЬ ПОДТВЕРЖДЕНА")
	elif mode=="artillery_battery":
		if key=="support_camp_signs":
			state["support_terminal_started"]=true
			mission.notify_objective_message(self,"ЗНАКИ СВЕРЕНЫ · ДВА ЛАГЕРНЫХ ФОНАРЯ")
		else:
			state["support_terminal_received"]=true
			mission.notify_objective_message(self,"ЖУРНАЛ ЛАГЕРЯ · ОБРАБОТКА")
	elif mode=="nests":
		if key=="trace_mosaic":
			state["trace_terminal_started"]=true
			mission.notify_objective_message(self,"ПЛАНШЕТ СВЕРЕН · ТРИ УСЛОВНЫЕ ОТМЕТКИ")
		else:
			state["trace_terminal_verified"]=true
			mission.notify_objective_message(self,"РЕЗУЛЬТАТ АНАЛИЗА СВЕРЕН")
	elif mode=="demolition":
		if key=="depot_archive_pages":
			state["depot_terminal_started"]=true
			mission.notify_objective_message(self,"СТРАНИЦЫ СВЕРЕНЫ · ОБРАБОТКА")
		else:
			state["depot_terminal_received"]=true
			mission.notify_objective_message(self,"ПРИЁМКА ПОДПИСАНА · ОБРАБОТКА")
	elif mode=="breach":
		if key=="route_waybill":
			state["route_terminal_started"]=true
			mission.notify_objective_message(self,"ПУТЕВОЙ ЛИСТ СВЕРЕН · ДВЕ ОТМЕТКИ")
		else:
			state["route_terminal_received"]=true
			mission.notify_objective_message(self,"СОБРАННЫЙ ЛИСТ ПРИНЯТ")
	elif mode=="upload":
		if key=="upload_note":
			state["upload_terminal_started"]=true
			mission.notify_objective_message(self,"КОНТРОЛЬНАЯ ЗАПИСЬ · ОБРАБОТКА")
		else:
			state["upload_terminal_verified"]=true
			mission.notify_objective_message(self,"АРХИВНЫЕ ПЕЧАТИ ПРИНЯТЫ")
	elif mode=="deliver":
		if key=="dispatch_labels":
			state["dispatch_terminal_started"]=true
			mission.notify_objective_message(self,"КВИТАНЦИИ ОТМЕЧЕНЫ · подойдите к трём отметкам")
		else:
			state["dispatch_terminal_verified"]=true
			mission.notify_objective_message(self,"РЕЕСТР · ОБРАБОТКА")
	elif mode=="clear":
		if key=="survey_chart":
			state["survey_terminal_started"]=true
			mission.notify_objective_message(self,"ПЛОЩАДКИ ОТМЕЧЕНЫ · ПОДТВЕРДИТЕ ИХ")
		else:
			state["survey_terminal_verified"]=true
			mission.notify_objective_message(self,"РЕЕСТР ПЛОЩАДОК ПОДТВЕРЖДЁН")
	elif mode=="destroy":
		if key=="warehouse_stock":
			state["warehouse_terminal_started"]=true
			mission.notify_objective_message(self,"ВЕДОМОСТЬ РАЗЛОЖЕНА · ОСМОТРИТЕ ПАРТИИ")
		else:
			state["warehouse_terminal_reading"]=true
			mission.notify_objective_message(self,"ВЕДОМОСТЬ · ОБРАБОТКА")
	elif mode=="boss":
		if key=="commander_message":
			state["commander_terminal_started"]=true
			mission.notify_objective_message(self,"ЗАПИСЬ ПРИНЯТА · ОБРАБОТКА")
		else:
			state["commander_terminal_verified"]=true
			mission.notify_objective_message(self,"ХРОНОЛОГИЯ АРХИВА ПОДТВЕРЖДЕНА")
	elif mode=="rescue":
		state["rescue_terminal_received"]=true
		mission.notify_objective_message(self,"РЕЕСТР СПАСЁННЫХ ПОДТВЕРЖДЁН")
	elif mode=="escort":
		if key in ["escort_waybill","escort_route_chart"]:
			state["escort_terminal_started"]=true
			mission.notify_objective_message(self,"ПУТЕВОЙ ЛИСТ · ОБРАБОТКА")
		else:
			state["escort_terminal_received"]=true
			mission.notify_objective_message(self,"ГРУЗ ВНЕСЁН В ВЕДОМОСТЬ")
	elif mode=="flag":
		state["capture_terminal_verified"]=true
		mission.notify_objective_message(self,"ПОСТ ЗАРЕГИСТРИРОВАН")
	elif mode=="search":
		if key=="search_receipt":
			state["search_terminal_accepted"]=true
			mission.notify_objective_message(self,"РЕЕСТР НАХОДОК ПОДТВЕРЖДЁН")
		else:
			state["search_terminal_running"]=true
			mission.notify_objective_message(self,"АРХИВНЫЙ ЭТАП · ОБРАБОТКА")
	else:return false
	return true


const FIELD_TERMINAL_SYNC_KEYS: Array[String] = [
	"training_terminal_running",
	"plane_terminal_started",
	"plane_terminal_read_complete",
	"plane_terminal_verified",
	"trace_terminal_started",
	"trace_analysis_ready",
	"trace_terminal_verified",
	"depot_terminal_started",
	"depot_terminal_received",
	"route_terminal_started",
	"route_terminal_received",
	"upload_terminal_started",
	"upload_terminal_verified",
	"dispatch_terminal_started",
	"dispatch_terminal_verified",
	"survey_terminal_started",
	"survey_terminal_verified",
	"warehouse_terminal_started",
	"warehouse_terminal_reading",
	"commander_terminal_started",
	"commander_terminal_verified",
	"rescue_terminal_started",
	"rescue_terminal_received",
	"rescue_receipt_pending",
	"escort_terminal_started",
	"escort_terminal_received",
	"capture_terminal_started",
	"capture_terminal_verified",
	"search_terminal_running",
	"search_terminal_accepted",
]


func apply_remote_field_terminal_confirm(key: String) -> bool:
	if confirm_field_terminal(key):
		return true
	match key:
		"plane_start": state["plane_terminal_started"] = true
		"plane_record": state["plane_terminal_verified"] = true
		"trace_mosaic": state["trace_terminal_started"] = true
		"trace_verify": state["trace_terminal_verified"] = true
		"depot_archive_pages": state["depot_terminal_started"] = true
		"depot_receipt_sign": state["depot_terminal_received"] = true
		"route_waybill": state["route_terminal_started"] = true
		"route_receipt": state["route_terminal_received"] = true
		"upload_note": state["upload_terminal_started"] = true
		"upload_seals": state["upload_terminal_verified"] = true
		"dispatch_labels": state["dispatch_terminal_started"] = true
		"dispatch_register","dispatch_registry","dispatch_receipts": state["dispatch_terminal_verified"] = true
		"survey_map","survey_chart": state["survey_terminal_started"] = true
		"survey_register": state["survey_terminal_verified"] = true
		"warehouse_stock": state["warehouse_terminal_started"] = true
		"warehouse_tally": state["warehouse_terminal_reading"] = true
		"commander_message": state["commander_terminal_started"] = true
		"commander_archive","commander_chronicle": state["commander_terminal_verified"] = true
		"rescue_roster": state["rescue_terminal_started"] = true
		"rescue_receipt","rescue_manifest": state["rescue_terminal_received"] = true
		"escort_waybill","escort_route_chart": state["escort_terminal_started"] = true
		"escort_receipt","escort_intake": state["escort_terminal_received"] = true
		"capture_roster": state["capture_terminal_started"] = true
		"capture_register": state["capture_terminal_verified"] = true
		"search_receipt": state["search_terminal_accepted"] = true
		_:
			if mode == "defuse": state["training_terminal_running"] = true
			elif mode == "nests": state["trace_terminal_verified"] = true
			elif mode == "demolition": state["depot_terminal_received"] = true
			elif mode == "breach": state["route_terminal_received"] = true
			elif mode == "upload": state["upload_terminal_verified"] = true
			elif mode == "deliver": state["dispatch_terminal_verified"] = true
			elif mode == "clear": state["survey_terminal_verified"] = true
			elif mode == "destroy": state["warehouse_terminal_reading"] = true
			elif mode == "boss": state["commander_terminal_verified"] = true
			elif mode == "rescue": state["rescue_terminal_received"] = true
			elif mode == "escort": state["escort_terminal_received"] = true
			elif mode == "flag": state["capture_terminal_verified"] = true
			elif mode == "search": state["search_terminal_running"] = true
			else: return false
	return true


func field_terminal_snapshot() -> Dictionary:
	var out: Dictionary = {"s": stage}
	for k in FIELD_TERMINAL_SYNC_KEYS:
		if bool(state.get(k, false)):
			out[k] = true
	return out


func apply_field_terminal_snapshot(data: Dictionary) -> void:
	if data.has("s"):
		stage = int(data["s"])
	for k in FIELD_TERMINAL_SYNC_KEYS:
		if data.has(k):
			state[k] = bool(data[k])
		elif state.has(k):
			state[k] = false


func _tick_warehouse_terminal_processing(delta:float)->void:
	if not bool(state.get("warehouse_terminal_reading",false)):return
	var duration:=float(route[stage][3])
	if stage_time<duration*.5 and stage_time+delta>=duration*.5:_spawn_wave(4)
	stage_time=minf(duration,stage_time+delta)
	if stage_time<duration:return
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


func _tick_commander_terminal_preparation(delta:float)->void:
	if not bool(state.get("commander_terminal_started",false)):return
	var duration:=float(route[stage][3])
	if stage_time<duration*.5 and stage_time+delta>=duration*.5:_spawn_wave(4)
	stage_time=minf(duration,stage_time+delta)
	if stage_time<duration:return
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


# Two actual items on reachable ground. Their checked textures are ordinary
# replicated prop state, so clients need no extra periodic dictionary.
const RESCUE_PREP_CAPTIONS:=["ПРОЧИТАТЬ ЖУРНАЛ СПАСЕНИЯ","ПОДТВЕРДИТЬ ПУТЕВУЮ ОТМЕТКУ"]
const RESCUE_PREP_UNCHECKED:=[preload("res://assets/missions/depot_archive_closed.svg"),preload("res://assets/missions/route_marker_idle.svg")]
const RESCUE_PREP_CHECKED:=[preload("res://assets/missions/depot_archive_open.svg"),preload("res://assets/missions/route_marker_checked.svg")]

func _begin_rescue_preparation(original:Node2D)->void:
	var empty:Array[Vector2]=[]
	var base:Vector2=mission.rescue_spawn_point(checkpoint,checkpoint,empty)
	var second:=base
	var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
	var points:Array=site.get("rescue_prep_points",[])
	if points.size()==2 and points.all(func(point):return mission.is_spawn_pos_walkable(Vector2(point))):
		base=Vector2(points[0]);second=Vector2(points[1])
	else:
		# Stage props are created before navigation has baked. A clear
		# sampled segment in the actual generated terrain is also valid.
		for radius in [84.,64.,44.,26.,16.]:
			for i in 12:
				var candidate:=base+Vector2.from_angle(TAU*float(i)/12.)*float(radius)
				var clear:bool=mission.is_spawn_pos_walkable(candidate,16.)
				for k in range(1,8):
					if clear and not mission.is_spawn_pos_walkable(base.lerp(candidate,float(k)/8.),12.):clear=false
				if clear or mission.archive_relay_reachable(base,candidate):
					second=candidate;break
			if second!=base:break
	var nodes:Array[Sprite2D]=[]
	for i in 2:
		var item:=original as Sprite2D if i==0 else mission.spawn_prop("samples",second) as Sprite2D
		if not is_instance_valid(item):
			item=mission.spawn_prop("samples",base if i==0 else second) as Sprite2D
			_spawned.append(item)
		elif i==1:_spawned.append(item)
		item.global_position=base if i==0 else second
		item.texture=RESCUE_PREP_UNCHECKED[i]
		item.scale=Vector2.ONE*((57.0 if i==0 else 52.0)/item.texture.get_width())
		item.offset.y=-item.texture.get_height()*.28
		# Rare cramped fallback: both parts share one interaction point,
		# but keep the art physically separated.
		if second==base:item.offset.x=(-1. if i==0 else 1.)*item.texture.get_width()*.37
		item.set_meta("mission_prop_objective",index)
		item.set_meta("mission_prop_variant",80+i)
		nodes.append(item)
		if i==1:mission.attach_route_marker(item)
		else:mission.attach_archive_seal(item)
	state["rescue_prep_props"]=nodes
	state["rescue_prep_count"]=0

func rescue_prep_offer(i:int)->Dictionary:
	if mode!="rescue" or done or failed or stage!=0 or not bool(state.get("started",false)) or bool(state.get("rescue_terminal_started",false)):return {}
	var props:Array=state.get("rescue_prep_props",[])
	if i<0 or i>=props.size():return {}
	var node:Variant=props[i]
	if not is_instance_valid(node) or node.texture!=RESCUE_PREP_UNCHECKED[i]:return {}
	return {"pos":node.global_position,"caption":RESCUE_PREP_CAPTIONS[i],"radius":34.}

func perform_rescue_prep(i:int,actor:PlayerEntity)->bool:
	var offer:=rescue_prep_offer(i)
	if offer.is_empty() or not is_instance_valid(actor) or actor.global_position.distance_to(Vector2(offer.pos))>float(offer.radius):return false
	var item:Sprite2D=state.rescue_prep_props[i]
	var width:=item.texture.get_width()*item.scale.x
	item.texture=RESCUE_PREP_CHECKED[i]
	item.scale=Vector2.ONE*(width/item.texture.get_width())
	item.offset.y=-item.texture.get_height()*.28
	state["rescue_prep_count"]=int(state.get("rescue_prep_count",0))+1
	if int(state.rescue_prep_count)==2:state["rescue_terminal_started"]=true
	mission.notify_objective_message(self,"ПОСТ ГОТОВ · ОБРАБОТКА, МОЖНО ОТОЙТИ" if bool(state.get("rescue_terminal_started",false)) else instruction())
	return true

func _tick_rescue_terminal_preparation(delta:float)->void:
	if not bool(state.get("rescue_terminal_started",false)):return
	var duration:=float(route[stage][3])
	if stage_time<duration*.5 and stage_time+delta>=duration*.5:_spawn_wave(4)
	stage_time=minf(duration,stage_time+delta)
	if stage_time<duration or not mission.enemies_in_radius(checkpoint,78.0).is_empty():return
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


func _tick_search_terminal(delta:float)->void:
	if stage==1 and state.get("search_bearing_records",[]).is_empty():
		# The nav mesh may still be baking in a very early scenario.
		# Do not invent a record or reveal an unverified hidden position.
		_prepare_search_record()
		return
	if not bool(state.get("search_terminal_running",false)):return
	var duration:=float(route[stage][3])
	var old:=float(state.get("search_terminal_elapsed",0.0))
	var value:=minf(duration,old+delta)
	state["search_terminal_elapsed"]=value
	stage_time=value
	if old<duration*.5 and value>=duration*.5:_spawn_wave(4)
	if value<duration:return
	if stage==1 and _search_record_needs_recheck():
		var previous:Array=state.get("search_bearing_records",[]).duplicate()
		if not _prepare_search_record(true):return
		if state.get("search_bearing_records",[])!=previous:
			# Physical obstruction changed the real coarse record while
			# processing. Ask for the corrected record, never stale clues.
			state["search_terminal_running"]=false
			state["search_terminal_elapsed"]=0.0;stage_time=0.
			mission.notify_objective_message(self,"СЕКТОР УТОЧНЁН · E — ОБНОВИТЕ ПУТЕВЫЕ ЗАПИСИ")
			return
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


func _tick_training_terminal(delta:float,duration:float)->void:
	checkpoint=state.get("training_terminal_pos",checkpoint)
	if not bool(state.get("training_terminal_running",false)):return
	var before:=float(state.get("training_terminal_elapsed",0.0))
	var value:=minf(duration,before+delta)
	state["training_terminal_elapsed"]=value
	stage_time=value
	var count:=mini(3,floori(value/(duration/3.0)))
	if count>int(state.get("training_step",0)):
		state["training_step"]=count
		if is_instance_valid(checkpoint_prop) and checkpoint_prop is Sprite2D:checkpoint_prop.texture=TRAINING_BOARD_ART[count]
	if value<duration:return
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


# Three independent fictional game checkpoints. Each retains its own existing
# secure-zone duration and confirmation rule; co-op players can progress different
# locations without waiting for the host to visit them in a prescribed order.
func _tick_survey(delta:float)->void:
	var terminal:bool=mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled()
	if terminal and not bool(state.get("survey_terminal_started",false)):
		checkpoint=zone
		return
	var points:Array=state.get("survey_points",[])
	var times:Array=state.get("survey_times",[])
	var durations:Array=state.get("survey_durations",[])
	var confirmed:Array=state.get("survey_confirmed",[])
	var entered:Array=state.get("survey_entered",[])
	var posts:Array=state.get("survey_posts",[])
	if points.size()!=3:return
	# A participant can progress one nearby marker, even if a generated
	# fallback layout places two rings close together.
	var occupied:Dictionary={}
	for p in mission.alive_players():
		var nearest:=-1
		var distance:=78.0
		for i in points.size():
			var d:float=p.global_position.distance_to(points[i])
			if not bool(confirmed[i]) and d<=distance:
				distance=d
				nearest=i
		if nearest>=0:occupied[nearest]=true
	stage_time=0.0
	var count:=0
	var pending:=0
	var next:=-1
	for i in 3:
		if not bool(confirmed[i]) and occupied.has(i):
			if not bool(entered[i]):
				entered[i]=true
				_spawn_wave(5)
			var old:=float(times[i])
			var total:=float(durations[i])
			times[i]=minf(total,old+delta)
			if old<total*.5 and float(times[i])>=total*.5:_spawn_wave(4)
			if float(times[i])>=total and mission.enemies_in_radius(points[i],78.0).is_empty():
				confirmed[i]=true
				if is_instance_valid(posts[i]):posts[i].texture=preload("res://assets/missions/sector_post_checked.svg")
				mission.notify_objective_message(self,"СИГНАЛ ПЛОЩАДКИ %d ПОДТВЕРЖДЁН"%(i+1))
		stage_time+=float(times[i])
		if bool(confirmed[i]):count+=1
		else:
			if float(times[i])>=float(durations[i]):pending+=1
			if next<0:next=i
	state["survey_count"]=count
	state["survey_pending"]=pending
	if next>=0:
		checkpoint=points[next]
		return
	if terminal and not bool(state.get("survey_terminal_verified",false)):
		checkpoint=zone
		return
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


# Locate three abstract fictional traces by walking through the marked trail.
# This visual interaction does not represent real biological sampling.
func _tick_trace(duration:float)->void:
	var points:Array=state.get("trace_points",[])
	var marks:Array=state.get("trace_props",[])
	var confirmed:Array=state.get("trace_confirmed",[])
	if points.size()!=3 or confirmed.size()!=3:return
	# Each operative confirms at most one nearby outstanding fictional
	# trace. Markers are independent, and confirmation belongs to the task.
	var occupied:Dictionary={}
	for p in mission.alive_players():
		var nearest:=-1
		var distance:=34.0
		for i in points.size():
			var d:float=p.global_position.distance_to(points[i])
			if not bool(confirmed[i]) and d<=distance:
				distance=d
				nearest=i
		if nearest>=0:occupied[nearest]=true
	var count:=0
	var next:=-1
	for i in points.size():
		if not bool(confirmed[i]) and occupied.has(i):
			confirmed[i]=true
			if i<marks.size() and is_instance_valid(marks[i]):
				var mark:Sprite2D=marks[i]
				mark.texture=preload("res://assets/missions/spore_trace_checked.svg")
				mark.self_modulate=Color(1.12,1.24,.94)
				mark.create_tween().tween_property(mark,"self_modulate",Color.WHITE,.32)
			mission.notify_objective_message(self,"СЛЕД %d ОТМЕЧЕН"%(i+1))
		if bool(confirmed[i]):count+=1
		elif next<0:next=i
	state["traces"]=count
	stage_time=duration*float(count)/3.0
	if next>=0:
		checkpoint=points[next]
		return
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


# Three ordinary fictional documents can be checked independently. One
# operative can visit all three in any order; each point advances at most
# once per tick even if several people stand on it. Partial work belongs
# to the station, not the player, and survives someone leaving the session.
func _tick_archive(delta: float, total: float) -> void:
	var points: Array = state.get("archive_points", [])
	var times: Array = state.get("archive_times", [])
	if points.size()!=3 or times.size()!=3:return
	var per_entry := total / 3.0
	var before := stage_time
	var confirmed := 0
	var next := -1
	var occupied:Dictionary={}
	for operative in mission.get_alive_players():
		var nearest:=-1
		var distance:=35.001
		for i in 3:
			var candidate:float=operative.global_position.distance_to(points[i])
			if float(times[i])<per_entry and candidate<distance:
				distance=candidate;nearest=i
		if nearest>=0:occupied[nearest]=true
	stage_time=0.0
	for i in 3:
		var old:=float(times[i])
		if old<per_entry and occupied.has(i):
			times[i]=minf(per_entry,old+delta)
		var value:=float(times[i])
		stage_time+=value
		if value>=per_entry:
			confirmed+=1
			if old<per_entry:
				var ids:Array=state.get("archive_record_ids",[])
				var caption:String=CHRONICLE.ENTRIES[int(ids[i])][0] if ids.size()==3 else str(i+1)
				mission.notify_objective_message(self,"ЗАПИСЬ ПРИНЯТА · "+caption)
		elif next<0:next=i
	state["archive_step"]=confirmed
	state["archive_hold"]=float(times[next]) if next>=0 else 0.0
	if before < total * 0.5 and stage_time >= total * 0.5:
		_spawn_wave(4)
	if next>=0:
		checkpoint=points[next]
		return
	if mode=="boss" and mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("commander_terminal_verified",false)):
		checkpoint=zone
		return
	stage += 1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


# Fictional stocktaking: any unconfirmed label can be inspected, and
# different operatives may work independently. This is purely a game
# collection/inspection interaction; existing final objective logic is unchanged.
func _ensure_inventory_points()->void:
	if state.has("inventory_points"):return
	var points:Array[Vector2]=[]
	var tags:Array[Sprite2D]=[]
	var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
	var authored:Array=site.get("inventory_points",[])
	var valid:=authored.size()==3 and authored.all(func(point):return mission.is_spawn_pos_walkable(Vector2(point)))
	for i in 3:
		var p:=Vector2(authored[i]) if valid else _spot((float(i)+0.5)*TAU/3.0,115.0)
		points.append(p)
		var tag:Sprite2D=mission.spawn_prop("samples",p)
		tag.texture=preload("res://assets/missions/warehouse_tag_open.svg")
		tag.scale=Vector2.ONE*(28.0/tag.texture.get_width())
		tag.offset.y=-tag.texture.get_height()*.32
		tags.append(tag)
		_spawned.append(tag)
	state["inventory_points"]=points
	state["inventory_props"]=tags
	state["inventory_times"]=[0.0,0.0,0.0]
	state["inventory_total"]=0.0
	state["inventory_confirmed"]=0

func _advance_inventory(delta:float,total:float)->int:
	if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("warehouse_terminal_started",false)):return 0
	var points:Array=state.get("inventory_points",[])
	var times:Array=state.get("inventory_times",[])
	var tags:Array=state.get("inventory_props",[])
	if points.size()!=3 or times.size()!=3:return 0
	var per:=total/3.0
	# Assign each operative to at most one nearby unfinished tag.
	var occupied:Dictionary={}
	for p in mission.alive_players():
		var nearest:=-1
		var distance:=32.0
		for i in points.size():
			var d:float=p.global_position.distance_to(points[i])
			if float(times[i])<per and d<=distance:
				distance=d
				nearest=i
		if nearest>=0:occupied[nearest]=true
	var before:=float(state.get("inventory_total",0.0))
	var progress:=0.0
	var confirmed:=0
	for i in points.size():
		var old:=float(times[i])
		if old<per and occupied.has(i):times[i]=minf(per,old+delta)
		var value:=float(times[i])
		progress+=value
		if value>=per:
			confirmed+=1
			if old<per and i<tags.size() and is_instance_valid(tags[i]):
				tags[i].texture=preload("res://assets/missions/warehouse_tag_checked.svg")
				mission.notify_objective_message(self,"ПАРТИЯ %d ПОДТВЕРЖДЕНА"%(i+1))
	state["inventory_total"]=progress
	state["inventory_confirmed"]=confirmed
	if before<total*.5 and progress>=total*.5:_spawn_wave(4)
	return confirmed

func _tick_inventory(delta: float, total: float) -> void:
	var confirmed:=_advance_inventory(delta,total)
	stage_time=float(state.get("inventory_total",0.0))
	if confirmed<3:
		var points:Array=state.get("inventory_points",[])
		var times:Array=state.get("inventory_times",[])
		for i in mini(points.size(),times.size()):
			if float(times[i])<total/3.0:
				checkpoint=points[i]
				break
		return
	stage+=1
	_begin_stage()
	mission.notify_objective_message(self,instruction())


func _start_main() -> void:
	match mode:
		"flag":
			_start_flag()
		"boss":
			_start_boss()
		"destroy":
			_start_destroy()
		"defuse":
			_start_defuse()
		"escort":
			_start_escort()
		"clear":
			_start_clear()
		"deliver", "artillery_battery":
			_start_deliver()
		"upload":
			_start_upload()
		"breach":
			_start_breach()
		"search":
			_start_search()
		"demolition":
			_start_demolition()
		"rescue":
			_start_rescue()
		"nests":
			_start_nests()
		"blackbox_hack":
			_start_blackbox_hack()


func tick(delta: float) -> void:
	if done or failed:
		return
	elapsed += delta
	if stage < route.size():
		_tick_stage(delta)
		if elapsed >= time_limit:
			fail("ВРЕМЯ ВЫШЛО",true)
		return
	match mode:
		"flag":
			_tick_flag(delta)
		"boss":
			_tick_boss(delta)
		"destroy":
			_tick_destroy()
		"defuse":
			_tick_defuse()
		"escort":
			_tick_escort(delta)
		"clear":
			_tick_clear(delta)
		"deliver", "artillery_battery":
			_tick_deliver(delta)
		"upload":
			_tick_upload(delta)
		"breach":
			_tick_breach()
		"search":
			_tick_search(delta)
		"demolition":
			_tick_demolition(delta)
		"rescue":
			_tick_rescue(delta)
		"nests":
			_tick_nests(delta)
		"blackbox_hack":
			_tick_blackbox_hack(delta)
	if not done and not failed and elapsed >= time_limit:
		fail("ВРЕМЯ ВЫШЛО",true)


# ==============================================================================
# HUD
# ==============================================================================

## 0..1 for the progress bar of the station.
func progress_ratio() -> float:
	if done:
		return 1.0
	# A rescue is primarily getting living people home; preliminary setup
	# must not consume 77% of the progress before a single one is saved.
	if mode=="rescue" and route.size()>=2:
		if stage==0:return .20*clampf(stage_time/float(route[0][3]),0.,1.)
		if stage==1:return .20+.10*clampf(stage_time/float(route[1][3]),0.,1.)
		if not bool(state.get("cage_opened",false)):
			return .30+.10*clampf(float(state.get("open_progress",0.)),0.,1.)
		return .40+.50*clampf(float(state.get("rescued",0))/maxf(1.,float(params.get("count",2))),0.,1.)
	# Search progress is about recovered documents, not two idle timers.
	if mode=="search" and route.size()>=2:
		if stage==0:return .15*clampf(stage_time/float(route[0][3]),0.,1.)
		if stage==1:return .15+.15*clampf(stage_time/float(route[1][3]),0.,1.)
		return .30+.65*_main_ratio()
	if mode=="blackbox_hack" and stage<2 and route.size()>=2:
		var record:=float(state.get("plane_record_total",0.0))/float(route[1][3])
		var delivered:=bool(state.get("plane_module_ready",false))
		return (float(delivered)+clampf(record,0.0,1.0 if delivered else .99))/3.0
	if mode=="upload" and stage<2 and route.size()>=2:
		var record:=float(state.get("upload_record_time",0.0))/float(route[1][3])
		var delivered:=bool(state.get("upload_cargo_ready",false))
		# Keep the existing visual-stage boundary accurate: the station is
		# still unpowered when only the paperwork is finished.
		return (float(delivered)+clampf(record,0.0,1.0 if delivered else .99))/3.0
	if mode=="escort" and stage<2 and route.size()>=2:
		var prepared:=1.0 if bool(state.get("escort_check_ready",false)) else minf(.99,float(state.get("escort_check_time",0.0))/float(route[1][3]))
		return (prepared+float(bool(state.get("escort_cargo_ready",false))))/3.0
	if mode=="flag" and stage<2 and route.size()>=2:
		var site_ratio:=1.0 if bool(state.get("capture_site_ready",false)) else minf(.99,float(state.get("capture_site_time",0.0))/float(route[0][3]))
		return (site_ratio+float(bool(state.get("capture_delivered",false))))/3.0
	if mode=="breach" and stage<2:
		var times:Array=state.get("route_times",[])
		var checked:Array=state.get("route_checked",[])
		var total:=0.0
		for i in mini(times.size(),checked.size()):
			total+=1.0 if bool(checked[i]) else minf(.99,float(times[i])/float(route[i][3]))
		return total/float(route.size()+1)
	if stage < route.size():
		return (stage + stage_time / float(route[stage][3])) / (route.size() + 1)
	return (stage + _main_ratio()) / (route.size() + 1)


func _main_ratio() -> float:
	match mode:
		"flag":
			if int(state.get("phase", 1)) == 1:
				return 0.6 * clampf(float(state.get("progress", 0.0)), 0.0, 1.0)
			return 0.6 + 0.4 * _clear_ratio()
		"boss":
			var boss: CreatureBase = state.get("boss")
			return 1.0 - clampf(boss.health / maxf(1.0, boss.max_health), 0.0, 1.0) if is_instance_valid(boss) else (1.0 if done else 0.0)
		"destroy":
			return _destroyed_ratio()
		"defuse":
			return _defused_ratio()
		"escort":
			return 0.85*_escort_ratio()+0.15*clampf(float(state.get("unload_progress",0.0)),0.0,1.0)
		"clear":
			return _clear_ratio()
		"deliver", "artillery_battery":
			return _delivered_ratio()
		"upload":
			return clampf(float(state.get("progress", 0.0)), 0.0, 1.0)
		"breach":
			return _breach_ratio()
		"search":
			return 0.25*clampf(float(state.get("found",0))/maxf(1.0,float(params.get("count",3))),0.0,1.0)+0.75*_delivered_ratio()
		"demolition":
			return _demolition_ratio()
		"rescue":
			return _rescue_ratio()
		"nests":
			return _nests_ratio()
		"blackbox_hack":
			return 0.8*clampf(float(state.get("progress",0.0)),0.0,1.0)+0.2*clampf(float(state.get("delivered",0)),0.0,1.0)
	return 0.0


## Short line for the task list on the left of the screen.
func status_text() -> String:
	if mode=="artillery_battery" and not done and not failed and not route.is_empty() and stage<route.size():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if not bool(state.get("support_terminal_started",false)):return "1/2 · Знаки [E]"
			if int(state.get("support_count",0))==2 and not bool(state.get("support_terminal_received",false)):return "1/2 · Журнал [E]"
		return "1/2 · %d/2" % int(state.get("support_count",0)) if int(state.get("support_count",0))<2 else "1/2 · Журнал %dс" % maxi(0,ceili(6.0-float(state.get("support_hold",0.0))))
	if mode=="deliver" and not done and not failed and not route.is_empty() and stage<route.size():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if not bool(state.get("dispatch_terminal_started",false)):return "1/2 · Журнал [E] · %d/3"%int(state.get("dispatch_count",0))
			if int(state.get("dispatch_count",0))==3 and not bool(state.get("dispatch_terminal_verified",false)):return "1/2 · Реестр [E]"
		return "1/2 · %d/3" % int(state.get("dispatch_count",0)) if int(state.get("dispatch_count",0))<3 else "1/2 · Реестр %dс" % maxi(0,ceili(float(route[0][3])*.4-float(state.get("dispatch_hold",0.0))))
	if mode=="demolition" and not done and not failed and not route.is_empty() and stage<route.size():
		if stage==0:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("depot_terminal_started",false)):return "1/4 · Страницы [E]"
			var remaining:=maxi(0,ceili(float(route[0][3])-stage_time))
			return "1/4 · Обработка %dс" % remaining if remaining>0 else "1/4 · Зона занята"
		if stage==1:return "2/4 · Ведомость · нести" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "2/4 · Ведомость · забрать"
		if stage==2:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("depot_terminal_received",false)):return "3/4 · Приём [E]"
			return "3/4 · Приёмка %dс" % maxi(0,ceili(float(route[2][3])-stage_time))
	if mode=="breach" and not done and not failed and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2 and not bool(state.get("route_terminal_started",false)):return "Лист [E]"
			if stage==2 and bool(state.get("route_sheet_delivered",false)):return "Лист принят" if bool(state.get("route_terminal_received",false)) else "Приём [E]"
			if stage==2:return "Схема · нести" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "Схема · забрать"
		if stage<2:return "Отметки %d/2 · ждут %d" % [int(state.get("route_confirmed",0)),int(state.get("route_pending",0))] if int(state.get("route_pending",0))>0 else "Отметки %d/2" % int(state.get("route_confirmed",0))
		if stage==2:return "3/4 · Схема"
		return "4/4 · %d%%" % roundi(_breach_ratio()*100.0)
	if mode=="defuse" and not done and not failed and not route.is_empty():
		if stage==0:return "1/4 · Карточка · нести" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "1/4 · Карточка · забрать"
		if stage in [1,2]:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
				return "%d/4 · Обработка %dс" % [stage+1,maxi(0,ceili(float(route[stage][3])-stage_time))] if bool(state.get("training_terminal_running",false)) else "%d/4 · Панель [E]" % (stage+1)
			return "%d/4 · %d/3" % [stage+1,int(state.get("training_step",0))]
		return "4/4 · %d/%d" % [_defused_count(),int(params.get("count",4))]
	if mode=="clear" and not done and not failed and not route.is_empty():
		if stage==0:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
				if not bool(state.get("survey_terminal_started",false)):return "Планшет [E]"
				if int(state.get("survey_count",0))==3:return "Реестр принят" if bool(state.get("survey_terminal_verified",false)) else "Реестр [E]"
			var pending:=int(state.get("survey_pending",0))
			return "1/2 · %d/3 · ждут %d" % [int(state.get("survey_count",0)),pending] if pending>0 else "1/2 · %d/3" % int(state.get("survey_count",0))
		return "2/2 · " + _defense_status()
	if mode=="nests" and not done and not failed and not route.is_empty():
		if stage==0:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("trace_terminal_started",false)):return "1/4 · Планшет [E]"
			return "1/4 · %d/3" % int(state.get("traces",0))
		if stage==1:return "2/4 · Образец · нести" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "2/4 · Образец · забрать"
		if stage==2:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
				if bool(state.get("trace_terminal_verified",false)):return "3/4 · Сверено"
				if bool(state.get("trace_analysis_ready",false)):return "3/4 · Печати [E]"
			var remaining:=maxi(0,ceili(float(route[2][3])-stage_time))
			return "3/4 · Анализ %dс" % remaining if remaining>0 else "3/4 · Зона занята"
		return "4/4 · %d/%d" % [_destroyed_nests_count(),_total_nests_count()]
	if mode == "blackbox_hack" and not done and not failed and not route.is_empty():
		if stage==0:return "Модуль · записи %d/2" % int(state.get("plane_record_count",0))
		if stage==1:return "2/4 · записи %d/2" % int(state.get("plane_record_count",0))
		if state.get("data_retrieved",false):
			return "4/4 · К маяку" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "4/4 · Забрать"
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if not bool(state.get("plane_terminal_started",false)):return "3/4 · Ввод [E]"
			if bool(state.get("plane_terminal_read_complete",false)):return "3/4 · Лента [E]"
			return "3/4 · Чтение %dс"%_plane_read_seconds()
		return "3/4 · %d%%" % roundi(float(state.get("progress",0.0))*100.0) if state.get("reading",false) else "3/4 · Пауза"
	if mode == "upload" and not done and not failed and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2:
				var carrying:=cargo.any(func(item):return is_instance_valid(item.get("carrier")))
				if carrying:return "Груз · запись [E]" if not bool(state.get("upload_terminal_started",false)) else ("Груз · готово" if bool(state.get("upload_record_ready",false)) else "Груз · %dс"%_upload_record_seconds())
				if not bool(state.get("upload_terminal_started",false)):return "Ввод [E]"
				if bool(state.get("upload_record_ready",false)):return "Груз · запись готова"
				return "Запись %dс"%_upload_record_seconds() if stage==1 else "Груз · запись %dс"%_upload_record_seconds()
			if int(state.get("packets",0))>=3:return "Печати приняты" if bool(state.get("upload_terminal_verified",false)) else "Печати [E]"
		if stage == 0:
			return "Груз · запись %d%%" % roundi(clampf(float(state.get("upload_record_time",0.0))/float(route[1][3]),0.0,1.0)*100.0)
		if stage == 1:
			return "2/3 · %dс" % maxi(0,ceili(float(route[1][3])-stage_time))
		if state.get("jammed",false) or not state.get("online",false):
			return "3/3 · Пауза"
		return "3/3 · %d%%" % roundi(float(state.get("progress",0.0))*100.0)
	if mode == "search" and not done and not failed and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2:
				var label:="Маяк" if stage==0 else "Сектора"
				return "%s %dс"%[label,maxi(0,ceili(float(route[stage][3])-stage_time))] if bool(state.get("search_terminal_running",false)) else label+" [E]"
			if cargo.is_empty():return "Учёт принят" if bool(state.get("search_terminal_accepted",false)) else "Учёт [E]"
		if stage == 0:
			return "1/3 · %dс" % maxi(0,ceili(float(route[0][3])-stage_time))
		if stage == 1:
			return "2/3 · %dс" % maxi(0,ceili(float(route[1][3])-stage_time))
		return "Найд. %d · Сдано %d/%d" % [int(state.get("found",0)),int(state.get("delivered",0)),int(params.get("count",3))]
	if mode == "rescue" and not done and not failed and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage==0:
				if not bool(state.get("rescue_terminal_started",false)):return "1/4 · Пост %d/2 [E]"%int(state.get("rescue_prep_count",0))
				var seconds:=maxi(0,ceili(float(route[0][3])-stage_time))
				return "Пост %dс"%seconds if seconds>0 else "Пост занят"
			if bool(state.get("rescue_receipt_pending",false)):return "Учёт принят" if bool(state.get("rescue_terminal_received",false)) else "Учёт [E]"
		if stage == 0:
			return "1/4 · %dс" % maxi(0,ceili(float(route[0][3])-stage_time))
		if stage == 1:
			return "2/4 · Ключи"
		if not state.get("cage_opened",false):
			return "3/4 · %d%%" % roundi(clampf(float(state.get("open_progress",0.0)),0.0,1.0)*100.0)
		return "4/4 · %d/%d" % [int(state.get("rescued",0)),int(params.get("count",2))]
	if mode == "escort" and not done and not failed and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2:
				var carrying:=cargo.any(func(item):return is_instance_valid(item.get("carrier")))
				var seconds:=_escort_check_seconds()
				if carrying:return "Груз · затем E" if not bool(state.get("escort_terminal_started",false)) else "Груз · к джипу"
				if not bool(state.get("escort_terminal_started",false)):return "Лист [E]"
				if bool(state.get("escort_check_ready",false)):return "Груз · лист готов"
				if seconds==0:return "Площадка занята" if stage==1 else "Груз · площадка"
				return "Ведомость %dс"%seconds if stage==1 else "Груз · ведомость %dс"%seconds
			if bool(state.get("unloading",false)) and float(state.get("unload_progress",0.0))>=1.0:return "Приёмка принята" if bool(state.get("escort_terminal_received",false)) else "Приёмка [E]"
		if stage == 0:
			return "Груз · ведомость %d%%" % roundi(clampf(float(state.get("escort_check_time",0.0))/float(route[1][3]),0.0,1.0)*100.0)
		if stage == 1:
			return "2/4 · %dс" % maxi(0, ceili(float(route[1][3])-stage_time))
		if state.get("unloading", false):
			return "4/4 · %d%%" % roundi(float(state.get("unload_progress",0.0))*100.0)
		return "3/4 · %d%%" % roundi(_escort_ratio()*100.0)
	if mode == "destroy" and not done and not failed and not route.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2:
				var carrying:=cargo.any(func(item):return is_instance_valid(item.get("carrier")))
				if carrying:return "Ведомость · затем E" if not bool(state.get("warehouse_terminal_started",false)) else "Ведомость · партии %d/3"%int(state.get("inventory_confirmed",0))
				if not bool(state.get("warehouse_terminal_started",false)):return "Раскладка [E]"
			if stage==2:return "Учёт %dс"%maxi(0,ceili(float(route[2][3])-stage_time)) if bool(state.get("warehouse_terminal_reading",false)) else "Осмотр [E]"
		if stage == 0:
			return "Ведомость · партии %d/3" % int(state.get("inventory_confirmed",0))
		if stage == 1:
			return "2/4 · %d/3" % int(state.get("inventory_confirmed", 0))
		if stage == 2:
			return "3/4 · %dс" % maxi(0, ceili(float(route[2][3])-stage_time))
		return "4/4 · %d/%d" % [_destroyed_groups(), int(params.get("count",3))]
	if mode == "boss" and not done and not failed and not route.is_empty():
		if stage == 0:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("commander_terminal_started",false)):return "1/4 · Донесение [E]"
			return "1/4 · Обработка %dс" % maxi(0, ceili(float(route[0][3]) - stage_time))
		if stage == 1:
			return "2/4 · Журнал · нести" if not cargo.is_empty() and is_instance_valid(cargo[0].carrier) else "2/4 · Журнал · забрать"
		if stage == 2:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and int(state.get("archive_step",0))==3:
				return "3/4 · Сверено" if bool(state.get("commander_terminal_verified",false)) else "3/4 · Хронология [E]"
			return "3/4 · %d/3" % int(state.get("archive_step", 0))
		return "4/4 · %d%%" % roundi((1.0 - _main_ratio()) * 100.0)
	if mode == "flag" and not done and not failed:
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled():
			if stage<2:
				var carrying:=cargo.any(func(item):return is_instance_valid(item.get("carrier")))
				var seconds:=_capture_site_seconds()
				if carrying:return "Полотно · журнал [E]" if not bool(state.get("capture_terminal_started",false)) else "Полотно · к мачте"
				if not bool(state.get("capture_terminal_started",false)):return "Журнал [E]"
				if bool(state.get("capture_site_ready",false)):return "Полотно · пост готов"
				if seconds==0:return "Площадка занята" if bool(state.get("capture_delivered",false)) else "Полотно · площадка"
				return "Площадка %dс"%seconds if bool(state.get("capture_delivered",false)) else "Полотно · %dс"%seconds
			if int(state.get("phase",1))==1 and not bool(state.get("capture_terminal_verified",false)):return "Регистрация [E]"
		if stage<2:
			var site_pct:=roundi(clampf(float(state.get("capture_site_time",0.0))/float(route[0][3]),0.,1.)*100.)
			return "П%d%% · Ф%d/1"%[site_pct,int(bool(state.get("capture_delivered",false)))]
		if int(state.get("phase", 1)) == 1:
			return "3/4 · %d%%" % int(float(state.get("progress", 0.0)) * 100.0)
		return "4/4 · %dс" % maxi(0, ceili(14.0 - float(state.get("defense", 0.0))))
	if stage < route.size():
		if not cargo.is_empty():
			return "Доставка"
		if route[stage][1] == "keys":
			return "Ключи"
		if stage_time >= float(route[stage][3]):
			return "Зачистка"
		return "%d/%d · %dс" % [stage + 1, route.size() + 1, ceili(float(route[stage][3]) - stage_time)]
	match mode:
		"flag":
			if int(state.get("phase", 1)) == 1:
				return "%d%%" % int(float(state.get("progress", 0.0)) * 100.0)
			return _defense_status()
		"boss":
			return "БОСС"
		"destroy":
			return "%d/%d" % [_destroyed_groups(), int(params.get("count", 3))]
		"defuse":
			return "%d/%d" % [_defused_count(), int(params.get("count", 4))]
		"escort":
			return "%d%%" % int(_escort_ratio() * 100.0)
		"clear":
			return _defense_status()
		"deliver", "artillery_battery":
			return "%d/%d" % [_delivered_count(), int(params.get("count", 3))]
		"upload":
			return "%d%%" % int(float(state.get("progress", 0.0)) * 100.0)
		"breach":
			return "%d%%" % int(_breach_ratio() * 100.0)
		"search":
			return "%d/%d" % [_delivered_count(), int(params.get("count", 3))]
		"demolition":
			if bool(state.get("armed", false)):
				return "ПОДРЫВ %.1fс" % maxf(0.0, float(state.get("detonate_timer", 0.0)))
			return "%d/%d" % [int(state.get("planted", 0)), int(params.get("count", 2))]
		"rescue":
			if not bool(state.get("cage_opened", false)):
				return "%d%%" % int(float(state.get("open_progress", 0.0)) * 100.0)
			return "%d/%d" % [int(state.get("rescued", 0)), int(params.get("count", 2))]
		"nests":
			return "%d/%d" % [_destroyed_nests_count(), _total_nests_count()]
		"blackbox_hack":
			return "%d%%" % int(float(state.get("progress", 0.0)) * 100.0)
	return ""


func is_done() -> bool:
	return done


func is_failed() -> bool:
	return failed


## Frees everything this task put into the world.
func cleanup() -> void:
	for item in cargo:
		if is_instance_valid(item.carrier):
			mission.set_carrying(item.carrier, false)
	cargo.clear()
	if bool(state.get("fog_active", false)) and mission != null and mission.has_method("set_objective_fog"):
		state["fog_active"] = false
		mission.set_objective_fog(false)
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()


# ==============================================================================
# Modes
# ==============================================================================

func _start_flag() -> void:
	state["phase"] = 1
	state["progress"] = 0.0
	state["spawned_in_radius"] = 0
	state["flag"] = station_prop
	_spawn_wave(3)


func _tick_flag(delta: float) -> void:
	if int(state.get("phase", 1)) == 1:
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("capture_terminal_verified",false)):
			state["raising"]=false
			return
		var flag_node: Node2D = state.get("flag")
		var center: Vector2 = flag_node.global_position if is_instance_valid(flag_node) else zone
		var radius := float(params.get("zone_radius", 70.0))
		state["contested"] = not mission.enemies_in_radius(center, radius).is_empty()
		state["raising"] = not state.contested and mission.any_player_in_radius(center, radius)
		if state.raising:
			var hold_time := clampf(time_limit * 0.45, 10.0, 22.0)
			state["progress"] = float(state.get("progress", 0.0)) + delta / hold_time
			if float(state.get("progress", 0.0)) >= 1.0:
				state["progress"] = 1.0
				state["phase"] = 2
				if is_instance_valid(flag_node) and flag_node is Sprite2D:
					(flag_node as Sprite2D).texture = preload("res://assets/missions/banner.svg")
				_spawn_wave(4)
				mission.notify_objective_message(self, "ФЛАГ ПОДНЯТ — ЗАЧИСТИТЕ РАДИУС")
		return
	if not _counterattack_over(delta):
		return
	if _enemies_left_in_radius() == 0 and int(state.get("spawned_in_radius", 0)) >= 3:
		_finish("ФЛАГ ЗАКРЕПЛЁН")


func _start_boss() -> void:
	state["summon_timer"] = 6.0
	state["boss_pending"] = true
	state["boss_retry"] = 0.0
	_try_spawn_boss()


func _try_spawn_boss() -> void:
	var pos:Vector2=mission.commander_spawn_point(zone)
	if not pos.is_finite():
		state["boss_retry"]=1.
		return
	var soviet:bool=mission.has_method("is_soviet_operation") and mission.is_soviet_operation()
	var vietnam:bool=mission.has_method("is_vietnam_operation") and mission.is_vietnam_operation()
	var boss:CreatureBase=mission.spawn_vietnam(pos,"vn_elder") if vietnam else (mission.spawn_soviet(pos,"sov_officer") if soviet else mission.spawn_devil(pos))
	if not is_instance_valid(boss):
		state["boss_retry"]=1.
		return
	state["boss_pending"]=false
	if soviet or vietnam:
		boss.max_health=220.;boss.health=220.;boss.set("score_value",0)
	else:
		boss.speed = 26.0
		boss.max_health = 1600.0
		boss.health = 1600.0
		boss.set("attack_damage",45.0 * float(params.get("damage_mult", 1.0)))
		boss.set("score_value",0)
	boss.died.connect(_on_boss_died)
	state["boss"] = boss
	_spawned.append(boss)
	_spawn_wave(2)


func _tick_boss(delta: float) -> void:
	if bool(state.get("boss_pending",false)):
		state["boss_retry"]=float(state.get("boss_retry",0.))-delta
		if float(state["boss_retry"])<=0.:_try_spawn_boss()
		return
	var timer := float(state.get("summon_timer", 6.0)) - delta
	if timer <= 0.0:
		timer = 8.0
		_spawn_wave(3)
	state["summon_timer"] = timer
	if not is_instance_valid(state.get("boss")):
		_finish("КОМАНДИР УНИЧТОЖЕН")


func _on_boss_died(_creature: CreatureBase) -> void:
	_finish("КОМАНДИР УНИЧТОЖЕН")


func _start_destroy() -> void:
	if not (_main_prespawned and state.has("groups")):
		var count := int(params.get("count", 3))
		var groups: Array = []
		for i in count:
			var spot := _spot(TAU * i / count, 235)
			var group: Array = []
			for j in 3:
				var b: Barrel = mission.spawn_barrel(spot + Vector2(float(j) * 26.0 - 26.0, 0.0))
				b.exploded.connect(_on_barrel_exploded.bind(group))
				group.append(b)
				_spawned.append(b)
			groups.append(group)
		state["groups"] = groups
	_spawn_wave(3)


func _tick_destroy() -> void:
	var groups: Array = state.get("groups", [])
	for g in groups:
		var all_gone := true
		for b in g:
			if is_instance_valid(b) and not bool(b.get("is_exploded")):
				all_gone = false
				break
		if not all_gone:
			return
	_finish("СКЛАД ВЗОРВАН")


func _on_barrel_exploded(_barrel: Barrel, _pos: Vector2, group: Array) -> void:
	if group.has(_barrel):
		group.erase(_barrel)


func _destroyed_groups() -> int:
	var groups: Array = state.get("groups", [])
	var done := 0
	for g in groups:
		var all_gone := true
		for b in g:
			if is_instance_valid(b) and not bool(b.get("is_exploded")):
				all_gone = false
				break
		if all_gone:
			done += 1
	return done


func _destroyed_ratio() -> float:
	var groups: Array = state.get("groups", [])
	if groups.is_empty():
		return 0.0
	return float(_destroyed_groups()) / float(groups.size())


func _start_defuse() -> void:
	if not (_main_prespawned and state.has("mines")):
		var count := int(params.get("count", 4))
		var mines: Array = []
		for i in count:
			var m: ProximityMine = mission.spawn_mine(_spot(TAU * i / count, 180))
			mines.append(m)
			_spawned.append(m)
		state["mines"] = mines
	_spawn_wave(2)


func _tick_defuse() -> void:
	var mines: Array = state.get("mines", [])
	var shots: Array[Vector2] = mission.projectile_positions()
	for m in mines:
		if not is_instance_valid(m):
			continue
		if bool(m.get("is_exploded")):
			continue
		var mp: Vector2 = m.global_position
		for s in shots:
			if s.distance_to(mp) < 26.0:
				m.queue_free()
				mission.notify_objective_message(self, "МИНА ОБЕЗВРЕЖЕНА")
				break
	if _defused_count() >= int(params.get("count", 4)):
		_finish("МИННОЕ ПОЛЕ ЧИСТО")


func _defused_count() -> int:
	var mines: Array = state.get("mines", [])
	var total := int(params.get("count", 4))
	var left := 0
	for m in mines:
		if is_instance_valid(m):
			left += 1
	return maxi(0, total - left)


func _defused_ratio() -> float:
	return float(_defused_count()) / maxf(1.0, float(params.get("count", 4)))


func _start_escort() -> void:
	time_limit = maxf(time_limit, 180.0)
	if not (_main_prespawned and state.has("waypoints")):
		var jeep_route: Dictionary = {}
		if mission.has_method("build_jeep_route"):
			jeep_route = mission.build_jeep_route(zone)
		var waypoints: PackedVector2Array = jeep_route.get("waypoints", PackedVector2Array([zone, zone + Vector2(2600.0, 0.0)]))
		if waypoints.size() < 2:
			waypoints = PackedVector2Array([zone, zone + Vector2(2600.0, 0.0)])
		var total_length := float(jeep_route.get("total_length", 0.0))
		if total_length <= 0.0:
			for i in range(waypoints.size() - 1):
				total_length += waypoints[i].distance_to(waypoints[i + 1])
			total_length = maxf(total_length, 1.0)
		var start_pos: Vector2 = waypoints[0]
		var target_pos: Vector2 = jeep_route.get("target", waypoints[waypoints.size() - 1])
		var jeep := station_prop as Sprite2D
		jeep.global_position = start_pos
		if is_instance_valid(jeep):
			var first_dir := (waypoints[1] - waypoints[0])
			if first_dir.length_squared() > 0.001:
				jeep.call("drive", first_dir, 0.0)
		state["jeep"] = jeep
		state["waypoints"] = waypoints
		state["target_pos"] = target_pos
		state["total_length"] = total_length
		var barricades: Array = []
		for frac in [0.35, 0.70]:
			var b_pos := _point_along_route(waypoints, total_length * float(frac))
			var b_node: Node2D = mission.spawn_prop("barricade", b_pos, {})
			if is_instance_valid(b_node):
				b_node.set_meta("mission_prop_objective", index)
				_spawned.append(b_node)
			barricades.append({
				"node": b_node,
				"pos": b_pos,
				"progress": 0.0,
				"cleared": false,
			})
		state["barricades"] = barricades
	var active_jeep: Node2D = state.get("jeep")
	if is_instance_valid(active_jeep):
		active_jeep.set_meta("escort_active", true)
	state["wp_index"] = 1
	state["traveled"] = 0.0
	state["blocked_by_barricade"] = false
	state["unloading"] = false
	state["unload_progress"] = 0.0
	state["escort_waiting"] = false
	_spawn_wave(3)


func _point_along_route(waypoints: PackedVector2Array, target_dist: float) -> Vector2:
	if waypoints.is_empty():
		return zone
	if waypoints.size() == 1 or target_dist <= 0.0:
		return waypoints[0]
	var acc := 0.0
	for i in range(waypoints.size() - 1):
		var a: Vector2 = waypoints[i]
		var b: Vector2 = waypoints[i + 1]
		var seg := a.distance_to(b)
		if acc + seg >= target_dist and seg > 0.001:
			var t := clampf((target_dist - acc) / seg, 0.0, 1.0)
			return a.lerp(b, t)
		acc += seg
	return waypoints[waypoints.size() - 1]


func _tick_escort(delta: float) -> void:
	var jeep: Node2D = state.get("jeep")
	if not is_instance_valid(jeep):
		fail("КОЛОННА ПОТЕРЯНА")
		return
	if state.get("unloading", false):
		if mission.any_player_in_radius(jeep.global_position, 70.0):
			state["unload_progress"] = minf(1.0,float(state.get("unload_progress",0.0))+delta/8.0)
		if float(state.get("unload_progress",0.0)) >= 1.0:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("escort_terminal_received",false)):return
			_finish("ГРУЗ ПРИНЯТ")
		return
	var eng: AudioStreamPlayer2D = state.get("engine_player")
	if eng == null or not is_instance_valid(eng):
		eng = _ensure_jeep_engine_player(jeep)
		state["engine_player"] = eng

	var waypoints: PackedVector2Array = state.get("waypoints", PackedVector2Array())
	var wp_index: int = int(state.get("wp_index", 1))
	if waypoints.is_empty():
		fail("МАРШРУТ КОЛОННЫ НЕДОСТУПЕН")
		return
	if wp_index >= waypoints.size():
		if eng != null and is_instance_valid(eng) and eng.playing:
			eng.stop()
		_begin_escort_unload()
		return

	# Check barricades along the route
	var blocked := false
	var barricades: Array = state.get("barricades", [])
	var force_clear := bool(state.get("force_clear_barricade", false))
	for entry in barricades:
		if not (entry is Dictionary):
			continue
		if bool(entry.get("cleared", false)):
			continue
		var b_pos: Vector2 = entry.get("pos", Vector2.ZERO)
		var b_node: Node2D = entry.get("node")
		if jeep.global_position.distance_to(b_pos) <= 90.0:
			blocked = true
		var interacting: bool = mission.escort_interactor_at(b_pos,120.0)
		if interacting or (force_clear and mission.any_player_in_radius(b_pos,120.0)):
			var prog: float = float(entry.get("progress", 0.0)) + delta / 3.0
			entry["progress"] = prog
			if is_instance_valid(b_node):
				var bg := b_node.get_node_or_null("BarricadeProgressBg") as ColorRect
				var bar := b_node.get_node_or_null("BarricadeProgress") as ColorRect
				if bg != null:
					bg.visible = true
				if bar != null:
					bar.visible = true
					bar.size.x = 54.0 * clampf(prog, 0.0, 1.0)
			if prog >= 1.0:
				entry["cleared"] = true
				if is_instance_valid(b_node):
					b_node.queue_free()
				entry["node"] = null
				mission.notify_objective_message(self, "ЗАВАЛ РАЗОБРАН")
	state["blocked_by_barricade"] = blocked

	# Player proximity requirement (250 px)
	var player_near: bool = mission.any_player_in_radius(jeep.global_position, 250.0)
	state["escort_waiting"] = not player_near
	var threat := 0
	for e in mission.enemies():
		if is_instance_valid(e) and e.global_position.distance_to(jeep.global_position) < 95.0:
			threat += 1

	var speed := 0.0
	if player_near and not blocked:
		if threat == 0:
			speed = 60.0
		elif threat == 1:
			speed = 28.0
		else:
			speed = 0.0

	if speed > 0.0:
		var remaining := speed * delta
		var moved := 0.0
		while remaining > 0.0 and wp_index < waypoints.size():
			var next_wp: Vector2 = waypoints[wp_index]
			var to_wp := next_wp - jeep.global_position
			var dist := to_wp.length()
			if dist < 12.0:
				wp_index += 1
				continue
			var dir := to_wp / dist
			jeep.call("drive", dir, minf(remaining, dist))
			if remaining >= dist:
				jeep.global_position = next_wp
				moved += dist
				remaining -= dist
				wp_index += 1
			else:
				jeep.global_position += dir * remaining
				moved += remaining
				remaining = 0.0
		state["wp_index"] = wp_index
		state["traveled"] = float(state.get("traveled", 0.0)) + moved
		if eng != null and is_instance_valid(eng):
			var sound_on := true
			var sfx_vol := 0.4
			if mission.has_node("/root/SoundManager"):
				var sm := mission.get_node("/root/SoundManager")
				sound_on = bool(sm.get("sound_active"))
				sfx_vol = float(sm.get("sfx_volume"))
			eng.volume_db = move_toward(eng.volume_db,linear_to_db(maxf(sfx_vol * 0.48, 0.0001)),delta*36.0)
			eng.pitch_scale = lerpf(eng.pitch_scale,1.20 if threat == 0 else 1.03,1.0-exp(-delta*5.5))
			if sound_on and not eng.playing:
				eng.play()
			elif not sound_on and eng.playing:
				eng.stop()
	elif eng != null and is_instance_valid(eng) and eng.playing:
		eng.stop()

	if wp_index >= waypoints.size():
		if eng != null and is_instance_valid(eng):
			eng.stop()
		_begin_escort_unload()


func _begin_escort_unload() -> void:
	if state.get("unloading", false):
		return
	state["traveled"] = float(state.get("total_length",1.0))
	state["unloading"] = true
	state["unload_progress"] = 0.0
	state["blocked_by_barricade"] = false
	state["escort_waiting"] = false
	mission.notify_objective_message(self,"КОЛОННА ПРИБЫЛА · ПРИМИТЕ ГРУЗ")


func _ensure_jeep_engine_player(jeep: Node2D) -> AudioStreamPlayer2D:
	if not is_instance_valid(jeep):
		return null
	var existing := jeep.get_node_or_null("JeepEngineAudio") as AudioStreamPlayer2D
	if existing != null:
		return existing
	if not ResourceLoader.exists("res://assets/sounds/jeep_engine_recorded.wav"):
		return null
	var stream := load("res://assets/sounds/jeep_engine_recorded.wav") as AudioStream
	if stream == null:
		return null
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var channels := 2 if wav.stereo else 1
		if bytes_per_sample * channels > 0:
			wav.loop_end = int(wav.data.size() / (bytes_per_sample * channels))
	var player := AudioStreamPlayer2D.new()
	player.name = "JeepEngineAudio"
	player.stream = stream
	player.bus = "SFX" if AudioServer.get_bus_index("SFX")>=0 else "Master"
	player.max_distance=400.0
	player.volume_db=-65.0
	jeep.add_child(player)
	return player


func _escort_ratio() -> float:
	var total := maxf(1.0, float(state.get("total_length", 1.0)))
	var traveled := float(state.get("traveled", 0.0))
	return clampf(traveled / total, 0.0, 1.0)


func _defense_status() -> String:
	var left := ceili(14.0 - float(state.get("defense", 0.0)))
	return "Оборона %dс" % left if left > 0 else "Врагов %d" % _enemies_left_in_radius()


func _counterattack_over(delta: float) -> bool:
	var radius := float(params.radius)
	if mission.any_player_in_radius(zone, radius):
		state["defense"] = minf(14.0, float(state.get("defense", 0.0)) + delta)
	return float(state.get("defense", 0.0)) >= 14.0


func _start_clear() -> void:
	state["killed"] = 0
	state["spawned"] = 0
	_spawn_wave(6)


func _tick_clear(delta: float) -> void:
	if not _counterattack_over(delta):
		return
	if _enemies_left_in_radius() == 0 and int(state.get("spawned", 0)) >= 3:
		_finish("СЕКТОР ЗАЧИЩЁН")


func _clear_ratio() -> float:
	return float(state.get("defense", 0.0)) / 14.0


func _make_cargo_box(point: Vector2) -> Sprite2D:
	var box: Sprite2D = mission.spawn_prop("samples", point)
	box.texture = ITEM_ART.get(mode, box.texture)
	box.scale = Vector2.ONE * ((50.0 if mode == "rescue" else 31.0) / box.texture.get_width())
	box.offset.y = -box.texture.get_height() * 0.4
	_spawned.append(box)
	return box


func _add_cargo(point: Vector2, destination: Vector2) -> void:
	dropoff = destination
	var box := _make_cargo_box(point)
	drop_radius = 42.0
	cargo.append({"box": box, "carrier": null})


# Drop both ordinary and discovered quest cargo at its latest accessible
# carrying point. Preserve the existing sprite, identity and delivery count.
func _release_cargo(item:Dictionary,desired:Vector2)->void:
	if item.has("courier_slot") and is_instance_valid(mission.field_packs):mission.field_packs.courier.clear_item(int(item.courier_slot),item)
	var box:Sprite2D=item.box
	var last_safe:Vector2=item.get("last_cargo_pos",box.global_position)
	var point:Vector2=mission.mission_cargo_drop_position(desired,last_safe)
	if point.is_finite():box.global_position=point
	if mission.mission_cargo_ground_valid(box.global_position):item["last_cargo_pos"]=box.global_position
	box.show()
	item.carrier=null
	load_progress=0.0

func put_down(player: PlayerEntity) -> void:
	for item in cargo:
		if item.carrier == player and not item.has("courier_slot"):
			_release_cargo(item,player.global_position)
			item.ignore_until_exit = player
			mission.set_carrying(player, false)
			return


func _tick_cargo(delta := 0.0) -> void:
	var shell := mode in ["deliver", "artillery_battery"]
	var players: Array = mission.get_alive_players()
	for item in cargo.duplicate():
		var box: Sprite2D = item.box
		# Optional game document collectibles are only revealed when a real
		# operative reaches their search area. This is not a trap system.
		if mode=="search" and stage>=route.size() and not item.get("revealed",false):
			if not mission.any_player_in_radius(box.global_position,SEARCH_DISCOVERY_RADIUS):
				box.hide()
				continue
			item["revealed"]=true
			box.set_meta("courier_candidate",true)
			state["found"]=int(state.get("found",0))+1
			box.show()
			mission.notify_objective_message(self,"НАЙДЕНО: %s · %d/%d" % [SEARCH_RECORD.find_name(int(item.get("find_kind",0))),state["found"],params.count])
		var courier_id:=int(item.get("courier_slot",0))
		if courier_id>0 and (not is_instance_valid(item.carrier) or not is_instance_valid(mission.field_packs) or not mission.field_packs.courier.owns_item(courier_id,item,item.carrier)):
			_release_cargo(item,Vector2(item.get("last_carrier_pos",box.global_position)))
			continue
		if not is_instance_valid(item.carrier) or item.carrier not in players:
			# If the carrier disappeared, restore the same box at the last
			# observed location, with its previously confirmed dry fallback.
			if not box.visible and item.has("last_cargo_pos"):
				var last_carrier:Vector2=item.get("last_carrier_pos",item.last_cargo_pos)
				if is_instance_valid(item.carrier):last_carrier=item.carrier.global_position
				if is_instance_valid(item.carrier) and courier_id==0:mission.set_carrying(item.carrier,false)
				_release_cargo(item,last_carrier)
				item.erase("ignore_until_exit")
			elif is_instance_valid(item.carrier) and courier_id==0:mission.set_carrying(item.carrier,false)
			load_progress = 0.0
			item.carrier = null
			box.visible = true
			for player in players:
				if player.global_position.distance_to(box.global_position) > 32.0:
					if item.get("ignore_until_exit") == player:
						item.erase("ignore_until_exit")
					continue
				if not player.carrying_cargo and item.get("ignore_until_exit") != player:
					item.erase("ignore_until_exit")
					item.carrier = player
					item["last_cargo_pos"]=box.global_position
					item["last_carrier_pos"]=player.global_position
					mission.set_carrying(player, true)
					player.carrying_shell = shell
					player.cargo_texture = box.texture
					if (shell or stage < route.size()) and not item.has("wave_sent"):
						item.wave_sent = true
						_spawn_wave(2)
					box.visible = false
					break
			continue
		var carrier: PlayerEntity = item.carrier
		item["last_carrier_pos"]=carrier.global_position
		var last:Vector2=item.get("last_cargo_pos",box.global_position)
		if carrier.global_position.distance_squared_to(last)>=64.0 and mission.mission_cargo_ground_valid(carrier.global_position):
			item["last_cargo_pos"]=carrier.global_position
		var receive_radius:=drop_radius+float(mission.field_packs.courier.delivery_bonus(courier_id)) if courier_id>0 else drop_radius
		if carrier.global_position.distance_to(dropoff) > receive_radius:
			load_progress = 0.0
			continue
		if shell:
			load_progress += delta / SHELL_LOAD_TIME
			if load_progress < 0.99999:
				continue
			load_progress = 0.0
		if courier_id>0:mission.field_packs.courier.clear_item(courier_id,item)
		else:mission.set_carrying(carrier, false)
		box.set_meta("courier_candidate",false)
		if mode=="escort" and stage<2:
			state["escort_loaded_lots"]=int(state.get("escort_loaded_lots",0))+1
		if mode in ["demolition", "upload", "blackbox_hack", "search"]:
			if mode=="search":
				var slot_id:=int(item.get("sector_index",-1))
				var kind_id:=SEARCH_RECORD.FIND_PATHS.find(box.texture.resource_path) if box.texture else -1
				if slot_id>=0 and kind_id>=0:
					var receipt:int=SEARCH_RECORD.receipt_id(slot_id,kind_id)
					var received:Array=state.get("search_received_ids",[])
					if not received.has(receipt):received.append(receipt);received.sort()
					state["search_received_ids"]=received
			var slot := int(state.get("planted", state.get("delivered", 0)))
			var receiver:Node2D=state.get("relay_prop",station_prop) if mode=="blackbox_hack" and state.get("data_retrieved",false) else station_prop
			box.reparent(receiver,true)
			box.global_position = receiver.global_position + Vector2(-20 + slot * 18, 8)
			if mode=="demolition" and stage<route.size() and box.texture.resource_path.ends_with("depot_archive_folio.svg"):
				box.global_position=receiver.global_position+Vector2(-32,18)
				state["archive_received"]=true
			box.global_scale = Vector2.ONE * (20.0 / box.texture.get_width())
			box.z_index = 1
			box.show()
		else:
			box.queue_free()
		_spawned.erase(box)
		cargo.erase(item)
		if stage >= route.size():
			var key := "planted" if mode == "demolition" else "delivered"
			state[key] = int(state.get(key, 0)) + 1
			if shell:
				return
			mission.notify_objective_message(self, "Груз принят · %d/%d" % [state[key], params.count])
			if mode!="blackbox_hack":_spawn_wave(2)


func _start_deliver() -> void:
	state["delivered"] = 0
	station_prop = mission.spawn_prop("artillery", zone)
	_spawned.append(station_prop)
	dropoff = zone
	drop_radius = 68.0
	var count := int(params.get("count", 3))
	for i in count:
		_spawn_shell(i)
	_spawn_wave(3)


func _spawn_shell(shell_idx: int = -1) -> void:
	var idx := shell_idx if shell_idx >= 0 else _delivered_count()
	var count := maxf(1.0, float(params.get("count", 3)))
	var angle := PI
	if mode == "artillery_battery":
		angle += TAU * float(idx) / count
	else:
		angle += (float(idx) - (count - 1.0) * 0.5) * 0.28
	var point := _spot(angle, 510.0)
	if point == zone:
		point = _spot(angle, 230.0)
	var shell := Sprite2D.new()
	shell.texture = SHELL_TEXTURE
	shell.scale = Vector2.ONE * (46.0 / SHELL_TEXTURE.get_width())
	shell.offset.y = -SHELL_TEXTURE.get_height() * 0.4
	shell.rotation = -0.22
	shell.z_index = 3
	mission.add_child(shell)
	shell.global_position = point
	# The heavy task item is the same existing visual-only cargo class.
	# Its authoritative texture, scale, rotation and visibility already
	# travel through the mission-prop codec.
	shell.set_meta("mission_prop_kind","samples")
	shell.set_meta("mission_prop_objective",index)
	shell.add_to_group("mission_network_props")
	_spawned.append(shell)
	cargo.append({"box": shell, "carrier": null})


func _tick_deliver(delta: float) -> void:
	var prev_count := cargo.size()
	var source: Vector2 = zone
	for item in cargo:
		if is_instance_valid(item.carrier):
			source = (item.carrier as Node2D).global_position
			break
	if source == zone and not cargo.is_empty() and is_instance_valid(cargo[0].box):
		source = (cargo[0].box as Node2D).global_position
	_tick_cargo(delta)
	if cargo.size() >= prev_count:
		return
	var fire_dir := source.direction_to(zone)
	if fire_dir.length_squared() < 0.001:
		fire_dir = Vector2.RIGHT.rotated(randf() * TAU)
	mission.fire_loaded_shell(zone, zone + fire_dir * 380.0)
	mission.notify_objective_message(self, "Выстрел · %d/%d" % [_delivered_count(), params.count])
	if _delivered_count() >= int(params.count) or cargo.is_empty():
		_finish("ОГНЕВАЯ ЗАДАЧА ВЫПОЛНЕНА")

func _delivered_count() -> int:
	return int(state.get("delivered", 0))


func _delivered_ratio() -> float:
	return float(_delivered_count()) / maxf(1.0, float(params.get("count", 3)))


func _start_upload() -> void:
	state["progress"] = 0.0
	state["online"] = false
	state["jammed"] = false
	state["packets"] = 0
	state["ack_delay"] = 0.0
	_spawn_wave(3)


func _tick_upload(delta: float) -> void:
	var terminal:bool=mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled()
	if terminal and int(state.get("packets",0))>=3:
		state["online"]=false
		if bool(state.get("upload_terminal_verified",false)):_finish("ПОМЕХИ ЗАДАВЛЕНЫ")
		return
	var radius := float(params.get("zone_radius", 60.0))
	state["jammed"] = not mission.enemies_in_radius(zone,radius).is_empty()
	state["online"] = not state.jammed and mission.any_player_in_radius(zone,radius)
	# A squad leaving the game zone must not receive progress remotely.
	if not state.online:
		return
	if float(state.get("ack_delay",0.0))>0.0:
		state["ack_delay"]=maxf(0.0,float(state.ack_delay)-delta)
		return
	var current_packet:=clampi(int(state.get("packets",0)),0,2)
	var boundary:=float(current_packet+1)/3.0
	var previous:=float(state.progress)
	state.progress=minf(boundary,previous+delta/26.0)
	for threshold in [0.25,0.65]:
		if previous<threshold and state.progress>=threshold:
			_spawn_wave(4)
	if state.progress>=boundary-0.00001:
		state.progress=boundary
		state["packets"]=current_packet+1
		if current_packet==2:
			if terminal:
				state["online"]=false
				mission.notify_objective_message(self,"ЗАПИСЬ ГОТОВА · E — ПОДТВЕРДИТЕ ПЕЧАТИ")
			else:_finish("ПОМЕХИ ЗАДАВЛЕНЫ")
		else:
			state["ack_delay"]=1.2
			mission.notify_objective_message(self,"ПАКЕТ ПРИНЯТ · %d/3" % int(state.packets))

func _start_breach() -> void:
	if not (_main_prespawned and state.has("wall")):
		var wall: Array = []
		for i in 8:
			var b: Barrel = mission.spawn_barrel(zone + Vector2(float(i) * 28.0 - 98.0, 0.0))
			b.exploded.connect(_on_breach_barrel_exploded.bind(b))
			wall.append(b)
			_spawned.append(b)
		state["wall"] = wall
	_spawn_wave(3)


func _tick_breach() -> void:
	var wall: Array = state.get("wall", [])
	var left := 0
	for b in wall:
		if is_instance_valid(b) and not bool(b.get("is_exploded")):
			left += 1
	if left == 0:
		_finish("КОРИДОР ПРОБИТ")


func _on_breach_barrel_exploded(_barrel: Barrel, _pos: Vector2, _b: Node) -> void:
	pass


func _breach_ratio() -> float:
	var wall: Array = state.get("wall", [])
	if wall.is_empty():
		return 1.0
	var left := 0
	for b in wall:
		if is_instance_valid(b) and not bool(b.get("is_exploded")):
			left += 1
	return clampf(1.0 - float(left) / float(wall.size()), 0.0, 1.0)


func _start_search() -> void:
	state["delivered"] = 0
	state["found"] = 0
	state["search_received_ids"]=[]
	dropoff = zone
	drop_radius = 42.0
	if not _main_cargo_boxes.is_empty():
		for box in _main_cargo_boxes:
			if is_instance_valid(box):
				cargo.append({"box": box, "carrier": null})
		_main_cargo_boxes.clear()
	else:
		for point in _search_cache_positions():_add_cargo(point,zone)
	var boxes:Array[Sprite2D]=[]
	for item in cargo:boxes.append(item.box)
	var centers:Array=state.get("search_record_centers",[])
	if centers.size()!=cargo.size():centers=_place_search_boxes(boxes)
	for slot in cargo.size():
		var item:=cargo[slot]
		item["revealed"]=false
		item["sector_index"]=slot
		item["sector_center"]=Vector2(centers[slot])
		var kind:=SEARCH_RECORD.kind_for_slot(slot,mission.mission_seed+index)
		item["find_kind"]=kind
		var box:Sprite2D=item.box
		box.texture=load(SEARCH_RECORD.FIND_PATHS[kind]) as Texture2D
		box.scale=Vector2.ONE*(31.0/box.texture.get_width())
		box.offset.y=-box.texture.get_height()*.4
		box.hide()
	_spawn_wave(2)


# Place the hidden objects with the same original walkable/nav checks
# before printing their approximate journal. Keep them out of active cargo.
func _prepare_search_record(refresh:=false)->bool:
	if not refresh and not state.get("search_bearing_records",[]).is_empty():return true
	if not is_instance_valid(mission.current_room) or not is_instance_valid(mission.current_room.nav_region):return false
	var nav:RID=mission.current_room.nav_region.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(nav)<=0:return false
	var boxes:Array[Sprite2D]=[]
	var seeds:=_search_cache_positions()
	for i in seeds.size():
		var box:Sprite2D
		if i<_main_cargo_boxes.size() and is_instance_valid(_main_cargo_boxes[i]):box=_main_cargo_boxes[i]
		else:
			box=_make_cargo_box(seeds[i])
			if i<_main_cargo_boxes.size():_main_cargo_boxes[i]=box
			else:_main_cargo_boxes.append(box)
		box.hide();boxes.append(box)
	var centers:=_place_search_boxes(boxes)
	state["search_record_centers"]=centers
	state["search_bearing_records"]=SEARCH_RECORD.encode(centers,zone)
	return not centers.is_empty()

func _search_record_needs_recheck()->bool:
	for box in _main_cargo_boxes:
		if not is_instance_valid(box) or not mission.is_spawn_pos_walkable(box.global_position) or not mission.archive_relay_reachable(zone,box.global_position):return true
	return false

func _place_search_boxes(boxes:Array[Sprite2D])->Array[Vector2]:
	# Terrain props have now registered their actual collision bodies.
	# Validate hidden positions again before the clue becomes visible.
	var assigned:Array[Vector2]=[]
	var centers:Array[Vector2]=[]
	for slot in boxes.size():
		var box:Sprite2D=boxes[slot]
		var point:Vector2=box.global_position
		var candidate:=point
		var found:bool=mission.is_spawn_pos_walkable(candidate) and mission.archive_relay_reachable(zone,candidate) and not assigned.any(func(p):return p.distance_to(candidate)<90.)
		if not found:
			for radius in [32.,64.,96.,144.]:
				for i in 16:
					candidate=point+Vector2.from_angle(TAU*float(i)/16.)*float(radius)
					if not mission.is_spawn_pos_walkable(candidate) or not mission.archive_relay_reachable(zone,candidate) or assigned.any(func(p):return p.distance_to(candidate)<90.):continue
					found=true;break
				if found:break
		# If foliage or another prop occupies the whole local area, search
		# around the accessible beacon instead of leaving an unreachable box.
		if not found:
			for min_gap in [90.,35.]:
				for radius in [200.,300.,430.,135.,78.]:
					for i in 16:
						candidate=zone+Vector2.from_angle(TAU*float(i)/16.+float(slot)*.39)*float(radius)
						if not mission.is_spawn_pos_walkable(candidate) or not mission.archive_relay_reachable(zone,candidate) or assigned.any(func(p):return p.distance_to(candidate)<min_gap):continue
						found=true;break
					if found:break
				if found:break
		if found:point=candidate
		elif mission.rescue_point_walkable(zone):point=zone
		assigned.append(point)
		box.global_position=point
		box.set_meta("mission_prop_objective",index)
		centers.append(_search_sector_center(point,slot))
		box.hide()
	return centers

func _tick_search(_delta: float) -> void:
	_tick_cargo()
	if cargo.is_empty():
		if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("search_terminal_accepted",false)):return
		_finish("ТАЙНИКИ СОБРАНЫ")


func _start_demolition() -> void:
	state["planted"] = 0
	state["armed"] = false
	state["detonate_timer"] = 4.0
	state["target_node"] = station_prop
	dropoff = zone
	drop_radius = 42.0
	if not _main_cargo_boxes.is_empty():
		for box in _main_cargo_boxes:
			if is_instance_valid(box):
				cargo.append({"box": box, "carrier": null})
		_main_cargo_boxes.clear()
	else:
		var count := maxi(1, int(params.get("count", 2)))
		for i in count:
			var ang := TAU * float(i) / float(count)
			_add_cargo(_spot(ang, 285), zone)
	_spawn_wave(3)


func _tick_demolition(delta: float) -> void:
	var count := maxi(1, int(params.get("count", 2)))
	if not bool(state.get("armed", false)):
		_tick_cargo()
		if int(state.get("planted", 0)) >= count:
			state["armed"] = true
			mission.notify_objective_message(self, "ЗАРЯДЫ УСТАНОВЛЕНЫ — ОТОЙДИТЕ!")
		return
	var dt := float(state.get("detonate_timer", 4.0)) - delta
	state["detonate_timer"] = dt
	var safe_dist := float(params.get("radius", 180.0)) * 0.9
	var all_clear: bool = not mission.any_player_in_radius(zone, safe_dist)
	if (dt <= 0.0 and all_clear) or dt <= -2.0:
		mission.artillery_strike(zone, float(params.get("radius", 180.0)))
		var target_node: Node2D = state.get("target_node")
		if is_instance_valid(target_node):
			target_node.queue_free()
		_finish("ОБЪЕКТ ПОДОРВАН")


func _demolition_ratio() -> float:
	if bool(state.get("armed", false)):
		return 1.0
	var count := maxf(1.0, float(params.get("count", 2)))
	return clampf(float(state.get("planted", 0)) / count, 0.0, 1.0)


func _start_rescue() -> void:
	state["cage_opened"] = false
	state["open_progress"] = 0.0
	state["prisoners"] = []
	state["rescued"] = 0
	state["lost"] = 0
	state["cage"] = station_prop
	_spawn_wave(3)


func _tick_rescue(delta: float) -> void:
	var count := maxi(1, int(params.get("count", 2)))
	if not bool(state.get("cage_opened", false)):
		var zr := 43.0
		if mission.any_player_in_radius(zone, zr) or bool(state.get("force_open", false)):
			var prog := float(state.get("open_progress", 0.0)) + delta / 2.0
			state["open_progress"] = prog
			var cage: Node2D = state.get("cage")
			if is_instance_valid(cage):
				var bg := cage.get_node_or_null("CageProgressBg") as ColorRect
				var bar := cage.get_node_or_null("CageProgress") as ColorRect
				if bg != null:
					bg.visible = true
				if bar != null:
					bar.visible = true
					bar.size.x = 54.0 * clampf(prog, 0.0, 1.0)
			if prog >= 1.0:
				state["cage_opened"] = true
				if is_instance_valid(cage):
					(cage.get_node("Gate") as Sprite2D).texture = preload("res://assets/missions/open_gate.svg")
					cage.get_node("CageProgressBg").hide()
					cage.get_node("CageProgress").hide()
					for index in count:
						cage.get_node("Inside%d" % index).hide()
				var prisoners: Array = []
				var occupied:Array[Vector2]=[]
				for i in count:
					var offset := Vector2((float(i) - (count - 1) * 0.5) * 30.0, 12.0)
					var release_pos:Vector2=mission.rescue_spawn_point(zone+offset,zone,occupied)
					occupied.append(release_pos)
					var pnode: Node2D = mission.spawn_prop("prisoner", release_pos, {"index": i})
					pnode.set_meta("mission_prop_objective",index)
					_spawned.append(pnode)
					prisoners.append({
						"node": pnode,
						"hp": 80.0,
						"max_hp": 80.0,
						"rescued": false,
						"dead": false,
						"owner":0,
						"owner_instance":0,
						"running":false,
					})
				state["prisoners"] = prisoners
				mission.notify_objective_message(self, "ПЛЕННЫЕ ОСВОБОЖДЕНЫ — E, НАЗНАЧЬТЕ СОПРОВОЖДАЮЩЕГО")
		return

	var prisoners: Array = state.get("prisoners", [])
	var extract_pos: Vector2 = mission.extract_pos if mission.get("extract_pos") is Vector2 else zone
	var active_count := 0
	var rescued_count := 0
	var dead_count := 0
	for p in prisoners:
		if bool(p.get("rescued", false)):
			rescued_count += 1
			continue
		if bool(p.get("dead", false)):
			dead_count += 1
			continue
		var pnode: Node2D = p.get("node")
		if not is_instance_valid(pnode):
			p["dead"] = true
			dead_count += 1
			continue
		# Explicit owner, not whoever happens to be nearest. A lost
		# connection releases the ordinary escort so another can claim it.
		var owner:=int(p.get("owner",0))
		var target_pl:PlayerEntity=mission.rescue_owner(owner,int(p.get("owner_instance",0)))
		if not is_instance_valid(target_pl):
			p["owner"]=0;p["owner_instance"]=0;p["running"]=false;p["follow_speed"]=0.;p["nav_refresh"]=0.
			pnode.set_meta("rescue_owner_slot",0)
			pnode.set_meta("rescue_running",false)
		else:
			pnode.global_position=mission.rescue_follow_owner(p,pnode.global_position,target_pl,delta,target_pl.global_position,52.,pnode)
			pnode.set_meta("rescue_owner_slot",owner)
			pnode.set_meta("rescue_running",bool(p.get("running",false)))
		# Enemy damage check
		var hp := float(p.get("hp", 80.0))
		for e in mission.enemies():
			if is_instance_valid(e) and e.global_position.distance_to(pnode.global_position) < 45.0:
				hp -= 25.0 * delta
		p["hp"] = hp
		var hp_bar := pnode.get_node_or_null("HpBar") as ColorRect
		if hp_bar != null:
			hp_bar.size.x = 22.0 * clampf(hp / maxf(1.0, float(p.get("max_hp", 80.0))), 0.0, 1.0)
		if hp <= 0.0:
			p["dead"] = true
			pnode.queue_free()
			dead_count += 1
			mission.notify_objective_message(self, "ПЛЕННЫЙ ПОГИБ!")
			continue
		# Extraction check
		if int(p.get("owner",0))>0 and not pnode.has_meta("medical_transport_car") and pnode.global_position.distance_to(extract_pos) <= 140.0:
			p["rescued"] = true
			pnode.queue_free()
			rescued_count += 1
			mission.notify_objective_message(self, "ПЛЕННЫЙ ЭВАКУИРОВАН (%d/%d)" % [rescued_count, count])
			continue
		active_count += 1

	state["rescued"] = rescued_count
	state["lost"] = dead_count
	if active_count == 0:
		if rescued_count > 0:
			if mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled() and not bool(state.get("rescue_terminal_received",false)):
				if not bool(state.get("rescue_receipt_pending",false)):
					state["rescue_receipt_pending"]=true
					var desk:Node2D=mission.spawn_prop("radio",extract_pos)
					if is_instance_valid(desk):_spawned.append(desk)
					mission.notify_objective_message(self,"СПАСЁННЫЕ У МЕТКИ · E — ПОДТВЕРДИТЕ РЕЕСТР")
				return
			state["rescue_partial"]=rescued_count<count
			if bool(state.rescue_partial):mission.notify_objective_message(self,"ЧАСТИЧНО СПАСЕНЫ · %d/%d"%[rescued_count,count])
			_finish("ПЛЕННЫЕ СПАСЕНЫ")
		else:
			fail("ПЛЕННЫЕ ПОГИБЛИ")


func _rescue_ratio() -> float:
	if not bool(state.get("cage_opened", false)):
		return clampf(float(state.get("open_progress", 0.0)) * 0.3, 0.0, 0.3)
	var count := maxf(1.0, float(params.get("count", 2)))
	return clampf(0.3 + 0.7 * float(state.get("rescued", 0)) / count, 0.0, 1.0)


func _start_nests() -> void:
	if not (_main_prespawned and state.has("nests")):
		var count := clampi(int(params.get("count", 4)), 3, 5)
		var nests: Array = []
		for i in count:
			var ang := TAU * float(i) / float(count)
			var pos := _spot(ang, 225)
			var n_node: Node2D = mission.spawn_prop("nest", pos, {"index":i})
			_spawned.append(n_node)
			nests.append({
				"node": n_node,
				"pos": pos,
				"hp": 180.0,
				"max_hp": 180.0,
				"destroyed": false,
				"spawn_timer": randf_range(4.0, 7.0),
			})
		state["nests"] = nests
	_spawn_wave(3)


func _tick_nests(delta: float) -> void:
	var nests: Array = state.get("nests", [])
	var shots: Array[Vector2] = mission.projectile_positions()
	var alive_nests := 0
	for i in nests.size():
		var nest: Dictionary = nests[i]
		if bool(nest.get("destroyed", false)):
			continue
		var n_node: Node2D = nest.get("node")
		if not is_instance_valid(n_node):
			nest["destroyed"] = true
			continue
		var n_pos: Vector2 = nest.get("pos", zone)
		for s in shots:
			if s.distance_to(n_pos) < 38.0:
				damage_nest(i, 45.0)
				break
		if bool(nest.get("destroyed", false)):
			continue
		var st := float(nest.get("spawn_timer", 7.0)) - delta
		if st <= 0.0:
			st = 7.0
			if mission.has_method("spawn_zombie"):
				mission.spawn_zombie(n_pos + Vector2(randf_range(-30.0, 30.0), randf_range(-30.0, 30.0)), "normal")
		nest["spawn_timer"] = st
		alive_nests += 1
	if alive_nests == 0 and not nests.is_empty():
		_finish("ГНЁЗДА УНИЧТОЖЕНЫ")


func damage_nest(idx: int, amount: float) -> void:
	var nests: Array = state.get("nests", [])
	if idx < 0 or idx >= nests.size():
		return
	var nest: Dictionary = nests[idx]
	if bool(nest.get("destroyed", false)):
		return
	var hp := float(nest.get("hp", 180.0)) - amount
	nest["hp"] = hp
	var n_node: Node2D = nest.get("node")
	if is_instance_valid(n_node):
		var hp_bar := n_node.get_node_or_null("HpBar") as ColorRect
		if hp_bar != null:
			hp_bar.size.x = 42.0 * clampf(hp / maxf(1.0, float(nest.get("max_hp", 180.0))), 0.0, 1.0)
	if hp <= 0.0:
		nest["destroyed"] = true
		var n_pos: Vector2 = nest.get("pos", zone)
		if is_instance_valid(n_node):
			n_node.queue_free()
		mission.artillery_strike(n_pos, 90.0)
		mission.notify_objective_message(self, "ГНЕЗДО УНИЧТОЖЕНО (%d/%d)" % [_destroyed_nests_count(), _total_nests_count()])


func _destroyed_nests_count() -> int:
	var nests: Array = state.get("nests", [])
	var done_n := 0
	for nest in nests:
		if bool(nest.get("destroyed", false)):
			done_n += 1
	return done_n


func _total_nests_count() -> int:
	var nests: Array = state.get("nests", [])
	return maxi(1, nests.size()) if not nests.is_empty() else clampi(int(params.get("count", 4)), 3, 5)


func _nests_ratio() -> float:
	return float(_destroyed_nests_count()) / float(_total_nests_count())


# The readout is shared by the action instruction and the task list.
func _plane_read_seconds()->int:
	return maxi(0,ceili(maxf(1.,float(state.get("hack_duration",45.0)))*(1.-clampf(float(state.get("progress",0.0)),0.,1.))))


func _start_blackbox_hack() -> void:
	state["data_retrieved"]=false
	state["reading"]=false
	state["delivered"]=0
	state["progress"] = 0.0
	state["hack_duration"] = float(params.get("hack_duration", 45.0))
	state["elite_timer"] = 10.0
	state["fog_active"] = false
	state["plane_terminal_started"]=false
	state["plane_terminal_read_complete"]=false
	state["plane_terminal_verified"]=false
	_spawn_wave(3)


func _tick_blackbox_hack(delta: float) -> void:
	if bool(state.get("data_retrieved",false)):
		_tick_cargo(delta)
		if cargo.is_empty():_finish("ЗАПИСЬ ДОСТАВЛЕНА")
		return
	var terminal:bool=mission.has_method("field_terminal_enabled") and mission.field_terminal_enabled()
	if terminal and not bool(state.get("plane_terminal_started",false)):
		state["reading"]=false
		return
	var zr := float(params.get("zone_radius", 90.0))
	var in_zone: bool = (terminal and not bool(state.get("plane_terminal_read_complete",false))) or (not terminal and mission.any_player_in_radius(zone, zr))
	state["reading"]=in_zone
	if in_zone:
		if not bool(state.get("fog_active", false)):
			state["fog_active"] = true
			if mission.has_method("set_objective_fog"):
				mission.set_objective_fog(true)
			mission.notify_objective_message(self, "ЧТЕНИЕ ЗАПИСИ — ОПУСКАЕТСЯ ТУМАН")
		var dur := maxf(1.0, float(state.get("hack_duration", 45.0)))
		state["progress"] = float(state.get("progress", 0.0)) + delta / dur
	if bool(state.get("fog_active", false)):
		var et := float(state.get("elite_timer", 12.0)) - delta
		if et <= 0.0:
			et = 12.0
			if mission.has_method("queue_zombie_spawn_at") and mission.has_method("pick_wave_monster_id"):
				mission.queue_zombie_spawn_at(mission.pick_wave_monster_id(),zone)
			elif mission.has_method("queue_zombie_spawn"):
				if mission.has_method("pick_wave_monster_id"):
					mission.queue_zombie_spawn(mission.pick_wave_monster_id())
				else:
					mission.queue_zombie_spawn("brute")
		state["elite_timer"] = et
	if float(state.get("progress", 0.0)) >= 1.0:
		state["progress"] = 1.0
		if bool(state.get("fog_active", false)):
			state["fog_active"] = false
			if mission.has_method("set_objective_fog"):
				mission.set_objective_fog(false)
		if terminal and not bool(state.get("plane_terminal_verified",false)):
			if not bool(state.get("plane_terminal_read_complete",false)):
				state["plane_terminal_read_complete"]=true
				mission.notify_objective_message(self,"ЧТЕНИЕ ГОТОВО · E — ПРОВЕДИТЕ ЛЕНТУ")
			state["reading"]=false
			return
		state["data_retrieved"]=true
		state["reading"]=false
		var relay_pos:=_record_relay_point()
		var relay:Node2D=mission.spawn_prop("radio",relay_pos)
		state["relay_prop"]=relay
		_spawned.append(relay)
		_add_cargo(zone,relay_pos)
		var box:Sprite2D=cargo[0].box
		box.texture=preload("res://assets/missions/blackbox_record.svg")
		box.scale=Vector2.ONE*(31.0/box.texture.get_width())
		box.offset.y=-box.texture.get_height()*.4
		mission.notify_objective_message(self,"ЗАПИСЬ ВОССТАНОВЛЕНА · ДОСТАВЬТЕ АРХИВ")


# Choose a dry accessible quest marker near the artwork, without altering the map.
func _record_relay_point()->Vector2:
	for radius in [270.0,220.0,165.0,110.0]:
		for k in 16:
			var p:=zone+Vector2.from_angle(float(k)*TAU/16.0)*float(radius)
			if mission.is_spawn_pos_walkable(p) and (not mission.has_method("archive_relay_reachable") or mission.archive_relay_reachable(zone,p)):
				return p
	return zone


# Helpers
# ==============================================================================

func trigger_initial_wave() -> void:
	var prev := bool(state.get("spawn_enemies_on_start", true))
	state["spawn_enemies_on_start"] = true
	var amount := 3
	if mode == "clear":
		amount = 6
	elif mode == "boss" or mode == "defuse" or mode == "search":
		amount = 2
	_spawn_wave(amount)
	state["spawn_enemies_on_start"] = prev


func _spawn_wave(amount: int) -> void:
	if not bool(state.get("spawn_enemies_on_start", true)):
		return
	var spots := int(state.get("spawned", 0))
	for i in amount:
		var mult := float(params.get("enemy_mult", 1.0))
		var variant := "normal"
		var roll := randf()
		if mult >= 1.6 and roll < 0.22:
			variant = "brute"
		elif roll < 0.18:
			variant = "runner"
		if mission.has_method("is_soviet_operation") and mission.is_soviet_operation():
			variant=SovietFaction.objective_member(int(mission.difficulty_index)+1,spots,int(mission.mission_seed)^index)
		if mission.has_method("is_vietnam_operation") and mission.is_vietnam_operation():variant=VietnamFaction.objective_member(int(mission.difficulty_index)+1,spots,int(mission.mission_seed)^index)
		if mission.has_method("queue_zombie_spawn_at"):
			mission.queue_zombie_spawn_at(variant,zone)
		elif mission.has_method("queue_zombie_spawn"):
			mission.queue_zombie_spawn(variant)
		else:
			var pos: Vector2 = mission.get_edge_spawn_pos(zone.x) if mission.has_method("get_edge_spawn_pos") else (zone + Vector2(360.0 if (i % 2 == 0) else -360.0, randf_range(-160.0, 160.0)))
			var e: ZombieEntity = mission.spawn_zombie(pos, variant)
			if is_instance_valid(e):
				e.global_position = pos
		spots += 1
	state["spawned"] = spots
	if float(params.get("radius", 0.0)) > 0.0:
		state["spawned_in_radius"] = int(state.get("spawned_in_radius", 0)) + amount


func _enemies_left_in_radius() -> int:
	var radius := float(params.get("radius", 220.0))
	if radius <= 0.0:
		return 0
	return mission.enemies_in_radius(zone, radius).size()


func _finish(_reason: String) -> void:
	if done or failed:
		return
	done = true
	mission.complete_objective(self)


func fail(reason:String,timed_out:bool=false)->void:
	if done or failed:return
	failed=true
	state["failure_reason"]=reason
	state["timed_out"]=timed_out
	mission.fail_objective(self,reason,timed_out)
