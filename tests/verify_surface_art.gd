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
	for seed in [777,103,431]:
		for prop in MissionGenerator.generate(seed,1).get("props",[]):
			if str(prop.get("kind",""))=="bush" and absf(float(prop.get("rot",0.0)))>.16:
				push_error("Isometric bush generated upside down");get_tree().quit(1);return
	for type in ["grass_tuft.svg","approved_fern.png","approved_bush.png","approved_bamboo.png","approved_palm.png","approved_stone.png","approved_log.png","approved_hut.png","approved_bridge.png"]:
		if not ResourceLoader.exists("res://assets/missions/foliage/"+type):
			push_error("Missing high density foliage "+type);get_tree().quit(1);return
	print("PASS: fully opaque seam-free water, independent shore/foliage vectors, upright seeded bushes")
	get_tree().quit(0)
