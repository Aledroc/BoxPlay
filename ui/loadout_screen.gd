class_name LoadoutScreen
extends Control

## Black Lotus pre-operation squad cards. Four teammates are shown together;
## only the local operative can change their own equipment and readiness.
signal loadout_changed(loadout:Array,stratagems:Array)
signal ready_changed(ready:bool)
signal closed
signal start_requested
signal random_requested
signal first_goal_changed(index:int)
signal landing_site_changed(index:int)

const BRIEFING_CHART:=preload("res://ui/operation_briefing_chart.gd")
const SQUAD_PREPARATION:=preload("res://scripts/squad_preparation.gd")
const MAX_PLAYERS:=4
const STRATAGEM_SLOT_COUNT:=4
const DEFAULT_UTILITY_TOOL:="machete"
const DEFAULT_STRATAGEMS:Array[String]=StratagemData.STARTER_STRATAGEMS
const PRIMARY_WEAPONS:Array[String]=["shotgun","uzi"]
const SECONDARY_WEAPONS:Array[String]=["m1911"]
const GRENADE_WEAPONS:Array[String]=["grenade"]
const WEAPON_NAMES:Dictionary={"pistol":"Пистолет M1911","shotgun":"Дробовик Ithaca 37","uzi":"ПП UZI","grenade":"Граната M26"}
const DEFAULT_PRESETS:=[
	{"name":"ПАТРУЛЬ","weapons":["shotgun","pistol","grenade"],"stratagems":["turret_m60","napalm_f4","m60","artillery_105"]},
	{"name":"РЕЙД","weapons":["uzi","pistol","grenade"],"stratagems":["turret_m2","bird_dog","jeep_m151","furry_mech"]},
	{"name":"РЕЗЕРВ","weapons":["shotgun","pistol","grenade"],"stratagems":["barricade_sandbags","flare","m79","turret_mortar"]}
]
const BASE_SIZE:=Vector2(1220,670)
const MAX_BOARD_SCALE:=1.0
const INK:=Color("#13180f")
const OLIVE:=Color("#303c27")
const PANEL:=Color("#222d1d")
const MUTED:=Color("#a8a485")
const GOLD:=Color("#dcc38b")
const CREAM:=Color("#f0e2c3")
const READY_COLOR:=Color("#a4ca7c")
const FIELD:=Color("#39462c")
const SLOT_LABELS:=["ОСНОВНОЕ","ВТОРИЧНОЕ","МАЧЕТЕ"]
const CATEGORY_LABELS:=["ОСНОВНОЕ","ВТОРИЧНОЕ","ГРАНАТЫ"]
const CATEGORY_IDS:=["primary","secondary","grenade"]

var local_slot:=1
var camp_mode:=false
var is_ready:=false
var all_ready:=false
var current_weapons:Array[String]=["shotgun","pistol","grenade"]
var current_stratagems:Array[String]=DEFAULT_STRATAGEMS.duplicate()
var current_preset:=0
var current_support:=""
var random_active:=false
var _start_button:Button
var player_cards:Array[Control]=[]
var stratagem_cards:Array[Control]=[]
var duplicate_labels:Array[Label]=[]

var _roster:Dictionary={}
var _cards:Array[Dictionary]=[]
var _available_stratagem_ids:Array[String]=[]
var _presets:Array=[]
var _text_floor:=9
var _content:Control
var _margin:MarginContainer
var _ready_button:Button
var _all_ready_label:Label
var _mission_label:Label
var _balance_label:Label
var _notice:Label
var _role_coverage:Label
var _drawer:PanelContainer
var _drawer_title:Label
var _drawer_list:VBoxContainer
var _drawer_icon:TextureRect
const StrategyPreviewScript=preload("res://ui/stratagem_preview.gd")
const MACHETE_ICON:Texture2D=preload("res://assets/utility/machete.svg")
var _strategy_preview:Control
var _drawer_name:Label
var _drawer_stats:Label
var _drawer_detail:Label
var _drawer_upgrade_head:Label
var _drawer_upgrade:Label
var _drawer_pick:Button
var _drawer_buy:Button
var _drawer_cost:Label
var _drawer_notice:Label
var _drawer_info_head:Label
var _drawer_footer:Label
var _drawer_art:PanelContainer
var _drawer_kind:=""
var _drawer_slot:=0
var _preview_id:=""
var _icon_cache:Dictionary={}
var _mission:Dictionary={}
var _briefing_key:=""
var _briefing_summary:Dictionary={}
var _briefing_button:Button
var _camp_instruction:Label
var _briefing_overlay:Control
var _briefing_panel:Panel
var _briefing_name:Label
var _briefing_conditions:Label
var _briefing_counts:Label
var _briefing_objectives:VBoxContainer
var _briefing_close:Button
var _briefing_chart:Control
var _briefing_route:Label
var _briefing_auto:Button
var _briefing_role:Label
var planned_first_goal:=-1
var planned_landing_site:=0
var _briefing_landing:Button
var _briefing_note:Label

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	_available_stratagem_ids=_collect_available_stratagems()
	_load_presets()
	_build_ui()
	_refresh_roster_cards()
	_refresh_balance()
	resized.connect(_apply_fit)
	_apply_fit.call_deferred()
	visible=false

func _unhandled_input(event:InputEvent)->void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if is_instance_valid(_briefing_overlay) and _briefing_overlay.visible:_close_briefing()
		elif is_instance_valid(_drawer) and _drawer.visible:_drawer.hide()
		else:close()

func set_mission_info(info:Dictionary)->void:
	_mission=info.duplicate()
	_refresh_mission_header()
	if is_instance_valid(_briefing_overlay) and _briefing_overlay.visible:
		if _has_operation_briefing():_refresh_briefing()
		else:_close_briefing()

func _has_operation_briefing()->bool:
	return not camp_mode and _mission.has("seed") and _mission.has("difficulty")

func _refresh_mission_header()->void:
	if not is_instance_valid(_mission_label):return
	if camp_mode:_mission_label.text="ЛАГЕРЬ  /  ЛИЧНАЯ ВЫКЛАДКА"
	elif _mission.is_empty():_mission_label.text="ПОДГОТОВКА К ОПЕРАЦИИ"
	else:_mission_label.text="%s   /   %s"%[str(_mission.get("name","ОПЕРАЦИЯ")).to_upper(),str(_mission.get("difficulty_title","ВЫСАДКА")).to_upper()]
	if is_instance_valid(_briefing_button):
		_briefing_button.visible=_has_operation_briefing()
		_camp_instruction.visible=not _briefing_button.visible

# Use the cheap, identical plan summary already used by the operation
# board. Never reveal unscouted side locations or hidden modifiers.
func _refresh_briefing()->void:
	if not _has_operation_briefing():return
	var seed_value:=int(_mission.seed)
	var difficulty:=int(_mission.difficulty)
	var key:="%d:%d"%[seed_value,difficulty]
	if key!=_briefing_key:
		_briefing_summary=MissionGenerator.generate_summary(seed_value,difficulty)
		# One complete deterministic plan only upon opening a new dossier.
		# Retain its compact chart, not the full generated scene.
		var actual_plan:=MissionGenerator.generate(seed_value,difficulty)
		_briefing_chart.configure(actual_plan)
		_briefing_key=key
	var summary:=_briefing_summary
	_briefing_name.text=str(summary.get("name",_mission.get("name","ОПЕРАЦИЯ"))).to_upper()
	_briefing_conditions.text="%s   /   %s   /   %s"%[MapNoise.TITLES[MapNoise.dominant_for(seed_value)].to_upper(),"НОЧЬ" if bool(summary.get("is_night",false)) else "ДЕНЬ",str(_mission.get("difficulty_title",MissionTypes.difficulty_by_index(difficulty).get("title",""))).to_upper()]
	_briefing_counts.text="%d ГЛАВНЫХ  /  %d ПОБОЧНЫХ"%[int(summary.get("station_count",0)),int(summary.get("side_objective_count",0))]
	_briefing_note.text="Дистанции по прямой. Порядок задач свободный. Побочные места откроются в операции."
	if "side_waypost" in summary.get("side_types",[]):
		_briefing_note.text="Дистанции по прямой. Порядок свободный. Путевой пост может открыть резерв у места высадки."
	for child in _briefing_objectives.get_children():_briefing_objectives.remove_child(child);child.queue_free()
	var stations:Array=summary.get("stations",[])
	planned_landing_site=clampi(planned_landing_site,0,_briefing_chart.landing_sites.size()-1)
	_briefing_chart.set_landing(planned_landing_site)
	var start:Vector2=_briefing_chart.insertion
	_briefing_landing.text="ВЫСАДКА "+("А" if planned_landing_site==0 else "Б")+("  ·  СМЕНИТЬ" if _briefing_chart.landing_sites.size()>1 and local_slot==1 else ("  ·  ВЫБРАНА" if _briefing_chart.landing_sites.size()>1 else "  ·  ЕДИНСТВЕННАЯ"))
	_briefing_landing.disabled=local_slot!=1 or _briefing_chart.landing_sites.size()<2
	var evacuation:Vector2=summary.extract_pos
	if planned_first_goal>=stations.size():planned_first_goal=-1
	_briefing_chart.selection_enabled=local_slot==1
	_briefing_chart.set_choice(planned_first_goal)
	_briefing_auto.disabled=local_slot!=1
	_briefing_role.text="ХОСТ: выберите площадку и первую цель." if local_slot==1 else "МАРШРУТ НАЗНАЧАЕТ ХОСТ"
	for i in stations.size():
		var station:Dictionary=stations[i]
		var distance:=roundi(start.distance_to(Vector2(station.pos)))
		var caption:="%d  %s  /  %s
    от высадки: %d ед."%[i+1,str(station.get("codename","")),str(station.objective.get("title","")),distance]
		var row:=_label(caption,18,GOLD if i==planned_first_goal else CREAM)
		row.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if local_slot==1:
			row.mouse_filter=Control.MOUSE_FILTER_STOP
			row.gui_input.connect(_briefing_row_input.bind(i))
		_briefing_objectives.add_child(row)
	if planned_first_goal>=0:
		var target:Vector2=stations[planned_first_goal].pos
		_briefing_route.text="ПЕРВАЯ ЦЕЛЬ · %d
