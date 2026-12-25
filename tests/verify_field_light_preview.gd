extends Node
## Regression for the field-catalogue card only; never launches an operation.
var errors:Array[String]=[]

func check(condition:bool, exc:String)->void:
	if not condition:errors.append(exc)

func _ready()->void:
	var card:Control=preload("res://ui/stratagem_preview.gd").new()
	add_child(card);card.size=Vector2(300,170)
	card.call("select_item","flare")
	var stage:TextureRect=card.get("_field_light") as TextureRect
	if stage==null:
		push_error("Missing field card");get_tree().quit(1);return
	check(stage.size==Vector2(300,142),"minimum-size layout")
	check(stage.mouse_filter==Control.MOUSE_FILTER_IGNORE,"input interception")
	check(card.is_processing(),"visible card timer")
	var labels:Dictionary={}
	for moment:float in [.0,.90,2.1,4.40]:
		stage.call("show_moment",moment)
		var got:float=stage.material.get_shader_parameter("story_time")
		check(absf(got-moment)<.002,"phase not delivered")
		labels[stage.call("moment_label",moment)]=true
	check(labels.size()==4,"four distinct legible states")
	stage.call("show_moment",4.9)
	check(absf(float(stage.material.get_shader_parameter("story_time"))-.1)<.002,"cycle wrap")
	card.call("select_item","resupply")
	await get_tree().process_frame
	check(card.get("_field_light")==null,"another catalogue entry retained the flare")
	card.call("select_item","flare");card.hide()
	await get_tree().process_frame
	check(card.get("_field_light")==null and not card.is_processing(),"hidden drawer still active")
	card.show();await get_tree().process_frame
	check(card.get("_field_light")!=null,"reopen did not restore the card")
	card.call("select_item","");await get_tree().process_frame
	check(card.get("_field_light")==null and not card.is_processing(),"clear selection")
	card.queue_free();await get_tree().process_frame
	if errors.is_empty():print("PASS: field preview size, four distinct phases, wrap, change item, hide/reopen/clear.")
	else:
		for exc in errors:push_error(exc)
	get_tree().quit(0 if errors.is_empty() else 1)
