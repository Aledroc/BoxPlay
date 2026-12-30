extends Control
## Original fictional paper and symbol puzzles. World continues running while open.
signal leave_requested
signal solved
const GLYPHS:=["▲","◆","●","■"]
const ARROWS:=["↑","→","↓","←"]
const AUDIT_NAMES:=["ЖУРНАЛ","СПИСОК","КВИТАНЦИЯ","ОТЧЁТ"]
var puzzle:Dictionary={}
var cursor:=0
var swap_anchor:=-1
var _timing_bar:Control
var _timing_marker:ColorRect
var _timing_phase:=0.0
var _timing_manual:=false
var _timing_position:=0.0
var _arcade_graph:Control
var _restore_graph:Control
var _inspect_graph:Control
var _arcade_manual:=false
var _title:Label
var _instruction:Label
var _tiles:HBoxContainer
var _status:Label
var _reference:Label
var _entered:Label
var _panel:PanelContainer
var _screen:PanelContainer
var _header:Label
var _header_art:TextureRect
var _material_tag:Label
var _confirm_button:Button
const PAPER_TONE:=Color("#d6c49c")
const FIELD_ART:Dictionary={
	"survey_chart":preload("res://assets/missions/breach_route_sheet.svg"),
	"search_bearings":preload("res://assets/missions/breach_route_sheet.svg"),
	"map":preload("res://assets/missions/breach_route_sheet.svg"),
	"grid":preload("res://assets/missions/breach_route_sheet.svg"),
	"path":preload("res://assets/missions/route_marker_idle.svg"),
	"inspect":preload("res://assets/missions/field_inspection_table.svg"),
	"ledger":preload("res://assets/missions/warehouse_manifest.svg"),
	"escort_intake":preload("res://assets/missions/escort_cargo.png"),
	"escort_route_chart":preload("res://assets/missions/breach_route_sheet.svg"),
	"dispatch_receipts":preload("res://assets/missions/dispatch_desk_3.svg"),
	"search_inventory":preload("res://assets/missions/field_inspection_table.svg"),
	"stamps":preload("res://assets/missions/depot_receipt_checked.svg"),
	"audit":preload("res://assets/missions/side_field_diary.svg"),
	"arcade":preload("res://assets/missions/blackbox_record.svg"),
	"timing":preload("res://assets/missions/dispatch_ticket.svg"),
	"lines":preload("res://assets/missions/training_board_0.svg"),
	"shape":preload("res://assets/missions/training_board_0.svg"),
	"match":preload("res://assets/missions/training_board_0.svg"),
	"rotate":preload("res://assets/missions/training_board_0.svg")
}
var _paper_mode:=false
const ESCORT_CHART:=preload("res://ui/escort_route_chart.gd")
const SURVEY_CHART:=preload("res://ui/survey_field_chart.gd")
const CHRONICLE:=preload("res://world/missions/commander_chronicle.gd")
const SEARCH_RECORD:=preload("res://world/missions/search_sector_record.gd")
const SEARCH_DIAL:=preload("res://ui/search_bearing_dial.gd")
var _bearing_dial:Control
var _survey_chart:Control
var _survey_plan:Dictionary={}
var _survey_origin:=Vector2.ZERO
var _survey_clue:Label
const FOLIO_ART:=preload("res://assets/missions/depot_archive_folio.svg")
const ROUTE_ART:=preload("res://assets/missions/breach_route_sheet.svg")
const RESCUE_PORTRAITS:=[preload("res://assets/missions/captive0.svg"),preload("res://assets/missions/captive1.svg")]

# Matte native field card, the same ink edge/olive face as the
# operation and Oyster menus. No invented industrial fittings.
class FieldRegisterCabinet extends PanelContainer:
	var paper_mode:=false
	func _ready()->void:resized.connect(queue_redraw)
	func _draw()->void:
		if size.x<40 or size.y<40:return
		var edge:=Color("#14190f")
		var khaki:=Color("#7d855b")
		draw_rect(Rect2(Vector2(2,2),size-Vector2(4,4)),edge,false,2.)
		draw_line(Vector2(6,5),Vector2(size.x-6,5),khaki,1.5,true)
		draw_line(Vector2(6,size.y-5),Vector2(size.x-6,size.y-5),Color("#182014"),2.,true)
		# Two restrained shaped edge facets follow the actual game UI.
		for x in [8.,size.x-8.]:
			var d:=-1. if x>size.x*.5 else 1.
			draw_colored_polygon(PackedVector2Array([Vector2(x,7),Vector2(x+d*20,7),Vector2(x,12)]),Color("#596542"))

class FieldRegisterSheet extends PanelContainer:
	var paper_mode:=false
	func _ready()->void:resized.connect(queue_redraw)
	func _draw()->void:
		if size.x<40 or size.y<40:return
		if paper_mode:
			# Printed margin and layered page edge, kept outside interaction
			# content. The document remains matte, not a bright yellow block.
			var ochre:=Color("#ac9367")
			draw_line(Vector2(7,8),Vector2(7,size.y-9),ochre,1.2,true)
			draw_line(Vector2(size.x-7,8),Vector2(size.x-7,size.y-9),ochre,1.2,true)
			draw_line(Vector2(7,size.y-7),Vector2(size.x-8,size.y-7),Color("#9c8258"),1.3,true)
			draw_colored_polygon(PackedVector2Array([Vector2(size.x-18,3),Vector2(size.x-3,3),Vector2(size.x-3,18)]),Color("#a99166"))
			draw_line(Vector2(size.x-18,3),Vector2(size.x-3,18),Color("#69563b"),1.2,true)
		else:
			draw_line(Vector2(7,6),Vector2(size.x-7,6),Color("#74805a"),1.,true)
			draw_line(Vector2(7,size.y-6),Vector2(size.x-7,size.y-6),Color("#475137"),1.,true)

static func make_chronicle(raw:Array)->Dictionary:
	return {"kind":"chronicle","source":raw.duplicate(),"target":CHRONICLE.chronological(raw),"values":[],"solved":false}

static func make_search_bearings(raw:Array)->Dictionary:
	var actual:=SEARCH_RECORD.answers(raw)
	var values:Array=[]
	for _cell in actual:values.append(-1)
	return {"kind":"search_bearings","source":raw.duplicate(),"target":actual,"values":values,"direction":0,"band":0,"solved":false}

static func make_survey_chart(actual:Array)->Dictionary:
	var values:Array=[]
	for _cell in actual:values.append(-1)
	return {"kind":"survey_chart","target":actual.duplicate(),"values":values,"position":40,"solved":false}

func configure_survey_chart(plan:Dictionary,origin:Vector2)->void:
	_survey_plan=plan;_survey_origin=origin

static func make_search_inventory(actual:Array)->Dictionary:
	return {"kind":"search_inventory","target":actual.duplicate(),"values":[],"solved":false}

static func make_sov_power_receipt(actual:Array)->Dictionary:
	return {"kind":"sov_power_receipt","target":actual.duplicate(),"values":[],"solved":false}

static func make_dispatch_receipts(actual:Array)->Dictionary:
	return {"kind":"dispatch_receipts","target":actual.duplicate(),"values":[],"solved":false}

static func make_escort_route_chart(road:PackedVector2Array,actual:Array)->Dictionary:
	return {"kind":"escort_route_chart","road":road.duplicate(),"target":actual.duplicate(),"values":[actual[0]],"solved":false}

static func make_escort_intake(actual:Array)->Dictionary:
	return {"kind":"escort_intake","target":actual.duplicate(),"values":[0],"solved":false}

static func make_rescue_manifest(actual:Array)->Dictionary:
	var values:Array=[]
	for _person in actual:values.append(-1)
	return {"kind":"rescue_manifest","target":actual.duplicate(),"values":values,"solved":false}

static func make_puzzle(seed_value:int,kind:String,profile:String="")->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var target:Array[int]=[]
	var values:Array[int]=[]
	if kind=="inspect":
		# Distinct story materials are mixed with plausible distractors;
		# object IDs are not screen locations or geometric codes.
		match profile:
			"patrol":target=[0,2,4]
			"stock":target=[6,3,2]
			_:target=[1,8,7]
		var items:Array[int]=target.duplicate()
		var pool:Array[int]=[]
		for id in 9:
			if id not in target:pool.append(id)
		for i in 3:items.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
		for i in range(5,0,-1):
			var j:=rng.randi_range(0,i)
			var temp:=items[i];items[i]=items[j];items[j]=temp
		for i in range(2,0,-1):
			var j:=rng.randi_range(0,i)
			var temp:=target[i];target[i]=target[j];target[j]=temp
		values=[-1,-1,-1]
		return {"kind":kind,"target":target,"values":values,"items":items,"solved":false}
	if kind=="restore":
		var total:=0
		for i in 12:
			var dirt:=rng.randi_range(2,3)
			values.append(dirt);target.append(0);total+=dirt
		return {"kind":kind,"target":target,"values":values,"total":total,"grain":rng.randi(),"record":["ПОЛЕВАЯ ЗАПИСЬ","СВЕДЕНИЯ СОХРАНЕНЫ","ПЕРЕДАТЬ В КАРТОТЕКУ"],"solved":false}
	if kind=="audit":
		# Four fictional archive entries, deduce order from relations rather
		# than copy a printed key. Every clue set has one unique permutation.
		target=[0,1,2,3]
		for i in range(3,0,-1):
			var j:=rng.randi_range(0,i)
			var temp:=target[i];target[i]=target[j];target[j]=temp
		var rules:Array=[]
		match rng.randi_range(0,2):
			0:rules=[[1,target[1],target[2]],[0,target[1],target[3]],[0,target[0],target[2]]]
			1:rules=[[1,target[0],target[1]],[0,target[0],target[2]],[0,target[2],target[3]]]
			2:rules=[[1,target[2],target[3]],[0,target[1],target[3]],[0,target[0],target[1]]]
		for i in range(2,0,-1):
			var j:=rng.randi_range(0,i)
			var temp:Variant=rules[i];rules[i]=rules[j];rules[j]=temp
		values.assign(target)
		for i in range(3,0,-1):
			var j:=rng.randi_range(0,i)
			var temp:=values[i];values[i]=values[j];values[j]=temp
		if values==target:
			var temp:=values[0];values[0]=values[1];values[1]=temp
		return {"kind":kind,"target":target,"values":values,"rules":rules,"solved":false}
	if kind=="stamps":
		# An abstract paper register, not a physical circuit. Start solved
		# and apply several reversible legal moves, so every seed is solvable.
		for i in 9:target.append(1);values.append(1)
		var pool:Array[int]=[0,1,2,3,4,5,6,7,8]
		var scramble:Array[int]=[]
		for i in rng.randi_range(3,4):
			var pick:=rng.randi_range(0,pool.size()-1)
			var cell:int=pool.pop_at(pick);scramble.append(cell)
			for index in stamp_neighbors(cell):values[index]=1-values[index]
		if values==target:
			scramble.append(4)
			for index in stamp_neighbors(4):values[index]=1-values[index]
		return {"kind":kind,"target":target,"values":values,"scramble":scramble,"solved":false}
	if kind=="pack":
		# Six fictional archive slips, three folders. Build a feasible
		# allocation first; every exact-capacity solution is accepted.
		var weights:Array[int]=[1,2,3,4,5,6]
		target=[0,0,1,1,2,2]
		for i in range(5,0,-1):
			var j:=rng.randi_range(0,i)
			var temp:=target[i];target[i]=target[j];target[j]=temp
		var capacity:Array[int]=[0,0,0]
		for i in weights.size():
			capacity[target[i]]+=weights[i];values.append(-1)
		return {"kind":kind,"target":target,"values":values,"weights":weights,"capacity":capacity,"solved":false}
	if kind=="path":
		return _make_path(rng)
	if kind=="lines":
		return _make_lines(rng)
	if kind=="echo":
		for i in 4:
			target.append(rng.randi_range(0,3));values.append(-1)
		return {"kind":kind,"target":target,"values":values,"preview":true,"solved":false}
	if kind=="grid":
		var first:=rng.randi_range(0,24)
		target=[first,(first+rng.randi_range(1,24))%25];values=[-1,-1]
		return {"kind":kind,"target":target,"values":values,"position":12,"solved":false}
	if kind=="digits":
		for i in 4:
			var v:=rng.randi_range(0,9)
			target.append(v);values.append((v+rng.randi_range(1,9))%10)
		return {"kind":kind,"target":target,"values":values,"solved":false}
	if kind=="arcade":
		for i in 4:
			target.append(rng.randi_range(0,2));values.append(-1)
		return {"kind":kind,"target":target,"values":values,"lane":1,"phase":0.0,"solved":false}
	if kind=="shape":
		for i in 3:
			var v:=rng.randi_range(0,4)
			target.append(v);values.append((v+rng.randi_range(1,4))%5)
		return {"kind":kind,"target":target,"values":values,"solved":false}
	if kind=="timing":
		target=[rng.randi_range(0,3),rng.randi_range(0,3)]
		values=[-1,-1]
		return {"kind":kind,"target":target,"values":values,"solved":false}
	if kind=="missing":
		for i in 4:
			var v:=rng.randi_range(0,3)
			target.append(v);values.append(v)
		var a:=rng.randi_range(0,3)
		var b:=(a+rng.randi_range(1,3))%4
		values[a]=-1;values[b]=-1
		return {"kind":kind,"target":target,"values":values,"solved":false}
	if kind in ["ledger","roster","map"]:
		var legend:Array[int]=[0,1,2]
		for i in range(2,0,-1):
			var j:=rng.randi_range(0,i)
			var tmp:=legend[i];legend[i]=legend[j];legend[j]=tmp
		var cards:Array[int]=[0,1,2]
		for i in range(2,0,-1):
			var j:=rng.randi_range(0,i)
			var tmp:=cards[i];cards[i]=cards[j];cards[j]=tmp
		for i in cards:
			target.append(legend[i]);values.append(-1)
		return {"kind":kind,"target":target,"values":values,"cards":cards,"legend":legend,"solved":false}
	if kind=="sort":
		target=[0,1,2,3]
		for i in range(3,0,-1):
			var j:=rng.randi_range(0,i)
			var tmp:=target[i];target[i]=target[j];target[j]=tmp
		values.assign(target)
		for i in range(3,0,-1):
			var j:=rng.randi_range(0,i)
			var tmp:=values[i];values[i]=values[j];values[j]=tmp
		if values==target:
			var tmp:=values[0];values[0]=values[1];values[1]=tmp
		return {"kind":kind,"target":target,"values":values,"solved":false}
	for i in 3:
		var v:=rng.randi_range(0,3)
		target.append(v)
		values.append((v+rng.randi_range(1,3))%4 if kind=="rotate" else -1)
	return {"kind":kind,"target":target,"values":values,"solved":false}

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var shade:=ColorRect.new();shade.name="FieldFocusShade";shade.color=Color(0.018,0.03,0.022,.18)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(shade)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel=FieldRegisterCabinet.new();_panel.custom_minimum_size=Vector2(420,0)
	_panel.add_theme_stylebox_override("panel",VietnamTheme.panel_stylebox(13,10));center.add_child(_panel)
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",7);_panel.add_child(col)
	var header_row:=HBoxContainer.new();header_row.add_theme_constant_override("separation",9);col.add_child(header_row)
	var art_frame:=PanelContainer.new();art_frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art_frame.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#20291b"),Color("#14190f"),2,1,3,3));header_row.add_child(art_frame)
	_header_art=TextureRect.new();_header_art.custom_minimum_size=Vector2(48,38);_header_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;_header_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;_header_art.mouse_filter=Control.MOUSE_FILTER_IGNORE;art_frame.add_child(_header_art)
	var titles:=VBoxContainer.new();titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL;titles.add_theme_constant_override("separation",0);header_row.add_child(titles)
	_header=Label.new();VietnamTheme.apply_label(_header,false);_header.add_theme_font_size_override("font_size",12);_header.add_theme_color_override("font_color",Color("#c1b384"));_header.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;titles.add_child(_header)
	_title=Label.new();_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT;VietnamTheme.apply_label(_title,true);_title.add_theme_font_size_override("font_size",20);_title.custom_minimum_size.x=170;_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;titles.add_child(_title)
	var tag:=PanelContainer.new();tag.size_flags_vertical=Control.SIZE_SHRINK_BEGIN;tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#3d4a2d"),Color("#151a10"),1,1,6,3));header_row.add_child(tag)
	_material_tag=Label.new();VietnamTheme.apply_label(_material_tag,true);_material_tag.add_theme_font_size_override("font_size",12);_material_tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;tag.add_child(_material_tag)
	_screen=FieldRegisterSheet.new();_screen.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#17241b"),Color("#687653"),2,0,10,9));col.add_child(_screen)
	var display:=VBoxContainer.new();display.add_theme_constant_override("separation",7);_screen.add_child(display)
	_instruction=Label.new();_instruction.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;VietnamTheme.apply_label(_instruction,false);_instruction.add_theme_font_size_override("font_size",14);display.add_child(_instruction)
	_reference=Label.new();_reference.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_reference.add_theme_font_size_override("font_size",22);_reference.add_theme_color_override("font_color",Color("#c6d6a1"));display.add_child(_reference)
	_entered=Label.new();_entered.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_entered.add_theme_font_size_override("font_size",18);_entered.add_theme_color_override("font_color",Color("#bdc58e"));display.add_child(_entered)
	_tiles=HBoxContainer.new();_tiles.alignment=BoxContainer.ALIGNMENT_CENTER;_tiles.add_theme_constant_override("separation",8);display.add_child(_tiles)
	# Controls / feedback are on the olive field interface, not printed
	# over the document or rendered in the physical miniature.
	_status=Label.new();_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_status.add_theme_font_size_override("font_size",13);VietnamTheme.apply_label(_status,false);col.add_child(_status)
	for lbl in [_instruction,_reference,_entered,_status]:
		lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var buttons:=HBoxContainer.new();buttons.add_theme_constant_override("separation",7);col.add_child(buttons)
	_confirm_button=Button.new();_confirm_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;_confirm_button.text="ПОДТВЕРДИТЬ [ENTER]";VietnamTheme.apply_button(_confirm_button,14);buttons.add_child(_confirm_button);_confirm_button.pressed.connect(func():command("confirm"))
	var close:=Button.new();close.text="ВЫЙТИ [ESC]";VietnamTheme.apply_button(close,14)
	close.add_theme_stylebox_override("normal",VietnamTheme.flat_style(Color("#273122"),Color("#151a10"),2,1,12,5))
	buttons.add_child(close);close.pressed.connect(func():leave_requested.emit())
	hide()