ОТ ВЫСАДКИ: %d ед. | ДО ЭВАКУАЦИИ: %d ед."%[planned_first_goal+1,roundi(start.distance_to(target)),roundi(target.distance_to(evacuation))]
	else:_briefing_route.text="ПЕРВАЯ ЦЕЛЬ · АВТО
КОМПАС ВЫБЕРЕТ БЛИЖАЙШУЮ ЦЕЛЬ ПОСЛЕ ВЫСАДКИ"

func _briefing_row_input(event:InputEvent,index:int)->void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:_select_first_goal(index)

func _select_landing_site(index:int)->void:
	if not _has_operation_briefing() or local_slot!=1 or index<0 or index>=_briefing_chart.landing_sites.size():return
	if planned_landing_site==index:return
	planned_landing_site=index;_refresh_briefing();landing_site_changed.emit(index)

func _select_first_goal(index:int)->void:
	if not _has_operation_briefing() or local_slot!=1 or index< -1 or index>=_briefing_summary.get("stations",[]).size():return
	if planned_first_goal==index:return
	planned_first_goal=index;_refresh_briefing();first_goal_changed.emit(index)

func _open_briefing()->void:
	if not _has_operation_briefing():return
	_drawer.hide()
	_refresh_briefing();_briefing_overlay.show()
	_center_briefing.call_deferred()

func _close_briefing()->void:
	if is_instance_valid(_briefing_overlay):_briefing_overlay.hide()

func _center_briefing()->void:
	if is_instance_valid(_briefing_panel):
		_briefing_panel.position=(_content.size-_briefing_panel.size)*.5

func open_loadout(roster:Dictionary,slot:int=1)->void:
	if camp_mode:_load_presets()
	camp_mode=false
	_close_briefing();_refresh_mission_header()
	current_support=""
	local_slot=clampi(slot,1,MAX_PLAYERS);is_ready=false;all_ready=false;random_active=false
	current_stratagems=StratagemData.normalize_selection(current_stratagems,_rank(),_owned_unlocks())
	_roster=roster.duplicate(true);planned_first_goal=int(_roster.get(1,{}).get("first_goal",-1));planned_landing_site=int(_roster.get(1,{}).get("landing_site",0))
	_drawer.hide()
	_notice.text="СНАРЯЖЕНИЕ · СТРАТАГЕМЫ · ПОДГОТОВКА ОТРЯДА · ГОТОВНОСТЬ."
	_refresh_roster_cards();_refresh_balance();_refresh_ready_button()
	show()
	loadout_changed.emit(get_weapon_loadout(),current_stratagems.duplicate())

# Independent local cards, using the existing preparation UI without
# starting the squad's operation or setting anybody READY.
func open_camp_loadout(roster:Dictionary,slot:int=1)->void:
	camp_mode=true;current_support="";local_slot=clampi(slot,1,MAX_PLAYERS)
	is_ready=false;all_ready=false;random_active=false
	_roster=roster.duplicate(true)
	_load_presets()
	_drawer.hide();_close_briefing();_mission.clear();_briefing_key="";_briefing_summary.clear();_refresh_mission_header()
	_notice.text="ВЫБЕРИ СВОИ КАРТОЧКИ И НАЖМИ ПРИМЕНИТЬ. ОТРЯД НЕ ВЫЛЕТАЕТ."
	_all_ready_label.hide()
	_refresh_roster_cards();_refresh_balance();_refresh_ready_button()
	show()


func set_roster(roster:Dictionary)->void:
	_roster=roster.duplicate(true)
	var prior_route:=planned_first_goal
	var prior_pad:=planned_landing_site
	if not camp_mode:
		planned_first_goal=int(_roster.get(1,{}).get("first_goal",-1))
		planned_landing_site=int(_roster.get(1,{}).get("landing_site",0))
	if (prior_route!=planned_first_goal or prior_pad!=planned_landing_site) and is_instance_valid(_briefing_overlay) and _briefing_overlay.visible:_refresh_briefing()
	if not camp_mode and _roster.has(local_slot):
		var accepted:Dictionary=_roster[local_slot]
		is_ready=bool(accepted.get("ready",false))
		if bool(accepted.get("support_denied",false)) and str(accepted.get("support_denied_id",""))==current_support:
			current_support=""
			_notice.text="УСИЛИТЕЛЬ УЖЕ У ОТРЯДА · ВЫБЕРИ ДРУГОЙ."
	_refresh_roster_cards();_refresh_ready_button()
	if is_instance_valid(_drawer) and _drawer.visible and _drawer_kind=="support":_rebuild_drawer_list();_refresh_preview()

func set_all_ready(flag:bool)->void:
	if camp_mode:return
	all_ready=flag
	_all_ready_label.visible=flag
	_refresh_roster_cards();_refresh_ready_button()

func close()->void:
	_close_briefing()
	if is_ready:
		is_ready=false;ready_changed.emit(false)
	hide();closed.emit()

func get_weapon_loadout()->Array[String]:
	# Heavy gear is delivered through the chosen support stratagem, while
	# the standard machete is an independent utility, not preissued ordnance.
	return [current_weapons[0],current_weapons[1],current_weapons[2]]

func get_utility_loadout()->Array[String]:return [DEFAULT_UTILITY_TOOL]

func _collect_available_stratagems()->Array[String]:
	var out:Array[String]=[]
	out.append_array(StratagemData.get_turret_ids())
	out.append_array(StratagemData.get_strike_ids())
	out.append_array(StratagemData.get_equipment_ids())
	return out

func _choices(category:String)->Array[String]:
	var out:Array[String]=[]
	match category:
		"primary":out.assign(PRIMARY_WEAPONS)
		"secondary":out.assign(SECONDARY_WEAPONS)
		"grenade":out.assign(GRENADE_WEAPONS)
	var seen:Dictionary={}
	for id in out:seen[WeaponData.resolve_id(id)]=true
	for id in WeaponData.get_ids_by_category(category):
		var canonical:=WeaponData.resolve_id(id)
		if not seen.has(canonical):out.append(id);seen[canonical]=true
	return out

func _choice_id(category:String,id:String)->String:
	var canonical:=WeaponData.resolve_id(id)
	for choice in _choices(category):
		if WeaponData.resolve_id(choice)==canonical:return choice
	return ""

func _rank()->int:
	var sd:=get_node_or_null("/root/SaveData")
	return int(sd.get_rank()) if sd else 1

func _owned_unlocks()->Array:
	var sd:=get_node_or_null("/root/SaveData")
	return sd.get_unlocked_ids() if sd else []

func _weapon_unlocked(id:String)->bool:
	if id in PRIMARY_WEAPONS or id in SECONDARY_WEAPONS or id in GRENADE_WEAPONS:return true
	var data:=WeaponData.get_weapon(id)
	if data.is_empty():return false
	var sd:=get_node_or_null("/root/SaveData")
	return int(data.get("rank",1))<=_rank() or (sd!=null and (sd.is_unlocked(id) or sd.is_unlocked(WeaponData.resolve_id(id))))

