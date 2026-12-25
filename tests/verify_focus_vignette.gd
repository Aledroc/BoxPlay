extends Node
## Existing presentation surfaces: only visual focus is under test.
const MISSION := preload("res://world/missions/mission_world.tscn")
var n := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	n += 1
	print("FOCUS_UI ",label," = ",ok)
	if not ok:
		failures += 1

func _ready() -> void:
	call_deferred("run")

func frames() -> void:
	for i in 3:
		await get_tree().process_frame

# Numerical reference for the simple fragment formula. Pixel outputs from
# the hardware shader require a graphical device; this headless test checks
# the same geometry and uniform values, not a purported GPU screenshot.
func rim_alpha(uv: Vector2, frame: Vector2, origin: Vector2, direction: Vector2) -> float:
	var p := (uv-origin)*Vector2(frame.x/frame.y,1.0)
	var along := p.normalized().dot(direction)
	var forward_open := smoothstep(cos(deg_to_rad(19.0)),cos(deg_to_rad(11.0)),along)
	var near := clampf(96.0,frame.y*0.11,frame.y*0.18)/frame.y
	var apex_open := 1.0-smoothstep(near,near*1.35,p.length())
	var rim := smoothstep(0.36,1.12,(uv*2.0-Vector2.ONE).length())
	return (0.50+0.075*rim)*(1.0-maxf(forward_open,apex_open))

func visual_edge(direction: Vector2, frame: Vector2) -> Vector2:
	var half_frame := frame * 0.5
	var ray := minf(half_frame.x/maxf(absf(direction.x),0.00001),half_frame.y/maxf(absf(direction.y),0.00001))
	return Vector2(0.5,0.5)+direction*ray*0.99/frame

