extends Node2D
func _ready()->void:
	var water:=load("res://assets/missions/terrain/river_water.png") as Texture2D
	var img:=water.get_image()
	for y in range(0,img.get_height(),4):
		for x in range(0,img.get_width(),4):
			var c:=img.get_pixel(x,y)
			if c.a<.99 or c.r+c.g+c.b<.21:
				push_error("Transparent or black water seam at %d,%d"%[x,y]);get_tree().quit(1);return
	for path in ["lily","lily_flower","reeds"]:
		if not ResourceLoader.exists("res://assets/missions/foliage/"+path+".svg"):
			push_error("Missing independent shoreline artwork "+path);get_tree().quit(1);return
	print("PASS: fully opaque seam-free water and all independent shoreline vectors")
	get_tree().quit(0)
