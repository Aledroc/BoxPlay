class_name ScreenDebrief
extends Control

## ScreenDebrief displays final game stats (Single & Coop modes),
## records high scores in SaveData, and provides an option to return to the lobby.

@onready var title_label: Label = $TitleLabel
@onready var score_label: Label = $StatsContainer/ScoreLabel
@onready var zombies_killed_label: Label = $StatsContainer/ZombiesKilledLabel
@onready var wave_reached_label: Label = $StatsContainer/WaveReachedLabel
@onready var time_survived_label: Label = $StatsContainer/TimeSurvivedLabel
@onready var menu_button: Button = $ButtonsContainer/MenuButton
@onready var back_button: Button = $BackButton

signal main_menu_pressed

const LoreDataScript = preload("res://scripts/lore_data.gd")

var score: int = 0
var kills: int = 0
var friendly_fire_kills: int = 0
var wave: int = 1
var mission_summary: Dictionary = {}
var _mission_extra_nodes: Array[Control] = []
var _mission_dossier:PanelContainer
var _legacy_ui:Dictionary={}
const MISSION_INK:=Color("#151b12")
const MISSION_PANEL:=Color("#293725")
const MISSION_MUTED:=Color("#c1c3ad")
const MISSION_GREEN:=Color("#a5c280")
const MISSION_RED:=Color("#d68770")
const MISSION_GOLD:=Color("#ddc58c")


func _ready() -> void:
	if menu_button:
		menu_button.pressed.connect(_on_menu_pressed)
	if back_button:
		back_button.pressed.connect(_on_back_pressed)

	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.is_network_active() and menu_button:
			menu_button.text = "LAN LOBBY"

	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)

	_legacy_ui={"title":title_label,"score":score_label,"kills":zombies_killed_label,"ff":wave_reached_label,"trophies":time_survived_label,"menu":menu_button,"back":back_button}
	_apply_vietnam_style()
	_load_stats()
	_update_display()
	resized.connect(_fit_mission_dossier)


func _apply_vietnam_style() -> void:
	VietnamTheme.set_background(self, true)

	var skull := get_node_or_null("SkullBg") as TextureRect
	if skull:
		skull.visible = false
	var back_tab := get_node_or_null("BackTabBg") as TextureRect
	if back_tab:
		back_tab.visible = false

	VietnamTheme.apply_button(back_button, 18)
	VietnamTheme.apply_label(title_label, true)

	var stats_panel := get_node_or_null("StatsPanel") as PanelContainer
	VietnamTheme.apply_panel(stats_panel, 26.0, 22.0)
	VietnamTheme.add_frame(self, stats_panel)

	VietnamTheme.apply_label(score_label, true)
	VietnamTheme.apply_label(zombies_killed_label)
	VietnamTheme.apply_label(wave_reached_label)
	VietnamTheme.apply_label(time_survived_label)

	VietnamTheme.apply_button(menu_button, 20)
	_style_footer_links()


func _style_footer_links() -> void:
	var footer := get_node_or_null("Footer")
	if footer == null:
		return
	for link_name in ["MoreGames", "SeanCooper", "Halloween", "TheRooms", "MoreRooms", "Series"]:
		var link := footer.get_node_or_null(link_name) as Label
		if link:
			VietnamTheme.apply_label(link)
			link.add_theme_font_size_override("font_size", 14)


func setup_debrief(p_score: int, p_kills: int = 0, p_wave: int = 1) -> void:
	score = p_score
	kills = p_kills
	wave = p_wave
	mission_summary = {}
	if is_inside_tree():
		_update_display()
		_record_high_score()


func setup_mission_debrief(summary: Dictionary) -> void:
	mission_summary = summary.duplicate(true)
	kills = int(summary.get("kills", 0))
	friendly_fire_kills = int(summary.get("friendly_fire_kills", 0))
	wave = int(summary.get("completed_objectives", 0))
	if is_inside_tree():
		_update_display()


