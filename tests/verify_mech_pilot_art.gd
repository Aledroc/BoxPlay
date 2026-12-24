extends Node2D
func _ready()->void:
	var mech:=FurryMech.new();add_child(mech);mech.set_physics_process(false)
	for tex in [FurryMech.HULL_ART,FurryMech.FOREGROUND_ART]:
		var img:Image=tex.get_image()
		if not img or img.get_pixel(0,0).a>.1:
			push_error("Mech texture must be real transparent artwork, not a square");get_tree().quit(1);return
	var observed:Dictionary={}
	for skin in ["boykisser","boxhead","swat","gordon"]:
		var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
		p.skin_id=skin;add_child(p);p.set_physics_process(false)
		if not mech.enter(p) or mech.get_pilot_skin_id()!=skin:
			push_error("Pilot skin did not follow actual driver: "+skin);get_tree().quit(1);return
		var head:=mech._get_pilot_texture() as AtlasTexture
		var torso:=mech._get_pilot_part("torso") as AtlasTexture
		if not head or not torso or not head.atlas.resource_path.ends_with(skin+".png") or observed.has(head.atlas.resource_path):
			push_error("Missing independent true driver art: "+skin);get_tree().quit(1);return
		observed[head.atlas.resource_path]=true
		mech.exit();p.queue_free()
	if mech._get_pilot_texture()!=null:
		push_error("Empty cockpit shows a baked pilot");get_tree().quit(1);return
	print("PASS: empty cockpit and four real driver skins, separate actual head and torso textures")
	get_tree().quit(0)
