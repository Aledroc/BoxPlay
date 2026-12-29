extends CanvasLayer
## Local notifications only. Non-modal, queued by actual earned unlocks or
## successful modification purchases; never shown for simply browsing gear.
var queue:Array[Dictionary]=[]
var _card:PanelContainer
var _header:Label
var _body:Label
var _time:=0.
var _current:Dictionary={}
var _last_rank:=1

func _ready()->void:
	layer=112
	process_mode=Node.PROCESS_MODE_ALWAYS
	var root:=Control.new()
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card=PanelContainer.new()
	_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size=Vector2(340,0)
	root.add_child(_card)
	_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_card.offset_left=-354.;_card.offset_right=-14.;_card.offset_top=76.;_card.offset_bottom=76.
	_card.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#202b20"),Color("#c5ae76"),2,3,14,10))
	var v:=VBoxContainer.new()
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE;v.add_theme_constant_override("separation",7);_card.add_child(v)
	_header=Label.new();_header.mouse_filter=Control.MOUSE_FILTER_IGNORE
	VietnamTheme.apply_label(_header,true);_header.add_theme_font_size_override("font_size",19)
	_header.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;v.add_child(_header)
	_body=Label.new();_body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	VietnamTheme.apply_label(_body);_body.add_theme_font_size_override("font_size",14)
	_body.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;v.add_child(_body)
	_card.hide();set_process(false)
	var sd:=get_node_or_null("/root/SaveData")
	if sd:
		_last_rank=sd.get_rank()
		sd.rank_updated.connect(_on_rank)
		sd.modification_acquired.connect(_on_modification)

func _on_rank(rank:int,_xp:int,unlocks:Array)->void:
	var old:=_last_rank
	_last_rank=rank
	if unlocks.is_empty():
		if rank>old:_append("ПОВЫШЕНИЕ · РАНГ %02d"%rank,ProgressionData.get_rank_title(rank))
		return
	var grouped:Dictionary={}
	for u in unlocks:
		if not u is Dictionary:continue
		var r:=int(u.get("rank",rank))
		if not grouped.has(r):grouped[r]=[]
		grouped[r].append("%s · %s"%[str(u.get("kind","СНАРЯЖЕНИЕ")),str(u.get("name",u.get("id","")))])
	for r in grouped:
		var lines:Array=grouped[r]
		for i in range(0,lines.size(),3):
			var part:=lines.slice(i,i+3)
			_append("ОТКРЫТО · РАНГ %02d"%int(r),"\n".join(part))

func _on_modification(item:String,modification:String,level:int)->void:
	_append("МОДИФИКАЦИЯ ОТКРЫТА","%s · УР. %d\n%s"%[item,level,modification])

func _append(title:String,body:String)->void:
	queue.append({"title":title,"body":body})
	if _current.is_empty():_next()

func _next()->void:
	if queue.is_empty():
		_current={};_card.hide();set_process(false);return
	_current=queue.pop_front();_header.text=str(_current.title);_body.text=str(_current.body)
	_card.size=Vector2(340.,48.+20.*float(_body.text.count("\n")+1))
	_card.show();_time=4.5;_card.modulate.a=1.;set_process(true)
	_fit_card.call_deferred()

func _fit_card()->void:
	if _current.is_empty():return
	_card.size=Vector2(340.,maxf(48.+20.*float(_body.text.count("\n")+1),_card.get_combined_minimum_size().y))

func _process(delta:float)->void:
	_time=maxf(0.,_time-delta)
	_card.modulate.a=minf(1.,_time/.3)
	if _time<=0.:_next()