func _weapon_name(id:String)->String:
	if id.is_empty():return "НЕ ВЫБРАНО"
	if WEAPON_NAMES.has(id):return str(WEAPON_NAMES[id])
	return str(WeaponData.get_weapon(id).get("name",id))

func _weapon_icon(id:String,local_art:bool=true)->Texture2D:
	if id.is_empty():return null
	if local_art:
		var decorated:=GearFinishArt.selected_texture(id)
		if decorated:return decorated
	if _icon_cache.has(id):return _icon_cache[id]
	var resolved:=WeaponData.resolve_id(id)
	for path in ["res://assets/weapons/held_hd/"+id+".png","res://assets/weapons/held_hd/"+resolved+".png",WeaponData.get_icon_path(id),"res://assets/weapons/icons/"+id+".png"]:
		if not path.is_empty() and ResourceLoader.exists(path):
			var tex:=load(path) as Texture2D
			if tex:_icon_cache[id]=tex;return tex
	return null

func set_weapon(category:String,weapon_id:String)->void:
	weapon_id=_choice_id(category,weapon_id)
	var i:=CATEGORY_IDS.find(category)
	if i<0 or not _choices(category).has(weapon_id) or not _weapon_unlocked(weapon_id):return
	if current_weapons[i]!=weapon_id:
		current_weapons[i]=weapon_id;_handle_loadout_modified()

func set_stratagem(slot_index:int,stratagem_id:String)->void:
	if slot_index<0 or slot_index>=STRATAGEM_SLOT_COUNT or not _available_stratagem_ids.has(stratagem_id) or not StratagemData.unlocked_at_rank(stratagem_id,_rank(),_owned_unlocks()):return
	if current_stratagems[slot_index]!=stratagem_id:
		var old_slot:=current_stratagems.find(stratagem_id)
		if old_slot>=0:current_stratagems[old_slot]=current_stratagems[slot_index]
		current_stratagems[slot_index]=stratagem_id;_handle_loadout_modified()

func _support_owner(id:String)->String:
	if id.is_empty():return ""
	for key in _roster:
		if int(key)==local_slot:continue
		if str(_roster[key].get("support",""))==id:return str(_roster[key].get("name","ИГРОК %d"%int(key)))
	return ""

func set_support(id:String)->bool:
	if camp_mode or not SQUAD_PREPARATION.unlocked_at_rank(id,_rank()):return false
	var owner:=_support_owner(id)
	if not owner.is_empty():
		_notice.text="УСИЛИТЕЛЬ ЗАНЯТ: "+owner
		return false
	if current_support==id:return true
	current_support=id;is_ready=false;all_ready=false
	_notice.text="ПОДГОТОВКА ОТРЯДА · "+str(SQUAD_PREPARATION.definition(id).name)
	_refresh_roster_cards();_refresh_ready_button()
	# Independent from mystery loadout: keep the actual random choice hidden.
	loadout_changed.emit(get_weapon_loadout(),current_stratagems.duplicate())
	return true

func _handle_loadout_modified()->void:
	random_active=false
	var was_ready:=is_ready
	is_ready=false;all_ready=false
	_refresh_roster_cards();_refresh_ready_button()
	if camp_mode:
		_notice.text="ИЗМЕНЕНИЯ ВЫКЛАДКИ · ПРИМЕНИТЬ ИЛИ НАЖАТЬ НАЗАД"
		return
	loadout_changed.emit(get_weapon_loadout(),current_stratagems.duplicate())
	if was_ready:ready_changed.emit(false)

func _on_ready_pressed()->void:
	if camp_mode:
		save_preset()
		close()
		return
	is_ready=not is_ready
	_refresh_roster_cards();_refresh_ready_button()
	ready_changed.emit(is_ready)

func _load_presets()->void:
	var sd:=get_node_or_null("/root/SaveData")
	_presets=DEFAULT_PRESETS.duplicate(true)
	if sd:
		var stored:Array=sd.loadout_presets
		for i in mini(3,stored.size()):
			if stored[i] is Dictionary:_presets[i]=stored[i].duplicate(true)
		current_preset=clampi(int(sd.selected_loadout_preset),0,2)
	_apply_preset(current_preset)

func _apply_preset(index:int)->void:
	var source:Dictionary=_presets[index]
	var fallback:Dictionary=DEFAULT_PRESETS[index]
	var weaps:Array=source.get("weapons",fallback.weapons)
	var strats:Array=source.get("stratagems",fallback.stratagems)
	for i in CATEGORY_IDS.size():
		var id:=_choice_id(CATEGORY_IDS[i],str(weaps[i]) if i<weaps.size() else str(fallback.weapons[i]))
		current_weapons[i]=id if not id.is_empty() and _weapon_unlocked(id) else _choice_id(CATEGORY_IDS[i],str(fallback.weapons[i]))
	current_stratagems=StratagemData.normalize_selection(strats,_rank(),_owned_unlocks())

func select_preset(index:int)->void:
	if index<0 or index>=3:return
	current_preset=index;_apply_preset(index)
	var sd:=get_node_or_null("/root/SaveData")
	if sd and not camp_mode:sd.selected_loadout_preset=index;sd.save_data()
	_notice.text="ВЫБРАН ПРЕСЕТ %d · %s"%[index+1,str(_presets[index].get("name",""))]
	_handle_loadout_modified()

func save_preset()->void:
	if random_active:return
	_presets[current_preset]={"name":str(DEFAULT_PRESETS[current_preset].name),"weapons":current_weapons.duplicate(),"stratagems":current_stratagems.duplicate()}
	var sd:=get_node_or_null("/root/SaveData")
	if sd:
		sd.loadout_presets=_presets.duplicate(true);sd.selected_loadout_preset=current_preset;sd.save_data()
	_notice.text="ПРЕСЕТ %d СОХРАНЁН"%[current_preset+1]
	if camp_mode:loadout_changed.emit(get_weapon_loadout(),current_stratagems.duplicate())

func apply_random_loadout(_weapons:Array,_stratagems:Array)->void:
	is_ready=false;all_ready=false;random_active=true
	_drawer.hide()
	_notice.text="СЛУЧАЙНАЯ ВЫКЛАДКА: +25% XP. СНАРЯЖЕНИЕ СТАНЕТ ИЗВЕСТНО ПРИ ВЫСАДКЕ."
	_refresh_roster_cards();_refresh_ready_button()
	loadout_changed.emit(get_weapon_loadout(),current_stratagems.duplicate())


func _on_random_pressed()->void:
	if camp_mode:return
	if random_active:
		select_preset(current_preset)
	else:random_requested.emit()

func _mask_random_card(gear:Dictionary,rolled:bool)->void:
	var button:Button=gear.button
	gear.stack.visible=not rolled
	button.text="?" if rolled else ""
	button.add_theme_font_size_override("font_size",32 if rolled else maxi(12,_text_floor))
	button.add_theme_color_override("font_disabled_color",GOLD if rolled else MUTED)
	if rolled:button.tooltip_text="СНАРЯЖЕНИЕ СКРЫТО ДО ВЫСАДКИ"


func _find_duplicate_owner(sid:String)->String:
	if sid.is_empty():return ""
	for key in _roster:
		if int(key)==local_slot:continue
		var other:Dictionary=_roster[key]
		if bool(other.get("random",false)) or not StratagemData.unlocked_at_rank(sid,int(other.get("rank",1)),other.get("unlocks",[])):continue
		if sid in other.get("stratagems",[]):return str(other.get("name","ИГРОК %d"%int(key)))
	return ""

func _weapon_lock_text(id:String)->String:
	var req:=maxi(1,int(WeaponData.get_weapon(id).get("rank",1)))
	var r_title:=str(ProgressionData.get_rank_entry(req).get("title",""))
	return "🔒 РАНГ %d · %s"%[req,r_title] if not r_title.is_empty() else "🔒 РАНГ %d"%req