func open_panel(data:Dictionary,stage:int,title:String="")->void:
	puzzle=data
	cursor=0
	swap_anchor=-1
	_timing_phase=0.0;_timing_position=0.0;_timing_manual=false
	_arcade_manual=false
	var source:=title if not title.is_empty() else "ЛАБОРАТОРИЯ-4  /  УЧЕБНАЯ ПАНЕЛЬ %d"%(stage)
	var parts:=source.split("/",false,1)
	_header.text=("BL-68  ·  "+parts[0].strip_edges()) if parts.size()>1 else "BL-68  ·  ПОЛЕВОЙ РЕГИСТР"
	_title.text=parts[1].strip_edges() if parts.size()>1 else source
	_apply_material(str(data.get("kind","")))
	_refresh()
	show()

# Color and material are a view of the existing puzzle, never part of
# its saved state. Printed record tasks now visibly belong to a folio.
func _apply_material(kind:String)->void:
	_instruction.visible=kind!="inspect"
	_paper_mode=kind in ["ledger","roster","map","sort","pack","stamps","audit","restore","rescue_manifest","survey_chart","search_bearings","chronicle","escort_intake","escort_route_chart","dispatch_receipts","search_inventory","sov_power_receipt"]
	_confirm_button.text="ПЕЧАТЬ [ENTER]" if kind=="stamps" else ("ОСМОТРЕТЬ [ENTER]" if kind=="inspect" else "ПОДТВЕРДИТЬ [ENTER]")
	if kind in ["dispatch_receipts","search_inventory"]:_confirm_button.text="ПОДПИСАТЬ РЕЕСТР [ENTER]"
	_panel.paper_mode=_paper_mode;_panel.queue_redraw()
	_screen.paper_mode=_paper_mode;_screen.queue_redraw()
	_header_art.visible=true;_header_art.texture=FIELD_ART.get(kind,FOLIO_ART)
	_material_tag.text="БЛАНК" if _paper_mode else ("ОСМОТР" if kind=="inspect" else "РЕГИСТР")
	var sheet_style:=VietnamTheme.flat_style(PAPER_TONE if _paper_mode else Color("#17241b"),Color("#4f4930") if _paper_mode else Color("#687653"),2,1,13 if _paper_mode else 10,10 if _paper_mode else 8)
	sheet_style.border_width_bottom=4
	sheet_style.shadow_color=Color("#151b12")
	sheet_style.shadow_size=2
	_screen.add_theme_stylebox_override("panel",sheet_style)
	for item in [_instruction,_reference,_entered,_status]:
		item.add_theme_font_override("font",VietnamTheme.FONT_BOLD if item==_reference or item==_entered else VietnamTheme.FONT_REGULAR)
		item.add_theme_constant_override("outline_size",0)
		item.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
		item.add_theme_color_override("font_color",Color("#352b1b") if _paper_mode else Color("#c6d6a1"))
	_instruction.add_theme_color_override("font_color",Color("#352b1b") if _paper_mode else VietnamTheme.COL_CREAM)
	_reference.add_theme_font_size_override("font_size",17 if kind in ["map","roster","ledger"] else 22)
	_entered.add_theme_font_size_override("font_size",16 if kind in ["map","roster","ledger"] else 18)
	_reference.add_theme_color_override("font_color",Color("#3b4c29") if _paper_mode else Color("#c6d6a1"))
	_entered.add_theme_color_override("font_color",Color("#554024") if _paper_mode else Color("#bdc58e"))
	_status.add_theme_color_override("font_color",VietnamTheme.COL_CREAM)

