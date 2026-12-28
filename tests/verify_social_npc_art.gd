extends Node2D
## Visual sheet rendered by Godot from exactly the imported in-game rigs.
## All eight octants are checked; four representative views are displayed.
const NPC_RIG:=preload("res://world/rooms/blue_oyster_npc_rig.gd")
const HERO_RIG:=preload("res://assets/characters/hero_reference_rig.gd")
const IDS:=["oyster_counter","oyster_ripple","oyster_filing","oyster_seam","camp_ember","camp_signal","camp_store"]
const NAMES:=["СЧЁТЧИК","РЯБЬ","КАРТОТЕКА","ШОВ","УГОЛЁК","ФАРА","КЛЁПКА"]
const VIEWS:=[2,1,0,6]
var errors:=0
var bg:Node2D
var sheet_size:=Vector2.ZERO
var card_size:=Vector2.ZERO
func _ready()->void:run.call_deferred()
func card(i:int,j:int)->Rect2:
	return Rect2(Vector2(8.+i*card_size.x,32.+j*card_size.y),card_size-Vector2(4,4))
func draw_sheet()->void:
	bg.draw_rect(Rect2(Vector2.ZERO,sheet_size),Color("#252c20"))
	var font:=VietnamTheme.FONT_BOLD
	bg.draw_string(font,Vector2(12,23),"BLACK LOTUS  /  НАТИВНЫЕ NPC",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("#e4c78b"))
	for i in 8:
		for j in 4:
			var box:=card(i,j)
			bg.draw_rect(box,Color("#343c2c"));bg.draw_rect(box,Color("#68674e"),false,1.3)
			bg.draw_line(box.position+Vector2(4,box.size.y-18),box.end-Vector2(4,18),Color("#5a5945"),1.0)
			var tags:=["СПЕРЕДИ","ТРИ ЧЕТВЕРТИ","ПРОФИЛЬ","СЗАДИ"]
			var label:String="ЭТАЛОН" if i==0 else NAMES[i-1]
			var txt:String=label if j==0 else tags[j]
			var w:=font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
			bg.draw_string(font,Vector2(box.position.x+(box.size.x-w)*.5,box.end.y-5),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#dbca9f"))
func art_bounds(rig:Node2D)->Rect2:
	var bounds:=Rect2()
	var first:=true
	for item in rig.illustration_sprites():
		var spr:=item as Sprite2D
		if not spr.visible or not spr.texture:continue
		var img:=spr.texture.get_image()
		if not img or img.is_empty():continue
		if img.is_compressed():img.decompress()
		var used:=img.get_used_rect()
		if img.get_size()!=Vector2i(spr.texture.get_size()) or used.size==Vector2i.ZERO:continue
		var local:=Rect2(spr.get_rect().position+Vector2(used.position),Vector2(used.size))
		var corners:=[local.position,Vector2(local.end.x,local.position.y),local.end,Vector2(local.position.x,local.end.y)]
		for point in corners:
			var p:=rig.to_local(spr.to_global(point))
			if first:bounds=Rect2(p,Vector2.ZERO);first=false
			else:bounds=bounds.expand(p)
	return bounds
func run()->void:
	sheet_size=get_viewport_rect().size
	card_size=Vector2((sheet_size.x-12.)/8.,(sheet_size.y-36.)/4.)
	bg=Node2D.new();bg.z_index=-100;add_child(bg);bg.draw.connect(draw_sheet)
	for id in IDS:
		var probe:=NPC_RIG.new();add_child(probe)
		if not probe.configure_social(id):errors+=1;continue
		for d in 8:
			probe.update_pose(d,Vector2.from_angle(float(d)*PI/4.),Vector2.ZERO,false,false,.035,Color.WHITE)
			if probe.part_count()!=15:errors+=1
			for name in probe._parts:
				var p:Sprite2D=probe._parts[name]
				var tex:=p.texture as AtlasTexture
				if not tex or not Rect2(Vector2.ZERO,tex.atlas.get_size()).encloses(tex.region):errors+=1
				if not p.scale.is_equal_approx(Vector2.ONE/probe._art_density):errors+=1
		probe.queue_free()
	for i in 8:
		for j in 4:
			var rig:Node2D=HERO_RIG.new() if i==0 else NPC_RIG.new()
			add_child(rig)
			if i==0:
				if not rig.configure("bambo",Vector2.ONE,Vector2.ZERO):errors+=1
			else:
				if not rig.configure_social(IDS[i-1]):errors+=1
			var d:int=VIEWS[j]
			rig.update_pose(d,Vector2.from_angle(float(d)*PI/4.),Vector2.ZERO,false,false,.035,Color.WHITE)
			if i>0:rig.fix_elbow_layers()
			var bounds:=art_bounds(rig)
			var box:=card(i,j)
			var common_scale:=2.60
			var fit:=minf(common_scale,minf((box.size.x-12.)/maxf(bounds.size.x,1.),(box.size.y-26.)/maxf(bounds.size.y,1.)))
			rig.scale=Vector2.ONE*fit
			rig.position=Vector2(box.get_center().x,box.end.y-21.)-Vector2(bounds.get_center().x,bounds.end.y)*fit
	for i in 8:await get_tree().process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-npc-art/sheet.png")
	print("SOCIAL_ART all_7_octants failures=",errors)
	get_tree().quit(0 if errors==0 else 1)