func _refresh_balance()->void:
	var sd:=get_node_or_null("/root/SaveData")
	if sd:
		var rank:=_rank()
		var xp:=int(sd.get_xp()) if sd.has_method("get_xp") else 0
		var prog:=ProgressionData.get_rank_progress(xp)
		var r_title:=str(ProgressionData.get_rank_entry(rank).get("title","Рядовой"))
		var xp_text:="%d XP (МАКС)"%xp if bool(prog.get("is_max",false)) else "%d / %d XP"%[xp,int(prog.get("next_threshold",0))]
		_balance_label.text="РАНГ %d · %s (%s)   |   ТРОФЕИ: ЖЕТОНЫ %d  РАЗВЕДДАННЫЕ %d  ЯЩИКИ %d"%[rank,r_title,xp_text,sd.get_trophy_count("dogtag"),sd.get_trophy_count("intel"),sd.get_trophy_count("blackbox")]
	else:_balance_label.text="ТРОФЕИ —"

# ---------- Canvas and simultaneous squad cards ----------
func _build_ui()->void:
	var dim:=ColorRect.new();dim.set_anchors_preset(Control.PRESET_FULL_RECT);dim.color=Color(.035,.05,.025,.64);add_child(dim)
	_content=Control.new();_content.size=BASE_SIZE;add_child(_content)
	var board:=Panel.new();board.set_anchors_preset(Control.PRESET_FULL_RECT);board.mouse_filter=Control.MOUSE_FILTER_IGNORE
	board.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#192117"),Color("#746d4f"),2,3,0,0));_content.add_child(board)
	var margin:=MarginContainer.new();_margin=margin;margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.minimum_size_changed.connect(_apply_fit.call_deferred)
	margin.add_theme_constant_override("margin_left",18);margin.add_theme_constant_override("margin_right",18)
	margin.add_theme_constant_override("margin_top",14);margin.add_theme_constant_override("margin_bottom",14);_content.add_child(margin)
	var root:=VBoxContainer.new();root.add_theme_constant_override("separation",10);margin.add_child(root)
	var header:=HBoxContainer.new();root.add_child(header)
	var titles:=VBoxContainer.new();titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(titles)
	titles.add_child(_label("BLACK LOTUS  /  ВЫКЛАДКА ОТРЯДА",26,GOLD))
	_mission_label=_label("ПОДГОТОВКА К ОПЕРАЦИИ",14,CREAM);titles.add_child(_mission_label)
	var balance:=VBoxContainer.new();balance.alignment=BoxContainer.ALIGNMENT_CENTER;header.add_child(balance)
	_balance_label=_label("",13,MUTED);_balance_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;balance.add_child(_balance_label)
	_camp_instruction=_label("ПОЛЕВАЯ ИНСТРУКЦИЯ  •  1968",12,GOLD);balance.add_child(_camp_instruction)
	_briefing_button=_button("СВОДКА ВЫЛЕТА",14,Vector2(174,30))
	_briefing_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	_briefing_button.pressed.connect(_open_briefing);balance.add_child(_briefing_button);_briefing_button.hide()
	var bar:=ColorRect.new();bar.custom_minimum_size.y=3;bar.color=GOLD.darkened(.3);root.add_child(bar)
	var cards:=HBoxContainer.new();cards.add_theme_constant_override("separation",10);cards.size_flags_vertical=Control.SIZE_SHRINK_BEGIN;root.add_child(cards)
	for i in MAX_PLAYERS:_build_card(cards,i+1)
	var footer:=HBoxContainer.new();footer.custom_minimum_size.y=42;root.add_child(footer)
	var back:=_button("НАЗАД [ESC]",14,Vector2(145,38));back.pressed.connect(close);footer.add_child(back)
	var note_stack:=VBoxContainer.new();note_stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL;note_stack.alignment=BoxContainer.ALIGNMENT_CENTER;note_stack.add_theme_constant_override("separation",1);footer.add_child(note_stack)
	_notice=_label("",13,CREAM);_notice.set_meta("field_priority_text",true);_notice.size_flags_horizontal=Control.SIZE_EXPAND_FILL;_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_notice.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;_notice.clip_text=true;note_stack.add_child(_notice)
	_role_coverage=_label("",11,MUTED);_role_coverage.name="SquadRoleCoverage";_role_coverage.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_role_coverage.clip_text=true;_role_coverage.mouse_filter=Control.MOUSE_FILTER_PASS;note_stack.add_child(_role_coverage);_role_coverage.hide()
	_all_ready_label=_label("ВСЕ ГОТОВЫ",13,READY_COLOR);_all_ready_label.visible=false;footer.add_child(_all_ready_label)
	_start_button=_button("ВЫСАДКА",16,Vector2(152,38));_start_button.disabled=true;_start_button.pressed.connect(func():start_requested.emit());footer.add_child(_start_button)
	_build_drawer()
	_build_briefing()

func _build_briefing()->void:
	# A modal overlay is outside the board's sizing container, so its
	# contents never enlarge or reflow the existing squad cards.
	_briefing_overlay=Control.new();_briefing_overlay.name="OperationBriefing"
	_content.add_child(_briefing_overlay);_briefing_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_briefing_overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	var shade:=ColorRect.new();shade.color=Color(0.02,0.035,0.02,.52)
	_briefing_overlay.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	# A fixed-size Panel avoids the transient autowrap minimum height
	# expanding the floating dossier at tiny canvas sizes.
	_briefing_panel=Panel.new();_briefing_panel.name="BriefingDossier"
	_briefing_panel.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#20291b"),GOLD,3,5,0,0))
	_briefing_overlay.add_child(_briefing_panel);_briefing_panel.size=Vector2(1030,550)
	_briefing_panel.resized.connect(_center_briefing)
	var margin:=MarginContainer.new();_briefing_panel.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left",20);margin.add_theme_constant_override("margin_right",20)
	margin.add_theme_constant_override("margin_top",16);margin.add_theme_constant_override("margin_bottom",16)
	var contents:=VBoxContainer.new();contents.add_theme_constant_override("separation",10);margin.add_child(contents)
	var header:=HBoxContainer.new();contents.add_child(header)
	var heading:=_label("ШТАБ  /  СВОДКА ВЫЛЕТА",23,GOLD);heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(heading)
	_briefing_close=_button("ЗАКРЫТЬ [ESC]",14,Vector2(160,34));_briefing_close.pressed.connect(_close_briefing);header.add_child(_briefing_close)
	var line:=ColorRect.new();line.color=GOLD.darkened(.3);line.custom_minimum_size.y=2;contents.add_child(line)
	_briefing_name=_label("",23,CREAM);_briefing_name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;contents.add_child(_briefing_name)
	_briefing_conditions=_label("",16,MUTED);_briefing_conditions.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;contents.add_child(_briefing_conditions)
	_briefing_counts=_label("",16,GOLD);contents.add_child(_briefing_counts)
	var body:=HBoxContainer.new();body.add_theme_constant_override("separation",20);contents.add_child(body)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_briefing_chart=BRIEFING_CHART.new();_briefing_chart.name="BriefingChart";_briefing_chart.custom_minimum_size=Vector2(330,330)
	_briefing_chart.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;_briefing_chart.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	body.add_child(_briefing_chart);_briefing_chart.goal_picked.connect(_select_first_goal);_briefing_chart.landing_picked.connect(_select_landing_site)
	var details:=VBoxContainer.new();details.add_theme_constant_override("separation",7);details.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_child(details)
	_briefing_role=_label("",16,MUTED);_briefing_role.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;details.add_child(_briefing_role)
	_briefing_landing=_button("ВЫСАДКА А",14,Vector2(180,30));_briefing_landing.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	_briefing_landing.pressed.connect(func():_select_landing_site((planned_landing_site+1)%maxi(1,_briefing_chart.landing_sites.size())))
	details.add_child(_briefing_landing)
	_briefing_objectives=VBoxContainer.new();_briefing_objectives.add_theme_constant_override("separation",6);details.add_child(_briefing_objectives)
	_briefing_route=_label("",16,GOLD);_briefing_route.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;details.add_child(_briefing_route)
	_briefing_auto=_button("АВТО · БЛИЖАЙШАЯ",14,Vector2(180,30));_briefing_auto.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN;_briefing_auto.pressed.connect(func():_select_first_goal(-1));details.add_child(_briefing_auto)
	_briefing_note=_label("",15,MUTED)
	_briefing_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;details.add_child(_briefing_note)
	_briefing_overlay.hide();_center_briefing()

