extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
const BEFORE:=preload("res://tests/fixtures/delta_human_art_before.gd")
const AFTER:=preload("res://assets/factions/vietnam/vietnam_human_art.gd")
var dst:=""
var failed:=false
func ck(value:bool,label:String)->void:
 print("DELTA_DISTINCT ",label," ok=",value)
 if not value:failed=true
func _ready()->void:run.call_deferred()
func capture(id:String)->void:
 for i in 3:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if img and not img.is_empty():img.save_png(dst+"/"+id+".png")
func pose(actor:VietnamUnit,dir:Vector2,old:bool)->void:
 var rig=actor.visual_root._body_rig
 rig.begin_frame(dir)
 if old:BEFORE.render(actor.visual_root,actor.role_id,0,dir,0.,0.,0.,0.,false)
 else:AFTER.render(actor.visual_root,actor.role_id,0,dir,0.,0.,0.,0.,false)
 rig.end_frame()
func snapshot(actor:VietnamUnit)->Dictionary:
 var rig=actor.visual_root._body_rig
 var data:Dictionary={}
 for key in rig._parts:
  var part:Sprite2D=rig._parts[key]
  if not part.visible:continue
  data[key]={"image":part.texture.get_image().get_data(),"position":part.position,"scale":part.scale,"rotation":part.rotation}
 return data
func dims(actor:VietnamUnit)->Dictionary:
 var rig=actor.visual_root._body_rig
 var out:Dictionary={}
 for key in rig.ORDER:out[key]=rig._zones[key].get_meta("dims")
 return out
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://delta-distinct")
 DirAccess.make_dir_recursive_absolute(dst)
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=FactionRegistry.mark_seed(777,VietnamFaction.ID);w.difficulty_index=7;get_tree().root.add_child(w);get_tree().current_scene=w
 for i in 9:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 if p.airlift_active:p.finish_airlift()
 for e in w.enemies():e.queue_free()
 await get_tree().process_frame
 var origin:Vector2=p.global_position
 var center:=origin;var best:=-10000
 for radius in [320.,460.,650.,850.,1050.]:
  for j in 24:
   var at:=origin+Vector2.from_angle(float(j)*TAU/24.)*float(radius)
   var score:=0
   for r in 4:
    for c in 8:
     var point:=at+Vector2(-203.+58.*c,-110.+68.*r)
     if w.is_spawn_pos_walkable(point,10.):score+=1
     if not w.current_room.is_ground_mark_surface(point,12.):score-=3
   for rec in w.current_room._tree_draw_records.values():
    var canopy:Vector2=rec.xf.origin
    if Rect2(at-Vector2(268,180),Vector2(536,360)).has_point(canopy):score-=2
   if score>best:best=score;center=at
 p.global_position=center+Vector2(-700,700)
 p.hide()
 var roles:Array[String]=["vn_bamboo","vn_weaver","vn_shadow","vn_gong"]
 var names:Array[String]=["БАМБУК A","ПЛЕТЕНЬ","ТЕНЬ","ГОНГ"]
 var dirs:Array[Vector2]=[Vector2.DOWN,Vector2(.707,.707),Vector2.RIGHT,Vector2(.707,-.707),Vector2.UP,Vector2(-.707,-.707),Vector2.LEFT,Vector2(-.707,.707)]
 var actors:Array[VietnamUnit]=[]
 var before_dims:Array[Dictionary]=[]
 var reference_snap:Dictionary={}
 for row in 4:
  var label:=Label.new();label.text=names[row];label.position=center+Vector2(-313.,-136.+68.*row);label.add_theme_font_override("font",VietnamTheme.FONT_BOLD);label.add_theme_font_size_override("font_size",12);label.add_theme_color_override("font_color",Color("#dec995"));label.add_theme_color_override("font_outline_color",Color("#20251b"));label.add_theme_constant_override("outline_size",3);label.z_index=9;w.add_child(label)
  for col in dirs.size():
   var actor:=w.spawn_vietnam(center+Vector2(-203.+58.*col,-110.+68.*row),roles[row])
   if not is_instance_valid(actor):continue
   actor.set_physics_process(false);actor.visual_root.set_process(false);actor.velocity=Vector2.ZERO;actor._appearance_variant=0;actor.facing_direction=dirs[col]
   pose(actor,dirs[col],true);actors.append(actor);before_dims.append(dims(actor))
   # Same actor, actual directional texture. Check unchanged A, Shadow,
   # and held decorative props at one representative direction.
   if col==1:reference_snap[roles[row]]=snapshot(actor)
 ck(actors.size()==32,"four actual roles, eight directions")
 if actors.size()!=32:get_tree().quit(1);return
 var cam:=Camera2D.new();cam.position=center+Vector2(0,-10);cam.zoom=Vector2.ONE*1.04;get_tree().root.add_child(cam);cam.make_current();cam.force_update_scroll()
 await capture("before")
 var same_dims:=true
 for row in 4:
  for col in 8:
   var i:int=row*8+col
   pose(actors[i],dirs[col],false)
   var old_dims:Dictionary=before_dims[i]
   same_dims=same_dims and old_dims.size()==12 and dims(actors[i])==old_dims
 var unchanged:=true;var props:=true
 for row in 4:
  var actor:=actors[row*8+1]
  var old:Dictionary=reference_snap[roles[row]]
  var current:=snapshot(actor)
  if roles[row] in ["vn_bamboo","vn_shadow"]:unchanged=unchanged and old==current
  props=props and old.has("equipment") and current.has("equipment") and old.equipment.image==current.equipment.image
 var before_weaver:Dictionary=reference_snap["vn_weaver"];var after_weaver:=snapshot(actors[9])
 var before_gong:Dictionary=reference_snap["vn_gong"];var after_gong:=snapshot(actors[25])
 ck(unchanged and props,"Bamboo A and Shadow identical; all held art exact")
 ck(same_dims,"same original twelve base zone dimensions across render")
 ck(before_weaver.rain_hood.image!=after_weaver.rain_hood.image and before_weaver.role_outer.scale!=after_weaver.role_outer.scale and before_gong.head.image!=after_gong.head.image,"targeted Weaver hat/basket and Gong head shapes differ")
 await capture("after")
 print("DELTA_DISTINCT_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
