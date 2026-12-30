extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failed:=false
var dst:=""
var w:MissionWorld
var p:PlayerEntity
var cam:Camera2D
var labels:Array[Label]=[]
func ck(value:bool,label:String)->void:
 print("DELTA_POSE ",label," ok=",value)
 if not value:failed=true
func _ready()->void:run.call_deferred()
func capture(id:String)->void:
 for i in 4:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if img and not img.is_empty():img.save_png(dst+"/"+id+".png")
func wait_for(pred:Callable,seconds:float)->bool:
 var deadline:=Time.get_ticks_msec()+int(seconds*1000.)
 while not pred.call() and Time.get_ticks_msec()<deadline:await get_tree().process_frame
 return pred.call()
func clean()->void:
 for e in w.enemies():e.queue_free()
 for group in ["delta_game_warning","delta_game_traps","delta_game_bursts"]:
  for item in get_tree().get_nodes_in_group(group):item.queue_free()
 for label in labels:
  if is_instance_valid(label):label.queue_free()
 labels.clear()
 await get_tree().process_frame
func focus(position:Vector2,zoom:float=1.5)->void:
 cam.position=position;cam.zoom=Vector2.ONE*zoom;cam.reset_smoothing();cam.force_update_scroll()
func label_at(title:String,pt:Vector2)->void:
 var label:=Label.new();label.text=title;label.position=pt;label.add_theme_font_override("font",VietnamTheme.FONT_BOLD);label.add_theme_font_size_override("font_size",12);label.add_theme_color_override("font_color",Color("#dec995"));label.add_theme_color_override("font_outline_color",Color("#20251b"));label.add_theme_constant_override("outline_size",3);label.z_index=9
 w.add_child(label);labels.append(label)