func _apply_fit()->void:
	if not is_instance_valid(_content) or size.x<=0 or size.y<=0:return
	# The four cards stay side by side, but at 800 px, a 9 pt label on
	# the virtual canvas would be only 5.9 px. Reserve space for its text
	# before sizing the artwork instead of simply magnifying the entire UI.
	var safe_size:=size
	if size.x>=1000.0: # Keep a visible margin around the dossier on wide screens.
		safe_size*=Vector2(.90,.92)
	var nominal:=minf(MAX_BOARD_SCALE,minf(safe_size.x/BASE_SIZE.x,safe_size.y/BASE_SIZE.y))
	var floor_now:=clampi(ceili(9.8/maxf(nominal,0.01)),9,16)
	if floor_now!=_text_floor:
		_text_floor=floor_now
		for ctl:Control in _content.find_children("*","Control",true,false):
			if ctl.has_meta("field_base_size"):
				if ctl is Button and ctl.text=="?":continue
				var minimum:=_text_floor
				if ctl.has_meta("field_priority_text"):
					minimum=maxi(minimum,clampi(ceili(10.0/maxf(nominal,0.01)),10,18))
				ctl.add_theme_font_size_override("font_size",maxi(minimum,int(ctl.get_meta("field_base_size"))))
			if ctl.has_meta("field_icon_height"):
				ctl.custom_minimum_size.y=maxi(10,int(ctl.get_meta("field_icon_height"))-maxi(_text_floor-10,0)*3)
			elif ctl.has_meta("field_strat_slot"):
				ctl.custom_minimum_size.y=103 if _text_floor>10 else 78
		_apply_fit.call_deferred() # Refit after the container minima settle.
	var need:=BASE_SIZE
	if is_instance_valid(_margin):
		var minimum:=_margin.get_combined_minimum_size()
		need=Vector2(maxf(need.x,minimum.x),maxf(570.,minimum.y+6.))
	_content.size=need
	var s:=minf(MAX_BOARD_SCALE,minf(safe_size.x/need.x,safe_size.y/need.y))
	_content.scale=Vector2.ONE*s;_content.position=(size-need*s)*.5
	_center_drawer();_center_briefing()

func _fit_drawer()->void:
	if not is_instance_valid(_drawer) or not _drawer.visible:return
	# Wrapping labels can temporarily report a very tall minimum while the
	# columns are being laid out. Refit once their actual widths are assigned.
	_drawer.size=Vector2(974,438) if _drawer_kind=="support" else Vector2(1024,504)
	_center_drawer()

func _center_drawer()->void:
	if is_instance_valid(_drawer):
		_drawer.position=(_content.size-_drawer.size)*.5

func _build_card(parent:HBoxContainer,slot:int)->void:
	var card:=PanelContainer.new();card.name="Operative%d"%slot;card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.x=270
	parent.add_child(card);player_cards.append(card)
	var v:=VBoxContainer.new();v.add_theme_constant_override("separation",5);card.add_child(v)
	var top:=HBoxContainer.new();v.add_child(top)
	var ident:=_label("0%d"%slot,22,GOLD);top.add_child(ident)
	var top_words:=VBoxContainer.new();top_words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top_words.add_theme_constant_override("separation",1);top.add_child(top_words)
	var name:=_label("СЛОТ %d"%slot,16,CREAM);name.clip_text=true;top_words.add_child(name)
	var rank:=_label("—",11,MUTED);rank.clip_text=false;rank.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;top_words.add_child(rank)
	var status:=_label("ПУСТО",12,MUTED);status.set_meta("field_priority_text",true);status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;top.add_child(status)
	v.add_child(_label("ПРЕСЕТЫ",12,GOLD))
	var presets:=HBoxContainer.new();presets.add_theme_constant_override("separation",4);v.add_child(presets)
	var preset_buttons:Array[Button]=[]
	for i in 3:
		var preset:=_button("%d"%(i+1),14,Vector2(42,33));preset.size_flags_horizontal=Control.SIZE_EXPAND_FILL;preset.pressed.connect(select_preset.bind(i));presets.add_child(preset);preset_buttons.append(preset)
	var save:=_button("СОХР.",11,Vector2(61,33));save.pressed.connect(save_preset);presets.add_child(save)
	var random_button:=_button("RANDOM  •  +25% XP",13,Vector2(220,32));random_button.pressed.connect(_on_random_pressed);v.add_child(random_button)
	var preset_note:=_label("—",11,MUTED);v.add_child(preset_note)
	v.add_child(_label("1  /  ОСНОВНОЕ",12,GOLD))
	var main:=_gear_button(Vector2(230,103),true);v.add_child(main.button)
	main.button.pressed.connect(_open_weapon.bind(0))
	var aux:=HBoxContainer.new();aux.add_theme_constant_override("separation",5);v.add_child(aux)
	var secondary:=_gear_button(Vector2(115,60),false);secondary.button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;aux.add_child(secondary.button)
	secondary.button.pressed.connect(_open_weapon.bind(1))
	var gren:=_gear_button(Vector2(115,60),false);gren.button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;aux.add_child(gren.button)
	gren.button.pressed.connect(_open_weapon.bind(2))
	var util:=HBoxContainer.new();util.add_theme_constant_override("separation",5);v.add_child(util)
	var machete:=_gear_button(Vector2(115,58),false);machete.button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;util.add_child(machete.button)
	machete.title.text="4  МАЧЕТЕ";machete.sub.text="ШТАТНОЕ";machete.icon.texture=MACHETE_ICON;machete.button.disabled=true
	var prep:=_gear_button(Vector2(115,58),false)
	prep.button.name="SquadPreparation";prep.button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;util.add_child(prep.button)
	prep.button.pressed.connect(_open_support)
	v.add_child(_label("СТРАТАГЕМЫ  /  4 СЛОТА",12,GOLD))
	var stratrow:=HBoxContainer.new();stratrow.add_theme_constant_override("separation",4);v.add_child(stratrow)
	var strats:Array[Dictionary]=[]
	for i in STRATAGEM_SLOT_COUNT:
		var st:=_gear_button(Vector2(55,78),false)
		st.button.set_meta("field_strat_slot",true)
		st.sub.clip_text=false
		st.sub.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
		st.button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;stratrow.add_child(st.button)
		st.button.pressed.connect(_open_stratagem.bind(i))
		var dup:=_label("",9,GOLD);dup.visible=false;dup.clip_text=true;st.stack.add_child(dup);st["dup"]=dup
		var role:=_label("",9,READY_COLOR);role.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;role.clip_text=true;role.hide();st.stack.add_child(role);st["role"]=role
		# The role and duplicate captions share the same vertical line.
		st.icon.set_meta("field_icon_height",22);st.icon.custom_minimum_size.y=22.
		strats.append(st)
	var spacer:=Control.new();spacer.custom_minimum_size.y=6.;v.add_child(spacer)
	var confirm:=_button("ГОТОВ",16,Vector2(230,40));confirm.pressed.connect(_on_ready_pressed);v.add_child(confirm)
	_cards.append({"panel":card,"name":name,"rank":rank,"status":status,"presets":preset_buttons,"save":save,"preset_note":preset_note,"random":random_button,"weapons":[main,secondary,gren],"stratagems":strats,"machete":machete,"support":prep,"confirm":confirm})

func _gear_button(min_size:Vector2,large:bool)->Dictionary:
	var button:=_button("",12,min_size)
	button.clip_contents=true
	var stack:=VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_KEEP_SIZE,5)
	stack.offset_left=5;stack.offset_right=-5;stack.offset_top=3;stack.offset_bottom=-3
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE;stack.add_theme_constant_override("separation",1)
	button.add_child(stack)
	var icon:=TextureRect.new();icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_meta("field_icon_height",65 if large else 27);icon.custom_minimum_size=Vector2(12,65 if large else 27);icon.size_flags_vertical=Control.SIZE_EXPAND_FILL;icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;stack.add_child(icon)
	var title:=_label("—",14 if large else 11,CREAM);title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;title.clip_text=true;stack.add_child(title)
	var sub:=_label("",10 if large else 9,MUTED);sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;sub.clip_text=true;stack.add_child(sub)
	return {"button":button,"stack":stack,"icon":icon,"title":title,"sub":sub}

