extends Node2D

const OUTPUT_PATH := "C:/Users/Aledroc/.gemini/antigravity/brain/65bff936-28d5-4e79-951c-47063b7bdbcf/map_preview_v15.png"

var _frames: int = 0


func _ready() -> void:
	var plan: Dictionary = MissionGenerator.generate(777, 1)
	var room := MissionStripRoom.new()
	room.configure_from_plan(plan)
	add_child(room)

	var target := Vector2(2400.0, 2400.0)
	var ponds: Array = plan.get("ponds", [])
	if not ponds.is_empty():
		target = ponds[0].get("pos", target)

	var cam := Camera2D.new()
	cam.position = target
	cam.zoom = Vector2(0.75, 0.75)
	cam.enabled = true
	add_child(cam)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 12:
		var img := get_viewport().get_texture().get_image()
		if img != null:
			var err := img.save_png(OUTPUT_PATH)
			print("PREVIEW_SAVED err=%d size=%dx%d path=%s" % [err, img.get_width(), img.get_height(), OUTPUT_PATH])
		else:
			push_error("PREVIEW_FAILED: viewport image is null")
		get_tree().quit(0)
