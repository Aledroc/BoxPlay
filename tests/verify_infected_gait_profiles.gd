extends Node2D
# Direct native visual poses. No AI, attacks, damage or gameplay modifiers.
const TYPES:=["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]
var failures:=0
var exports:Array=[]
var textures:Dictionary={}
var path:=OS.get_environment("BL_GAIT_QA_OUT")
func check(ok:bool,msg:String)->void:
 print("INFECTED_GAIT ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func record_pose(rig:Node,label:String)->void:
 if path.is_empty():return
 var rows:Array=[]
 for name in rig.ORDER:
  var art:Sprite2D=rig.get_part(name)
  if not art.is_visible_in_tree() or not art.texture:continue
  var t:=art.global_transform
  var key:=str(art.texture.get_instance_id())
  if not textures.has(key):
   var im:=art.texture.get_image()
   if im.is_compressed():im.decompress()
   im.save_png(path+"/"+key+".png")
   textures[key]=true
  var rect:=art.get_rect()
  var z:=art.z_index
  var ancestor:=art.get_parent()
  while ancestor!=rig and ancestor is CanvasItem:
   z+=ancestor.z_index;ancestor=ancestor.get_parent()
  rows.append({"path":key+".png","z":z,"order":rows.size(),"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"x":[t.x.x,t.x.y],"y":[t.y.x,t.y.y],"origin":[t.origin.x,t.origin.y],"flip_h":art.flip_h,"flip_v":art.flip_v})
 exports.append({"id":label,"rows":rows})
func signature(rig:Node)->Array[float]:
 var a:Array[float]=[]
 for limb in ["torso","head","upper_arm_left","forearm_right","thigh_left","shin_right","foot_left"]:
  a.append(snappedf(rig._bones[limb].rotation,.0001))
  a.append(snappedf(rig._bones[limb].position.x,.0001))
 return a
func run()->void:
 if not path.is_empty():DirAccess.make_dir_recursive_absolute(path)
 var kind_profiles:Dictionary={}
 for kind in TYPES:
  var actor:CreatureBase=load("res://entities/"+kind+".tscn").instantiate()
  add_child(actor);actor.set_physics_process(false);actor.visual_root.set_process(false)
  var rig:Node=actor.visual_root.get("_body_rig")
  if not rig.is_configured():check(false,"missing rig "+kind);continue
  # Existing host registry ID versus the replica's equivalent local meta.
  actor.set_meta("net_id",17);actor.visual_root._sync_visuals(.035)
  var host_profile:int=rig.gait_variant
  var host_appearance:int=rig.appearance_variant
  var host_head:Texture2D=rig.get_part("head").texture
  actor.remove_meta("net_id");actor.set_meta("gait_visual_id",17);actor.visual_root._sync_visuals(.035)
  var identity_ok:bool=host_profile==2 and rig.gait_variant==host_profile and host_appearance==int(kind in ["runner","zombie","screamer","spitter","swamper","bomber","tank","devil"]) and rig.appearance_variant==host_appearance and rig.get_part("head").texture==host_head
  var hp:=actor.health;var speed:=actor.speed
  var signatures:Array=[]
  var crawl_signatures:Array=[]
  var valid:=identity_ok
  for variant in 3:
   rig.set_gait_identity(variant,"normal")
   if rig.gait_variant!=variant or rig.appearance_variant!=int(kind in ["runner","zombie","screamer","spitter","swamper","bomber","tank","devil"] and variant!=0):valid=false
   for d in 8:
    rig.reset_life_pose()
    var f:=Vector2.from_angle(d*PI/4.)
    for frame in 14:
     rig.update_pose(d,f,f*85.,false,false,.035,Color.WHITE)
     for limb in rig.ORDER:
      var art:Sprite2D=rig.get_part(limb)
      valid=valid and art.visible and art.scale.is_equal_approx(Vector2(.5,.5)) and art.global_position.is_finite()
    var region:AtlasTexture=rig.get_part("head").texture
    var expected_path:String=rig._skin_data["atlas"] if variant==0 or kind not in ["runner","zombie","screamer","spitter","swamper","bomber","tank","devil"] else "res://assets/characters/skeletons/variants/%s_%s.webp"%[kind,rig.BIOME_APPEARANCES[rig.appearance_biome]]
    valid=valid and region.atlas.resource_path==expected_path
    var rect:Array=rig._skin_data["directions"][str(d)]["head"]["independent_rect"]
    valid=valid and region.region==Rect2(rect[0],rect[1],rect[2],rect[3])
    if d==6:valid=valid and rig._bones["foot_right"].global_position.x-rig._bones["foot_left"].global_position.x>2.
    if d==1:
     signatures.append(signature(rig))
     record_pose(rig,kind+" · "+str(variant+1))
   rig.reset_life_pose();rig.set_part_visible("leg_left",false);rig.set_crawling(true)
   for frame in 24:rig.update_pose(0,Vector2.RIGHT,Vector2.RIGHT*32.,false,false,.035,Color.WHITE)
   valid=valid and rig._crawl_blend>.99 and not rig.get_part("foot_left").is_visible_in_tree()
   crawl_signatures.append(signature(rig))
   if variant==1:record_pose(rig,kind+" · crawl")
   rig.reset_life_pose()
  check(valid and hp==actor.health and speed==actor.speed and signatures[0]!=signatures[1] and signatures[1]!=signatures[2] and crawl_signatures[0]!=crawl_signatures[2],kind+" 3 distinct pose identities; native appearance and ground unchanged")
  kind_profiles[kind]=str(rig._visual_gait)+str(rig._visual_pose)+str(rig._visual_crawl)
  actor.queue_free()
  await get_tree().process_frame
 check(kind_profiles.values().size()==TYPES.size() and kind_profiles.values().all(func(v):return kind_profiles.values().count(v)==1),"all eight profiles are unique")
 var boss:CreatureBase=load("res://entities/queen.tscn").instantiate()
 add_child(boss);boss.set_physics_process(false);boss.visual_root.set_process(false)
 boss.velocity=Vector2(70,0)
 var v:Node=boss.visual_root
 for i in 12:v._update_queen_motion(.033)
 check(v._queen_gait_strength>.9 and absf(v.char_sprite.rotation)>.001,"queen uses separate grounded swaying locomotion")
 boss.velocity=Vector2.ZERO
 for i in 15:v._update_queen_motion(.033)
 check(v._queen_gait_strength<.01 and is_zero_approx(v.char_sprite.rotation),"queen stops without residual tilt")
 if not path.is_empty():
  var f:=FileAccess.open(path+"/poses.json",FileAccess.WRITE);f.store_string(JSON.stringify(exports))
 print("INFECTED_GAIT_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
