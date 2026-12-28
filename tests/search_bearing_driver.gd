extends RefCounted
## Independent solve from the printed coarse offsets, not hidden target.
static func answer(raw:Array,i:int)->int:
	var x:=int(raw[i*2])-128;var y:=int(raw[i*2+1])-128
	var angle:=posmod(roundi(rad_to_deg(atan2(float(x),-float(y)))/45.),8)
	var direction:=8 if x==0 and y==0 else angle
	var distance:=roundi(sqrt(float(x*x+y*y))*100.)
	return direction*5+mini(4,floori(float(distance)/150.))
static func mark(panel:Control,i:int,mouse:=false)->bool:
	var v:=answer(panel.puzzle.source,i)
	var dir:=int(v/5);var band:=v%5
	if mouse:
		var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true
		event.position=panel._bearing_dial.direction_point(dir)
		panel._bearing_dial._gui_input(event)
	else:panel._bearing_direction(dir)
	panel._bearing_band(band)
	panel.command("confirm")
	return int(panel.puzzle.values[i])==v
static func solve(panel:Control)->bool:
	for i in panel.puzzle.values.size():
		if int(panel.puzzle.values[i])<0 and not mark(panel,i):return false
	if not panel.visible:return false
	panel.command("confirm")
	return not panel.visible
