extends RefCounted
## Drive the real canvas input handler with a continuous held-mouse stroke.
static func swipe_row(panel:Control,row:int)->void:
	var graph:Control=panel._restore_graph
	var from:Vector2=graph.point_for(row*4)-Vector2(25,0)
	var to:Vector2=graph.point_for(row*4+3)+Vector2(25,0)
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=from
	graph._gui_input(press)
	for k in range(1,13):
		var motion:=InputEventMouseMotion.new()
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT;motion.position=from.lerp(to,float(k)/12.)
		graph._gui_input(motion)
	var release:=InputEventMouseButton.new()
	release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;release.position=to
	graph._gui_input(release)

static func partial(panel:Control,mouse:=false)->bool:
	if panel.puzzle.kind!="restore":return false
	var before:int=panel._restore_remaining()
	if mouse:swipe_row(panel,0)
	else:panel.command("brush")
	var remaining:int=panel._restore_remaining()
	return remaining>0 and remaining<before

static func solve(panel:Control,mouse:=false)->bool:
	if panel.puzzle.kind!="restore":return false
	if mouse:
		for row in 3:
			for pass_index in 3:swipe_row(panel,row)
	else:
		for i in 12:
			while floori(float(panel.cursor)/4.)<floori(float(i)/4.):panel.command("down")
			while floori(float(panel.cursor)/4.)>floori(float(i)/4.):panel.command("up")
			while panel.cursor%4<i%4:panel.command("right")
			while panel.cursor%4>i%4:panel.command("left")
			while int(panel.puzzle.values[i])>0:
				panel.command("brush")
	if panel._restore_remaining()!=0:return false
	panel.command("confirm")
	return bool(panel.puzzle.solved) and not panel.visible

static func open_e(world:MissionWorld)->bool:
	var event:=InputEventKey.new();event.keycode=KEY_E;event.pressed=true
	world._input(event)
	return is_instance_valid(world._field_terminal) and world._field_terminal.visible
