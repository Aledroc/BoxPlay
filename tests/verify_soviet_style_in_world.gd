extends Node
## Asset comparison only: true MissionWorld renderer and actual native actor/vehicle nodes.
const WORLD:=preload("res://world/missions/mission_world.tscn")
const ART:="res://assets/factions/soviet/style_candidates/v4/"
var dest:=""
func _ready()->void:_run.call_deferred()
func sample_sprite(container:Node,texture:Texture2D,base:Vector2,size:Vector2,offset:Vector2=Vector2.ZERO,z:int=0)->Sprite2D:
 var sp:=Sprite2D.new()
 sp.texture=texture
 sp.scale=size/Vector2(texture.get_size())
 sp.position=base+offset
 sp.z_index=z
 container.add_child(sp)
 return sp
func tag(container:Node,where:Vector2,caption:String)->void:
 var l:=Label.new();l.text=caption;l.position=where-Vector2(65.,0.)
 l.size=Vector2(130.,20.);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 l.add_theme_font_size_override("font_size",9)
 l.add_theme_color_override("font_color",Color("#f4ddb1"));l.add_theme_color_override("font_outline_color",Color("#171710"));l.add_theme_constant_override("outline_size",3)
 l.z_index=80;container.add_child(l)
func _capture(name:String)->void:
 for i in 6:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if img==null or img.is_empty():push_error("missing render");get_tree().quit(1);return
 print("STYLE_WORLD_CAPTURE ",name," ",img.get_size()," ",img.save_png(dest+"/"+name+".png"))
func _run()->void:
 dest=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dest.is_empty():dest=ProjectSettings.globalize_path("user://style-world")
 DirAccess.make_dir_recursive_absolute(dest)
 var world:=WORLD.instantiate() as MissionWorld
 world.mission_seed=777;world.difficulty_index=2
 add_child(world)
 for i in 4:await get_tree().process_frame
 world.set_process(false);world._end_intro();world.phase="station"
 var local:=world._get_local_player()
 if not is_instance_valid(local):push_error("missing native player");get_tree().quit(1);return
 var center:Vector2=local.global_position
 var container:Node=world.entities if is_instance_valid(world.entities) else world
 # Actual player and zombie entity nodes in the native scene, not icons.
 local.global_position=center+Vector2(-58,110)
 local.facing_direction=Vector2(.707,.707);local.use_mouse_aim=false
 local.set_physics_process(false);local.set_process(false)
 var zombie:=world.spawn_zombie(center+Vector2(58,110),"normal",false)
 zombie.facing_direction=Vector2(.707,.707);zombie.set_physics_process(false);zombie.set_process(false)
 var jeep:=JeepM151.new();jeep.position=center+Vector2(-130,6);container.add_child(jeep)
 jeep.rotation=PI*.25;jeep._view.rotation=-jeep.rotation
 jeep._art.drive(Vector2(.707,.707),0.0);jeep.set_physics_process(false)
 # Native eight-view helicopter source and real rotor drawing.
 var heli:=sample_sprite(container,preload("res://assets/missions/heli_views/heli_se.png"),center+Vector2(-130,-120),Vector2(180,180),Vector2(0,-20),5)
 heli.add_child(preload("res://assets/missions/heli_rotor_visual.gd").new())
 var dog:=sample_sprite(container,preload("res://assets/factions/soviet/style_candidates/v4/dog_iso.svg"),center+Vector2(0,110),Vector2(54,38),Vector2(0,-18),2)
 var tank:=sample_sprite(container,preload("res://assets/factions/soviet/style_candidates/v4/tank_iso.svg"),center+Vector2(130,6),Vector2(146,92),Vector2(0,-37),2)
 var plane:=sample_sprite(container,preload("res://assets/factions/soviet/style_candidates/v4/air_iso.svg"),center+Vector2(130,-120),Vector2(150,150),Vector2(0,-28),5)
 tag(container,center+Vector2(-58,120),"РОДНОЙ ИГРОК")
 tag(container,center+Vector2(58,120),"РОДНОЙ ЗОМБИ")
 tag(container,center+Vector2(0,128),"СОБАКА · ЭСКИЗ")
 tag(container,center+Vector2(-130,42),"РОДНОЙ ДЖИП")
 tag(container,center+Vector2(130,42),"ТАНК · ЭСКИЗ")
 tag(container,center+Vector2(-130,-46),"РОДНОЙ ВЕРТОЛЁТ")
 tag(container,center+Vector2(130,-46),"САМОЛЁТ · ЭСКИЗ")
 if not is_instance_valid(world.camera):push_error("missing native camera");get_tree().quit(1);return
 world.camera.global_position=center;world.camera.zoom=Vector2.ONE;world.camera.make_current()
 await _capture("world_native_scale")
 world.camera.zoom=Vector2.ONE*1.6;world.camera.global_position=center
 await _capture("world_close")
 print("STYLE_WORLD_RESULT native_player=",is_instance_valid(local)," native_zombie=",is_instance_valid(zombie)," native_jeep=",is_instance_valid(jeep)," art=3")
 get_tree().quit()
