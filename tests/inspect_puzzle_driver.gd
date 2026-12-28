extends RefCounted
## Use the same scene hitboxes and actual input handlers as the player.
static func choose(panel:Control,index:int,mouse:=false)->bool:
	if panel.puzzle.kind!="inspect" or index<0 or index>=6:return false
	if mouse:
		var graph:Control=panel._inspect_graph
		var rect:Rect2=graph.object_rect(index)
		var point:=rect.get_center()
		if graph.item_at(point)!=index:
			point=Vector2.INF
			for x in [.35,.5,.65]:
				for y in [.35,.5,.65]:
					var candidate:=rect.position+rect.size*Vector2(x,y)
					if graph.item_at(candidate)==index:point=candidate;break
				if point.is_finite():break
			if not point.is_finite():return false
		var motion:=InputEventMouseMotion.new();motion.position=point
		graph._gui_input(motion)
		if panel.cursor!=index:return false
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true;click.position=point
		graph._gui_input(click)
	else:
		while floori(float(panel.cursor)/3.)<floori(float(index)/3.):panel.command("down")
		while floori(float(panel.cursor)/3.)>floori(float(index)/3.):panel.command("up")
		while panel.cursor%3<index%3:panel.command("right")
		while panel.cursor%3>index%3:panel.command("left")
		panel.command("confirm")
	return panel.cursor==index

static func partial(panel:Control,mouse:=false)->bool:
	if panel.puzzle.kind!="inspect":return false
	var slot:int=panel.puzzle.values.find(-1)
	var before:Array=panel.puzzle.values.duplicate()
	var wrong:=-1
	for i in 6:
		if panel.puzzle.items[i]!=panel.puzzle.target[slot]:wrong=i;break
	if wrong<0 or not choose(panel,wrong,mouse) or panel.puzzle.values!=before:return false
	var good:int=panel.puzzle.items.find(panel.puzzle.target[slot])
	if not choose(panel,good,mouse):return false
	return panel.puzzle.values[slot]==panel.puzzle.target[slot] and panel.visible

static func solve(panel:Control,mouse:=false)->bool:
	if panel.puzzle.kind!="inspect":return false
	for i in panel.puzzle.target.size():
		if panel.puzzle.values[i]==panel.puzzle.target[i]:continue
		if not choose(panel,panel.puzzle.items.find(panel.puzzle.target[i]),mouse):return false
	if panel.puzzle.values!=panel.puzzle.target:return false
	panel.command("confirm")
	return bool(panel.puzzle.solved) and not panel.visible

static func open_e(world:MissionWorld)->bool:
	var event:=InputEventKey.new();event.keycode=KEY_E;event.pressed=true
	world._input(event)
	return is_instance_valid(world._field_terminal) and world._field_terminal.visible