func _refresh_roster_cards()->void:
	if _cards.size()!=MAX_PLAYERS:return
	stratagem_cards.clear();duplicate_labels.clear()
	for i in MAX_PLAYERS:
		var slot:=i+1;var card:Dictionary=_cards[i]
		var local:=slot==local_slot
		var entry:Dictionary=_roster.get(slot,_roster.get(str(slot),{}))
		var present:=local or not entry.is_empty()
		var rank:=int(entry.get("rank",_rank() if local else 1))
		var ready:=is_ready if local else bool(entry.get("ready",false))
		card.panel.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#2e3925") if local else Color("#1c2419"),GOLD if local else Color("#4b503b"),3 if local else 1,4,10,9))
		card.name.text=str(entry.get("name","СЛОТ %d"%slot)) if present else "СЛОТ %d"%slot
		card.rank.text="РАНГ %d · %s"%( [rank,str(ProgressionData.get_rank_entry(rank).title)] ) if present else "—"
		card.status.text=("ВАША ВЫКЛАДКА" if local else "В ЛАГЕРЕ" if present else "ПУСТО") if camp_mode else ("ГОТОВ" if ready else ("НЕ ГОТОВ" if present else "ПУСТО"))
		card.status.add_theme_color_override("font_color",READY_COLOR if ready else (Color("#de9b88") if present else MUTED))
		var rolled:=random_active if local else bool(entry.get("random",false))
		for p in 3:
			var btn:Button=card.presets[p];btn.disabled=not local
			btn.add_theme_stylebox_override("normal",VietnamTheme.flat_style(FIELD,GOLD if local and not rolled and p==current_preset else INK,2,2,5,4))
		card.save.disabled=not local or random_active
		card.random.visible=not camp_mode
		card.random.disabled=not local or camp_mode
		card.random.text="RANDOM  •  +25% XP" if not (local and rolled) else "RANDOM  •  +25% XP  ×"
		card.random.add_theme_stylebox_override("normal",VietnamTheme.flat_style(FIELD,GOLD if rolled else INK,2,2,5,4))
		card.machete.icon.texture=MACHETE_ICON if present else null
		card.machete.title.text="4  МАЧЕТЕ" if present else "—"
		card.machete.sub.text="ШТАТНОЕ" if present else ""
		var prep:Dictionary=card.support
		var support_id:=current_support if local else str(entry.get("support",""))
		var support_def:=SQUAD_PREPARATION.definition(support_id)
		prep.button.visible=not camp_mode
		prep.button.disabled=not local or camp_mode
		prep.icon.texture=SQUAD_PREPARATION.icon(support_id) if present else null
		prep.title.text=str(support_def.short) if present and not support_id.is_empty() else "ПОДГОТОВКА" if present else "—"
		prep.sub.text="ОТРЯД" if present and not support_id.is_empty() else "ВЫБРАТЬ" if local else ""
		prep.button.tooltip_text=str(support_def.name)+"\n"+str(support_def.detail)
		prep.button.add_theme_stylebox_override("normal",VietnamTheme.flat_style(Color("#263128"),READY_COLOR if not support_id.is_empty() else MUTED,2,2,3,3))
		card.preset_note.text="СЛУЧАЙНАЯ ВЫКЛАДКА · +25% XP" if rolled else (str(_presets[current_preset].get("name","ПРЕСЕТ")) if local else ("ПРЕСЕТ %d"%(int(entry.get("preset",0))+1) if present else "—"))
		var weapons:Array=current_weapons if local else entry.get("weapons",[])
		for k in 3:
			var gear:Dictionary=card.weapons[k];var id:=str(weapons[k]) if k<weapons.size() else ""
			gear.button.disabled=not local or rolled
			gear.icon.texture=_weapon_icon(id,local)
			gear.title.text=_weapon_name(id)
			var lvl:=UpgradeManager.get_level(id,"weapon") if local and not id.is_empty() else 0
			gear.sub.text=("ОСНОВНОЕ" if k==0 else ("2  ВТОРИЧНОЕ" if k==1 else "ГРАНАТЫ"))+(" · УР. %d"%lvl if lvl>0 else "")
			gear.button.tooltip_text=_weapon_name(id)
			_mask_random_card(gear,rolled)
		var selected:Array=current_stratagems if local else entry.get("stratagems",[])
		for j in STRATAGEM_SLOT_COUNT:
			var st:Dictionary=card.stratagems[j];var sid:=str(selected[j]) if j<selected.size() else ""
			var def:=StratagemData.get_stratagem(sid);var color:=StratagemData.category_color(sid) if not def.is_empty() else MUTED
			st.icon.texture=StratagemData.load_icon(sid) if not def.is_empty() else null
			st.button.disabled=not local or rolled
			st.button.add_theme_stylebox_override("normal",VietnamTheme.flat_style(Color("#222a1e"),GOLD if rolled else color,2,2,2,2))
			st.title.text="%d"%int(round(float(def.get("cooldown",0.))))+"с" if not def.is_empty() else "—"
			st.sub.text=StratagemData.format_combo(def.get("combo",[]))
			st.button.tooltip_text="%s\n%s\nКД: %dс · ЗАРЯДЫ: %s"%[str(def.get("name","НЕ ВЫБРАНО")),st.sub.text,int(round(float(def.get("cooldown",0.)))),"∞" if int(def.get("max_uses",-1))<0 else str(def.get("max_uses",0))]
			var other:=_find_duplicate_owner(sid) if local and not rolled else ""
			st.dup.visible=not other.is_empty()
			st.dup.text="также у "+other if not other.is_empty() else ""
			st.dup.add_theme_color_override("font_color",MUTED)
			var roles:=SquadRoles.roles_for(sid) if present and not rolled and StratagemData.unlocked_at_rank(sid,_rank() if local else rank,_owned_unlocks() if local else entry.get("unlocks",[])) else []
			st.role.text=SquadRoles.names([roles[0]],true) if not roles.is_empty() else ""
			st.role.visible=not roles.is_empty() and other.is_empty()
			if not roles.is_empty() and not other.is_empty():
				st.dup.text=SquadRoles.names([roles[0]],true)+" +";st.dup.add_theme_color_override("font_color",GOLD)
			if not roles.is_empty():st.button.tooltip_text+="\nРОЛЬ: "+SquadRoles.names(roles)
			if not other.is_empty():st.button.tooltip_text+="\nТАКЖЕ У "+other
			_mask_random_card(st,rolled)
			if local:stratagem_cards.append(st.button);duplicate_labels.append(st.dup)
		card.confirm.disabled=not local
		card.confirm.text=("ПРИМЕНИТЬ" if local else "В ЛАГЕРЕ" if present else "ПУСТО") if camp_mode else ("ОТМЕНА ГОТОВНОСТИ" if local and ready else ("ГОТОВ" if local or ready else ("НЕ ГОТОВ" if present else "ПУСТО")))
		if local:_ready_button=card.confirm
	_refresh_role_coverage()

func _refresh_role_coverage()->void:
	if not is_instance_valid(_role_coverage):return
	var info:=SquadRoles.coverage(_roster,local_slot,current_stratagems,_rank(),random_active)
	_role_coverage.visible=not camp_mode and int(info.occupied)>1
	if not _role_coverage.visible:return
	var missing:Array=info.missing
	var mystery:=int(info.mystery)
	var caption:="РОЛИ %d/5"%info.covered.size()
	if mystery>0:caption+=" · RANDOM %d · НЕИЗВЕСТНЫ"%mystery
	elif not missing.is_empty():caption+=" · ПО ЖЕЛАНИЮ: "+SquadRoles.names(missing,true)
	else:caption+=" · ВСЕ РОЛИ ПОКРЫТЫ"
	_role_coverage.text=caption
	_role_coverage.tooltip_text="Покрытие выбранных игровых ролей. Вылет не ограничивается.\nНе подтверждены: "+(SquadRoles.names(missing) if not missing.is_empty() else "нет")
	_role_coverage.add_theme_color_override("font_color",READY_COLOR if missing.is_empty() else MUTED)

func _refresh_ready_button()->void:
	if is_instance_valid(_ready_button):
		_ready_button.disabled=false;_ready_button.text="ПРИМЕНИТЬ" if camp_mode else ("ОТМЕНА ГОТОВНОСТИ" if is_ready else "ГОТОВ")
	if is_instance_valid(_start_button):
		_start_button.visible=not camp_mode and local_slot==1
		_start_button.disabled=not all_ready
		_start_button.text="ВЫСАДКА" if all_ready else "ЖДЁМ ОТРЯД"

