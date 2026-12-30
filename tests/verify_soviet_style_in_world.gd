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
func ground_cast(container:Node,base:Vector2,w:float,h:float)->void:
 var anchor:=Node2D.new();anchor.position=base
 container.add_child(anchor)
 var cast:=GameGroundShadow.actor_cast(anchor)
 GameGroundShadow.update_actor_cast(cast,Vector2.ZERO,w,h,false)
func tag(container:Node,where:Vector2,caption:String)->void:
 var l:=Label.new();l.text=caption;l.position=where-Vector2(47.,0.)
 l.size=Vector2(94.,20.);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 l.add_theme_font_size_override("font_size",8)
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
 var original:Vector2=local.global_position
 var center:Vector2=original+Vector2(500.,0.)
 var score_best:=-1
 # Use a genuinely clear actual terrain patch, away from the original landing marker.
 for radius in [420.,570.,760.]:
  for i in 12:
   var candidate:=original+Vector2.from_angle(float(i)*TAU/12.)*float(radius)
   var score:=0
   for offset in [Vector2.ZERO,Vector2(-130,-120),Vector2(130,-120),Vector2(-130,0),Vector2(130,0),Vector2(-100,100),Vector2(0,100),Vector2(100,100)]:
    if world.is_spawn_pos_walkable(candidate+offset):score+=1
   if score>score_best:center=candidate;score_best=score
 print("STYLE_WORLD_CLEAR_PATCH score=",score_best)
 var container:Node=world.entities if is_instance_valid(world.entities) else world
 # Actual player and zombie entity nodes in the native scene, not icons.
 local.global_position=center+Vector2(-83,110)
 local.facing_direction=Vector2(.707,.707);local.use_mouse_aim=false
 local.set_physics_process(false);local.set_process(false)
 var zombie:=world.spawn_zombie(center+Vector2(83,110),"normal",false)
 zombie.facing_direction=Vector2(.707,.707);zombie.set_physics_process(false);zombie.set_process(false)
 var jeep:=JeepM151.new();jeep.position=center+Vector2(-130,6);container.add_child(jeep)
 jeep.rotation=PI*.25;jeep._view.rotation=-jeep.rotation
 jeep._art.drive(Vector2(.707,.707),0.0);jeep.set_physics_process(false)
 # Native eight-view helicopter source and real rotor drawing.
 var heli:=sample_sprite(container,preload("res://assets/missions/heli_views/heli_se.png"),center+Vector2(-130,-120),Vector2(180,180),Vector2(0,-20),5)
 heli.add_child(preload("res://assets/missions/heli_rotor_visual.gd").new())
 ground_cast(container,center+Vector2(0,110),32.,23.)
 ground_cast(container,center+Vector2(130,6),91.,34.)
 var dog:=sample_sprite(container,preload("res://assets/factions/soviet/style_candidates/v4/dog_iso.svg"),center+Vector2(0,110),Vector2(54,38),Vector2(0,-18),2)
 var tank:=sample_sprite(container,preload("res://assets/factions/soviet/style_candidates/v4/tank_iso.svg"),center+Vector2(130,6),Vector2(146,92),Vector2(0,-37),2)
 var plane:=sample_sprite(container,preload("res://assets/factions/soviet/style_candidates/v4/air_iso.svg"),center+Vector2(130,-120),Vector2(125,125),Vector2(0,-20),5)
 tag(container,center+Vector2(-83,122),"ИГРОК · ОРИГ.")
 tag(container,center+Vector2(83,122),"ЗОМБИ · ОРИГ.")
 tag(container,center+Vector2(0,122),"СОБАКА · ЭСКИЗ")
 tag(container,center+Vector2(-130,42),"РОДНОЙ ДЖИП")
 tag(container,center+Vector2(130,42),"ТАНК · ЭСКИЗ")
 tag(container,center+Vector2(-130,-50),"ВЕРТОЛЁТ · ОРИГ.")
 tag(container,center+Vector2(130,-50),"САМОЛЁТ · ЭСКИЗ")
 var cam:=Camera2D.new();cam.position=center;cam.zoom=Vector2.ONE
 add_child(cam);cam.make_current();cam.force_update_scroll()
 await _capture("world_native_scale")
 cam.zoom=Vector2.ONE*1.45;cam.force_update_scroll()
 await _capture("world_close")
 print("STYLE_WORLD_RESULT native_player=",is_instance_valid(local)," native_zombie=",is_instance_valid(zombie)," native_jeep=",is_instance_valid(jeep)," art=3")
 get_tree().quit()
