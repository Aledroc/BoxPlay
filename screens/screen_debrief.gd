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

	_load_stats()
	_update_display()
	_apply_vietnam_style()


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
			n.queue_free()
	_mission_extra_nodes.clear()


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


func _update_mission_display() -> void:
	var success := bool(mission_summary.get("success", false))
	var report: Dictionary = LoreDataScript.get_debrief_report(success, _get_debrief_seed(success))
	var elapsed := float(mission_summary.get("time_elapsed", 0.0))
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	var m_kills := int(mission_summary.get("kills", kills))
	var deaths := int(mission_summary.get("deaths", 0))
	var ff := int(mission_summary.get("friendly_fire_kills", friendly_fire_kills))
	var trophies: Dictionary = mission_summary.get("extracted_trophies", {})
	var dogtags := int(trophies.get("dogtag", 0))
	var intel := int(trophies.get("intel", 0))
	var blackbox := int(trophies.get("blackbox", 0))
	var xp_b: Dictionary = mission_summary.get("xp_breakdown", {})
	var xp_total := int(xp_b.get("total_xp", 0))
	var rank_res: Dictionary = mission_summary.get("rank_result", {})

	if title_label:
		var stamp := str(report.get("stamp", "")).strip_edges()
		title_label.text = stamp if not stamp.is_empty() else ("ЭВАКУАЦИЯ УСПЕШНА" if success else "ОПЕРАЦИЯ ПРОВАЛЕНА")
		if mission_summary.get("evacuated_slots") is Array:
			title_label.text += " · %d/%d" % [mission_summary.evacuated_slots.size(),int(mission_summary.get("evacuation_squad_size",0))]
	if score_label:
		score_label.text = "+%d XP" % xp_total
	if zombies_killed_label:
		zombies_killed_label.text = "Время: %02d:%02d | Убийства: %d | Смерти: %d" % [mins, secs, m_kills, deaths]
	if wave_reached_label:
		if ff > 0:
			wave_reached_label.text = "Дружественный огонь: %d — Командование недовольно" % ff
		else:
			wave_reached_label.text = "Дружественный огонь: 0 — Чистая работа"
	if time_survived_label:
		time_survived_label.visible = true
		time_survived_label.text = "Образцы и трофеи: Жетоны %d | Разведпакеты %d | Чёрный ящик %d" % [dogtags, intel, blackbox]

	var stats_container := get_node_or_null("StatsContainer") as VBoxContainer
	if stats_container == null:
		return

	var obj_xp := int(xp_b.get("objective_xp", 0))
	var mod_xp := int(xp_b.get("modifier_bonus", 0))
	var penalty := int(xp_b.get("death_penalty", 0))
	var breakdown_label := Label.new()
	breakdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	breakdown_label.text = "Цели: +%d XP | Модификаторы: +%d XP | Штраф: -%d XP" % [obj_xp, mod_xp, penalty]
	if int(xp_b.get("rescue_bonus",0))>0:breakdown_label.text+="\nСпасено людей: %d · +%d XP"%[int(xp_b.get("rescued_count",0)),int(xp_b.rescue_bonus)]
	if int(xp_b.get("side_bonus",0))>0:breakdown_label.text+="\nПобочные цели: +%d XP"%int(xp_b.side_bonus)
	if int(xp_b.get("random_bonus",0))>0:breakdown_label.text+=" | RANDOM: +%d XP"%int(xp_b.random_bonus)
	VietnamTheme.apply_label(breakdown_label)
	breakdown_label.add_theme_font_size_override("font_size", 15)
	stats_container.add_child(breakdown_label)
	_mission_extra_nodes.append(breakdown_label)

	var total_xp := int(rank_res.get("new_xp", 0))
	var prog := ProgressionData.get_rank_progress(total_xp)
	var rank_num := int(prog.get("rank", 1))
	var rank_title := String(prog.get("title", "Рядовой"))
	var next_xp := int(prog.get("next_threshold", 0))
	var ratio := float(prog.get("progress_ratio", 0.0))

	var rank_label := Label.new()
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if bool(prog.get("is_max", false)):
		rank_label.text = "Ранг %d — %s (%d XP МАКС)" % [rank_num, rank_title, total_xp]
	else:
		rank_label.text = "Ранг %d — %s (%d / %d XP)" % [rank_num, rank_title, total_xp, next_xp]
	VietnamTheme.apply_label(rank_label)
	rank_label.add_theme_font_size_override("font_size", 16)
	stats_container.add_child(rank_label)
	_mission_extra_nodes.append(rank_label)

	var xp_bar := ProgressBar.new()
	xp_bar.min_value = 0.0
	xp_bar.max_value = 100.0
	xp_bar.value = ratio * 100.0
	xp_bar.show_percentage = false
	xp_bar.custom_minimum_size = Vector2(360.0, 14.0)
	xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stats_container.add_child(xp_bar)
	_mission_extra_nodes.append(xp_bar)

	if bool(rank_res.get("ranked_up", false)):
		var unlock_names: Array[String] = []
		for u in rank_res.get("newly_unlocked", []):
			if u is Dictionary:
				unlock_names.append(String(u.get("name", u.get("id", ""))))
			elif u is String and not String(u).is_empty():
				unlock_names.append(String(u))
		var up_label := Label.new()
		up_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var new_r := int(rank_res.get("new_rank", rank_num))
		var new_r_title := String(ProgressionData.get_rank_entry(new_r).get("title", ""))
		var up_text := "ПОВЫШЕНИЕ ДО РАНГА %d · %s!" % [new_r, new_r_title] if not new_r_title.is_empty() else "ПОВЫШЕНИЕ ДО РАНГА %d!" % new_r
		if not unlock_names.is_empty():
			up_text += " Открыто: " + ", ".join(unlock_names)
		up_label.text = up_text
		VietnamTheme.apply_label(up_label, true)
		up_label.add_theme_font_size_override("font_size", 15)
		stats_container.add_child(up_label)
		_mission_extra_nodes.append(up_label)

	_add_debrief_lore_note(str(report.get("note", "")))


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
