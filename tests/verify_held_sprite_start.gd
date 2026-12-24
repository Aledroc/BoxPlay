extends Node2D
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func small_item(p:PlayerEntity,kind:String)->void:
	var s:=p.visual_root._weapon_sprite as Sprite2D
	if not s or not s.texture:
		check(false,kind+" missing held artwork");return
	var actual_width:=float(s.texture.get_width())*absf(s.scale.x)
	check(actual_width<=35.01 and actual_width>=7.,kind+" visible size is character-scale, not raw texture")
	check(s.physics_interpolation_mode==Node.PHYSICS_INTERPOLATION_MODE_OFF,kind+" discrete visual transform not interpolated from identity")
func _ready()->void:
	var actors:Array[PlayerEntity]=[]
	for sid in ["boxhead","boykisser","bambo","bond","gijoe","chief","deadpool"]:
		var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity;p.skin_id=sid;p.use_mouse_aim=false;add_child(p);p.set_physics_process(false)
		actors.append(p)
		# Before the first process or render tick the visual must already be
		# initialized at hand-sized scale.
		var initialized:=p.visual_root._weapon_sprite as Sprite2D
		check(not initialized.visible and initialized.scale.x<=.01 and initialized.physics_interpolation_mode==Node.PHYSICS_INTERPOLATION_MODE_OFF,sid+" initial hidden transform initialized safely")
		# Parent equipment is selected after child _ready; synchronize the actual
		# first equipped frame before it may be shown by the renderer.
		p.visual_root._sync_visuals(0.)
		small_item(p,sid+" first visible")
	await get_tree().process_frame
	await get_tree().process_frame
	for p in actors:
		small_item(p,p.skin_id+" first process")
		var weapon:=p.equip_weapon_by_id("m16a1");p.select_weapon_index(p.weapons.find(weapon))
		p.visual_root._sync_visuals(0.)
		small_item(p,p.skin_id+" changed texture")
		p.stratagem_throw_timer=.2;p.visual_root._sync_visuals(0.)
		check(not p.visual_root._weapon_sprite.visible,p.skin_id+" hidden while throwing")
		p.stratagem_throw_timer=0.;p.visual_root._sync_visuals(0.)
		small_item(p,p.skin_id+" reveal")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: actual first-ready held texture, all sprite scales, discrete skin/weapon switch, hide and reveal, no identity-scale interpolation")
	get_tree().quit(0 if failures.is_empty() else 1)
