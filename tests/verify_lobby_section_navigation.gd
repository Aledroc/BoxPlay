extends Node
## Existing UI routes + no animated skin preview. No operations or gameplay
## actions are launched by this check.
const LOBBY := preload("res://world/lobby_world.tscn")
var n:=0
var failures:=0
func ck(ok:bool,label:String)->void:
	n+=1;print("CAMP_NAV ",label," = ",ok)
	if not ok:failures+=1
func _ready()->void:call_deferred("run")
func frames()->void:
	for i in 6:await get_tree().process_frame
func fits(node:Control,dims:Vector2i,top:float=0.)->bool:
	var rect:=node.get_global_transform()*Rect2(Vector2.ZERO,node.size)
	return Rect2(Vector2(0,top),Vector2(dims.x,dims.y-top)).grow(2.).encloses(rect)
func run()->void:
	for dims in [Vector2i(800,600),Vector2i(1280,720)]:
		var vp:=SubViewport.new();vp.size=dims;add_child(vp)
		var lobby:=LOBBY.instantiate() as LobbyWorld
		vp.add_child(lobby);await frames()
		lobby.set_process(false);lobby.set_physics_process(false)
		lobby._get_local_player().set_process(false)
		lobby._get_local_player().set_physics_process(false)
		var nav=lobby._section_navigation
		lobby._open_skin_modal();nav.refresh();await frames();nav.refresh()
		ck(nav._panel.visible and nav.buttons.size()==9 and nav.group_buttons.size()==4 and fits(nav._panel,dims),"%s complete upper navigation fits"%dims)
		var buttons_fit:=true
		for b:Button in nav.buttons.values():
			if not b.visible:continue
			buttons_fit=buttons_fit and fits(b,dims) and b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x < b.size.x
		# Primary labels and only the active group's submenus remain visible.
		for b:Button in nav.group_buttons.values():
			buttons_fit=buttons_fit and fits(b,dims)
		ck(buttons_fit,"visible group and submenu labels fit and bar is separate")
		ck(nav.buttons.skin.visible and nav.buttons.camp_loadout.visible and not nav.buttons.operations.visible and not nav.buttons.armory.visible and nav.group_buttons.squad.get_node("ActiveRule").visible,"only active group submenus displayed")
		ck(nav.buttons["bar"].disabled==not lobby.has_method("request_blue_oyster_entry"),"bar action never invents portal")
		ck(fits(lobby._skin_panel,dims,nav.HEIGHT),"skin panel below navigation")
		var no_boxes:=true
		for b:Button in nav.buttons.values():
			no_boxes=no_boxes and b.get_theme_stylebox("normal") is StyleBoxEmpty
		ck(no_boxes and nav.buttons.skin.get_node("ActiveRule").visible and nav.buttons.bar.icon!=null,"flat text nav, active rule and entry icon")
		var q:=InputEventKey.new();q.pressed=true;q.physical_keycode=KEY_Q
		var e:=InputEventKey.new();e.pressed=true;e.physical_keycode=KEY_E
		ck(nav.handle_section_key(e) and lobby._lobby_navigation_page().get("id")=="armory","E advances to adjacent tab")
		ck(nav.handle_section_key(q) and lobby._lobby_navigation_page().get("id")=="skin","Q goes back across tabs")
		await frames()
		var skins_ok:=true
		var names_ok:=true
		var thumbs_ok:=true
		var dossier_ok:=true
		var portrait_fits:=true
		for skin in lobby.SKIN_OPTIONS:
			lobby._on_select_skin_pressed(str(skin.id))
			await frames()
			var lore:Dictionary=lobby.LoreDataScript.get_character(str(skin.id))
			var expected:=str(lore.get("callsign"))
			var metadata:=str(lore.get("role")).split("//",false,1)
			dossier_ok=dossier_ok and metadata.size()==2 and lobby._skin_dossier_callsign.text==metadata[0].strip_edges() and lobby._skin_dossier_profile.text==metadata[1].strip_edges() and lobby._skin_dossier_quote.text==str(lore.get("quote")).strip_edges() and lobby._skin_dossier_quote.visible and fits(lobby._skin_dossier_quote,dims,nav.HEIGHT) and fits(lobby._skin_preview_stage,dims,nav.HEIGHT)
			names_ok=names_ok and lobby._skin_preview_name.text==expected and lobby._skin_buttons[str(skin.id)].text==expected
			var thumb:Texture2D=lobby._skin_buttons[str(skin.id)].icon
			thumbs_ok=thumbs_ok and thumb is AtlasTexture and thumb.get_size().x>0 and thumb.get_size().y>0
			var rig:Node2D=lobby._skin_preview_rig
			var pose:Dictionary={}
			if is_instance_valid(rig):
				for part in rig.ORDER:
					var sprite:Sprite2D=rig.get_part(part)
					pose[part]=sprite.get_global_transform()
				# Each real part rectangle, including ears/boots, must sit
				# inside the mount's safe interior, not merely its outer rect.
				var stage:Control=lobby._skin_preview_stage
				var safe:=Rect2(Vector2(22,30),stage.custom_minimum_size-Vector2(44,60))
				for part in rig.ORDER:
					var sprite:Sprite2D=rig.get_part(part)
					if not sprite.is_visible_in_tree() or not is_instance_valid(sprite.texture):continue
					var part_rect:Rect2=(stage.get_global_transform().affine_inverse()*sprite.get_global_transform())*sprite.get_rect()
					portrait_fits=portrait_fits and safe.grow(1.).encloses(part_rect)
				var full:bool=rig.part_count()==15 and rig.get_part("foot_left").visible and rig.get_part("foot_right").visible
				await frames()
				var stable:=true
				for part in pose:stable=stable and rig.get_part(part).get_global_transform().is_equal_approx(pose[part])
				skins_ok=skins_ok and full and stable and not lobby._skin_preview_sprite.visible
				print("CAMP_SKIN ",dims," ",skin.id," rig=",full," still=",stable)
			else:
				skins_ok=skins_ok and lobby._skin_preview_sprite.visible and not lobby._skin_preview_sprite.is_playing()
		ck(skins_ok,"%s all skins static and complete"%dims)
		ck(names_ok,"%s all 14 canonical callsigns in roster and title"%dims)
		ck(thumbs_ok,"%s all 14 roster thumbnails use native authored atlas parts"%dims)
		ck(dossier_ok,"%s all 14 role/profile/quote from canon and visibly fit portrait"%dims)
		ck(portrait_fits,"%s all 14 native full-body part rectangles sit safely inside enlarged archival mount"%dims)
		await frames()
		ck(lobby._skin_scroll.get_global_rect().grow(1.0).encloses(lobby._skin_buttons["boykisser"].get_global_rect()),"selected final row autoscrolls into visible roster")
		var brief:String=lobby._skin_dossier_text.text
		lobby._skin_details_button.pressed.emit();await frames()
		ck(lobby._skin_dossier_quote.visible and lobby._skin_dossier_text.text.length()>brief.length() and fits(lobby._skin_panel,dims,nav.HEIGHT),"expand lore within stable scroll layout")
		lobby._skin_details_button.pressed.emit();await frames()
		ck(lobby._skin_dossier_quote.visible and lobby._skin_dossier_text.text==brief,"details collapse to brief canon while character quote stays visible")
		lobby._skin_name_input.grab_focus();await frames()
		ck(not nav.handle_section_key(q) and lobby._skin_panel.visible,"Q/E never steals text entry")
		lobby._skin_name_input.release_focus()

		var nm:=get_node("/root/NetworkManager")
		var original_profile:=str(nm.local_player_skin)
		lobby._on_select_skin_pressed("boykisser")
		var names:=["operations","difficulty","armory","camp_loadout","bestiary","settings","join","skin"]
		for id in names:
			var group:String=nav._group_for(id)
			if nav._selected_group!=group:
				nav.group_buttons[group].pressed.emit();await frames();nav.refresh()
			ck(nav.buttons[id].visible,"group reveals only requested submenu "+id)
			nav.buttons[id].pressed.emit()
			await frames()
			nav.refresh();await frames()
			var page:Dictionary=lobby._lobby_navigation_page()
			ck(str(page.get("id",""))==id and nav._panel.visible and lobby._get_local_player().input_locked,"%s route %s retains local modal lock"%[dims,id])
			var control:Control=page.get("control") as Control
			if is_instance_valid(control):
				ck(fits(control,dims,nav.HEIGHT),"%s %s content fits reserved space"%[dims,id])
				var clipped: Array[String] = []
				for button: Button in control.find_children("*","Button",true,false):
					if not button.is_visible_in_tree():continue
					var parent:=button.get_parent()
					var scroll:=false
					while is_instance_valid(parent) and parent!=control:
						if parent is ScrollContainer:
							scroll=true;break
						parent=parent.get_parent()
					if not scroll and not fits(button,dims,nav.HEIGHT):
						clipped.append(button.text)
				ck(clipped.is_empty(),"%s %s actionable buttons inside area (clipped=%s)"%[dims,id,clipped])
		ck(str(nm.local_player_skin)==original_profile,"unsaved skin choice not silently applied by switching")
		var existing_seed:=int(lobby._operation_options[0].seed)
		lobby._navigate_lobby_section("operations")
		await frames()
		ck(int(lobby._operation_options[0].seed)==existing_seed,"returning to map preserves offered operation list")
		lobby._close_modals();nav.refresh();await frames()
		ck(not nav._panel.visible and not lobby._get_local_player().input_locked,"closing restores camp control and hides navigation")
		ck(not nav.handle_section_key(e),"E in the world is not intercepted by tabs")
		vp.queue_free();await frames()
	print("CAMP_NAV_RESULT ",n-failures,"/",n)
	get_tree().quit(1 if failures else 0)
