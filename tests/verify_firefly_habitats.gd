extends Node2D
var errors:Array[String]=[]
func check(yes:bool,msg:String)->void:
 if not yes:errors.append(msg)
func make_room(seed_value:int)->MissionStripRoom:
 var plan:=MissionGenerator.generate(seed_value,1)
 var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
 room.configure_from_plan(plan);add_child(room);return room
func _ready()->void:
 var camera:=Camera2D.new();add_child(camera);camera.make_current();camera.zoom=Vector2.ONE*1.35
 var capture:=OS.get_cmdline_user_args().has("--capture")
 # Actual generated sites, not random editor positions.
 var room:=make_room(777)
 var at:=room.get_atmosphere();at.set_process(false);var base_count:=LocalLight.live_count
 var before:Array[Vector2]=at._firefly_origins.duplicate()
 var kinds:Dictionary={}
 for p in before:
  check(room.is_firefly_habitat(room.to_global(p)),"real eligible habitat")
  var k:=room.get_biome_at(room.to_global(p));kinds[k]=int(kinds.get(k,0))+1
 check(before.size()>=12 and kinds.has("jungle") and (kinds.has("swamp") or kinds.has("shore")),"multiple forest and wet sites")
 room.set_day_night(150.);at._refresh_fireflies();check(at._firefly_lights.is_empty(),"daytime no allocated lights")
 var bank:=before[0];room.set_rain_enabled(false);camera.global_position=room.to_global(bank);camera.reset_physics_interpolation();camera.force_update_scroll()
 room.set_day_night(450.);at._refresh_fireflies()
 for i in 2:await get_tree().process_frame
 at._refresh_fireflies();check(not at._firefly_lights.is_empty() and at._firefly_lights.size()<=AtmosphereLayer.FIREFLY_LIGHT_BUDGET,"native night lights budget")
 var first_positions:Array[Vector2]=at._firefly_positions.duplicate();at._firefly_time+=.9;at._refresh_fireflies();check(at._firefly_positions!=first_positions,"organic movement")
 var near_count:=at._firefly_lights.size()
 if capture and DisplayServer.get_name()!="headless":
  for i in 4:await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/firefly-habitat.png")
 camera.global_position=Vector2(-1500,-1500);camera.reset_physics_interpolation();camera.force_update_scroll()
 for i in 2:await get_tree().process_frame
 at._refresh_fireflies();check(at._firefly_lights.is_empty() and LocalLight.live_count==base_count,"offscreen frees native lights")
 camera.global_position=room.to_global(bank);camera.reset_physics_interpolation();camera.force_update_scroll()
 for i in 2:await get_tree().process_frame
 at._refresh_fireflies();check(not at._firefly_lights.is_empty(),"return to actual habitat restores light")
 room.set_day_night(150.);check(at._firefly_lights.is_empty(),"dawn releases native lights")
 room.queue_free();await get_tree().process_frame
 var other:=make_room(103);var other_at:=other.get_atmosphere();var other_kinds:Dictionary={}
 for p in other_at._firefly_origins:
  check(other.is_firefly_habitat(other.to_global(p)),"second seed real eligible habitat")
  var k:=other.get_biome_at(other.to_global(p));other_kinds[k]=int(other_kinds.get(k,0))+1
 check(other_at._firefly_origins.size()>=12 and other_at._firefly_origins!=before,"second seed different sites")
 print("FIREFLIES seed777=",kinds," seed103=",other_kinds," on_screen_native_before=",near_count," max=",AtmosphereLayer.FIREFLY_LIGHT_BUDGET," failures=",errors.size())
 for er in errors:push_error(er)
 get_tree().quit(0 if errors.is_empty() else 1)
