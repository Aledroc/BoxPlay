extends Node2D
const F=preload("res://assets/stratagems/visuals/field_art.gd")
var failures:=0
func ck(ok:bool,msg:String)->void:
	print("R223_ART ",msg," ok=",ok)
	if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
	var beacon:=StratagemController.BeaconVisual.new()
	beacon.delivery_id="barricade_sandbags";beacon.origin=Vector2(190,190);beacon.destination=beacon.origin
	beacon.flight_duration=.35;beacon.time_elapsed=.4;beacon.remaining=.01
	add_child(beacon);beacon.set_process(false)
	var wall:=TurretBase.new();wall.position=Vector2(390,190);add_child(wall)
	wall.setup("barricade_sandbags");wall.set_physics_process(false)
	var preview:=StratagemPreview.new();add_child(preview);preview.size=Vector2(320,180);preview.select_item("barricade_sandbags")
	await get_tree().process_frame
	var texture:Texture2D=F.WALL
	var rect:=F.barricade_rect()
	var dimensions_ok:=is_equal_approx(rect.size.aspect(),texture.get_size().aspect())
	var stable:=true
	for i in 121:
		var u:=float(i)/120.
		var r:=F.barricade_rect(F.barricade_drop_offset(u))
		stable=stable and r.size==rect.size and is_equal_approx(r.size.aspect(),texture.get_size().aspect())
	ck(dimensions_ok and stable and F.barricade_drop_offset(0.)==Vector2.ZERO and F.barricade_rect(F.barricade_drop_offset(0.))==rect,"121 flight samples preserve proportions and settle to exact deployed anchor")
	ck(beacon.payload==wall._barricade_art and beacon.payload==texture and texture.get_size()==Vector2(456,224),"actual beacon and deployed wall share original native aspect asset")
	var shape:=wall.get_node("CollisionShape2D").shape as RectangleShape2D
	ck(shape.size==Vector2(110,26) and rect.end.y==17. and is_equal_approx(F.barricade_rect(Vector2.ZERO,137./114.).size.aspect(),texture.get_size().aspect()),"unchanged gameplay footprint and uniform preview scale")
	preview.elapsed=2.1;preview.queue_redraw()
	await get_tree().process_frame
	preview.elapsed=2.7;preview.queue_redraw()
	await get_tree().process_frame
	ck(preview.item_id=="barricade_sandbags" and F.cargo_texture(preview.item_id)==texture,"the existing animated catalogue selects same wall")
	print("R223_ART_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
