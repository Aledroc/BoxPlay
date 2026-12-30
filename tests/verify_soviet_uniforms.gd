extends Node
## Native game scene fixture: four genuinely different sectional uniform
## variants, five approved human roles, same sizes and camera.
const WORLD:=preload("res://world/missions/mission_world.tscn")
const UNIT:=preload("res://entities/soviet_unit.tscn")
const ART:=preload("res://assets/factions/soviet/soviet_human_art.gd")
const ROLES:Array[String]=["sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer"]
const HABITATS:Array[String]=["ДЖУНГЛИ","РИСОВЫЕ ПОЛЯ","БОЛОТА","СКАЛЫ"]
var dst:=""
func _ready()->void:run.call_deferred()
func capture(name:String)->void:
 for i in 5:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if not img or img.is_empty():push_error("missing uniform proof frame");return
 img.save_png(dst+"/"+name+".png")
func label_at(w:Node2D,at:Vector2,value:String)->void:
 var lab:=Label.new();lab.text=value;lab.position=at;lab.mouse_filter=Control.MOUSE_FILTER_IGNORE
 VietnamTheme.apply_label(lab,true);lab.add_theme_font_size_override("font_size",9)
 lab.add_theme_color_override("font_color",Color("#f5e1af"));lab.add_theme_color_override("font_outline_color",Color("#24241a"));lab.add_theme_constant_override("outline_size",3)
 w.add_child(lab);lab.z_index=20
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://soviet-uniform-review")
 DirAccess.make_dir_recursive_absolute(dst)
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=SovietFaction.mark_seed(777,true);w.difficulty_index=7;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 for e in w.enemies():e.queue_free()
 var center:=p.global_position+Vector2(490,0)
 var best:=-10000
 var thickets:=w.current_room.get_node_or_null("JungleThickets") as JungleThickets
 var targets:Array[Vector2]=[w.plan.extract_pos,w.plan.landing_pos]
 for base in [w.plan.extract_pos,w.plan.landing_pos]:
  for rad in [120.,240.,420.,610.,760.]:
   for n in 16:targets.append(Vector2(base)+Vector2.from_angle(float(n)*TAU/16.)*float(rad))
 for target in targets:
   var score:=0
   for y in 4:
    for x in 5:
     var point:=target+Vector2(-144.+72.*float(x),-93.+62.*float(y))
     if w.is_spawn_pos_walkable(point,18.):score+=1
     if not w.current_room.is_ground_mark_surface(point,14.):score-=4
     if is_instance_valid(thickets) and thickets.has_live_brush_near(thickets.to_local(point),30.):score-=2
   for record in w.current_room._tree_draw_records.values():
    var canopy:Vector2=record.xf.origin
    if Rect2(target-Vector2(210,144),Vector2(420,285)).has_point(canopy):score-=4
   if score>best:best=score;center=target
 p.global_position=center+Vector2(-420,0)
 var units:Array[SovietUnit]=[]
 for y in 4:
  for x in 5:
   var u:=UNIT.instantiate() as SovietUnit
   u.role_id=ROLES[x];u.set_meta("appearance_biome",y+1)
   w.entities.add_child(u)
   u.global_position=center+Vector2(-144.+72.*float(x),-93.+62.*float(y))
   u.set_physics_process(false);u.visual_root.set_process(false)
   u.facing_direction=Vector2(.707,.707);u.visual_root._last_direction=u.facing_direction
   u.visual_root.queue_redraw()
   if u._appearance_variant!=y:
    push_error("habitat metadata does not reach live actor");get_tree().quit(1);return
   units.append(u)
 for y in 4:label_at(w,center+Vector2(-231.,-118.+62.*float(y)),HABITATS[y])
 for x in 5:label_at(w,center+Vector2(-164.+72.*float(x),-151.),["РЯДОВОЙ","РАЗВЕДЧИК","СВЯЗИСТ","ТЯЖЁЛЫЙ","КОМАНДИР"][x])
 var cam:=Camera2D.new();cam.position=center+Vector2(-34.,-22.);cam.zoom=Vector2.ONE*2.15;add_child(cam);cam.make_current();cam.force_update_scroll()
 await capture("uniform_diag")
 for unit in units:
  unit.facing_direction=Vector2.DOWN;unit.visual_root._last_direction=Vector2.DOWN;unit.visual_root.queue_redraw()
 await capture("uniform_front")
 for unit in units:
  unit.facing_direction=Vector2.RIGHT;unit.visual_root._last_direction=Vector2.RIGHT;unit.visual_root.queue_redraw()
 await capture("uniform_side")
 var unique_count:=0
 for id in ROLES:
  var signatures:Dictionary={}
  for habitat in 4:
   var key:="%s_%s_front_torso_false"%[id,habitat]
   var texture:Texture2D=ART._cache.get(key,null)
   if texture==null:push_error("texture cache missing "+key);get_tree().quit(1);return
   signatures[hash(texture.get_image().get_data())]=true
  if signatures.size()!=4:push_error("uniform appearance reused "+id);get_tree().quit(1);return
  unique_count+=signatures.size()
 print("SOV_UNIFORMS_PASS roles=5 habitats=4 unique_torsos=",unique_count," actual_units=",units.size())
 get_tree().quit(0)
