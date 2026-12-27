extends Node
## Render the actual selection modal and check three representative body shapes.
func frames(n:int=6)->void:
	for i in n:await get_tree().process_frame
func _ready()->void:_run.call_deferred()
func _run()->void:
	var vp:=SubViewport.new();vp.size=Vector2i(800,600);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp)
	var lobby:=load("res://world/lobby_world.tscn").instantiate() as LobbyWorld;vp.add_child(lobby);await frames(14)
	lobby._open_skin_modal();await frames()
	var failed:=0
	for row in [["boxhead",Vector2i(800,600)],["boykisser",Vector2i(800,600)],["kratos",Vector2i(1280,720)]]:
		vp.size=row[1];lobby._on_select_skin_pressed(row[0]);await frames()
		var stage:Control=lobby._skin_preview_stage;var mat:TextureRect=stage.get_node("ArchiveIllustrationMat");var rig:Node2D=lobby._skin_preview_rig
		var found:=false;var bounds:=Rect2()
		for key in rig.ORDER:
			var part:Sprite2D=rig.get_part(key)
			if not is_instance_valid(part) or not part.visible or not is_instance_valid(part.texture):continue
			var r:Rect2=(stage.get_global_transform().affine_inverse()*part.get_global_transform())*part.get_rect()
			bounds=r if not found else bounds.merge(r);found=true
		var mat_top:=mat.position.y+mat.size.y*(11./224.)
		var full:bool=found and Rect2(Vector2(4,4),stage.custom_minimum_size-Vector2(8,8)).encloses(bounds) and rig.part_count()==15 and rig.get_part("foot_left").visible and rig.get_part("foot_right").visible
		var contained:bool=Rect2(Vector2(22,27),stage.custom_minimum_size-Vector2(44,54)).grow(1.).encloses(bounds) and lobby._skin_preview_holder.z_index>mat.z_index
		var still:bool=not lobby._skin_preview_sprite.visible and lobby._skin_preview_name.text==str(lobby.LoreDataScript.get_character(row[0]).callsign)
		var ok:=full and contained and still
		print("SKIN_FOREGROUND ",row[0]," dims=",row[1]," bounds=",bounds," card_top=",mat_top," full=",full," contained=",contained," still=",still," ok=",ok)
		if not ok:failed+=1
		if OS.get_cmdline_user_args().has("--capture") and row[0]=="kratos":
			await RenderingServer.frame_post_draw;vp.get_texture().get_image().save_png("/tmp/lotus-skin-foreground.png")
	print("SKIN_FOREGROUND_RESULT failures=",failed);get_tree().quit(1 if failed>0 else 0)