func run() -> void:
	for dims in [Vector2i(800,600),Vector2i(1280,720)]:
		var vp := SubViewport.new()
		vp.size = dims
		add_child(vp)
		var mission := MISSION.instantiate() as MissionWorld
		vp.add_child(mission)
		await frames()
		var display = mission._hud.get_node_or_null("FocusVignette")
		check(is_instance_valid(display), "%s operation owns one local vignette" % dims)
		if not is_instance_valid(display):
			vp.queue_free()
			continue
		display.set_process(false) # Deterministic gestures; real UI states.
		var actor := mission._get_local_player()
		mission.phase = "landing"
		check(not display.allowed(), "silent throughout insertion")
		mission.phase = "station"
		mission._set_intro_hud_alpha(1.0)
		mission.set_physics_process(false)
		mission.set_process(false)
		actor.input_locked = false
		actor.airlift_active = false
		actor.map_open = false
		actor.stratagem_input_active = false
		actor.operation_grenade_selected = false
		actor.is_dead = false
		mission.hud.is_paused = false
		mission.hud.pause_overlay.hide()
		mission.hud.game_over_overlay.hide()
		mission._hud._tactical_panel.hide()
		mission.stratagem_controller.menu_open = false
		check(display.allowed(), "%s ordinary play presentation available" % dims)
		await frames()
		check(display.layer == 7 and display.layer < mission.hud.layer and display.layer < mission._hud.layer, "world-only shade below both HUDs")
		check(display._shade.mouse_filter == Control.MOUSE_FILTER_IGNORE and display._shade.focus_mode == Control.FOCUS_NONE, "cannot intercept pointer/keyboard")
		check(display._shade.size.is_equal_approx(Vector2(dims)), "full frame resized without shifting center")
		var frame := Vector2(dims)
		var directions_ok := true
		var origin := Vector2(0.47,0.54)
		for i in 8:
			var direction := Vector2.from_angle(PI*i/4.0)
			display._update_pointer_visual(0.05,origin*frame+direction*100.0,frame,origin*frame)
			var shader_direction: Vector2 = display._material.get_shader_parameter("visual_direction")
			var shader_origin: Vector2 = display._material.get_shader_parameter("focus_origin")
			var screen_ratio: float = display._material.get_shader_parameter("frame_aspect")
			var ray := direction*210.0/frame
			directions_ok = directions_ok and shader_direction.dot(direction)>0.999 and shader_origin.is_equal_approx(origin) and is_equal_approx(screen_ratio,frame.x/frame.y)
			directions_ok = directions_ok and rim_alpha(origin+ray,frame,origin,shader_direction)<0.001 and rim_alpha(origin-ray,frame,origin,shader_direction)>0.40
			directions_ok = directions_ok and rim_alpha(origin,frame,origin,shader_direction)<0.001
		check(directions_ok,"%s eight 30-degree visual directions: apex and cone clear; opposite field dimmed"%dims)
		display._update_pointer_visual(0.05,origin*frame+Vector2(100,0),frame,origin*frame)
		var just_inside:=origin+Vector2.from_angle(deg_to_rad(10.9))*200.0/frame
		var just_outside:=origin+Vector2.from_angle(deg_to_rad(19.1))*200.0/frame
		var feather:=origin+Vector2.from_angle(deg_to_rad(15.0))*200.0/frame
		var feather_alpha:=rim_alpha(feather,frame,origin,Vector2.RIGHT)
		check(rim_alpha(just_inside,frame,origin,Vector2.RIGHT)<0.001 and rim_alpha(just_outside,frame,origin,Vector2.RIGHT)>0.4 and feather_alpha>0.08 and feather_alpha<0.44,"nominal 30 degree cone with broad smooth feather")
		display._step(0.20,true,true)
		var old_dir: Vector2=display._visual_direction
		display._update_pointer_visual(0.035,origin*frame+Vector2(0,-100),frame,origin*frame)
		check(display._visual_direction.dot(old_dir)<0.999 and display._visual_direction.dot(Vector2.UP)<0.999,"visual turning interpolates")
		display._step(0.20,false,true)
		# Safe decorative placeholders stand in for the existing entity
		# canvas-root rendering. No AI, combat, weapons or damage invoked.
		var front:=CreatureBase.new()
		var rear:=CreatureBase.new()
		var side:=CreatureBase.new()
		var close_rear:=CreatureBase.new()
		var close_side:=CreatureBase.new()
		var prop:=Node2D.new()
		for participant in [front,rear,side,close_rear,close_side,prop]:
			mission.entities.add_child(participant)
			participant.set_process(false)
			participant.set_physics_process(false)
		var retained:=Color(0.8,0.7,0.6,0.55)
		rear.modulate=retained
		var actual_origin:=actor.get_global_transform_with_canvas().origin
		var inverse:=mission.entities.get_global_transform_with_canvas().affine_inverse()
		front.position=inverse*(actual_origin+Vector2(210,0))
		rear.position=inverse*(actual_origin-Vector2(210,0))
		side.position=inverse*(actual_origin+Vector2(0,210))
		close_rear.position=inverse*(actual_origin-Vector2(45,0))
		close_side.position=inverse*(actual_origin+Vector2(0,45))
		prop.position=inverse*(actual_origin-Vector2(210,30))
		display._local_actor=actor
		display._update_pointer_visual(0.05,actual_origin+Vector2(100,0),frame,actual_origin)
		display._step(0.20,true,true)
		display._update_entity_presentation(0.20)
		check(float(display._presentation_alpha.get(rear,1.0))<0.001 and not display._presentation_alpha.has(front),"rear character presentation disappears; forward unaffected")
		check(float(display._presentation_alpha.get(side,1.0))<0.001 and not display._presentation_alpha.has(prop),"side character also disappears outside the cone; world prop unchanged")
		check(not display._presentation_alpha.has(actor),"own hero never hidden")
		check(not display._presentation_alpha.has(close_rear) and not display._presentation_alpha.has(close_side),"close side and rear characters remain visible in nearby display circle")
		check(display._cone_entity_visibility(actual_origin-Vector2(45,0),frame)>0.999 and display._cone_entity_visibility(actual_origin-Vector2(210,0),frame)<0.001,"local entity visibility matches near-circle union")
		check(rear.visible and rear.modulate.is_equal_approx(retained),"Node visibility/authoritative alpha never edited")
		display._step(0.20,false,true)
		display._update_entity_presentation(0.20)
		check(display._presentation_alpha.is_empty() and rear.modulate.is_equal_approx(retained),"exact local presentation restoration")
		front.free()
		rear.free()
		side.free()
		close_rear.free()
		close_side.free()
		prop.free()
		var normal_alpha: float = mission.hud.get_node("RootControl").modulate.a
		display._step(0.05,true,display.allowed())
		var first: float = display._material.get_shader_parameter("opacity")
		check(first > 0.0 and first < 1.0 and display._shade.visible, "soft reveal begins")
		display._step(0.20,true,display.allowed())
		check(is_equal_approx(display._weight,1.0), "reaches steady visual strength")
		display._step(0.05,false,display.allowed())
		var faded: float = display._material.get_shader_parameter("opacity")
		check(faded < 1.0 and faded > 0.0, "release fades smoothly")
		display._step(0.20,false,display.allowed())
		check(not display._shade.visible and display._weight == 0.0, "release removes all shade")
		# Explicit UI gates. Every gated state clears both weight and visibility
		# on the next visual tick without editing a single gameplay field.
		display._step(0.20,true,display.allowed())
		mission.hud.pause_overlay.show()
		check(not display.allowed(), "pause panel blocks effect")
		display._step(0.01,true,display.allowed())
		check(not display._shade.visible and display._weight == 0.0, "pause immediately clears existing shade")
		mission.hud.pause_overlay.hide()
		display._step(0.20,true,display.allowed())
		check(not display._shade.visible, "no stale press after closing modal")
		display._step(0.01,false,display.allowed())
		display._step(0.20,true,display.allowed())
		check(display._shade.visible, "fresh press works after modal closes")
		var overlay := Control.new()
		mission.hud.add_child(overlay)
		mission.hud._settings_overlay = overlay
		check(not display.allowed(), "settings overlay blocks")
		overlay.free()
		mission.hud._settings_overlay = null
		mission._hud._tactical_panel.show()
		check(not display.allowed(), "large tactical map blocks")
		mission._hud._tactical_panel.hide()
		actor.map_open = true
		check(not display.allowed(), "map transition blocks immediately")
		actor.map_open = false
		mission.stratagem_controller.menu_open = true
		check(not display.allowed(), "interactive radio panel blocks")
		mission.stratagem_controller.menu_open = false
		actor.operation_grenade_selected = true
		check(not display.allowed(), "inventory interaction remains separate")
		actor.operation_grenade_selected = false
		actor.input_locked = true
		check(not display.allowed(), "local modal lock blocks")
		actor.input_locked = false
		actor.is_dead = true
		check(not display.allowed(), "spectator/death blocks")
		display._step(0.01,true,display.allowed())
		actor.is_dead = false
		actor.airlift_active = true
		check(not display.allowed(), "reinforcement flight blocks")
		actor.airlift_active = false
		display._step(0.20,true,display.allowed())
		check(not display._shade.visible, "respawn never restores stale dim layer")
		display._step(0.01,false,display.allowed())
		mission._set_intro_hud_alpha(0.6)
		check(not display.allowed(), "HUD reveal transition blocks")
		mission._set_intro_hud_alpha(1.0)
		mission._finished = true
		check(not display.allowed(), "mission completion blocks")
		mission._finished = false
		check(is_equal_approx(mission.hud.get_node("RootControl").modulate.a,normal_alpha), "HUD opacity never changed")
		vp.queue_free()
		await frames()
	print("FOCUS_UI_RESULT ",n-failures,"/",n)
	get_tree().quit(1 if failures else 0)
