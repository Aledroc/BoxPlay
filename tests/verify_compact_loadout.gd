extends Node

const SCENE = preload("res://ui/loadout_screen.tscn")
var failures := 0

func _ready() -> void:
	call_deferred("run")

func frames() -> void:
	for i in 12:
		await get_tree().process_frame

func check(ok: bool, label: String) -> void:
	print("COMPACT_LOADOUT ", label, " = ", ok)
	if not ok:
		failures += 1

func run() -> void:
	for dims in [Vector2i(800,600), Vector2i(1067,600), Vector2i(1280,720),Vector2i(1920,1080)]:
		var vp := SubViewport.new()
		vp.size = dims
		add_child(vp)
		var screen := SCENE.instantiate() as LoadoutScreen
		vp.add_child(screen)
		screen.open_camp_loadout({1: {"name":"БЕРЁЗА","ready":false}},1)
		await frames()
		var rect := screen._content.get_global_rect()
		var bounds := Rect2(Vector2.ZERO, Vector2(dims)).grow(1)
		check(bounds.encloses(rect) and rect.get_center().distance_to(Vector2(dims)*.5)<2, "%s board centered %s" % [dims,rect])
		check(dims.x<1000 or (rect.size.x<=dims.x*.91 and rect.size.y<=dims.y*.93), "%s visible margin" % dims)
		var card:Dictionary=screen._cards[0]
		var caption:Label=card.weapons[0].sub
		check(caption.get_theme_font_size("font_size")*caption.get_global_transform().get_scale().y>=9.0, "%s readable captions" % dims)
		for kind in ["weapon","stratagem"]:
			if kind=="weapon":screen._open_weapon(0)
			else:screen._open_stratagem(0)
			await frames()
			var drawer:=screen._drawer.get_global_rect()
			var pick:=screen._drawer_pick.get_global_rect()
			check(bounds.encloses(drawer) and bounds.encloses(pick), "%s %s drawer %s select %s" % [dims,kind,drawer,pick])
			screen._drawer.hide()
		for tile in screen._cards[0].stratagems:
			var label: Label=tile.sub
			check(tile.button.get_global_rect().grow(1).encloses(label.get_global_rect()), "%s combo inside slot" % dims)
		vp.queue_free()
		await frames()
	print("COMPACT_LOADOUT_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
