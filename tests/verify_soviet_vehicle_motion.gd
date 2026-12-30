extends Node2D
## Cosmetic renderer proof: actual unit scenes, physics and gameplay disabled.
const UNIT:=preload("res://entities/soviet_unit.tscn")
const ART:=preload("res://assets/factions/soviet/soviet_vehicle_art.gd")
var group:Node2D
var dest:String
func _ready()->void:
 get_window().content_scale_size=Vector2i(1600,1200)
 _run.call_deferred()
func _draw()->void:
 draw_rect(Rect2(0,0,1800,1200),Color("#343e28"))
func label_at(pos:Vector2,caption:String)->void:
 var label:=Label.new()
 label.text=caption;label.position=pos;label.size=Vector2(250,28)
 label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.add_theme_font_size_override("font_size",19)
 label.add_theme_color_override("font_color",Color("#edd5a5"))
 group.add_child(label)
func build(role:String,direction:Vector2,pos:Vector2,phase:float,moving:bool)->void:
 var actor:=UNIT.instantiate() as SovietUnit
 actor.role_id=role;actor.position=pos
 group.add_child(actor)
 actor.set_process(false);actor.set_physics_process(false)
 actor.velocity=direction*80. if moving else Vector2.ZERO
 actor.facing_direction=direction
 var vr:=actor.get_node("VisualRoot")
 vr.set_process(false);vr._last_direction=direction;vr._phase=phase;vr._pose_clock=phase;vr.queue_redraw()
func next_group()->void:
 if is_instance_valid(group):group.queue_free();await get_tree().process_frame
 group=Node2D.new();add_child(group)
func capture(name:String)->void:
 for i in 4:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if img==null or img.is_empty():push_error("Empty frame");get_tree().quit(1);return
 var err:=img.save_png(dest+"/"+name+".png")
 print("VEHICLE_CAPTURE ",name," error=",err," size=",img.get_size())
 if err!=OK:get_tree().quit(1)
func _run()->void:
 dest=OS.get_environment("VEHICLE_ART_OUTPUT")
 if dest.is_empty():dest=ProjectSettings.globalize_path("user://vehicle-art")
 DirAccess.make_dir_recursive_absolute(dest)
 var headings:=["E","SE","S","SW","W","NW","N","NE"]
 # Scenario 1/2: true runtime visuals for eight headings in each role.
 for role in ["sov_tank","sov_air"]:
  await next_group()
  for i in 8:
   var d:=Vector2.from_angle(i*PI*.25)
   var f:=ART.sample(d)
   if int(f.sector)!=i:push_error("Heading mismatch");get_tree().quit(1);return
   var cell:=Vector2(200+(i%4)*400,300+floori(i/4.)*520)
   build(role,d,cell+Vector2(0,95. if role=="sov_air" else 0.),0.,false)
   label_at(cell+Vector2(-125,55),headings[i]+" / "+str(f.view)+(" (mirror)" if f.flip else ""))
  await capture(role+"_headings")
 # Scenario 3: visually distinct moving track overlay plus aircraft bob/bank.
 await next_group()
 for i in 6:
  var cell:=Vector2(260+(i%3)*530,210+floori(i/3.)*340)
  build("sov_tank",Vector2(.707,.707),cell,float(i)*TAU/6.+.01,true)
  label_at(cell+Vector2(-125,40),"Track frame "+str(i+1))
 for i in 3:
  var cell:=Vector2(260+i*530,980)
  build("sov_air",Vector2(.707,.707),cell+Vector2(0,95),float(i)*.67,true)
  label_at(cell+Vector2(-125,55),"Exterior motion "+str(i+1))
 await capture("vehicle_motion")
 print("VEHICLE_ART_RESULT headings=16 track_frames=6 exterior_motion=3 scenarios=3")
 get_tree().quit()