# ---------- Detail drawer, browsable item catalogue and real upgrade tier ----------
func _build_drawer()->void:
	_drawer=PanelContainer.new();_drawer.name="SelectionDrawer";_drawer.position=Vector2(98,86);_drawer.size=Vector2(1024,504)
	_drawer.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#20291b"),GOLD,3,5,14,12));_content.add_child(_drawer)
	_drawer.resized.connect(_center_drawer)
	_drawer.minimum_size_changed.connect(_fit_drawer.call_deferred)
	var v:=VBoxContainer.new();v.add_theme_constant_override("separation",9);_drawer.add_child(v)
	var head:=HBoxContainer.new();v.add_child(head)
	_drawer_title=_label("ВЫБОР",22,GOLD);_drawer_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;head.add_child(_drawer_title)
	var back:=_button("НАЗАД",14,Vector2(105,35));back.pressed.connect(func():_drawer.hide());head.add_child(back)
	var body:=HBoxContainer.new();body.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",12);v.add_child(body)
	var scroll:=ScrollContainer.new();scroll.custom_minimum_size=Vector2(294,335);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;body.add_child(scroll)
	_drawer_list=VBoxContainer.new();_drawer_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;_drawer_list.add_theme_constant_override("separation",4);scroll.add_child(_drawer_list)
	var artwork:=PanelContainer.new();_drawer_art=artwork;artwork.custom_minimum_size=Vector2(325,340);artwork.size_flags_horizontal=Control.SIZE_EXPAND_FILL;artwork.add_theme_stylebox_override("panel",VietnamTheme.flat_style(INK,Color("#4a5136"),1,3,10,10));body.add_child(artwork)
	var av:=VBoxContainer.new();artwork.add_child(av)
	_drawer_name=_label("",19,GOLD);_drawer_name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;av.add_child(_drawer_name)
	_drawer_icon=TextureRect.new();_drawer_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;_drawer_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;_drawer_icon.custom_minimum_size=Vector2(300,170);_drawer_icon.size_flags_vertical=Control.SIZE_EXPAND_FILL;av.add_child(_drawer_icon)
	_strategy_preview=StrategyPreviewScript.new();av.add_child(_strategy_preview);_strategy_preview.hide()
	_drawer_stats=_label("",15,CREAM);_drawer_stats.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;av.add_child(_drawer_stats)
	var info:=VBoxContainer.new();info.custom_minimum_size.x=258;info.add_theme_constant_override("separation",8);body.add_child(info)
	_drawer_info_head=_label("ИГРОВЫЕ ПАРАМЕТРЫ",15,GOLD);info.add_child(_drawer_info_head)
	_drawer_detail=_label("",14,CREAM);_drawer_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;info.add_child(_drawer_detail)
	_drawer_upgrade_head=_label("ПРОКАЧКА",15,GOLD);info.add_child(_drawer_upgrade_head)
	_drawer_upgrade=_label("",13,CREAM);_drawer_upgrade.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;info.add_child(_drawer_upgrade)
	_drawer_cost=_label("",12,MUTED);_drawer_cost.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;info.add_child(_drawer_cost)
	_drawer_buy=_button("УЛУЧШИТЬ",14,Vector2(232,36));_drawer_buy.pressed.connect(_buy_preview_upgrade);info.add_child(_drawer_buy)
	_drawer_notice=_label("",12,READY_COLOR);_drawer_notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;info.add_child(_drawer_notice)
	var bottom:=HBoxContainer.new();v.add_child(bottom)
	var hint:=_label("Характеристики относятся только к игровой системе BLACK LOTUS.",12,MUTED);_drawer_footer=hint;hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bottom.add_child(hint)
	_drawer_pick=_button("ВЫБРАТЬ",16,Vector2(175,40));_drawer_pick.pressed.connect(_pick_preview);bottom.add_child(_drawer_pick)
	_drawer.hide()

func _open_weapon(slot:int)->void:
	_drawer_kind="weapon";_drawer_slot=slot;_preview_id=current_weapons[slot]
	_drawer_title.text="ВЫБОР · "+CATEGORY_LABELS[slot];_drawer_notice.text=""
	_rebuild_drawer_list();_refresh_preview();_drawer.show();_fit_drawer.call_deferred()

func _open_stratagem(slot:int)->void:
	_drawer_kind="stratagem";_drawer_slot=slot;_preview_id=current_stratagems[slot]
	_drawer_title.text="СТРАТАГЕМЫ · СЛОТ %d"%(slot+1);_drawer_notice.text=""
	_rebuild_drawer_list();_refresh_preview();_drawer.show();_fit_drawer.call_deferred()

func _open_support()->void:
	if camp_mode:return
	_drawer_kind="support";_drawer_slot=0;_preview_id=current_support
	_drawer_title.text="ПОЛЕВАЯ ПОДГОТОВКА  /  ВЕДОМОСТЬ ОТРЯДА";_drawer_notice.text=""
	_rebuild_drawer_list();_refresh_preview();_drawer.show();_fit_drawer.call_deferred()

func _rebuild_drawer_list()->void:
	for child in _drawer_list.get_children():_drawer_list.remove_child(child);child.queue_free()
	if _drawer_kind=="support":
		var options:Array[String]=[""]
		options.append_array(SQUAD_PREPARATION.IDS)
		for id in options:
			var def:=SQUAD_PREPARATION.definition(id)
			var owner:=_support_owner(id)
			var unlocked:=SQUAD_PREPARATION.unlocked_at_rank(id,_rank())
			var row:=_button((str(def.name) if unlocked else "🔒 %d · %s"%[SQUAD_PREPARATION.required_rank(id),str(def.name)])+("  ×" if not owner.is_empty() else ""),14,Vector2(276,53))
			row.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;row.tooltip_text=str(def.name);row.alignment=HORIZONTAL_ALIGNMENT_LEFT;row.icon=SQUAD_PREPARATION.icon(id);row.expand_icon=true
			row.add_theme_constant_override("icon_max_width",60)
			row.add_theme_stylebox_override("normal",VietnamTheme.flat_style(Color("#425034") if id==current_support else Color("#303c27"),Color("#c1ab72") if id==current_support else INK,2,2,7,5))
			row.pressed.connect(_inspect.bind(id));_drawer_list.add_child(row)
		return
	var choices:Array[String]=_choices(CATEGORY_IDS[_drawer_slot]) if _drawer_kind=="weapon" else _available_stratagem_ids+StratagemData.get_general_ids()
	var ordered:=choices.duplicate()
	choices.sort_custom(func(a:String,b:String)->bool:
		if _drawer_kind=="stratagem":
			var ga:=a in StratagemData.get_general_ids()
			var gb:=b in StratagemData.get_general_ids()
			if ga!=gb:return not ga
		var aa:=_weapon_unlocked(a) if _drawer_kind=="weapon" else StratagemData.unlocked_at_rank(a,_rank(),_owned_unlocks()) and a not in StratagemData.get_general_ids()
		var bb:=_weapon_unlocked(b) if _drawer_kind=="weapon" else StratagemData.unlocked_at_rank(b,_rank(),_owned_unlocks()) and b not in StratagemData.get_general_ids()
		if aa!=bb:return aa
		var ra:=int(WeaponData.get_weapon(a).get("rank",1)) if _drawer_kind=="weapon" else StratagemData.required_rank(a)
		var rb:=int(WeaponData.get_weapon(b).get("rank",1)) if _drawer_kind=="weapon" else StratagemData.required_rank(b)
		return ra<rb if ra!=rb else ordered.find(a)<ordered.find(b))
	for id in choices:
		var name:=_weapon_name(id) if _drawer_kind=="weapon" else str(StratagemData.get_stratagem(id).get("name",id))
		var unlocked:=_weapon_unlocked(id) if _drawer_kind=="weapon" else StratagemData.unlocked_at_rank(id,_rank(),_owned_unlocks())
		var lock_text:=_weapon_lock_text(id) if _drawer_kind=="weapon" else "🔒 РАНГ %d"%StratagemData.required_rank(id)
		if _drawer_kind=="stratagem" and id in StratagemData.get_general_ids():name+=" · ОБЩИЙ"
		var req:=int(WeaponData.get_weapon(id).get("rank",1)) if _drawer_kind=="weapon" else StratagemData.required_rank(id)
		var row:=_button(name if unlocked else "🔒 %d · %s"%[req,name],13,Vector2(276,42));row.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;row.tooltip_text=name if unlocked else name+" · "+lock_text
		if _drawer_kind=="stratagem" and not SquadRoles.roles_for(id).is_empty():row.tooltip_text+="\nРОЛЬ: "+SquadRoles.names(SquadRoles.roles_for(id))
		row.icon=_weapon_icon(id) if _drawer_kind=="weapon" else StratagemData.load_icon(id);row.expand_icon=true
		row.add_theme_constant_override("icon_max_width",58)
		if _drawer_kind=="stratagem":row.add_theme_stylebox_override("normal",VietnamTheme.flat_style(PANEL,StratagemData.category_color(id),1,3,6,4))
		row.pressed.connect(_inspect.bind(id));_drawer_list.add_child(row)

func _inspect(id:String)->void:
	_preview_id=id;_drawer_notice.text="";_refresh_preview()