func _load_stats() -> void:
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		score = gm.player1_score + gm.player2_score
		if "total_kills" in gm:
			kills = gm.total_kills
		if "friendly_fire_kills" in gm:
			friendly_fire_kills = gm.friendly_fire_kills
		if "current_wave" in gm:
			wave = gm.current_wave
		if "last_mission_summary" in gm and gm.last_mission_summary is Dictionary and not gm.last_mission_summary.is_empty():
			mission_summary = (gm.last_mission_summary as Dictionary).duplicate(true)
			gm.last_mission_summary = {}
	if mission_summary.is_empty():
		_record_high_score()


func _clear_mission_extras() -> void:
	for n in _mission_extra_nodes:
		if is_instance_valid(n):
			if n.get_parent():n.get_parent().remove_child(n)
			n.queue_free()
	_mission_extra_nodes.clear()
	if is_instance_valid(_mission_dossier):
		remove_child(_mission_dossier);_mission_dossier.queue_free();_mission_dossier=null
	if not _legacy_ui.is_empty():
		title_label=_legacy_ui.title;score_label=_legacy_ui.score
		zombies_killed_label=_legacy_ui.kills;wave_reached_label=_legacy_ui.ff;time_survived_label=_legacy_ui.trophies
		menu_button=_legacy_ui.menu;back_button=_legacy_ui.back
	for path in ["TitleLabel","StatsPanel","StatsContainer","ButtonsContainer","BackButton","Footer"]:
		var ctl:=get_node_or_null(path) as Control
		if is_instance_valid(ctl):ctl.show()


func _get_debrief_seed(victory: bool) -> int:
	if mission_summary.has("seed"):
		return int(mission_summary.get("seed", 0))
	var derived := score * 31 + kills * 17 + wave * 7 + (1 if victory else 0)
	return derived if derived != 0 else randi()


func _add_debrief_lore_note(note_text: String) -> void:
	var clean_note := note_text.strip_edges()
	if clean_note.is_empty():
		return
	var stats_container := get_node_or_null("StatsContainer") as VBoxContainer
	if stats_container == null:
		return
	var note_panel := PanelContainer.new()
	note_panel.name = "DebriefLoreNote"
	note_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.06, 0.08, 0.05, 0.90), VietnamTheme.COL_KHAKI, 1, 3, 12, 8))
	var note_label := Label.new()
	note_label.text = clean_note
	note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(note_label)
	note_label.add_theme_font_size_override("font_size", 13)
	note_label.add_theme_color_override("font_color", Color(0.86, 0.80, 0.60, 0.96))
	note_panel.add_child(note_label)
	stats_container.add_child(note_panel)
	_mission_extra_nodes.append(note_panel)


func _update_display() -> void:
	_clear_mission_extras()
	if not mission_summary.is_empty():
		_update_mission_display()
		return
	var report: Dictionary = LoreDataScript.get_debrief_report(false, _get_debrief_seed(false))
	if title_label:
		var stamp := str(report.get("stamp", "")).strip_edges()
		title_label.text = stamp if not stamp.is_empty() else "СВЯЗЬ ПОТЕРЯНА — СЕКТОР ДЕЛЬТА-9"
	if time_survived_label:
		time_survived_label.visible = false
	if score_label:
		score_label.text = "Final Score: %d" % score
	if zombies_killed_label:
		var kill_text := "Zombies Eliminated: %d" % kills
		if friendly_fire_kills > 0:
			kill_text += " | Friendly Fire: %d" % friendly_fire_kills
		zombies_killed_label.text = kill_text
	if wave_reached_label:
		wave_reached_label.text = "Wave Reached: %d" % wave
	_add_debrief_lore_note(str(report.get("note", "")))


# Black Lotus field report. Built exclusively from the confirmed summary:
# no random victory claims, lost trophies or hidden XP contributions.
func _report_label(parent:Control,caption:String,pt:int=14,color:Color=VietnamTheme.COL_CREAM,display:bool=false,wrap:bool=false)->Label:
	var l:=Label.new();l.text=caption
	VietnamTheme.apply_label(l,display)
	l.add_theme_font_size_override("font_size",pt);l.add_theme_color_override("font_color",color)
	if wrap:l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l);return l