# Exact old compositor fixture: old cached diamond stamp on the same
# already-authored 16-cell state, before clipping and tinted marks.
func legacy_wound(mask:int)->Texture2D:
 var img:=Image.create(48,48,false,Image.FORMAT_RGBA8);img.fill(Color.TRANSPARENT)
 for cell in 16:
  if (mask&(1<<cell))==0:continue
  var center:=Vector2i((cell%4)*12+6,floori(float(cell)/4.)*12+6)
  var deep:bool=(mask&(1<<(cell+16)))!=0
  for y in range(-4,5):
   for x in range(-4,5):
    if abs(x)+abs(y)>6:continue
    var pnt:=center+Vector2i(x,y)
    var shade:=Color("#63332e") if abs(x)+abs(y)>3 else (Color("#b66e56") if deep else Color("#873b30"))
    img.set_pixelv(pnt,shade)
 return ImageTexture.create_from_image(img)
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://delta-native-poses")
 DirAccess.make_dir_recursive_absolute(dst)
 w=WORLD.instantiate() as MissionWorld
 w.mission_seed=FactionRegistry.mark_seed(777,VietnamFaction.ID);w.difficulty_index=7;get_tree().root.add_child(w);get_tree().current_scene=w
 for i in 9:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 p=w._get_local_player();p.skin_id="leon";p.use_mouse_aim=false;p.set_physics_process(false)
 if p.airlift_active:p.finish_airlift()
 await clean()
 cam=Camera2D.new();get_tree().root.add_child(cam);cam.make_current()
 # Three comparable actual actors on a clear mission surface.
 var origin:Vector2=p.global_position
 var center:=origin;var best:=-10000
 for radius in [320.,460.,650.,850.]:
  for j in 24:
   var at:=origin+Vector2.from_angle(float(j)*TAU/24.)*float(radius)
   var score:=0
   for off in [Vector2(-85,0),Vector2.ZERO,Vector2(85,0),Vector2(-85,75),Vector2(0,75),Vector2(85,75)]:
    if w.is_spawn_pos_walkable(at+off,10.):score+=1
    if not w.current_room.is_ground_mark_surface(at+off,12.):score-=3
   for rec in w.current_room._tree_draw_records.values():
    var canopy:Vector2=rec.xf.origin
    if Rect2(at-Vector2(150,90),Vector2(300,190)).has_point(canopy):score-=2
   if score>best:best=score;center=at
 p.global_position=center+Vector2(0,450)
 var actors:Array[CreatureBase]=[]
 var z:=w.spawn_zombie(center+Vector2(-85,0),"normal",false)
 var sov:=w.spawn_soviet(center,"sov_guard")
 var vn:=w.spawn_vietnam(center+Vector2(85,0),"vn_weaver")
 actors.assign([z,sov,vn])
 for a in actors:a.set_physics_process(false)
 for i in 3:await get_tree().process_frame
 var zr=z.visual_root._body_rig
 z.set_meta("gait_visual_id",4);z.set_meta("appearance_biome",2);zr.set_gait_identity(4,"normal",2)
 var sr=sov.visual_root._body_rig
 var vr=vn.visual_root._body_rig
 sov._appearance_variant=2;vn._appearance_variant=2
 var dirs:Array[Vector2]=[Vector2.DOWN,Vector2(.707,.707),Vector2.RIGHT,Vector2(.707,-.707),Vector2.UP,Vector2(-.707,-.707),Vector2.LEFT,Vector2(-.707,.707)]
 var moving_ok:=true
 for dir in dirs:
  for a in actors:
   a.facing_direction=dir;a.velocity=dir*60.
   if a==z:z.visual_root._sync_visuals(.10)
   else:
    a.visual_root._last_direction=dir;a.visual_root._phase=PI*.5;a.visual_root.refresh_human_pose()
  var sfoot:Vector2=sr.get_part("foot_left").position;var vfoot:Vector2=vr.get_part("foot_left").position
  sov.visual_root._phase=PI*1.5;sov.visual_root.refresh_human_pose()
  vn.visual_root._phase=PI*1.5;vn.visual_root.refresh_human_pose()
  moving_ok=moving_ok and sfoot.distance_to(sr.get_part("foot_left").position)>.3 and vfoot.distance_to(vr.get_part("foot_left").position)>.3
 ck(moving_ok and sr._zones.size()==12 and vr._zones.size()==12,"eight directions, articulated motion and existing body layout")
 for a in actors:
  a.facing_direction=Vector2(.707,.707);a.velocity=Vector2.ZERO
  if a==z:z.visual_root._sync_visuals(.10)
  else:a.visual_root._last_direction=a.facing_direction;a.visual_root.refresh_human_pose()
 focus(center+Vector2(0,-18),2.0)
 label_at("ЗАРАЖЁННЫЙ",center+Vector2(-122,16));label_at("С-7",center+Vector2(-12,16));label_at("ДЕЛЬТА",center+Vector2(62,16))
 await capture("life_movement")
 # 2. Compare the exact old overlay compositing to the fixed one on the
 # same real actors/camera, and ensure the existing state does not reset.
 var torso_mask:int=(1<<5)|(1<<10)|(1<<26)
 var head_mask:int=(1<<6)|(1<<9)|(1<<22)
 var stain:={"burn":3,"torso@cells":torso_mask,"head@cells":head_mask}
 sov.sync_trauma(stain,false,Vector2.ZERO);vn.sync_trauma(stain,false,Vector2.ZERO)
 z.sync_trauma({"burn":3},false,Vector2.ZERO)
 var materials:Array=[]
 for rig in [sr,vr]:
  for key in ["torso","head"]:
   var patch:Sprite2D=rig._marks[key]
   materials.append([patch,patch.material,patch.self_modulate,patch.texture])
   patch.texture=legacy_wound(int(stain[key+"@cells"]));patch.material=null;patch.self_modulate=Color.WHITE
 # Freeze the visual frame for this controlled compositor A/B only.
 sov.visual_root.set_process(false);vn.visual_root.set_process(false)
 await capture("life_wound_before")
 for row in materials:
  row[0].material=row[1];row[0].self_modulate=row[2];row[0].texture=row[3]
 var clipped:=true
 for rig in [sr,vr]:
  for key in ["torso","head"]:
   var patch:Sprite2D=rig._marks[key]
   clipped=clipped and patch.material is ShaderMaterial and patch.self_modulate==rig.get_part(key).self_modulate and patch.material.get_shader_parameter("part_silhouette")==rig.get_part(key).texture
 ck(clipped and sr.trauma==stain and vr.trauma==stain,"wounds clipped by native silhouette and persistent burn tint")
 await capture("life_wound_after")
 # Changing direction keeps the exact mask; an explicit cleared row
 # hides only that mark (does not change any damage calculation).
 for a in [sov,vn]:
  a.visual_root._last_direction=Vector2.LEFT;a.visual_root.refresh_human_pose()
  var rig=a.visual_root._body_rig
  ck(int(rig.trauma["torso@cells"])==torso_mask and rig._marks.torso.material.get_shader_parameter("part_silhouette")==rig.get_part("torso").texture,"direction updates visual clip only")
  a.sync_trauma({"burn":3,"head@cells":head_mask},false,Vector2.ZERO)
  ck(not rig._marks.torso.visible and rig._marks.head.visible,"cleared visual row cannot leave stale patch")
  a.sync_trauma(stain,false,Vector2.ZERO)
  a.apply_limb_mask(8,false);a.visual_root._last_direction=Vector2.LEFT;a.visual_root.refresh_human_pose()
  ck(not rig.get_part("foot_left").visible and absf(rig.rotation)>1.,"crawl presentation retains hidden part")
  a.visual_root.set_process(true)
 z.apply_limb_mask(8,false);z.velocity=Vector2.LEFT*14.;z.visual_root._sync_visuals(.10)
 await capture("life_crawl")
 # 3. Fresh guest corpse and host lifecycles, no fake hit/damage math.
 # Snapshot order is the same as WorldScene._apply_world_snapshot:
 # final facing, mask, dead bit, trauma.
 var fresh_s:=w._create_net_enemy("sov_guard",9001,center+Vector2(0,78),3) as SovietUnit
 var fresh_v:=w._create_net_enemy("vn_shadow",9002,center+Vector2(85,78),3) as VietnamUnit
 if not is_instance_valid(fresh_s) or not is_instance_valid(fresh_v):ck(false,"fresh replicas");get_tree().quit(1);return
 fresh_s.facing_direction=Vector2.LEFT;fresh_v.facing_direction=Vector2.LEFT
 fresh_s.apply_limb_mask(8,false);fresh_v.apply_limb_mask(8,false)
 fresh_v.visual_root._lift=14.;fresh_v.visual_root.position.y=-14.
 fresh_v.visual_root._ground_anchor.position.y=14.;fresh_v.visual_root._cast.position.y=14.
 fresh_s.apply_replica_death_visual(true);fresh_v.apply_replica_death_visual(true)
 fresh_s.sync_trauma(stain,false,Vector2.ZERO);fresh_v.sync_trauma(stain,false,Vector2.ZERO)
 var replica_ok:=true
 for a in [fresh_s,fresh_v]:
  var rig=a.visual_root._body_rig
  replica_ok=replica_ok and a.is_dead and a.visual_root._last_direction==Vector2.LEFT and not rig.get_part("foot_left").visible and absf(a.visual_root.rotation+rig.rotation+.95)<.02
  for zone in rig._zones.values():replica_ok=replica_ok and not zone._enabled
 ck(replica_ok and is_zero_approx(fresh_v.visual_root.position.y) and fresh_v.blood_ground().distance_to(fresh_v.global_position)<.1,"fresh guest corpse grounded, correct facing, crawl tilt not doubled")
 var atlas:Texture2D=(zr.get_part("torso").texture as AtlasTexture).atlas
 var original_s:Texture2D=sr.get_part("torso").texture
 var original_v:Texture2D=vr.get_part("torso").texture
 z.die();sov.die();vn.die()
 await get_tree().create_timer(.30).timeout
 z.visual_root._sync_visuals(.10)
 var same:bool=(zr.get_part("torso").texture as AtlasTexture).atlas==atlas and sr.get_part("torso").texture==original_s and vr.get_part("torso").texture==original_v
 ck(same and not sr.get_part("foot_left").visible and not vr.get_part("foot_left").visible,"corpse retains selected native art and missing part")
 ck(absf(sov.visual_root.rotation+sr.rotation)<=1.05 and absf(vn.visual_root.rotation+vr.rotation)<=1.05,"host crawler corpse does not double-rotate")
 label_at("ХОСТ",center+Vector2(-143,-25));label_at("ГОСТЬ",center+Vector2(-10,96))
 focus(center+Vector2(0,17),1.75)
 await capture("life_corpses")
 print("FACTION_LIFE_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