func _refresh_preview()->void:
	var id:=_preview_id
	var available:=true
	var prep:=_drawer_kind=="support"
	_drawer_info_head.text="ПОЛЕВОЙ ЭФФЕКТ" if prep else "ИГРОВЫЕ ПАРАМЕТРЫ"
	_drawer_footer.text="ОДНА КАРТОЧКА НА БОЙЦА · ОБЩАЯ НА ВЕСЬ ОТРЯД" if prep else "Характеристики относятся только к игровой системе BLACK LOTUS."
	_drawer_art.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#303a27") if prep else INK,Color("#151a10") if prep else Color("#4a5136"),3 if prep else 1,2,12,10))
	_drawer_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_drawer_upgrade_head.visible=not prep;_drawer_upgrade.visible=not prep;_drawer_cost.visible=not prep;_drawer_buy.visible=not prep
	_drawer_icon.visible=_drawer_kind=="weapon" or prep
	_strategy_preview.visible=_drawer_kind=="stratagem"
	if prep:
		var def:=SQUAD_PREPARATION.definition(id)
		var owner:=_support_owner(id)
		_drawer_name.text=str(def.name);_drawer_icon.texture=SQUAD_PREPARATION.icon(id)
		_drawer_stats.text=str(def.detail)
		_drawer_detail.text="Общий эффект отряда до конца операции. Повторный выбор исключён. Без карточки вылет разрешён."
		_drawer_notice.text="УЖЕ ВЫБРАЛ: "+owner if not owner.is_empty() else "ДОСТУПНО" if not id.is_empty() else "БЕЗ ДОПОЛНИТЕЛЬНОЙ ПОДГОТОВКИ"
		var unlocked:=SQUAD_PREPARATION.unlocked_at_rank(id,_rank())
		if not unlocked:_drawer_notice.text="🔒 РАНГ %d"%SQUAD_PREPARATION.required_rank(id)
		_drawer_pick.disabled=not owner.is_empty() or not unlocked
		if _drawer.visible:_fit_drawer.call_deferred()
		return
	if _drawer_kind=="weapon":
		_drawer_name.text=_weapon_name(id);_drawer_icon.texture=_weapon_icon(id)
		var data:=WeaponData.get_weapon(id)
		var w:=MissionWorld._make_weapon(id)
		available=_weapon_unlocked(id)
		if w:
			if CATEGORY_IDS[_drawer_slot]=="grenade":WeaponData.prepare_operation_grenade(w)
			UpgradeManager.apply_to_weapon(w)
			_drawer_stats.text="УРОН  %.1f  HP     ТЕМП  %.1f / с\nЗАПАС  %s     МАГАЗИН  %s"%[w.damage,1.0/maxf(w.cooldown_time,.05),"∞" if w.max_ammo<0 else str(w.max_ammo),str(w.mag_size) if w.mag_size>0 else "—"]
			_drawer_detail.text="Дальность в игре: %d px\nПерезарядка: %.1f с\nКласс пробития: %s\n%s"%[roundi(w.range_px),w.reload_time,WeaponData.game_penetration_label(w.penetration),"Доступно" if available else _weapon_lock_text(id)]
			if CATEGORY_IDS[_drawer_slot]=="grenade":
				_drawer_stats.text="НА ВЫСАДКУ · %d ШТ.
ПОПОЛНЕНИЕ · ПО ОДНОЙ ИЗ ПОДСУМКА"%w.max_ammo
				if id=="signal_decoy":_drawer_detail.text="Звуковая приманка · финальный взрыв
Дельта-9: приманивает заражённых. С-7: не приманивает; в финале поражает и оглушает пеших противников.
"+("Доступно" if available else _weapon_lock_text(id))
			w.free()
		else:_drawer_stats.text="Данные отсутствуют";_drawer_detail.text=""
	else:
		var def:=StratagemData.get_stratagem(id);var mods:=UpgradeManager.get_stratagem_modifiers(id)
		available=StratagemData.unlocked_at_rank(id,_rank(),_owned_unlocks())
		_drawer_name.text=str(def.get("name",id));_drawer_icon.texture=null;_strategy_preview.select_item(id)
		var uses:=int(def.get("max_uses",-1))
		_drawer_stats.text=StratagemData.format_combo(def.get("combo",[]))
		if not SquadRoles.roles_for(id).is_empty():_drawer_stats.text+="  ·  "+SquadRoles.names(SquadRoles.roles_for(id),true)
		_drawer_detail.text="КД: %.1f с\nПрибытие: %.1f с\nЗаряды: %s"%[float(def.get("cooldown",0.))*float(mods.cooldown_mult),float(def.get("delay",0.))*float(mods.delay_mult),"∞" if uses<0 else str(uses+int(mods.extra_uses))]
		if id=="resupply":_drawer_detail.text+="\n%d порции на доставку · [E] взять · [Alt+E] передать товарищу."%(4+int(mods.resupply_bonus))
		if id=="field_stasis":_drawer_detail.text+="\n%d контактов · замедление и урон пешим противникам обеих фракций. [E] развернуть; напарник может помочь."%(12+4*int(str(mods.branch_id)=="a" and int(mods.pack_level)>=1))
		if id=="field_lotus":_drawer_detail.text+="\nОглушает пеших противников обеих фракций. На тяжёлых мутантов и технику не действует."
		if id=="pack_survey":_drawer_detail.text+="\n3 обследования на ранец · до 3 новых целей и находок; напарник добавляет свой сектор (до +2)."
		if not available:_drawer_detail.text+="\n🔒 РАНГ %d"%StratagemData.required_rank(id)
		if id in StratagemData.get_general_ids():
			available=false
			_drawer_detail.text+="\nОбщий вызов · не занимает слот"
		var dup:=_find_duplicate_owner(id)
		if not dup.is_empty():_drawer_detail.text+="\nТакже у %s · доступно каждому"%dup
	var level:=UpgradeManager.get_level(id,_drawer_kind)
	var max_level:=UpgradeManager.get_max_level(id,_drawer_kind)
	var tier:=UpgradeManager.get_next_tier(id,_drawer_kind)
	if max_level==0:
		_drawer_upgrade.text="Нет улучшений в текущем дереве."
		_drawer_cost.text="—";_drawer_buy.disabled=true
	else:
		_drawer_upgrade.text="Уровень %d / %d\n%s"%( [level,max_level,("Следующее: "+str(tier.get("title",""))+"\n"+str(tier.get("desc",""))) if not tier.is_empty() else "Максимальный уровень"] )
		var check:=UpgradeManager.can_purchase(id,_drawer_kind)
		var costs:Array[String]=[]
		var cost:Dictionary=check.get("cost",{})
		for key in ["dogtag","intel","blackbox"]:
			if int(cost.get(key,0))>0:costs.append(["Жетоны","Разведданные","Ящик"][["dogtag","intel","blackbox"].find(key)]+": "+str(cost[key]))
		_drawer_cost.text=" · ".join(costs) if not costs.is_empty() else str(check.get("reason",""))
		_drawer_buy.disabled=not available or not bool(check.get("ok",false))
	_drawer_pick.disabled=not available
	if _drawer.visible:_fit_drawer.call_deferred()

func _pick_preview()->void:
	if _drawer_kind=="support":
		if set_support(_preview_id):_drawer.hide()
		return
	if _drawer_kind=="weapon":set_weapon(CATEGORY_IDS[_drawer_slot],_preview_id)
	else:set_stratagem(_drawer_slot,_preview_id)
	_drawer.hide()

func _buy_preview_upgrade()->void:
	var result:=UpgradeManager.purchase_upgrade(_preview_id,true,_drawer_kind)
	_drawer_notice.text="Улучшение установлено" if bool(result.get("ok",false)) else str(result.get("reason","Недоступно"))
	if bool(result.get("ok",false)):_handle_loadout_modified()
	_refresh_balance();_refresh_preview()

func _button(text_value:String,font_size:int,min_size:Vector2)->Button:
	var b:=Button.new();b.text=text_value;b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size=min_size
	b.set_meta("field_base_size",font_size)
	VietnamTheme.apply_button(b,maxi(font_size,_text_floor))
	return b

func _label(text_value:String,font_size:int,color:Color)->Label:
	var l:=Label.new();l.text=text_value;l.add_theme_font_override("font",VietnamTheme.FONT_DISPLAY if font_size >= 18 else VietnamTheme.FONT_BOLD)
	l.set_meta("field_base_size",font_size);l.add_theme_font_size_override("font_size",maxi(font_size,_text_floor));l.add_theme_color_override("font_color",color);l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l