func _report_separator(parent:Control)->void:
	var line:=ColorRect.new();line.custom_minimum_size.y=1
	line.color=Color("#756c4f");line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _report_card(parent:Control,accent:Color=MISSION_GOLD)->VBoxContainer:
	var box:=PanelContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel",VietnamTheme.flat_style(MISSION_PANEL,Color("#151b12"),2,2,10,5))
	parent.add_child(box)
	var content:=VBoxContainer.new();content.add_theme_constant_override("separation",3);box.add_child(content)
	var stripe:=ColorRect.new();stripe.custom_minimum_size.y=2;stripe.color=Color(accent,.65)
	stripe.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_child(stripe)
	return content


func _report_value(parent:Control,caption:String,value:String,c:Color=VietnamTheme.COL_CREAM)->Label:
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",5);parent.add_child(row)
	var label:=_report_label(row,caption,13,MISSION_MUTED);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.clip_text=true;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var result:=_report_label(row,value,14,c,true);result.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	return result


func _fit_mission_dossier()->void:
	if not is_instance_valid(_mission_dossier):return
	var view:=get_viewport_rect().size
	var margin:=Vector2(18,16)
	var target:=Vector2(minf(940.,view.x-margin.x*2.),maxf(280.,view.y-margin.y*2.))
	_mission_dossier.size=target
	_mission_dossier.position=(view-_mission_dossier.size)*.5


func _primary_report(parent:VBoxContainer,completed:int,total:int)->void:
	_report_label(parent,"ОСНОВНЫЕ ЦЕЛИ",16,MISSION_GOLD,true)
	_report_value(parent,"Закрыто по журналу","%d/%d"%[completed,total],MISSION_GREEN if total>0 and completed>=total else MISSION_GOLD)
	var rows:Variant=mission_summary.get("objective_report",[])
	if rows is Array and not rows.is_empty():
		for raw in rows:
			if not raw is Dictionary:continue
			var outcome:=str(raw.get("outcome","unfinished"))
			var info:Dictionary={"complete":["ВЫПОЛНЕНО",MISSION_GREEN],"partial":["ЧАСТИЧНО",MISSION_GOLD],"failed":["ПРОВАЛЕНО",MISSION_RED],"unfinished":["НЕ ЗАКРЫТО",MISSION_MUTED]}
			var result:Array=info.get(outcome,info.unfinished)
			var row:=HBoxContainer.new();row.add_theme_constant_override("separation",5);parent.add_child(row)
			var mark:=ColorRect.new();mark.custom_minimum_size=Vector2(4,0);mark.color=Color(result[1]);row.add_child(mark)
			var task_name:=str(raw.get("name","ЗАДАНИЕ"))
			var codename:=str(raw.get("codename","")).strip_edges()
			if not codename.is_empty() and codename!="ЗАДАНИЕ":task_name=codename+" · "+task_name
			var name:=_report_label(row,task_name,13,VietnamTheme.COL_CREAM,false,true)
			name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var detail:=str(result[0])
			if raw.has("rescue_total"):detail+=" %d/%d"%[int(raw.get("rescued",0)),int(raw.get("rescue_total",0))]
			var status:=_report_label(row,detail,12,Color(result[1]),true);status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	else:
		# Older summaries have only aggregate counts; do not fabricate
		# exact task outcomes or pretend that zero targets is a victory.
		_report_label(parent,"Не закрыто: %d"%maxi(0,total-completed),13,MISSION_MUTED,false)
	_report_value(parent,"Спасено людей",str(maxi(0,int(mission_summary.get("rescued_count",0)))),MISSION_GREEN)
	var side:Variant=mission_summary.get("side_completed",[])
	var side_done:int=side.size() if side is Array else 0
	var side_count:=int(mission_summary.get("side_total",-1))
	_report_value(parent,"Побочные цели","%d/%d"%[side_done,side_count] if side_count>=side_done else str(side_done),MISSION_GREEN if side_done>0 else MISSION_MUTED)