func _paper_tile(button:Button,selected:bool,held:bool=false)->void:
	if not _paper_mode:return
	var fill:=Color("#acb07b") if selected else Color("#ecdcad")
	var edge:=Color("#425532") if selected else Color("#62563a")
	if held:fill=Color("#ad8050");edge=Color("#53351f")
	var normal:=VietnamTheme.flat_style(fill,edge,2,1,10,5);normal.border_width_bottom=4
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",VietnamTheme.flat_style(fill.lightened(.08),Color("#455535"),3,1,10,5))
	button.add_theme_stylebox_override("pressed",VietnamTheme.flat_style(fill.darkened(.10),edge,3,1,10,5))
	button.add_theme_stylebox_override("focus",VietnamTheme.flat_style(fill,Color("#455535"),3,1,10,5))
	button.add_theme_color_override("font_color",Color("#302c1c"))
	for state in ["font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,Color("#302c1c"))
	button.add_theme_constant_override("outline_size",0)

func _refresh(note:String="")->void:
	for child in _tiles.get_children():
		_tiles.remove_child(child);child.queue_free()
	# A complete local solution can survive an interrupted submission.
	# Show a clear retry rather than repeating an already finished puzzle.
	if bool(puzzle.get("solved",false)):
		_instruction.text="Запись сохранилась после прерывания."
		_reference.text="ВВОД ЗАВЕРШЁН"
		_entered.text="ПОДТВЕРДИТЕ ЗАПИСЬ"
		_status.text="ENTER — повторить подтверждение"
		return
	if puzzle.get("kind")=="chronicle":
		_refresh_chronicle(note)
		return
	if puzzle.get("kind")=="search_bearings":
		_refresh_search_bearings(note)
		return
	if puzzle.get("kind")=="survey_chart":
		_refresh_survey_chart(note)
		return
	if puzzle.get("kind")=="dispatch_receipts":
		_refresh_dispatch_receipts(note)
		return
	if puzzle.get("kind")=="sov_power_receipt":
		_refresh_sov_power_receipt(note)
		return
	if puzzle.get("kind")=="search_inventory":
		_refresh_search_inventory(note)
		return
	if puzzle.get("kind")=="escort_route_chart":
		_refresh_escort_route_chart(note)
		return
	if puzzle.get("kind")=="escort_intake":
		_refresh_escort_intake(note)
		return
	if puzzle.get("kind")=="rescue_manifest":
		_refresh_rescue_manifest(note)
		return
	if puzzle.get("kind")=="inspect":
		_refresh_inspect(note)
		return
	if puzzle.get("kind")=="restore":
		_refresh_restore(note)
		return
	if puzzle.get("kind")=="audit":
		_refresh_audit(note)
		return
	if puzzle.get("kind")=="stamps":
		_refresh_stamps(note)
		return
	if puzzle.get("kind")=="pack":
		_refresh_pack(note)
		return
	if puzzle.get("kind")=="timing":
		_refresh_timing(note)
		return
	if puzzle.get("kind")=="path":
		_refresh_path(note)
		return
	if puzzle.get("kind")=="lines":
		_refresh_lines(note)
		return
	if puzzle.get("kind")=="shape":
		_refresh_shape(note)
		return
	if puzzle.get("kind")=="arcade":
		_refresh_arcade(note)
		return
	if puzzle.get("kind")=="digits":
		_refresh_digits(note)
		return
	if puzzle.get("kind")=="grid":
		_refresh_grid(note)
		return
	if puzzle.get("kind")=="echo":
		_refresh_echo(note)
		return
	var rotate:bool=puzzle.get("kind")=="rotate"
	var sorting:bool=puzzle.get("kind")=="sort"
	var roster:bool=puzzle.get("kind")=="roster"
	var mapping:bool=puzzle.get("kind")=="map"
	var ledger:bool=puzzle.get("kind") in ["ledger","roster","map"]
	var missing:bool=puzzle.get("kind")=="missing"
	var glyphs:Array=ARROWS if rotate else (["РЯБЬ","ШОВ","ФАРА"] if roster else (["МЕТКА А","МЕТКА Б","МЕТКА В"] if mapping else (["I","II","III"] if ledger else GLYPHS)))
	var target:Array=puzzle.target
	var values:Array=puzzle.values
	_instruction.text=("Сверьте жетоны с открытым табелем позывных." if roster else ("Сопоставьте путевые значки с условными метками." if mapping else "Разложите квитанции по напечатанным группам.")) if ledger else ("Впишите только отсутствующие знаки." if missing else ("Переставьте четыре страницы по образцу." if sorting else ("Поверните три плитки до совпадения с образцом." if rotate else "Выбирайте значки по образцу, слева направо.")))
	var ref:Array[String]=[]
	if ledger:
		for i in 3:ref.append("%s → %s"%[GLYPHS[i],glyphs[int(puzzle.legend[i])]])
	else:
		for value in target:ref.append(String(glyphs[int(value)]))
	_reference.text=("ОБРАЗЕЦ\n" if ledger else "ОБРАЗЕЦ   ")+"    ".join(ref)
	var entered:Array[String]=[]
	for i in values.size():
		if ledger:
			entered.append("%s:%s"%[GLYPHS[int(puzzle.cards[i])],glyphs[int(values[i])] if int(values[i])>=0 else "□"])
		else:entered.append(String(glyphs[int(values[i])]) if int(values[i])>=0 else "□")
	_entered.text="ВВОД   "+"    ".join(entered)
	if sorting:
		for i in values.size():
			var b:=Button.new();b.custom_minimum_size=Vector2(70,54);b.text=String(glyphs[int(values[i])]);VietnamTheme.apply_button(b,23);_tiles.add_child(b)
			if i==cursor or i==swap_anchor:b.add_theme_color_override("font_color",Color("#ffe496"))
			_paper_tile(b,i==cursor,i==swap_anchor)
			b.pressed.connect(func():_choose_sort_tile(i))
	elif rotate:
		for i in values.size():
			var b:=Button.new();b.custom_minimum_size=Vector2(70,54);b.text=String(glyphs[int(values[i])]);VietnamTheme.apply_button(b,23);_tiles.add_child(b)
			if i==cursor:b.add_theme_color_override("font_color",Color("#ffe496"))
			b.pressed.connect(func():cursor=i;command("up"))
	else:
		for i in glyphs.size():
			var b:=Button.new();b.custom_minimum_size=Vector2(110 if roster or mapping else 70,54);b.text=String(glyphs[i]);VietnamTheme.apply_button(b,15 if mapping else (18 if roster else 23));_tiles.add_child(b)
			if i==cursor:b.add_theme_color_override("font_color",Color("#ffe496"))
			_paper_tile(b,i==cursor)
			b.pressed.connect(func():cursor=i;command("confirm"))
	var confirmed:=0
	for i in target.size():
		if int(values[i])==int(target[i]):confirmed+=1
	var controls:="W/S переставить" if sorting else ("W/S повернуть" if rotate else "ENTER вписать")
	_status.text="Совпало %d/%d · A/D выбрать · %s" % [confirmed,target.size(),controls] if note.is_empty() else note

# Purely decorative paper maze, guaranteed a route by construction.
static func _make_path(rng:RandomNumberGenerator)->Dictionary:
	var route:Array[int]=[0]
	var x:=0;var y:=0
	while x<4 or y<4:
		if y==4 or (x<4 and rng.randi_range(0,1)==0):x+=1
		else:y+=1
		route.append(y*5+x)
	var flip_x:=rng.randi_range(0,1)==1
	var flip_y:=rng.randi_range(0,1)==1
	for i in route.size():
		var at:=route[i]
		var col:=at%5;var row:=floori(at/5.0)
		route[i]=(4-row if flip_y else row)*5+(4-col if flip_x else col)
	var blocked:Array[int]=[]
	for i in 25:
		if i not in route and rng.randf()<.65:blocked.append(i)
	return {"kind":"path","target":[route[-1]],"values":[route[0]],"blocked":blocked,"solved":false}

func _refresh_path(note:String="")->void:
	_instruction.text="Проведите перо от начальной до конечной печати."
	_reference.text="ПУТЕВОЙ РИСУНОК  /  5 × 5"
	_entered.text="ДЛИНА ЛИНИИ: %02d"%maxi(0,puzzle.values.size()-1)
	var grid:=GridContainer.new()
	grid.columns=5
	grid.add_theme_constant_override("h_separation",3)
	grid.add_theme_constant_override("v_separation",3)
	_tiles.add_child(grid)
	var current:int=puzzle.values[-1]
	for i in 25:
		var b:=Button.new()
		b.custom_minimum_size=Vector2(45,30)
		b.focus_mode=Control.FOCUS_NONE
		var wall:bool=i in puzzle.blocked
		var trail:bool=i in puzzle.values
		var color:=Color("#56623b") if trail else Color("#29362a")
		if wall:color=Color("#151d17")
		if i==current:color=Color("#80754c")
		var line:=Color("#cdb678") if i==current else Color("#78805b")
		b.add_theme_stylebox_override("normal",VietnamTheme.flat_style(color,line,1,1,3,2))
		b.add_theme_stylebox_override("hover",VietnamTheme.flat_style(color.lightened(.12),Color("#d2b778"),1,1,3,2))
		b.add_theme_stylebox_override("pressed",VietnamTheme.flat_style(color.darkened(.12),Color("#e2ca87"),1,1,3,2))
		b.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
		b.add_theme_font_size_override("font_size",13)
		b.add_theme_color_override("font_color",Color("#e9d8a4") if trail or i==int(puzzle.target[0]) else Color("#83916d"))
		b.text="×" if wall else ("СТАРТ" if i==int(puzzle.values[0]) else ("ФИНИШ" if i==int(puzzle.target[0]) else ("●" if i==current else ("•" if trail else ""))))
		b.pressed.connect(_path_step.bind(i))
		grid.add_child(b)
	_status.text=("МЕТКА ДОСТИГНУТА · ENTER ПОДТВЕРДИТЬ" if current==int(puzzle.target[0]) else "W/A/S/D — вести перо · назад — отступить") if note.is_empty() else note

func _path_step(next:int)->void:
	if not visible or puzzle.kind!="path" or bool(puzzle.solved):return
	var current:int=puzzle.values[-1]
	if next<0 or next>=25 or absi(next%5-current%5)+absi(floori(next/5.0)-floori(current/5.0))!=1 or next in puzzle.blocked:
		_refresh("ЛИНИЯ ЗАКРЫТА · ВЫБЕРИТЕ СОСЕДНЮЮ КЛЕТКУ")
		return
	var prior:int=puzzle.values.find(next)
	if prior>=0:puzzle.values.resize(prior+1)
	else:puzzle.values.append(next)
	_refresh()

func _command_path(action:String)->void:
	var current:int=puzzle.values[-1]
	match action:
		"left":_path_step(current-1)
		"right":_path_step(current+1)
		"up":_path_step(current-5)
		"down":_path_step(current+5)
		"confirm":
			if current==int(puzzle.target[0]):
				puzzle.solved=true
				solved.emit()
			else:_refresh("ДОВЕДИТЕ ЛИНИЮ ДО КОНЕЧНОЙ ПЕЧАТИ")

# Geometric paper strips, not wiring or a device circuit.
class LineStripTile extends Button:
	var mask:=0
	var seal:=false
	func _draw()->void:
		if mask==0:
			draw_rect(Rect2(Vector2(11,11),size-Vector2(22,22)),Color("#586044"),false,1.0)
			return
		var mid:=size*.5
		var ends:=[Vector2(mid.x,3),Vector2(size.x-3,mid.y),Vector2(mid.x,size.y-3),Vector2(3,mid.y)]
		for i in 4:
			if mask&(1<<i):
				draw_line(mid,ends[i],Color("#0d1913"),9.0,true)
				draw_line(mid,ends[i],Color("#c3cb8b"),4.0,true)
		draw_circle(mid,4.0,Color("#d0cb95"))
		if seal:draw_arc(mid,10,0,TAU,24,Color("#ebc77e"),2.5,true)

static func _rotate_strip(mask:int,clockwise:bool=true)->int:
	return ((mask<<1)&15)|(mask>>3) if clockwise else (mask>>1)|((mask&1)<<3)

static func _make_lines(rng:RandomNumberGenerator)->Dictionary:
	var route:Array[int]=[0]
	var x:=0;var y:=0
	while x<2 or y<2:
		if y==2 or (x<2 and rng.randi_range(0,1)==0):x+=1
		else:y+=1
		route.append(y*3+x)
	var target:Array[int]=[0,0,0,0,0,0,0,0,0]
	for i in range(1,route.size()):
		var first:=route[i-1];var second:=route[i]
		var east:=second-first==1
		target[first]|=2 if east else 4
		target[second]|=8 if east else 1
	var values:Array[int]=target.duplicate()
	for i in route:
		for turn in rng.randi_range(0,3):values[i]=_rotate_strip(values[i])
	if values==target:values[0]=_rotate_strip(values[0])
	return {"kind":"lines","target":target,"values":values,"solved":false}

func _refresh_lines(note:String="")->void:
	_instruction.text="Поверните полоски: соедините две бумажные печати."
	_reference.text="НАЧАЛО  ◉   →   ◉  КОНЕЦ"
	_entered.text="СОБЕРИТЕ НЕПРЕРЫВНЫЙ УЗОР"
	var grid:=GridContainer.new();grid.columns=3
	grid.add_theme_constant_override("h_separation",3)
	grid.add_theme_constant_override("v_separation",3)
	_tiles.add_child(grid)
	for i in 9:
		var b:=LineStripTile.new()
		b.custom_minimum_size=Vector2(57,49)
		b.focus_mode=Control.FOCUS_NONE
		b.mask=int(puzzle.values[i]);b.seal=i in [0,8]
		var color:=Color("#485539") if b.mask!=0 else Color("#1b261d")
		var border:=Color("#e2c47c") if i==cursor else Color("#737c54")
		b.add_theme_stylebox_override("normal",VietnamTheme.flat_style(color,border,2,1,1,1))
		b.add_theme_stylebox_override("hover",VietnamTheme.flat_style(color.lightened(.13),Color("#e2c47c"),2,1,1,1))
		b.add_theme_stylebox_override("pressed",VietnamTheme.flat_style(color.darkened(.12),Color("#e2c47c"),2,1,1,1))
		b.pressed.connect(func():cursor=i;_command_lines("up"))
		grid.add_child(b)
	var complete:bool=puzzle.values==puzzle.target
	_status.text=("УЗОР СОБРАН · ENTER ПОДТВЕРДИТЬ" if complete else "A/D — плитка · W/S — повернуть · ENTER") if note.is_empty() else note

func _command_lines(action:String)->void:
	match action:
		"left","right":
			var step:=1 if action=="right" else -1
			for i in 9:
				cursor=posmod(cursor+step,9)
				if int(puzzle.values[cursor])!=0:break
		"up","down":
			puzzle.values[cursor]=_rotate_strip(int(puzzle.values[cursor]),action=="up")
		"confirm":
			if puzzle.values==puzzle.target:
				puzzle.solved=true;solved.emit();return
			_refresh("УЗОР НЕ СОМКНУТ · ПРОВЕРЬТЕ ПОЛОСКИ");return
	_refresh()

# Match two decorative ink strokes on a printed archive card. The
# controls are purely abstract shape handles, without physical units.
class ArchiveInkGraph extends Control:
	var sample:Array=[]
	var drawn:Array=[]
	func _stroke(params:Array)->PackedVector2Array:
		var points:=PackedVector2Array()
		for i in 61:
			var u:=float(i)/60.0
			var offset:=float(params[2]-2)*.24
			var v:=sin((u*(1.25+float(params[1])*.25)+offset)*TAU)
			var height:=10.0+float(params[0])*6.0
			points.append(Vector2(15+u*(size.x-30),size.y*.5+v*height))
		return points
	func _draw()->void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#142118"))
		for i in 11:
			var x:=10.0+float(i)*(size.x-20.0)/10.0
			draw_line(Vector2(x,6),Vector2(x,size.y-6),Color("#3b4e37"),1.0)
		for i in 7:
			var y:=8+float(i)*(size.y-16)/6.0
			draw_line(Vector2(8,y),Vector2(size.x-8,y),Color("#3b4e37"),1.0)
		if sample.size()==3 and drawn.size()==3:
			draw_polyline(_stroke(sample),Color("#dfbd70"),4.5,true)
			draw_polyline(_stroke(drawn),Color("#9ec486"),2.0,true)

func _refresh_shape(note:String="")->void:
	_instruction.text="Совместите зелёный рисунок с янтарным образцом."
	_reference.text="ЯНТАРЬ — ОБРАЗЕЦ   /   ЗЕЛЁНЫЙ — ВВОД"
	_entered.text="СОВМЕЩЕНИЕ КОНТУРА"
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",6)
	_tiles.add_child(body)
	var graph:=ArchiveInkGraph.new()
	graph.custom_minimum_size=Vector2(390,108)
	graph.sample=puzzle.target;graph.drawn=puzzle.values
	body.add_child(graph)
	var knobs:=HBoxContainer.new();knobs.alignment=BoxContainer.ALIGNMENT_CENTER
	knobs.add_theme_constant_override("separation",6)
	body.add_child(knobs)
	for i in 3:
		var b:=Button.new()
		b.custom_minimum_size=Vector2(118,44)
		b.text=["ВЫСОТА","ФОРМА","СДВИГ"][i]+"\n◀ %d ▶"%int(puzzle.values[i]+1)
		VietnamTheme.apply_button(b,13)
		if i==cursor:b.add_theme_color_override("font_color",Color("#ffe496"))
		b.pressed.connect(func():cursor=i;_command_shape("up"))
		knobs.add_child(b)
	var complete:bool=puzzle.values==puzzle.target
	_status.text=("КОНТУР СОВПАЛ · ENTER" if complete else "A/D — параметр · W/S — изменить · ENTER") if note.is_empty() else note

func _command_shape(action:String)->void:
	match action:
		"left":cursor=posmod(cursor-1,3)
		"right":cursor=posmod(cursor+1,3)
		"up","down":puzzle.values[cursor]=posmod(int(puzzle.values[cursor])+(1 if action=="up" else -1),5)
		"confirm":
			if puzzle.values==puzzle.target:
				puzzle.solved=true;solved.emit();return
			_refresh("КОНТУР НЕ СОВПАЛ · ПОПРОБУЙТЕ СНОВА");return
	_refresh()

# A small fictional archive animation: slide an ink token through gaps
# on a moving decorative strip. Manual steps use the same gap rules.
class ArchiveStripGame extends Control:
	const TOKEN_ART:=preload("res://assets/missions/depot_archive_folio.svg")
	var data:Dictionary={}
	func _draw()->void:
		if data.is_empty():return
		draw_rect(Rect2(Vector2.ZERO,size),Color("#142118"))
		var lane_h:=size.y/3.0
		for i in 3:
			draw_rect(Rect2(5,i*lane_h+2,size.x-10,lane_h-4),Color("#293b28") if i%2==0 else Color("#243322"))
			draw_line(Vector2(5,(i+1)*lane_h),Vector2(size.x-5,(i+1)*lane_h),Color("#627451"),1.0)
		var gate:int=data.values.find(-1)
		if gate<0:return
		var token_x:=size.x*.20
		var x:=lerpf(size.x*.89,token_x,float(data.phase))
		for row in 3:
			if row==int(data.target[gate]):
				draw_rect(Rect2(x-11,row*lane_h+5,22,lane_h-10),Color("#b9c68a"),false,2.0)
			else:
				draw_rect(Rect2(x-6,row*lane_h+2,12,lane_h-4),Color("#bd875a"))
				draw_line(Vector2(x-6,row*lane_h+5),Vector2(x+6,(row+1)*lane_h-5),Color("#695639"),2.0)
		var at:=Vector2(token_x,(float(data.lane)+.5)*lane_h)
		# The moving token is the existing Black Lotus archive folio,
		# not an arbitrary geometric dot. The gap geometry is unchanged.
		draw_texture_rect(TOKEN_ART,Rect2(at-Vector2(20,15),Vector2(40,30)),false)
		draw_arc(at,14.0,0,TAU,24,Color("#e5d19c"),1.3,true)

func _refresh_arcade(note:String="")->void:
	_instruction.text="Проведите жетон через четыре окна в ленте."
	_reference.text="АРХИВНАЯ ЛЕНТА"
	_entered.text="ПЕЧАТИ %d/4"%maxi(0,puzzle.values.find(-1))
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",4)
	_tiles.add_child(body)
	var graph:=ArchiveStripGame.new()
	graph.custom_minimum_size=Vector2(390,125)
	graph.data=puzzle
	body.add_child(graph);_arcade_graph=graph
	var controls:=HBoxContainer.new();controls.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_child(controls)
	for i in 3:
		var b:=Button.new();b.text=["ВЕРХ","СЕРЕДИНА","НИЗ"][i];b.custom_minimum_size=Vector2(107,33)
		VietnamTheme.apply_button(b,12)
		if i==int(puzzle.lane):b.add_theme_color_override("font_color",Color("#ffe496"))
		b.pressed.connect(func():puzzle.lane=i;_refresh_arcade_controls())
		controls.add_child(b)
	_status.text=("ПОШАГОВО · W/S — полоса · ENTER — шаг" if _arcade_manual else "W/S — полоса · A/D — пошаговый режим") if note.is_empty() else note

func _refresh_arcade_controls()->void:
	_refresh()

func _arcade_advance()->void:
	var gate:int=puzzle.values.find(-1)
	if gate<0:return
	puzzle.phase=0.0
	if int(puzzle.lane)!=int(puzzle.target[gate]):
		_refresh("МЕТКА НЕ ПРОШЛА · ПОВТОРИТЕ ТЕКУЩЕЕ ОКНО")
		return
	puzzle.values[gate]=puzzle.lane
	if puzzle.values==puzzle.target:
		puzzle.solved=true;solved.emit();return
	_refresh("ПЕЧАТЬ ПРИНЯТА · СЛЕДУЮЩЕЕ ОКНО")

func _command_arcade(action:String)->void:
	match action:
		"up":puzzle.lane=maxi(0,int(puzzle.lane)-1)
		"down":puzzle.lane=mini(2,int(puzzle.lane)+1)
		"left","right":_arcade_manual=true
		"confirm":
			_arcade_manual=true
			_arcade_advance();return
	_refresh()

# Four independent paper number wheels; no access code for a real device.
func _refresh_digits(note:String="")->void:
	_instruction.text="Прокрутите барабаны до номера напечатанного бланка."
	var series:=""
	for digit in puzzle.target:series+=str(digit)+"    "
	_reference.text="БЛАНК №   "+series.strip_edges()
	_entered.text="ПОДБОР ЦИФР"
	for i in 4:
		var col:=VBoxContainer.new()
		col.add_theme_constant_override("separation",1)
		_tiles.add_child(col)
		var up:=Button.new();up.text="▲";up.custom_minimum_size=Vector2(72,28);VietnamTheme.apply_button(up,13)
		up.pressed.connect(func():cursor=i;_command_digits("up"))
		col.add_child(up)
		var digit:=Label.new();digit.text=str(puzzle.values[i]);digit.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;digit.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;digit.custom_minimum_size=Vector2(72,56)
		digit.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
		digit.add_theme_font_size_override("font_size",32)
		digit.add_theme_color_override("font_color",Color("#e6cd86") if i==cursor else Color("#c0cb9a"))
		digit.add_theme_stylebox_override("normal",VietnamTheme.flat_style(Color("#293124"),Color("#e6cd86") if i==cursor else Color("#687653"),2,1,6,6))
		col.add_child(digit)
		var down:=Button.new();down.text="▼";down.custom_minimum_size=Vector2(72,28);VietnamTheme.apply_button(down,13)
		down.pressed.connect(func():cursor=i;_command_digits("down"))
		col.add_child(down)
	var count:=0
	for i in 4:
		if puzzle.values[i]==puzzle.target[i]:count+=1
	_status.text=("НОМЕР СОВПАЛ · ENTER" if count==4 else "Совпало %d/4 · A/D — барабан · W/S — цифра"%count) if note.is_empty() else note

func _command_digits(action:String)->void:
	match action:
		"left":cursor=posmod(cursor-1,4)
		"right":cursor=posmod(cursor+1,4)
		"up","down":puzzle.values[cursor]=posmod(int(puzzle.values[cursor])+(1 if action=="up" else -1),10)
		"confirm":
			if puzzle.values==puzzle.target:
				puzzle.solved=true;solved.emit();return
			_refresh("НОМЕР НЕ СОВПАЛ · СВЕРЬТЕ БЛАНК");return
	_refresh()

# An abstract fictional archive card with letter/number cell labels.
# Plot the actual three local survey squares from the field notebook.
# The clue uses signed relative offsets, not a row of copied shapes.
static func survey_chart_clue(cell:int)->String:
	var dx:=cell%9-4
	var dy:=floori(float(cell)/9.)-4
	if dx==0 and dy==0:return "НА ПЛОЩАДКЕ ПОСТА"
	var parts:Array[String]=[]
	if dx!=0:parts.append("%s %d"%["ВОСТОК" if dx>0 else "ЗАПАД",absi(dx)])
	if dy!=0:parts.append("%s %d"%["ЮГ" if dy>0 else "СЕВЕР",absi(dy)])
	return "  ·  ".join(parts)

func _refresh_survey_chart(note:String="")->void:
	_instruction.text="Отметьте три реальные площадки по полевым записям."
	_reference.text="КАРТА УЧАСТКА  ·  1 КЛЕТКА = 100 ЕД."
	_reference.add_theme_font_size_override("font_size",15)
	_entered.text="СЕВЕР ↑   ·   ОТСЧЁТ ОТ ЗНАКА «ПОСТ»"
	_entered.add_theme_font_size_override("font_size",12)
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",4);_tiles.add_child(col)
	_survey_clue=Label.new();_survey_clue.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_survey_clue.add_theme_font_override("font",VietnamTheme.FONT_BOLD);_survey_clue.add_theme_font_size_override("font_size",16);_survey_clue.add_theme_color_override("font_color",Color("#3b4c29"));col.add_child(_survey_clue)
	_survey_chart=SURVEY_CHART.new();_survey_chart.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;col.add_child(_survey_chart)
	_survey_chart.configure(_survey_plan,_survey_origin)
	_survey_chart.cell_selected.connect(_survey_select)
	_survey_status(note)

func _survey_status(note:String="")->void:
	var next:int=puzzle.values.find(-1)
	_survey_clue.text="ПЛОЩАДКА %d/3  ·  %s"%[next+1,survey_chart_clue(int(puzzle.target[next]))] if next>=0 else "ВСЕ ТРИ ПЛОЩАДКИ ОТМЕЧЕНЫ"
	_survey_chart.set_marks(int(puzzle.position),puzzle.values)
	_status.text=("ЛКМ или W/A/S/D — клетка  ·  ENTER — отметка" if next>=0 else "ENTER — подтвердить полевой планшет") if note.is_empty() else note

func _survey_select(cell:int)->void:
	if cell<0 or cell>=81:return
	puzzle.position=cell
	_survey_status()

func _command_survey_chart(action:String)->void:
	var at:int=puzzle.position
	match action:
		"left":_survey_select(at-1 if at%9>0 else at)
		"right":_survey_select(at+1 if at%9<8 else at)
		"up":_survey_select(at-9 if at>=9 else at)
		"down":_survey_select(at+9 if at<72 else at)
		"confirm":
			var next:int=puzzle.values.find(-1)
			if next<0:
				if puzzle.values==puzzle.target:puzzle.solved=true;solved.emit()
				return
			if at!=int(puzzle.target[next]):
				_survey_status("НЕ ТА КЛЕТКА · ОТСЧИТАЙТЕ ОТ ПОСТА");return
			puzzle.values[next]=at
			_survey_status("ПЛОЩАДКА %d ПРИНЯТА"%[next+1] if puzzle.values.find(-1)>=0 else "")

# Approximate journal readings are decoded on a compass and distance
# scale. The wire contains only rounded offsets of actual search areas.
func _refresh_search_bearings(note:String="")->void:
	var next:int=puzzle.values.find(-1)
	_instruction.text="Определите направление от маяка и примерный диапазон."
	_reference.text="ЗАПИСЬ %d/%d  ·  %s"%[next+1,puzzle.target.size(),SEARCH_RECORD.clue(puzzle.source,next)] if next>=0 else "ВСЕ ПОИСКОВЫЕ ЗАПИСИ РАСШИФРОВАНЫ"
	_reference.add_theme_font_size_override("font_size",15)
	_entered.text="ПРИНЯТО %d / %d  ·  НЕ ТОЧНЫЕ КООРДИНАТЫ"%[puzzle.values.size()-puzzle.values.count(-1),puzzle.values.size()]
	_entered.add_theme_font_size_override("font_size",12)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",10);_tiles.add_child(row)
	_bearing_dial=SEARCH_DIAL.new();row.add_child(_bearing_dial);_bearing_dial.selected=int(puzzle.direction)
	_bearing_dial.direction_selected.connect(_bearing_direction)
	var right:=VBoxContainer.new();right.custom_minimum_size=Vector2(148,0);right.add_theme_constant_override("separation",3);row.add_child(right)
	var title:=Label.new();title.text="ДИАПАЗОН · ЕД.";title.add_theme_font_override("font",VietnamTheme.FONT_BOLD);title.add_theme_font_size_override("font_size",13);title.add_theme_color_override("font_color",Color("#3b4c29"));right.add_child(title)
	for i in SEARCH_RECORD.RANGES.size():
		var b:=Button.new();b.text=SEARCH_RECORD.RANGES[i];b.custom_minimum_size=Vector2(142,33);VietnamTheme.apply_button(b,14);_paper_tile(b,i==int(puzzle.band));right.add_child(b)
		b.pressed.connect(_bearing_band.bind(i))
	var reading:=Label.new();reading.text=SEARCH_RECORD.DIRECTION_NAMES[int(puzzle.direction)]
	reading.add_theme_font_override("font",VietnamTheme.FONT_BOLD);reading.add_theme_font_size_override("font_size",12);reading.add_theme_color_override("font_color",Color("#3b4c29"));right.add_child(reading)
	_status.text=("ЛКМ или A/D — компас · W/S — диапазон · ENTER" if next>=0 else "ENTER — передать записи на обработку") if note.is_empty() else note

func _bearing_direction(i:int)->void:
	if i<0 or i>8:return
	puzzle.direction=i;_refresh()

func _bearing_band(i:int)->void:
	if i<0 or i>=SEARCH_RECORD.RANGES.size():return
	puzzle.band=i;_refresh()

func _command_search_bearings(action:String)->void:
	match action:
		"left","right":_bearing_direction(posmod(int(puzzle.direction)+(1 if action=="right" else -1),9))
		"up","down":_bearing_band(posmod(int(puzzle.band)+(1 if action=="down" else -1),5))
		"confirm":
			var next:int=puzzle.values.find(-1)
			if next<0:
				if puzzle.values==puzzle.target:puzzle.solved=true;solved.emit()
				return
			var answer:int=int(puzzle.direction)*5+int(puzzle.band)
			if answer!=int(puzzle.target[next]):
				_refresh("НЕ СОВПАЛО · ПРОВЕРЬТЕ НАПРАВЛЕНИЕ И ДИАПАЗОН");return
			puzzle.values[next]=answer
			_refresh()

func _grid_label(n:int)->String:
	return ["А","Б","В","Г","Д"][floori(n/5.0)]+str(n%5+1)

func _refresh_grid(note:String="")->void:
	_instruction.text="Поставьте две печати в ячейки из карточки."
	_reference.text="КАРТОЧКА  %s  →  %s"%[_grid_label(int(puzzle.target[0])),_grid_label(int(puzzle.target[1]))]
	_entered.text="ВЫБРАНО: "+_grid_label(int(puzzle.position))
	var grid:=GridContainer.new();grid.columns=6
	grid.add_theme_constant_override("h_separation",3)
	grid.add_theme_constant_override("v_separation",3)
	_tiles.add_child(grid)
	for n in 36:
		var col:=n%6
		var row:=floori(n/6.0)
		if col==0 or row==0:
			var label:=Label.new()
			label.text="" if n==0 else (str(col) if row==0 else ["А","Б","В","Г","Д"][row-1])
			label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.custom_minimum_size=Vector2(32,23)
			label.add_theme_font_size_override("font_size",13);label.add_theme_color_override("font_color",Color("#cfbe87"))
			grid.add_child(label)
			continue
		var i:=(row-1)*5+col-1
		var b:=Button.new();b.custom_minimum_size=Vector2(46,25);b.focus_mode=Control.FOCUS_NONE
		var selected:bool=i==int(puzzle.position)
		var accepted:bool=i in puzzle.values
		var fill:=Color("#606e45") if accepted else Color("#2d3929")
		var edge:=Color("#e4c57e") if selected else Color("#707c53")
		b.text="✓" if accepted else ("⊕" if selected else "·")
		b.add_theme_stylebox_override("normal",VietnamTheme.flat_style(fill,edge,2 if selected else 1,1,2,2))
		b.add_theme_stylebox_override("hover",VietnamTheme.flat_style(fill.lightened(.12),Color("#e4c57e"),2,1,2,2))
		b.add_theme_stylebox_override("pressed",VietnamTheme.flat_style(fill.darkened(.1),Color("#e4c57e"),2,1,2,2))
		b.add_theme_color_override("font_color",Color("#e9d8a4"))
		b.pressed.connect(_grid_select.bind(i))
		grid.add_child(b)
	var found:=0
	for i in puzzle.values:
		if i>=0:found+=1
	_status.text="Печати %d/2 · W/A/S/D — ячейка · ENTER"%found if note.is_empty() else note

func _grid_select(n:int)->void:
	if n>=0 and n<25:puzzle.position=n
	_refresh()

func _command_grid(action:String)->void:
	var at:int=puzzle.position
	match action:
		"left":_grid_select(at-1 if at%5>0 else at)
		"right":_grid_select(at+1 if at%5<4 else at)
		"up":_grid_select(at-5 if at>=5 else at)
		"down":_grid_select(at+5 if at<20 else at)
		"confirm":
			var index:int=puzzle.values.find(-1)
			if index<0:return
			if at!=int(puzzle.target[index]):
				_refresh("НЕ ТА ЯЧЕЙКА · ПРОВЕРЬТЕ КАРТОЧКУ");return
			puzzle.values[index]=at
			if puzzle.values==puzzle.target:
				puzzle.solved=true;solved.emit();return
			_refresh("ПЕРВАЯ ПЕЧАТЬ ПРИНЯТА")

# Memory round on an imaginary paper sequence. An explicit preview
# can always be reopened without withdrawing already correct stamps.
func _refresh_echo(note:String="")->void:
	var showing:bool=bool(puzzle.preview)
	_instruction.text="Запомните рисунок печатей и повторите стрелками." if showing else "Повторите ленту из памяти."
	var example:Array[String]=[]
	var entered:Array[String]=[]
	for i in puzzle.target.size():
		example.append(ARROWS[int(puzzle.target[i])] if showing else "▪")
		entered.append(ARROWS[int(puzzle.values[i])] if int(puzzle.values[i])>=0 else "□")
	_reference.text="ОБРАЗЕЦ   "+"    ".join(example)
	_entered.text="ВВОД   "+"    ".join(entered)
	var pad:=GridContainer.new();pad.columns=3
	pad.add_theme_constant_override("h_separation",5)
	pad.add_theme_constant_override("v_separation",5)
	_tiles.add_child(pad)
	for i in 9:
		var step:int=0 if i==1 else 3 if i==3 else 1 if i==5 else 2 if i==7 else -1
		if step<0:
			var spacer:=Control.new();spacer.custom_minimum_size=Vector2(56,44);pad.add_child(spacer);continue
		var b:=Button.new();b.text=ARROWS[step];b.custom_minimum_size=Vector2(56,44);VietnamTheme.apply_button(b,23)
		b.disabled=showing
		b.pressed.connect(_echo_press.bind(step))
		pad.add_child(b)
	var found:=0
	for v in puzzle.values:
		if int(v)>=0:found+=1
	_status.text=("ENTER — скрыть образец" if showing else "Печати %d/4 · W/A/S/D — повторить · ENTER — подсказка"%found) if note.is_empty() else note

func _echo_press(direction:int)->void:
	if bool(puzzle.preview) or bool(puzzle.solved):return
	var index:int=puzzle.values.find(-1)
	if index<0:return
	if direction!=int(puzzle.target[index]):
		_refresh("НЕ ТА ПЕЧАТЬ · ENTER — ПОСМОТРЕТЬ ОБРАЗЕЦ")
		return
	puzzle.values[index]=direction
	if puzzle.values==puzzle.target:
		puzzle.solved=true;solved.emit();return
	_refresh()

func _command_echo(action:String)->void:
	match action:
		"confirm":puzzle.preview=not bool(puzzle.preview);_refresh()
		"up":_echo_press(0)
		"right":_echo_press(1)
		"down":_echo_press(2)
		"left":_echo_press(3)

func _refresh_timing(note:String="")->void:
	_instruction.text="Поставьте две печати в отмеченных окнах."
	_reference.text="КОНТРОЛЬНАЯ ПЕЧАТЬ"
	var round_index:int=maxi(0,puzzle.values.find(-1))
	_entered.text="ПЕЧАТЬ %d/2"%(round_index+1)
	_timing_bar=Control.new();_timing_bar.custom_minimum_size=Vector2(350,48);_tiles.add_child(_timing_bar)
	var border:=ColorRect.new();border.color=Color("#0c1710");border.position=Vector2(5,9);border.size=Vector2(340,26);_timing_bar.add_child(border)
	var base:=ColorRect.new();base.color=Color("#354332");base.position=Vector2(8,12);base.size=Vector2(334,20);_timing_bar.add_child(base)
	for i in 11:
		var tick:=ColorRect.new();tick.color=Color("#8d9568");tick.position=Vector2(8.+334.*float(i)/10.,36);tick.size=Vector2(1.,5. if i%5!=0 else 8.);_timing_bar.add_child(tick)
	var center:float=(float(puzzle.target[round_index])+1.0)/5.0
	var window:=ColorRect.new();window.color=Color("#8c9c62");window.position=Vector2(8.0+334.0*(center-.14),12);window.size=Vector2(334*.28,20);_timing_bar.add_child(window)
	_timing_marker=ColorRect.new();_timing_marker.color=Color("#e9cb85");_timing_marker.size=Vector2(4,34);_timing_bar.add_child(_timing_marker)
	_status.text="ENTER — печать в окне · A/D — ручной шаг" if note.is_empty() else note
	_update_timing_marker()


func _update_timing_marker()->void:
	if is_instance_valid(_timing_marker):_timing_marker.position=Vector2(6.0+334.0*_timing_position,5)


func _process(delta:float)->void:
	if visible and puzzle.get("kind")=="arcade" and not _arcade_manual and not bool(puzzle.get("solved",false)):
		puzzle.phase=minf(1.0,float(puzzle.phase)+delta/2.5)
		if is_instance_valid(_arcade_graph):_arcade_graph.queue_redraw()
		if float(puzzle.phase)>=1.0:_arcade_advance()
	if visible and puzzle.get("kind")=="timing" and not _timing_manual and not bool(puzzle.get("solved",false)):
		_timing_phase=fposmod(_timing_phase+delta*.85,2.0)
		_timing_position=1.0-absf(1.0-_timing_phase)
		_update_timing_marker()


func _command_timing(action:String)->void:
	if action in ["left","right"]:
		_timing_manual=true
		_timing_position=clampf(_timing_position+(.05 if action=="right" else -.05),0.0,1.0)
		_update_timing_marker()
		return
	if action!="confirm":return
	var i:int=puzzle.values.find(-1)
	if i<0:return
	var center:float=(float(puzzle.target[i])+1.0)/5.0
	if absf(_timing_position-center)>.14:
		_refresh("НЕ ПОПАЛО В ОКНО · ПОВТОРИТЕ")
		return
	puzzle.values[i]=puzzle.target[i]
	if puzzle.values==puzzle.target:
		puzzle.solved=true
		solved.emit()
		return
	_refresh()


# Nine linked stamps. A stamp toggles its four orthogonal neighbours;
# the accepted state is all nine marks, not a copied reference pattern.
static func stamp_neighbors(index:int)->Array[int]:
	var result:Array[int]=[index]
	if index%3>0:result.append(index-1)
	if index%3<2:result.append(index+1)
	if index>=3:result.append(index-3)
	if index<6:result.append(index+3)
	return result

func _stamp_press(index:int)->void:
	if not visible or puzzle.kind!="stamps" or bool(puzzle.solved) or index<0 or index>=9:return
	cursor=index
	for n in stamp_neighbors(index):puzzle.values[n]=1-int(puzzle.values[n])
	if puzzle.values==puzzle.target:
		puzzle.solved=true;solved.emit();return
	_refresh()

func _refresh_stamps(note:String="")->void:
	_instruction.text="Печать меняет себя и соседей по сторонам."
	_reference.text="СОГЛАСУЙТЕ РЕЕСТР"
	var count:int=puzzle.values.count(1)
	_entered.text="ПРИНЯТО %d / 9"%count
	var grid:=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",5);grid.add_theme_constant_override("v_separation",5);_tiles.add_child(grid)
	var affected:=stamp_neighbors(cursor)
	for i in 9:
		var marked:=int(puzzle.values[i])==1
		var cell:=Button.new();cell.custom_minimum_size=Vector2(119,53)
		cell.text="%02d · %s"%[i+1,"ПРИНЯТ" if marked else "ПУСТО"]
		cell.icon=FOLIO_ART;cell.expand_icon=true;cell.add_theme_constant_override("icon_max_width",27)
		VietnamTheme.apply_button(cell,13)
		var fill:=Color("#a8b384") if marked else Color("#f0deb1")
		var edge:=Color("#626344")
		if i==cursor:edge=Color("#354a27")
		elif i in affected:edge=Color("#ab8150")
		var normal:=VietnamTheme.flat_style(fill,edge,3 if i==cursor else 2,1,7,5)
		normal.border_width_bottom=4
		cell.add_theme_stylebox_override("normal",normal)
		cell.add_theme_stylebox_override("hover",VietnamTheme.flat_style(fill.lightened(.07),Color("#354a27"),3,1,7,5))
		cell.add_theme_stylebox_override("pressed",VietnamTheme.flat_style(fill.darkened(.12),edge,3,1,7,5))
		cell.add_theme_stylebox_override("focus",VietnamTheme.flat_style(fill,Color("#354a27"),3,1,7,5))
		for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			cell.add_theme_color_override(key,Color("#304126") if marked else Color("#6a402b"))
		cell.add_theme_constant_override("outline_size",0)
		cell.pressed.connect(_stamp_press.bind(i));grid.add_child(cell)
	_status.text="W/A/S/D — выбрать · ENTER или ЛКМ — печать" if note.is_empty() else note

func _command_stamps(action:String)->void:
	match action:
		"left":cursor=maxi(0,cursor-1) if cursor%3>0 else cursor
		"right":cursor=mini(8,cursor+1) if cursor%3<2 else cursor
		"up":cursor=maxi(0,cursor-3) if cursor>=3 else cursor
		"down":cursor=mini(8,cursor+3) if cursor<6 else cursor
		"confirm":_stamp_press(cursor);return
	_refresh()

# The archive has finite space, not an example to copy. Each slip can
# be freely moved, and an alternative valid partition succeeds.
func _pack_loads()->Array[int]:
	var loads:Array[int]=[0,0,0]
	for i in puzzle.values.size():
		var bin:=int(puzzle.values[i])
		if bin>=0 and bin<3:loads[bin]+=int(puzzle.weights[i])
	return loads

func _pack_select(i:int)->void:
	cursor=clampi(i,0,puzzle.values.size()-1)
	_refresh()

func _pack_assign(bin:int)->void:
	if not visible or puzzle.kind!="pack" or bool(puzzle.solved):return
	puzzle.values[cursor]=bin if int(puzzle.values[cursor])!=bin else -1
	_refresh()

func _refresh_pack(note:String="")->void:
	_instruction.text="Распределите пачки листов по трём папкам."
	_reference.text="АРХИВНАЯ ВЕДОМОСТЬ"
	_entered.text="ПАПКИ ДОЛЖНЫ БЫТЬ ЗАПОЛНЕНЫ ТОЧНО"
	_entered.add_theme_font_size_override("font_size",15)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",7);_tiles.add_child(column)
	var cards:=GridContainer.new();cards.columns=3;cards.add_theme_constant_override("h_separation",5);cards.add_theme_constant_override("v_separation",5);column.add_child(cards)
	var names:=["А","Б","В"]
	for i in puzzle.weights.size():
		var card:=Button.new();card.custom_minimum_size=Vector2(122,50)
		card.text="%d Л. · %s"%[int(puzzle.weights[i]),names[int(puzzle.values[i])] if int(puzzle.values[i])>=0 else "—"]
		card.icon=FOLIO_ART;card.expand_icon=true;card.add_theme_constant_override("icon_max_width",31)
		VietnamTheme.apply_button(card,14);_paper_tile(card,cursor==i,int(puzzle.values[i])>=0 and cursor!=i)
		card.pressed.connect(_pack_select.bind(i));cards.add_child(card)
	var loads:=_pack_loads()
	var bins:=HBoxContainer.new();bins.add_theme_constant_override("separation",5);column.add_child(bins)
	for i in 3:
		var b:=Button.new();b.custom_minimum_size=Vector2(122,62)
		b.text="ПАПКА %s\n%d / %d Л."%[names[i],loads[i],int(puzzle.capacity[i])]
		VietnamTheme.apply_button(b,14);_paper_tile(b,loads[i]==int(puzzle.capacity[i]),loads[i]>int(puzzle.capacity[i]))
		if loads[i]>int(puzzle.capacity[i]):
			b.add_theme_color_override("font_color",Color("#772a20"))
			b.add_theme_color_override("font_hover_color",Color("#772a20"))
		b.pressed.connect(_pack_assign.bind(i));bins.add_child(b)
	var complete:bool=not puzzle.values.has(-1) and loads==puzzle.capacity
	_status.text=("ВЕДОМОСТЬ ГОТОВА · ENTER" if complete else "A/D — пачка · W/S — папка · ENTER — сдать") if note.is_empty() else note

func _command_pack(action:String)->void:
	match action:
		"left":_pack_select(posmod(cursor-1,puzzle.values.size()));return
		"right":_pack_select(posmod(cursor+1,puzzle.values.size()));return
		"up","down":
			var bin:=int(puzzle.values[cursor])
			puzzle.values[cursor]=posmod(bin+1+(1 if action=="up" else -1),4)-1
		"confirm":
			if not puzzle.values.has(-1) and _pack_loads()==puzzle.capacity:
				puzzle.solved=true;solved.emit();return
			_refresh("НЕ ВСЕ ПАПКИ ЗАПОЛНЕНЫ ТОЧНО · ИСПРАВЬТЕ");return
	_refresh()

# The physical E interactions have already collected the documents.
# The shared signature is one action, not three duplicate pickup puzzles.
const DISPATCH_RECEIPT_ART:=[preload("res://assets/missions/dispatch_ticket_medical.svg"),preload("res://assets/missions/dispatch_ticket_water.svg"),preload("res://assets/missions/dispatch_ticket_rations.svg")]
const DISPATCH_RECEIPT_NAMES:=["МЕДПУНКТ","ВОДА","ПАЙКИ"]
const SOV_POWER_ART:=[preload("res://assets/factions/soviet/power/a_ready.svg"),preload("res://assets/factions/soviet/power/b_ready.svg")]
func _refresh_sov_power_receipt(note:String="")->void:
	_instruction.text="Оба игровых отчёта получены. Подпишите итоговый акт."
	_reference.text="ПОДСТАНЦИЯ С-7"
	_reference.add_theme_font_size_override("font_size",19)
	_entered.text="ПРОВЕРЕНО: %d / 2"%puzzle.target.size()
	_entered.add_theme_font_size_override("font_size",14)
	for id in puzzle.target:
		if int(id)<0 or int(id)>1:continue
		var card:=PanelContainer.new();card.custom_minimum_size=Vector2(142,114)
		card.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#f1dfb2"),Color("#675338"),2,1,6,6))
		_tiles.add_child(card)
		var col:=VBoxContainer.new();col.add_theme_constant_override("separation",4);card.add_child(col)
		var picture:=TextureRect.new();picture.texture=SOV_POWER_ART[int(id)]
		picture.custom_minimum_size=Vector2(102,61);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.add_child(picture)
		var title:=_manifest_label("МОДУЛЬ А" if int(id)==0 else "МОДУЛЬ Б",14,Color("#3a301f"));title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;col.add_child(title)
		var status:=_manifest_label("ОТЧЁТ ПРИНЯТ",12,Color("#45633a"));status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;col.add_child(status)
	_status.text="ENTER — подписать итоговый акт" if note.is_empty() else note

func _refresh_dispatch_receipts(note:String="")->void:
	_instruction.text="Все квитанции на столе. Подпишите общий реестр."
	_reference.text="ПОЛЕВОЕ СНАБЖЕНИЕ"
	_reference.add_theme_font_size_override("font_size",19)
	_entered.text="ПОЛУЧЕНО %d ИЗ 3"%puzzle.target.size()
	_entered.add_theme_font_size_override("font_size",14)
	for id in puzzle.target:
		if int(id)<0 or int(id)>=DISPATCH_RECEIPT_ART.size():continue
		var card:=PanelContainer.new();card.custom_minimum_size=Vector2(112,114)
		card.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#f1dfb2"),Color("#675338"),2,1,6,6))
		_tiles.add_child(card)
		var col:=VBoxContainer.new();col.add_theme_constant_override("separation",4);card.add_child(col)
		var picture:=TextureRect.new();picture.texture=DISPATCH_RECEIPT_ART[id]
		picture.custom_minimum_size=Vector2(94,60);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.add_child(picture)
		var name_label:=_manifest_label(DISPATCH_RECEIPT_NAMES[id],14,Color("#3a301f"));name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;col.add_child(name_label)
		var status:=_manifest_label("ПОЛУЧЕНО",12,Color("#45633a"));status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;col.add_child(status)
	_status.text="ENTER — подпись · обработка продолжится без вас" if note.is_empty() else note

# The list is the actual inventory received in the world, not a random
# second puzzle to duplicate the player's entire physical search.
func _refresh_search_inventory(note:String="")->void:
	_instruction.text="Сверьте доставленные находки и подпишите реестр."
	_reference.text="АРХИВ РАЗВЕДГРУПП · ДЕЛЬТА-9"
	_reference.add_theme_font_size_override("font_size",19)
	_entered.text="ПРИБЫЛО: %d"%puzzle.target.size()
	_entered.add_theme_font_size_override("font_size",14)
	var grid:=GridContainer.new()
	grid.columns=mini(3,puzzle.target.size())
	grid.add_theme_constant_override("h_separation",5);grid.add_theme_constant_override("v_separation",5)
	_tiles.add_child(grid)
	for id in puzzle.target:
		var kind_id:int=posmod(int(id),SEARCH_RECORD.FIND_PATHS.size())
		var slot:=floori(float(id)/SEARCH_RECORD.FIND_PATHS.size())
		var card:=PanelContainer.new();card.custom_minimum_size=Vector2(103,120)
		card.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#f1dfb2"),Color("#675338"),2,1,6,6))
		grid.add_child(card)
		var col:=VBoxContainer.new();col.add_theme_constant_override("separation",4);card.add_child(col)
		var picture:=TextureRect.new();picture.texture=load(SEARCH_RECORD.FIND_PATHS[kind_id]) as Texture2D
		picture.custom_minimum_size=Vector2(90,63);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.add_child(picture)
		var name_label:=_manifest_label(SEARCH_RECORD.FIND_NAMES[kind_id],14,Color("#3a301f"));name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;col.add_child(name_label)
		var sector:=_manifest_label("СЕКТОР %02d"%(slot+1),12,Color("#6b583c"));sector.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;col.add_child(sector)
		var status:=_manifest_label("ПРИНЯТО",12,Color("#45633a"));status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;col.add_child(status)
	_status.text="ENTER — подписать реальные находки · поиск завершён" if note.is_empty() else note

# Real game waypoints instead of a random sequence of geometric symbols.
func _mark_escort_endpoint(index:int)->void:
	if not visible or puzzle.kind!="escort_route_chart" or bool(puzzle.solved):return
	var marks:Array=puzzle.values
	if index==0:
		marks.resize(1);marks.append(0)
	elif index==1 and marks.size()==2:
		marks.append(1)
	elif index==1 and marks.size()==1:
		_refresh("СНАЧАЛА ОТМЕТЬТЕ ОТПРАВЛЕНИЕ");return
	_refresh()

func _refresh_escort_route_chart(note:String="")->void:
	_instruction.text="Отметьте отправление и приёмку."
	_reference.text="МАРШРУТ КОЛОННЫ · СЕВЕР ВВЕРХ"
	_reference.add_theme_font_size_override("font_size",17)
	_entered.text="ПОДТВЕРЖДЕНО %d / 2"%(puzzle.values.size()-1)
	_entered.add_theme_font_size_override("font_size",13)
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",5);_tiles.add_child(col)
	var chart:=ESCORT_CHART.new();col.add_child(chart)
	chart.configure(puzzle.road,puzzle.values.slice(1));chart.endpoint_selected.connect(_mark_escort_endpoint)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",5);col.add_child(row)
	for index in 2:
		var button:=Button.new()
		button.text="А · ОТПРАВЛЕНИЕ" if index==0 else "Б · ПРИЁМКА"
		button.custom_minimum_size=Vector2(172,33);button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		VietnamTheme.apply_button(button,13);_paper_tile(button,index in puzzle.values.slice(1))
		button.pressed.connect(_mark_escort_endpoint.bind(index));row.add_child(button)
	_status.text="ЛКМ по точкам или A/D · ENTER — подписать" if note.is_empty() else note

func _command_escort_route_chart(action:String)->void:
	match action:
		"left","up":_mark_escort_endpoint(0)
		"right","down":_mark_escort_endpoint(1)
		"confirm":
			if puzzle.values==puzzle.target:
				puzzle.solved=true;solved.emit()
			else:_refresh("ОТМЕТЬТЕ ОБЕ ТОЧКИ МАРШРУТА")

# The same cargo artwork used during actual unloading, one lot per
# physically loaded package. The player records the count and stamps.
func _change_escort_intake(amount:int)->void:
	if not visible or puzzle.kind!="escort_intake" or bool(puzzle.solved):return
	puzzle.values[0]=clampi(int(puzzle.values[0])+amount,0,int(puzzle.target[0])+1)
	_refresh()

func _refresh_escort_intake(note:String="")->void:
	_instruction.text="Укажите число партий и подпишите бланк."
	_reference.text="КОЛОННА ПРИБЫЛА · ГРУЗ РАЗГРУЖЕН"
	_reference.add_theme_font_size_override("font_size",17)
	_entered.text="ПОЛЕВАЯ КВИТАНЦИЯ  /  ЛОТОС-СЕВЕР"
	_entered.add_theme_font_size_override("font_size",13)
	var card:=PanelContainer.new()
	card.custom_minimum_size.x=344
	card.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#f1dfb2"),Color("#675338"),2,1,8,7))
	_tiles.add_child(card)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",10);card.add_child(row)
	var picture:=TextureRect.new();picture.texture=FIELD_ART["escort_intake"];picture.custom_minimum_size=Vector2(88,88)
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE;row.add_child(picture)
	var col:=VBoxContainer.new();col.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(col)
	col.add_child(_manifest_label("ПАРТИЯ СНАБЖЕНИЯ",15,Color("#3a301f")))
	col.add_child(_manifest_label("РАЗГРУЖЕНО: %d"%int(puzzle.target[0]),14,Color("#45633a")))
	var controls:=HBoxContainer.new();controls.add_theme_constant_override("separation",5);col.add_child(controls)
	for direction in [-1,0,1]:
		if direction==0:
			var count:=_manifest_label("УЧТЕНО: %d"%int(puzzle.values[0]),16,Color("#3a301f"));count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;controls.add_child(count)
			continue
		var button:=Button.new();button.text="−" if direction<0 else "+";button.custom_minimum_size=Vector2(34,31)
		VietnamTheme.apply_button(button,16);_paper_tile(button,false);button.pressed.connect(_change_escort_intake.bind(direction));controls.add_child(button)
	_status.text="A/D или −/+ — количество · ENTER — подпись" if note.is_empty() else note

func _command_escort_intake(action:String)->void:
	match action:
		"left","down":_change_escort_intake(-1)
		"right","up":_change_escort_intake(1)
		"confirm":
			if puzzle.values==puzzle.target:
				puzzle.solved=true;solved.emit()
			else:_refresh("КОЛИЧЕСТВО НЕ СОВПАЛО С РАЗГРУЗКОЙ")

# Actual civilian intake register. Every portrait is the same variant
# used in the mission and every source status comes from the host.
func _manifest_select(index:int,disposition:int)->void:
	if not visible or puzzle.kind!="rescue_manifest" or bool(puzzle.solved):return
	if index<0 or index>=puzzle.values.size() or disposition not in [0,1]:return
	cursor=index;puzzle.values[index]=disposition
	_refresh()

func _manifest_label(caption:String,font_size:int,color:Color)->Label:
	var label:=Label.new();label.text=caption
	label.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	return label

func _refresh_rescue_manifest(note:String="")->void:
	_instruction.text="Сверьте фактическое прибытие каждого человека и поставьте отметку."
	_reference.text="ПРИБЫЛИ %d ИЗ %d  ·  НЕ ВЕРНУЛИСЬ %d"%[puzzle.target.count(1),puzzle.target.size(),puzzle.target.count(0)]
	_reference.add_theme_font_size_override("font_size",17)
	_entered.text="ПОЛЕВАЯ КАРТОТЕКА  /  ИНДИВИДУАЛЬНЫЕ КАРТОЧКИ"
	_entered.add_theme_font_size_override("font_size",13)
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",6);grid.add_theme_constant_override("v_separation",5);_tiles.add_child(grid)
	for i in puzzle.target.size():
		var card:=PanelContainer.new()
		var color:=Color("#748050") if cursor==i else Color("#675338")
		card.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#f1dfb2"),color,2,1,7,5));grid.add_child(card)
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",7);card.add_child(row)
		var portrait:=TextureRect.new();portrait.texture=RESCUE_PORTRAITS[i%RESCUE_PORTRAITS.size()];portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;portrait.custom_minimum_size=Vector2(39,59);portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(portrait)
		var col:=VBoxContainer.new();col.add_theme_constant_override("separation",3);row.add_child(col)
		col.add_child(_manifest_label("ЭВАКУИРУЕМЫЙ №%02d"%(i+1),12,Color("#3a301f")))
		var returned:bool=int(puzzle.target[i])==1
		col.add_child(_manifest_label("ПРИБЫЛ К ПОСТУ" if returned else "НЕ ВЕРНУЛСЯ",12,Color("#45633a") if returned else Color("#84513b")))
		var stamps:=HBoxContainer.new();stamps.add_theme_constant_override("separation",3);col.add_child(stamps)
		for value in [1,0]:
			var button:=Button.new();button.text="ПРИНЯТ" if value==1 else "НЕ ПРИБ."
			button.custom_minimum_size=Vector2(66 if value==1 else 67,29)
			VietnamTheme.apply_button(button,11);_paper_tile(button,int(puzzle.values[i])==value)
			button.pressed.connect(_manifest_select.bind(i,value));stamps.add_child(button)
	_status.text=("УЧТЕНО %d/%d · A/D карточка · W принят / S не приб. · ENTER сдать"%[puzzle.values.size()-puzzle.values.count(-1),puzzle.values.size()]) if note.is_empty() else note

func _command_rescue_manifest(action:String)->void:
	match action:
		"left":cursor=posmod(cursor-1,puzzle.values.size());_refresh()
		"right":cursor=posmod(cursor+1,puzzle.values.size());_refresh()
		"up":_manifest_select(cursor,1)
		"down":_manifest_select(cursor,0)
		"confirm":
			if puzzle.values==puzzle.target:
				puzzle.solved=true;solved.emit()
			elif puzzle.values.has(-1):_refresh("НЕ ВСЕ ЛЮДИ УЧТЕНЫ · ПОСТАВЬТЕ ОТМЕТКИ")
			else:_refresh("ВЕДОМОСТЬ НЕ СОВПАЛА С ПРИБЫТИЕМ · ИСПРАВЬТЕ")

# Close-up of an actual native isometric game table with approved prop
# sprites. Read the clue, inspect the objects themselves, not glyphs.
const INSPECT_CLUES: Array[String]=[
	"Найдите закрытый журнал наблюдений в зелёном переплёте.",
	"Найдите тёмную архивную папку с листом наверху.",
	"Найдите светлый медицинский свёрток с зелёной стяжкой.",
	"Найдите полевую сумку с ручкой и двумя пряжками.",
	"Найдите предмет, который освещал стол ночью.",
	"Найдите эмалированную кружку с боковой ручкой.",
	"Найдите ведомость на планшете с зажимом.",
	"Найдите путевой лист с зелёной линией.",
	"Найдите раскрытый журнал с двумя страницами."
]
class FieldInspectionScene extends Control:
	signal hovered(index:int)
	signal picked(index:int)
	const TABLE:=preload("res://assets/missions/field_inspection_table.svg")
	const ITEMS: Array[Texture2D]=[
		preload("res://assets/missions/side_field_diary.svg"),
		preload("res://assets/missions/depot_archive_folio.svg"),
		preload("res://assets/missions/field_aid_roll.svg"),
		preload("res://assets/missions/field_supply_satchel.svg"),
		preload("res://assets/lobby/blue_oyster_proposal/hurricane_lamp.svg"),
		preload("res://assets/lobby/blue_oyster_proposal/enamel_mug.svg"),
		preload("res://assets/missions/warehouse_manifest.svg"),
		preload("res://assets/missions/breach_route_sheet.svg"),
		preload("res://assets/lobby/blue_oyster_proposal/names_ledger.svg")]
	const WIDTHS:=[70.,74.,63.,74.,40.,43.,73.,70.,76.]
	# Contact points lie on the TABLE's top, ordered by screen-space
	# depth; far and near props use the same isometric projection.
	const POINTS:=[Vector2(197,68),Vector2(274,105),Vector2(350,142),Vector2(108,110),Vector2(185,147),Vector2(260,184)]
	const DEPTH:=[0,1,3,2,4,5]
	var data:Dictionary={}
	var selected:=0
	var crops:Array[Rect2]=[]
	func _ready()->void:
		clip_contents=true
		for tex in ITEMS:
			var crop:=Rect2(tex.get_image().get_used_rect())
			crops.append(crop if crop.has_area() else Rect2(Vector2.ZERO,tex.get_size()))
		resized.connect(queue_redraw)
	func _table_rect()->Rect2:
		var aspect:=float(TABLE.get_height())/float(TABLE.get_width())
		var w:=minf(410.,minf(size.x-150.,(size.y-12.)/aspect))
		return Rect2(Vector2(4.+(size.x-150.-w)*.5,6.),Vector2(w,w*aspect))
	func _contact(index:int)->Vector2:
		var tr:=_table_rect()
		return tr.position+POINTS[index]*(tr.size.x/460.)
	func object_rect(index:int)->Rect2:
		var id:=int(data.items[index])
		var w:float=WIDTHS[id]*_table_rect().size.x/460.
		var h:=w*crops[id].size.y/crops[id].size.x
		return Rect2(_contact(index)-Vector2(w*.5,h*.78),Vector2(w,h))
	func item_at(point:Vector2)->int:
		for i in range(DEPTH.size()-1,-1,-1):
			var idx:int=DEPTH[i]
			if object_rect(idx).grow(4.).has_point(point):return idx
		return -1
	func _draw()->void:
		if data.is_empty() or crops.size()!=ITEMS.size():return
		draw_rect(Rect2(Vector2.ZERO,size),Color("#25291f"))
		draw_rect(Rect2(Vector2(2,2),size-Vector2(4,4)),Color("#80754b"),false,2.)
		var table:=_table_rect()
		draw_texture_rect(TABLE,table,false)
		for idx in DEPTH:
			var id:=int(data.items[idx])
			var rect:=object_rect(idx)
			var found:bool=id in data.values
			var contact:=_contact(idx)
			var diamond:=PackedVector2Array([contact-Vector2(rect.size.x*.53,0),contact-Vector2(0,rect.size.x*.24),contact+Vector2(rect.size.x*.53,0),contact+Vector2(0,rect.size.x*.24)])
			if found or idx==selected:
				draw_colored_polygon(diamond,Color(0.52,0.68,0.33,.68) if found else Color(0.94,0.78,0.37,.7))
				draw_polyline(PackedVector2Array([diamond[0],diamond[1],diamond[2],diamond[3],diamond[0]]),Color("#242d1f"),2.,true)
			draw_texture_rect_region(ITEMS[id],rect,crops[id])
			if found:
				var seal:=contact+Vector2(rect.size.x*.27,rect.size.x*.10)
				draw_circle(seal,7.5,Color("#253b24"))
				draw_circle(seal,6.0,Color("#9eb779"))
				draw_polyline(PackedVector2Array([seal+Vector2(-3,0),seal+Vector2(-1,2),seal+Vector2(3,-3)]),Color("#283c25"),1.8,true)
		# A separate loupe-like inspection window magnifies native sprite
		# detail without moving its tabletop hitbox or perspective.
		var side:=Rect2(size.x-140,17,126,size.y-32)
		draw_rect(side,Color("#4b5136"))
		draw_rect(side,Color("#ad985b"),false,2.)
		draw_string(VietnamTheme.FONT_BOLD,side.position+Vector2(10,24),"ОСМОТР",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#ead7a0"))
		var id:=int(data.items[selected])
		var maxsize:=Vector2(side.size.x-18,side.size.y-74)
		var factor:=minf(maxsize.x/crops[id].size.x,maxsize.y/crops[id].size.y)
		var view:=crops[id].size*factor
		draw_texture_rect_region(ITEMS[id],Rect2(side.position+Vector2(side.size.x*.5,side.size.y*.49)-view*.5,view),crops[id])
		var text:="ПРИНЯТО" if id in data.values else "К ВЫБОРУ"
		draw_string(VietnamTheme.FONT_BOLD,side.position+Vector2(10,side.size.y-14),text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#d3dfa0") if id in data.values else Color("#ead7a0"))
	func _gui_input(event:InputEvent)->void:
		if event is InputEventMouseMotion:
			var idx:=item_at(event.position)
			if idx>=0 and idx!=selected:hovered.emit(idx)
			accept_event()
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var idx:=item_at(event.position)
			if idx>=0:picked.emit(idx)
			accept_event()

func _update_inspect_text(note:String="")->void:
	var completed:bool=puzzle.values.count(-1)==0
	var found:int=puzzle.target.size()-puzzle.values.count(-1)
	_reference.text="МАТЕРИАЛЫ СОБРАНЫ" if completed else INSPECT_CLUES[int(puzzle.target[found])]
	_entered.text="НАЙДЕНО %d / %d"%[found,puzzle.target.size()]
	_confirm_button.text="ПОДТВЕРДИТЬ [ENTER]" if completed else "ОСМОТРЕТЬ [ENTER]"
	_status.text=("ENTER — передать материалы" if completed else "ЛКМ — предмет · W/A/S/D — выбор · ENTER — осмотр") if note.is_empty() else note

func _inspect_select(index:int)->void:
	cursor=clampi(index,0,5)
	if is_instance_valid(_inspect_graph):
		_inspect_graph.selected=cursor
		_inspect_graph.queue_redraw()

func _inspect_pick(index:int)->void:
	if not visible or puzzle.kind!="inspect" or bool(puzzle.solved):return
	_inspect_select(index)
	var slot:int=puzzle.values.find(-1)
	if slot<0:return
	var id:=int(puzzle.items[cursor])
	if id!=int(puzzle.target[slot]):
		_update_inspect_text("НЕ ТА ВЕЩЬ · ПРИСМОТРИТЕСЬ К ПОДСКАЗКЕ");return
	puzzle.values[slot]=id
	_update_inspect_text();_inspect_graph.queue_redraw()

func _refresh_inspect(note:String="")->void:
	_reference.add_theme_font_size_override("font_size",17)
	_entered.add_theme_font_size_override("font_size",16)
	var scene:=FieldInspectionScene.new()
	scene.custom_minimum_size=Vector2(560,300);scene.mouse_filter=Control.MOUSE_FILTER_STOP
	scene.data=puzzle;scene.selected=cursor
	scene.hovered.connect(_inspect_select);scene.picked.connect(_inspect_pick)
	_tiles.add_child(scene);_inspect_graph=scene
	_update_inspect_text(note)

func _command_inspect(action:String)->void:
	match action:
		"left":_inspect_select(maxi(0,cursor-1) if cursor%3>0 else cursor)
		"right":_inspect_select(mini(5,cursor+1) if cursor%3<2 else cursor)
		"up":_inspect_select(maxi(0,cursor-3) if cursor>=3 else cursor)
		"down":_inspect_select(mini(5,cursor+3) if cursor<3 else cursor)
		"confirm":
			if puzzle.values==puzzle.target:
				puzzle.solved=true;solved.emit();return
			_inspect_pick(cursor)

# Physical interaction with a fictional, dirt-stained paper record.
# It is not a pattern to copy: only brush travel over dirty locations
# removes the animated layers. Keyboard controls use the same local cells.
class ArchiveRestoreCanvas extends Control:
	signal brushed(index:int)
	const ART:=preload("res://assets/missions/depot_archive_folio.svg")
	var data:Dictionary={}
	var selected:=0
	var dragging:=false
	var brush:=Vector2(-100,-100)
	var previous:=Vector2.ZERO
	var use_mouse:=false
	func point_for(i:int)->Vector2:
		return Vector2(size.x*(.14+.24*float(i%4)),68.+float(floori(float(i)/4.))*48.)
	func _draw()->void:
		if data.is_empty():return
		var outline:=Color("#4a3825")
		var paper:=Color("#f0deb1")
		draw_rect(Rect2(Vector2(4,4),size-Vector2(8,8)),Color("#87633b"))
		var page:=PackedVector2Array([Vector2(8,5),Vector2(size.x-25,5),Vector2(size.x-6,23),Vector2(size.x-6,size.y-7),Vector2(8,size.y-7)])
		draw_colored_polygon(page,paper)
		draw_polyline(PackedVector2Array([page[0],page[1],page[2],page[3],page[4],page[0]]),outline,2.,true)
		draw_colored_polygon(PackedVector2Array([page[1],Vector2(size.x-25,23),page[2]]),Color("#cba979"))
		draw_texture_rect(ART,Rect2(Vector2(19,12),Vector2(37,26)),false)
		draw_string(VietnamTheme.FONT_BOLD,Vector2(65,30),"BL-68  /  АРХИВНАЯ ВЫПИСКА",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#6b5134"))
		draw_line(Vector2(20,40),Vector2(size.x-24,40),Color("#9a7951"),1.5,true)
		var lines:Array=data.record
		for row in 3:
			var y:=68.+48.*float(row)
			draw_rect(Rect2(19,y-17,size.x-38,35),Color("#d6bd8b"),false,1.)
			draw_string(VietnamTheme.FONT_BOLD,Vector2(26,y+5),str(lines[row]),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#4d4b30"))
			draw_line(Vector2(26,y+11),Vector2(size.x-29,y+11),Color("#b79c72"),1.,true)
		# Each patch has a stable jagged silhouette, lighter facets and
		# falling opacity/size as its actual stored dirt amount decreases.
		for i in data.values.size():
			var strength:=int(data.values[i])
			if strength<=0:continue
			var rng:=RandomNumberGenerator.new();rng.seed=int(data.grain)+i*917
			var centre:=point_for(i)
			var fraction:=float(strength)/3.
			var rx:=size.x*.137*(.48+.52*fraction)
			var ry:=19.*(.60+.40*fraction)
			var dirt:=PackedVector2Array()
			for k in 12:
				var a:=TAU*float(k)/12.
				var jitter:=rng.randf_range(.83,1.08)
				var edge:=centre+Vector2(cos(a)*rx,sin(a)*ry)*jitter
				edge.x=clampf(edge.x,19.,size.x-19.)
				dirt.append(edge)
			draw_colored_polygon(dirt,Color(0.28,0.22,0.14,.42+.58*fraction))
			for j in 4:
				var offset:=Vector2(rng.randf_range(-rx*.72,rx*.72),rng.randf_range(-ry*.65,ry*.65))
				offset.x=clampf(centre.x+offset.x,27.,size.x-27.)-centre.x
				var r:=rng.randf_range(3.,7.)*(.6+.4*fraction)
				draw_colored_polygon(PackedVector2Array([centre+offset+Vector2(-r,0),centre+offset+Vector2(0,-r*.55),centre+offset+Vector2(r,1),centre+offset+Vector2(0,r*.65)]),Color(0.48,0.36,0.22,.55*fraction))
		var at:=brush if use_mouse else point_for(selected)
		if Rect2(Vector2.ZERO,size).has_point(at):
			draw_arc(at,25.,0.,TAU,36,Color("#f7d68b"),2.,true)
			draw_arc(at,26.,0.,TAU,36,Color("#493c24"),1.,true)
			if not use_mouse:draw_line(at-Vector2(4,0),at+Vector2(4,0),Color("#493c24"),1.5,true)
	func _gui_input(event:InputEvent)->void:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			dragging=event.pressed;brush=event.position;previous=brush;use_mouse=true
			queue_redraw();accept_event()
		elif event is InputEventMouseMotion:
			brush=event.position;use_mouse=true
			if dragging and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
				var length:=previous.distance_to(brush)
				if length>=2.:
					var steps:=maxi(1,ceili(length/15.))
					for k in range(1,steps+1):
						var sample:=previous.lerp(brush,float(k)/float(steps))
						for i in data.values.size():
							if int(data.values[i])>0 and sample.distance_to(point_for(i))<30.:brushed.emit(i)
					previous=brush
			elif dragging:dragging=false
			queue_redraw();accept_event()

func _restore_remaining()->int:
	var remaining:=0
	for v in puzzle.values:remaining+=int(v)
	return remaining

func _update_restore_text(note:String="")->void:
	var remaining:=_restore_remaining()
	var pct:=roundi(100.*(1.-float(remaining)/float(puzzle.total)))
	_entered.text="ПРОЧИТАНО %d%%"%pct
	_status.text=("СТРАНИЦА ЧИТАЕМА · ENTER" if remaining==0 else "ЛКМ + движение · W/A/S/D — кисть · ПРОБЕЛ — очистить") if note.is_empty() else note

func _restore_brush(index:int)->void:
	if not visible or puzzle.kind!="restore" or bool(puzzle.solved) or index<0 or index>=puzzle.values.size():return
	if int(puzzle.values[index])>0:puzzle.values[index]=int(puzzle.values[index])-1
	_update_restore_text()
	if is_instance_valid(_restore_graph):_restore_graph.queue_redraw()

func _refresh_restore(note:String="")->void:
	_instruction.text="Смахните грязь с документа, чтобы прочесть запись."
	_reference.text="ВОССТАНОВЛЕНИЕ СТРАНИЦЫ"
	var graph:=ArchiveRestoreCanvas.new()
	graph.custom_minimum_size=Vector2(410,213)
	graph.mouse_filter=Control.MOUSE_FILTER_STOP
	graph.data=puzzle;graph.selected=cursor
	graph.brushed.connect(_restore_brush)
	_tiles.add_child(graph);_restore_graph=graph
	_update_restore_text(note)

func _command_restore(action:String)->void:
	match action:
		"left":cursor=maxi(0,cursor-1) if cursor%4>0 else cursor
		"right":cursor=mini(11,cursor+1) if cursor%4<3 else cursor
		"up":cursor=maxi(0,cursor-4) if cursor>=4 else cursor
		"down":cursor=mini(11,cursor+4) if cursor<8 else cursor
		"brush":_restore_brush(cursor)
		"confirm":
			if _restore_remaining()==0:
				puzzle.solved=true;solved.emit();return
			_update_restore_text("ОСТАЛИСЬ ЗАГРЯЗНЁННЫЕ ОБЛАСТИ · ПРОДОЛЖАЙТЕ");return
	if is_instance_valid(_restore_graph):
		_restore_graph.selected=cursor;_restore_graph.use_mouse=false;_restore_graph.queue_redraw()

# Audit is a deduction puzzle. The order is judged against the printed
# facts, not against a copyable reference pattern.
static func audit_rule_count(order:Array,rules:Array)->int:
	if order.size()!=4:return 0
	for i in 4:
		if order.count(i)!=1:return 0
	var count:=0
	for r in rules:
		var first:=order.find(int(r[1]))
		var second:=order.find(int(r[2]))
		if (second==first+1 if int(r[0])==1 else first<second):count+=1
	return count

func _audit_choose(i:int)->void:
	if not visible or puzzle.kind!="audit" or bool(puzzle.solved):return
	cursor=i
	if swap_anchor<0:
		swap_anchor=i
	else:
		var tmp:int=puzzle.values[swap_anchor]
		puzzle.values[swap_anchor]=puzzle.values[i];puzzle.values[i]=tmp
		swap_anchor=-1
	_refresh()

func _refresh_audit(note:String="")->void:
	_instruction.text="Восстановите порядок приёма четырёх записей."
	_reference.text="АРХИВНАЯ РЕВИЗИЯ"
	_reference.add_theme_font_size_override("font_size",19)
	_entered.text="ПАМЯТКА СЧЁТЧИКА · ЧИТАТЬ СВЕРХУ ВНИЗ"
	_entered.add_theme_font_size_override("font_size",12)
	var col:=VBoxContainer.new();col.custom_minimum_size=Vector2(385,0);col.add_theme_constant_override("separation",4);_tiles.add_child(col)
	var note_bg:=PanelContainer.new();note_bg.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#f0deb1"),Color("#8b7047"),1,0,9,5));col.add_child(note_bg)
	var facts:=VBoxContainer.new();facts.add_theme_constant_override("separation",2);note_bg.add_child(facts)
	for r in puzzle.rules:
		var clue:=Label.new();clue.text="%s %s %s"%[AUDIT_NAMES[int(r[1])],"СРАЗУ ПЕРЕД" if int(r[0])==1 else "РАНЬШЕ",AUDIT_NAMES[int(r[2])]]
		clue.add_theme_font_override("font",VietnamTheme.FONT_REGULAR);clue.add_theme_font_size_override("font_size",14);clue.add_theme_color_override("font_color",Color("#483421"));facts.add_child(clue)
	for i in 4:
		var line:=HBoxContainer.new();line.add_theme_constant_override("separation",6);col.add_child(line)
		var hour:=Label.new();hour.custom_minimum_size=Vector2(65,0);hour.text="%02d:00"%(7+i)
		hour.add_theme_font_override("font",VietnamTheme.FONT_BOLD);hour.add_theme_font_size_override("font_size",15);hour.add_theme_color_override("font_color",Color("#5e5132"));hour.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;line.add_child(hour)
		var card:=Button.new();card.custom_minimum_size=Vector2(300,35);card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;card.alignment=HORIZONTAL_ALIGNMENT_LEFT
		card.text=AUDIT_NAMES[int(puzzle.values[i])]
		card.icon=FOLIO_ART;card.expand_icon=true;card.add_theme_constant_override("icon_max_width",27)
		VietnamTheme.apply_button(card,14);_paper_tile(card,cursor==i,swap_anchor==i)
		card.pressed.connect(_audit_choose.bind(i));line.add_child(card)
	_status.text=("ЛКМ: две строки · W/S: выбор · A/D: перенести" if swap_anchor<0 else "ВЫБЕРИТЕ ВТОРУЮ СТРОКУ") if note.is_empty() else note

func _command_audit(action:String)->void:
	match action:
		"up","down":
			cursor=clampi(cursor+(1 if action=="down" else -1),0,3);swap_anchor=-1
		"left","right":
			var other:=clampi(cursor+(1 if action=="right" else -1),0,3)
			var tmp:int=puzzle.values[cursor]
			puzzle.values[cursor]=puzzle.values[other];puzzle.values[other]=tmp;cursor=other;swap_anchor=-1
		"confirm":
			var matches:=audit_rule_count(puzzle.values,puzzle.rules)
			if matches==puzzle.rules.size():
				puzzle.solved=true;solved.emit();return
			_refresh("УСЛОВИЙ ВЫПОЛНЕНО %d / %d · ИСПРАВЬТЕ ПОРЯДОК"%[matches,puzzle.rules.size()]);return
	_refresh()

func _choose_chronicle(i:int)->void:
	if not visible or puzzle.kind!="chronicle" or bool(puzzle.solved) or i<0 or i>=puzzle.source.size():return
	cursor=i
	var record:int=puzzle.source[i]
	var chosen:Array=puzzle.values
	if record in chosen:chosen.erase(record)
	else:chosen.append(record)
	_refresh()

func _refresh_chronicle(note:String="")->void:
	_instruction.text="Вложите найденные записи в порядке дат — от ранней к поздней."
	_reference.text="ДЕЛЬТА-9 · АРХИВ 1968"
	_reference.add_theme_font_size_override("font_size",19)
	_entered.text="ПРИНЯТО К ПОДШИВКЕ   %d / 3"%puzzle.values.size()
	_entered.add_theme_font_size_override("font_size",13)
	var col:=VBoxContainer.new()
	col.custom_minimum_size=Vector2(470,0);col.add_theme_constant_override("separation",5);_tiles.add_child(col)
	for i in puzzle.source.size():
		var id:int=puzzle.source[i]
		var entry:Array=CHRONICLE.ENTRIES[id]
		var rank:int=puzzle.values.find(id)
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",7);col.add_child(row)
		var number:=Label.new();number.custom_minimum_size=Vector2(36,0);number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		number.text="%02d"%(rank+1) if rank>=0 else "—"
		number.add_theme_font_override("font",VietnamTheme.FONT_BOLD);number.add_theme_font_size_override("font_size",21);number.add_theme_color_override("font_color",Color("#39502d") if rank>=0 else Color("#8c7654"));row.add_child(number)
		var card:=Button.new();card.custom_minimum_size=Vector2(410,70);card.size_flags_horizontal=Control.SIZE_EXPAND_FILL;card.alignment=HORIZONTAL_ALIGNMENT_LEFT
		card.text="%s  ·  %s\n%s"%[entry[1],entry[0],entry[2]]
		# Wrap within a known compact width instead of expanding past the viewport.
		card.icon=FOLIO_ART;card.expand_icon=true;card.add_theme_constant_override("icon_max_width",27)
		VietnamTheme.apply_button(card,13);_paper_tile(card,cursor==i,rank>=0)
		card.pressed.connect(_choose_chronicle.bind(i));row.add_child(card)
	_status.text="ЛКМ — подшить / снять · W/S — выбор · D — подшить / снять" if note.is_empty() else note

func _command_chronicle(action:String)->void:
	match action:
		"up","down":cursor=clampi(cursor+(1 if action=="down" else -1),0,puzzle.source.size()-1)
		"right","left":
			_choose_chronicle(cursor)
			return
		"confirm":
			if puzzle.values==puzzle.target and not puzzle.target.is_empty():
				puzzle.solved=true;solved.emit();return
			_refresh("НЕ ВСЕ ЗАПИСИ ПОДШИТЫ" if puzzle.values.size()<puzzle.source.size() else "НАРУШЕН ПОРЯДОК ДАТ · СНИМИТЕ И ПОДШЕЙТЕ ЗАНОВО")
			return
	_refresh()

func _choose_sort_tile(i:int)->void:
	cursor=i
	if swap_anchor<0:
		swap_anchor=i
	else:
		var old:int=puzzle.values[swap_anchor]
		puzzle.values[swap_anchor]=puzzle.values[i]
		puzzle.values[i]=old
		swap_anchor=-1
	_refresh()

func command(action:String)->void:
	if not visible or puzzle.is_empty():return
	if bool(puzzle.get("solved",false)):
		if action=="confirm":solved.emit()
		return
	if puzzle.kind=="chronicle":
		_command_chronicle(action)
		return
	if puzzle.kind=="search_bearings":
		_command_search_bearings(action)
		return
	if puzzle.kind=="survey_chart":
		_command_survey_chart(action)
		return
	if puzzle.kind=="search_inventory":
		if action=="confirm" and SEARCH_RECORD.receipt_valid(puzzle.target,puzzle.target.size()):
			puzzle.values=puzzle.target.duplicate();puzzle.solved=true;solved.emit()
		return
	if puzzle.kind=="sov_power_receipt":
		if action=="confirm" and puzzle.target==[0,1]:
			puzzle.values=puzzle.target.duplicate();puzzle.solved=true;solved.emit()
		return
	if puzzle.kind=="dispatch_receipts":
		if action=="confirm" and puzzle.target==[0,1,2]:
			puzzle.values=puzzle.target.duplicate();puzzle.solved=true;solved.emit()
		return
	if puzzle.kind=="escort_route_chart":
		_command_escort_route_chart(action)
		return
	if puzzle.kind=="escort_intake":
		_command_escort_intake(action)
		return
	if puzzle.kind=="rescue_manifest":
		_command_rescue_manifest(action)
		return
	if puzzle.kind=="inspect":
		_command_inspect(action)
		return
	if puzzle.kind=="restore":
		_command_restore(action)
		return
	if puzzle.kind=="audit":
		_command_audit(action)
		return
	if puzzle.kind=="stamps":
		_command_stamps(action)
		return
	if puzzle.kind=="pack":
		_command_pack(action)
		return
	if puzzle.kind=="timing":
		_command_timing(action)
		return
	if puzzle.kind=="path":
		_command_path(action)
		return
	if puzzle.kind=="lines":
		_command_lines(action)
		return
	if puzzle.kind=="shape":
		_command_shape(action)
		return
	if puzzle.kind=="arcade":
		_command_arcade(action)
		return
	if puzzle.kind=="digits":
		_command_digits(action)
		return
	if puzzle.kind=="grid":
		_command_grid(action)
		return
	if puzzle.kind=="echo":
		_command_echo(action)
		return
	var rotate:bool=puzzle.kind=="rotate"
	var sorting:bool=puzzle.kind=="sort"
	var slots:int=puzzle.values.size() if sorting or rotate else (3 if puzzle.kind in ["ledger","roster","map"] else 4)
	if action=="left":cursor=posmod(cursor-1,slots)
	elif action=="right":cursor=posmod(cursor+1,slots)
	elif sorting and action in ["up","down"]:
		var other:=clampi(cursor+(1 if action=="up" else -1),0,slots-1)
		var old:int=puzzle.values[cursor]
		puzzle.values[cursor]=puzzle.values[other]
		puzzle.values[other]=old;cursor=other
	elif rotate and action in ["up","down"]:
		puzzle.values[cursor]=posmod(int(puzzle.values[cursor])+(1 if action=="up" else -1),4)
	elif action=="confirm":
		if not rotate and not sorting:
			for i in puzzle.values.size():
				if int(puzzle.values[i])<0:
					if int(puzzle.target[i])!=cursor:
						_refresh("НЕ СОВПАЛО · ПОПРОБУЙТЕ СНОВА")
						return
					puzzle.values[i]=cursor
					break
		if puzzle.values==puzzle.target:
			puzzle.solved=true
			solved.emit()
			return
		elif rotate or sorting:
			_refresh("ПРОВЕРЬТЕ ПОРЯДОК ПЛИТОК")
			return
	_refresh()

func _input(event:InputEvent)->void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:return
	var key:int=int(event.physical_keycode) if event.physical_keycode!=0 else int(event.keycode)
	match key:
		KEY_ESCAPE,KEY_E:leave_requested.emit()
		KEY_A,KEY_LEFT:command("left")
		KEY_D,KEY_RIGHT:command("right")
		KEY_W,KEY_UP:command("up")
		KEY_S,KEY_DOWN:command("down")
		KEY_ENTER:command("confirm")
		KEY_SPACE:command("brush" if puzzle.get("kind")=="restore" else "confirm")
	get_viewport().set_input_as_handled()