# The authoritative result lists individual jobs, not inferred rewards.
# XP eligibility is per person: a guest who missed evacuation must see zero.
func _optional_report(parent:VBoxContainer,xp:Dictionary)->void:
	var rows:Variant=mission_summary.get("side_report",[])
	if not rows is Array or rows.is_empty():return
	var card:=_report_card(parent,MISSION_GOLD)
	card.name="OptionalObjectiveReport"
	_report_label(card,"ПОБОЧНЫЕ ЦЕЛИ  /  ПОЛЕВОЙ ЖУРНАЛ",14,MISSION_GOLD,true)
	var credited:bool=int(xp.get("side_bonus",0))>0
	for raw in rows:
		if not raw is Dictionary:continue
		var outcome:=str(raw.get("outcome","unknown"))
		var done:=outcome=="complete"
		var color:=MISSION_GREEN if done else MISSION_MUTED
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",7);card.add_child(row)
		var mark:=ColorRect.new();mark.custom_minimum_size.x=4;mark.color=color;row.add_child(mark)
		var label:=_report_label(row,str(raw.get("name","РАЙОН")),13,VietnamTheme.COL_CREAM,false,true)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var detail:="НЕ РАЗВЕДАНО" if outcome=="unknown" else "НЕ ЗАКРЫТО"
		if done:detail="ВЫПОЛНЕНО · +%d XP"%(int(raw.get("bonus",0)) if credited else 0)
		var status:=_report_label(row,detail,12,color,true);status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT


func _update_mission_display() -> void:
	for path in ["TitleLabel","StatsPanel","StatsContainer","ButtonsContainer","BackButton","Footer"]:
		var ctl:=get_node_or_null(path) as Control
		if is_instance_valid(ctl):ctl.hide()
	var success:=bool(mission_summary.get("success",false))
	var completed:=maxi(0,int(mission_summary.get("completed_objectives",0)))
	var total:=maxi(completed,int(mission_summary.get("total_objectives",completed)))
	var evacuated:Variant=mission_summary.get("evacuated_slots",null)
	var evac_count:int=evacuated.size() if evacuated is Array else -1
	var squad_size:=int(mission_summary.get("evacuation_squad_size",0))
	var extracted_all:=success and (evac_count<0 or squad_size<=0 or evac_count>=squad_size)
	var evac_text:="ЭВАКУАЦИЯ УСПЕШНА" if extracted_all else ("ЭВАКУАЦИЯ ЧАСТИЧНАЯ" if success else "ЭВАКУАЦИЯ СОРВАНА")
	if evac_count>=0:evac_text+=" · %d/%d"%[evac_count,squad_size]
	var xp:Dictionary=mission_summary.get("xp_breakdown",{})
	var rank_res:Dictionary=mission_summary.get("rank_result",{})
	var xp_total:=maxi(0,int(xp.get("total_xp",0)))
	var trophies:Dictionary=mission_summary.get("extracted_trophies",{})
	var elapsed:=maxi(0,int(mission_summary.get("time_elapsed",0.)))
	var m_kills:=int(mission_summary.get("kills",kills))
	var deaths:=int(mission_summary.get("deaths",0))
	var ff:=int(mission_summary.get("friendly_fire_kills",friendly_fire_kills))
	var root:=PanelContainer.new();root.name="MissionDossier";_mission_dossier=root
	root.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#192117"),Color("#746d4f"),2,3,14,8))
	add_child(root)
	var frame:=VBoxContainer.new();frame.add_theme_constant_override("separation",5);root.add_child(frame)
	var mast:=HBoxContainer.new();frame.add_child(mast)
	var title_box:=VBoxContainer.new();title_box.add_theme_constant_override("separation",0);title_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;mast.add_child(title_box)
	_report_label(title_box,"BLACK LOTUS  /  ОПЕРАТИВНАЯ СВОДКА",14,MISSION_GOLD,true)
	title_label=_report_label(title_box,evac_text,26,MISSION_GREEN if extracted_all else (MISSION_GOLD if success else MISSION_RED),true)
	var stamp:=_report_label(mast,"ШТАБ · ДЕЛЬТА-9\nСЕКРЕТНО",13,MISSION_GOLD,true);stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;stamp.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_report_separator(frame)
	var scroll:=ScrollContainer.new();scroll.name="ReportScroll";scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;frame.add_child(scroll)
	var content:=VBoxContainer.new();content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;content.add_theme_constant_override("separation",6);scroll.add_child(content)
	var columns:=HBoxContainer.new();columns.add_theme_constant_override("separation",8);content.add_child(columns)
	var left:=_report_card(columns,MISSION_GOLD);left.custom_minimum_size.x=270
	_primary_report(left,completed,total)
	_report_separator(left)
	zombies_killed_label=_report_label(left,"Время: %02d:%02d  ·  Убийства: %d  ·  Смерти: %d"%[elapsed/60,elapsed%60,m_kills,deaths],13,VietnamTheme.COL_CREAM,false,true)
	wave_reached_label=_report_label(left,"Дружественный огонь: %d — %s"%[ff,"Командование недовольно" if ff>0 else "Чистая работа"],12,MISSION_RED if ff>0 else MISSION_MUTED,false,true)
	var coops:=maxi(0,int(mission_summary.get("coop_actions",0)))
	var cooperation:=_report_label(left,"Совместные действия: %d · без XP"%coops,12,MISSION_GOLD if coops>0 else MISSION_MUTED,false,true)
	var breakdown:Variant=mission_summary.get("coop_action_counts",{})
	if breakdown is Dictionary:
		var categories:Dictionary={"aid":"Медицина","supply":"Снабжение","repair":"Обслуживание","survey":"Разведка","cargo":"Передача","shield":"Защита","route":"Переправа","rescue":"Эвакуация","support":"Связь/поддержка"}
		var parts:PackedStringArray=[]
		for key in categories:
			var count:=maxi(0,int(breakdown.get(key,0)))
			if count>0:parts.append("%s: %d"%[categories[key],count])
		if not parts.is_empty():cooperation.tooltip_text="\n".join(parts);cooperation.mouse_filter=Control.MOUSE_FILTER_PASS
	var rewards:=_report_card(columns,MISSION_GREEN);rewards.custom_minimum_size.x=270
	var xp_head:=HBoxContainer.new();rewards.add_child(xp_head)
	var xp_title:=_report_label(xp_head,"НАЧИСЛЕНО",16,MISSION_GOLD,true);xp_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	score_label=_report_label(xp_head,"+%d XP"%xp_total,25,MISSION_GREEN,true)
	# Every contributing term is present, including zero and the deduction.
	for item in [["Основные цели","objective_xp"],["Спасённые люди","rescue_bonus"],["Модификаторы","modifier_bonus"],["Побочные цели","side_bonus"],["Случайная выкладка","random_bonus"]]:
		var amount:=int(xp.get(item[1],0))
		_report_value(rewards,str(item[0]),"+%d XP"%amount,MISSION_GREEN if amount>0 else MISSION_MUTED)
	var penalty:=int(xp.get("death_penalty",0))
	_report_value(rewards,"Штраф за смерти","-%d XP"%penalty,MISSION_RED if penalty>0 else MISSION_MUTED)
	if int(xp.get("side_bonus",0))==0 and mission_summary.get("side_completed",[]) is Array and not mission_summary.get("side_completed",[]).is_empty():
		_report_label(rewards,"Бонус побочных не начислен: требуется личная эвакуация." if success else "Бонус побочных не начислен: эвакуация сорвана.",11,MISSION_GOLD,false,true)
	_report_separator(rewards)
	_report_value(rewards,"ИТОГО","%d XP"%xp_total,MISSION_GREEN)
	var cargo:=_report_card(content,MISSION_GOLD)
	time_survived_label=_report_label(cargo,"ВЫВЕЗЕННЫЕ ТРОФЕИ  /  ОБЩИЙ ЗАПАС ОТРЯДА",14,MISSION_GOLD,true)
	var items:=HBoxContainer.new();items.add_theme_constant_override("separation",10);cargo.add_child(items)
	for entry in [["dogtag","Жетоны"],["intel","Разведпакеты"],["blackbox","Чёрный ящик"]]:
		var group:=HBoxContainer.new();group.size_flags_horizontal=Control.SIZE_EXPAND_FILL;group.add_theme_constant_override("separation",6);items.add_child(group)
		var art:=TextureRect.new();art.texture=TrophyPickup.TROPHY_ART.get(entry[0]);art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;art.custom_minimum_size=Vector2(37,34);group.add_child(art)
		var words:=VBoxContainer.new();words.add_theme_constant_override("separation",0);words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;group.add_child(words)
		_report_label(words,entry[1],12,MISSION_MUTED)
		var count:=maxi(0,int(trophies.get(entry[0],0)))
		var amount:=_report_label(words,str(count),22,MISSION_GREEN if count>0 else MISSION_MUTED,true);amount.name="Trophy_"+str(entry[0])
	if not success:_report_label(cargo,"Эвакуация сорвана: трофеи с поля не доставлены.",11,MISSION_RED,false,true)
	var rank:=_report_card(content,MISSION_GREEN)
	var total_xp:=int(rank_res.get("new_xp",0))
	var prog:=ProgressionData.get_rank_progress(total_xp)
	var rank_num:=int(prog.get("rank",1))
	var rank_title:=str(prog.get("title","Рядовой"))
	var rank_line:="РАНГ %d · %s"%[rank_num,rank_title]
	var rank_head:=HBoxContainer.new();rank.add_child(rank_head)
	var rank_name:=_report_label(rank_head,rank_line,16,MISSION_GOLD,true);rank_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_report_label(rank_head,"%d XP МАКС"%total_xp if bool(prog.get("is_max",false)) else "%d / %d XP"%[total_xp,int(prog.get("next_threshold",0))],13,MISSION_MUTED)
	var bar:=ProgressBar.new();bar.max_value=100.;bar.value=float(prog.get("progress_ratio",0.))*100.;bar.show_percentage=false;bar.custom_minimum_size.y=12.
	bar.add_theme_stylebox_override("background",VietnamTheme.flat_style(MISSION_INK,MISSION_INK,1,1,0,0))
	bar.add_theme_stylebox_override("fill",VietnamTheme.flat_style(MISSION_GREEN,Color("#6f884c"),1,1,0,0));rank.add_child(bar)
	if bool(rank_res.get("ranked_up",false)):
		var names:Array[String]=[]
		for u in rank_res.get("newly_unlocked",[]):
			var name:=str(u.get("name",u.get("id",""))) if u is Dictionary else str(u)
			if not name.is_empty() and not names.has(name):names.append(name)
		var up:="ПОВЫШЕНИЕ ДО РАНГА %d"%int(rank_res.get("new_rank",rank_num))
		if not names.is_empty():up+=" · Открыто: "+", ".join(names)
		_report_label(rank,up,13,MISSION_GREEN,false,true).name="RankUnlocks"
	_report_separator(frame)
	_optional_report(content,xp)
	var footer:=HBoxContainer.new();footer.add_theme_constant_override("separation",10);frame.add_child(footer)
	var note:=_report_label(footer,"ПОДТВЕРЖДЁННЫЙ ОТЧЁТ · ЦЕЛИ И ЭВАКУАЦИЯ УЧИТЫВАЮТСЯ ОТДЕЛЬНО",11,MISSION_MUTED,false,true);note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if has_node("/root/NetworkManager") and get_node("/root/NetworkManager").is_network_active():
		back_button=Button.new();back_button.text="ПОКИНУТЬ СЕССИЮ";VietnamTheme.apply_button(back_button,13);back_button.pressed.connect(_on_back_pressed);footer.add_child(back_button)
	menu_button=Button.new();menu_button.text="ВЕРНУТЬСЯ В ЛАГЕРЬ";VietnamTheme.apply_button(menu_button,15);menu_button.pressed.connect(_on_menu_pressed);footer.add_child(menu_button)
	_fit_mission_dossier()
	_fit_mission_dossier.call_deferred()


func _record_high_score() -> void:
	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		var p_name: String = "Player 1"
		if not sd.username.is_empty():
			p_name = sd.username
		sd.add_high_score(p_name, score, wave, kills)


func _on_menu_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)
	main_menu_pressed.emit()
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.is_network_active():
			if get_tree().current_scene == self:
				get_tree().change_scene_to_file("res://world/lobby_world.tscn")
			return
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").change_state(GameManager.State.MAIN)
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://world/lobby_world.tscn")


func _on_back_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)
	main_menu_pressed.emit()
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.is_network_active():
			nm.disconnect_network()
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").change_state(GameManager.State.MAIN)
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://world/lobby_world.tscn")
