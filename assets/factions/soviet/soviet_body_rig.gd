extends Node2D
# Segmented presentation of the original C-7 artwork. The movement body
# remains separate; exact game hit zones follow the visible sprite parts.
const ORDER:Array[String]=["torso","head","upper_arm_left","forearm_left","upper_arm_right","forearm_right","thigh_left","shin_left","foot_left","thigh_right","shin_right","foot_right"]
const PARENTS:Dictionary={"torso":"root","head":"torso","upper_arm_left":"torso","forearm_left":"upper_arm_left","upper_arm_right":"torso","forearm_right":"upper_arm_right","thigh_left":"torso","shin_left":"thigh_left","foot_left":"shin_left","thigh_right":"torso","shin_right":"thigh_right","foot_right":"shin_right"}
const ZONE=preload("res://entities/limb_hit_zone.gd")
const LOOSE=preload("res://effects/detached_limb.gd")
const BLOOD_STREAM=preload("res://effects/blood_stream.gd")
const WOUND_CLIP=preload("res://assets/factions/shared/human_wound_clip.gdshader")
static var _wound_cache:Dictionary={}
var actor:SovietUnit
var _parts:Dictionary={}
var _zones:Dictionary={}
var _marks:Dictionary={}
var _hidden:Dictionary={}
var _frame_seen:Dictionary={}
var _parts_root:Node2D
var _zone_root:Node2D
var _order_index:=0
var _crawl:=false
var trauma:Dictionary={}
func configure(unit:SovietUnit)->void:
 actor=unit
 _parts_root=Node2D.new();_parts_root.name="Art";add_child(_parts_root)
 _zone_root=Node2D.new();_zone_root.name="HitZones";add_child(_zone_root)
func is_configured()->bool:return is_instance_valid(actor) and is_instance_valid(_parts_root)
func get_part(part:String)->Sprite2D:return _parts.get(part) as Sprite2D
func begin_frame(direction:Vector2)->void:
 _frame_seen.clear();_order_index=0
 var angle:float=(1.12 if direction.x>=0. else -1.12) if _crawl else 0.
 rotation=angle
 position=Vector2(-sin(angle)*16.,(cos(angle)*16.-7.) if _crawl else 0.)
func _limb(part:String)->String:
 if part=="head" or part=="rain_hood":return "head"
 if part=="guard_pad":return "arm_"+str(actor.get_meta("soviet_near_side","left"))
 if part.begins_with("upper_arm_") or part.begins_with("forearm_"):return "arm_"+part.get_slice("_",part.get_slice_count("_")-1)
 if part.begins_with("thigh_") or part.begins_with("shin_") or part.begins_with("foot_"):return "leg_"+part.get_slice("_",part.get_slice_count("_")-1)
 return "torso"
func _visible(key:String)->bool:
 if key in ["equipment","officer_board"] and _hidden.has("arm_left") and _hidden.has("arm_right"):return false
 return not _hidden.has(_limb(key))
func present(key:String,texture:Texture2D,p:Vector2,size:Vector2,angle:float,flip:float)->void:
 if not texture:return
 _frame_seen[key]=true
 var art:=get_part(key)
 if art==null:
  art=Sprite2D.new();art.centered=false;art.name=key
  _parts_root.add_child(art);_parts[key]=art
 if art.get_index()!=_order_index:_parts_root.move_child(art,_order_index)
 _order_index+=1
 if art.texture!=texture:art.texture=texture;art.offset=-texture.get_size()*.5
 art.position=p*.83;art.rotation=angle;art.scale=size*.83/texture.get_size()*Vector2(flip,1.)
 art.visible=_visible(key)
 if ORDER.has(key):
  var zone:=_zones.get(key) as LimbHitZone
  if zone==null:
   zone=ZONE.new();zone.name="Hit_"+key;_zone_root.add_child(zone);zone.configure(actor,key);_zones[key]=zone
  zone.position=art.position;zone.rotation=art.rotation
  var dims:=size*.83
  var cache_key:="soviet:%s:%s"%[key,str(dims)]
  if str(zone.get_meta("dims",""))!=cache_key:
   zone.set_meta("dims",cache_key);zone.update_rect(dims,dims*.5,cache_key)
  zone.set_active(art.visible and not actor.is_dead and not actor.get_meta("network_visual_puppet",false))
 _paint_part(key)
func end_frame()->void:
 for key in _parts:
  if not _frame_seen.has(key):
   _parts[key].hide()
   if _zones.has(key):_zones[key].set_active(false)
func set_crawling(value:bool)->void:_crawl=value
func set_part_visible(limb:String,show:bool)->void:
 if show:_hidden.erase(limb)
 else:_hidden[limb]=true
 for key in _parts:
  if _limb(key)==limb or key in ["equipment","officer_board"]:
   var art:Sprite2D=_parts[key];art.visible=_visible(key) and _frame_seen.has(key)
   if _zones.has(key):_zones[key].set_active(art.visible and not actor.is_dead and not actor.get_meta("network_visual_puppet",false))
func disable_hit_zones()->void:
 for zone in _zones.values():zone.set_active(false)
func update_death_pose(_progress:float,_direction:Vector2)->void:disable_hit_zones()
func part_at_world_point(p:Vector2)->String:
 var nearest:=INF;var best:="torso"
 for key in _zones:
  var zone:LimbHitZone=_zones[key]
  if zone.contains_world_point(p):
   var d:=zone.global_position.distance_squared_to(p)
   if d<nearest:nearest=d;best=key
 return best
func limb_at_world_point(p:Vector2)->String:return _limb(part_at_world_point(p))
func record_hit(state:Dictionary,part:String,point:Vector2,deep:bool,_force:float)->void:
 var art:=get_part(part)
 if not art or not art.texture or not ORDER.has(part):return
 var rect:=art.get_rect()
 var uv:=((art.to_local(point)-rect.position)/rect.size).clamp(Vector2(.02,.02),Vector2(.98,.98))
 var cell:=clampi(floori(uv.x*4.),0,3)+4*clampi(floori(uv.y*4.),0,3)
 var old:int=int(state.get(part+"@cells",0));var bit:=1<<cell
 deep=deep or (old&bit)!=0
 state[part+"@cells"]=old|bit|((bit<<16) if deep else 0)
 state[part]=(2 if deep or int(state.get(part,0))>>16==2 else 1)<<16
func apply_trauma(state:Dictionary,_animate:bool,_dir:Vector2)->void:
 trauma=state.duplicate()
 for key in ORDER:_paint_part(key)
static func _wound_texture(mask:int)->Texture2D:
 if _wound_cache.has(mask):return _wound_cache[mask]
 var image:=Image.create(48,48,false,Image.FORMAT_RGBA8)
 image.fill(Color.TRANSPARENT)
 for cell in 16:
  if (mask&(1<<cell))==0:continue
  var center:=Vector2i((cell%4)*12+6,floori(float(cell)/4.)*12+6)
  var deep:bool=(mask&(1<<(cell+16)))!=0
  for y in range(-4,5):
   for x in range(-4,5):
    if abs(x)+abs(y)>6:continue
    var p:=center+Vector2i(x,y)
    if p.x<0 or p.x>=48 or p.y<0 or p.y>=48:continue
    var shade:=Color("#63332e") if abs(x)+abs(y)>3 else (Color("#b66e56") if deep else Color("#873b30"))
    image.set_pixelv(p,shade)
 var tex:=ImageTexture.create_from_image(image)
 if _wound_cache.size()>=256:_wound_cache.clear()
 _wound_cache[mask]=tex
 return tex
func _paint_part(key:String)->void:
 var art:=get_part(key)
 if not art or not art.texture:return
 var burn:=clampi(int(trauma.get("burn",0)),0,3)
 var tint:=Color.WHITE.lerp(Color("#5f5046"),float(burn)*.17)
 if art.self_modulate!=tint:art.self_modulate=tint
 if not ORDER.has(key):return
 var mask:=int(trauma.get(key+"@cells",0))
 var patch:=_marks.get(key) as Sprite2D
 if mask==0:
  if is_instance_valid(patch):patch.hide()
  return
 if not patch:
  patch=Sprite2D.new();patch.centered=false;art.add_child(patch);_marks[key]=patch
  var clip:=ShaderMaterial.new();clip.shader=WOUND_CLIP;patch.material=clip
 if not patch.has_meta("silhouette") or patch.get_meta("silhouette")!=art.texture:
  patch.set_meta("silhouette",art.texture)
  (patch.material as ShaderMaterial).set_shader_parameter("part_silhouette",art.texture)
 if int(patch.get_meta("mask",-1))!=mask:
  patch.texture=_wound_texture(mask);patch.set_meta("mask",mask)
 patch.position=art.offset;patch.scale=art.texture.get_size()/Vector2(48,48)
 patch.self_modulate=tint
 patch.show()
func detach_limb(limb:String,dir:Vector2)->void:
 if _hidden.has(limb):return
 var names:Array[String]=[]
 for key in ORDER:
  if _limb(key)==limb and is_instance_valid(get_part(key)):names.append(key)
 if names.is_empty():set_part_visible(limb,false);return
 var parent:=actor.get_parent()
 if not is_instance_valid(parent):set_part_visible(limb,false);return
 var first:=get_part(names[0])
 var loose:=LOOSE.new();parent.add_child(loose);loose.global_position=first.global_position
 # Copy the already presented layer order, including purely decorative
 # headwear or arm cloth with no independent zone.
 for art:Sprite2D in _parts_root.get_children():
  var key:=str(art.name)
  if _limb(key)!=limb or not art.visible:continue
  var copy:=Sprite2D.new();copy.centered=false;copy.texture=art.texture;copy.offset=art.offset;copy.self_modulate=art.self_modulate
  loose.add_child(copy);copy.global_transform=art.global_transform
  if _marks.has(key) and _marks[key].visible:
   var source:Sprite2D=_marks[key]
   var patch:=Sprite2D.new();patch.centered=false;patch.texture=source.texture;copy.add_child(patch);patch.position=source.position;patch.scale=source.scale
   patch.self_modulate=source.self_modulate;patch.material=source.material.duplicate()
 if actor.get_tree().get_node_count_in_group("blood_streams")<12:
  var anchor:=Node2D.new();add_child(anchor);anchor.global_position=first.global_position
  var stream:=BLOOD_STREAM.new();stream.anchor=anchor;stream.actor=actor;stream.direction=dir.normalized();stream.speed=100.;stream.volume=12.;stream.duration=.58
  parent.add_child(stream)
  var anchor_ref:WeakRef=weakref(anchor)
  actor.get_tree().create_timer(.75).timeout.connect(func():
   var node=anchor_ref.get_ref()
   if is_instance_valid(node):node.queue_free())
 loose.kick(dir,actor.blood_ground(),limb)
 set_part_visible(limb,false)
# Sparse persistent game presentation state. Each row is a part byte and
# four-byte cell mask, including an optional burn-stage row.
func append_wire(packet:PackedByteArray,id:int)->void:
 for i in ORDER.size()+1:
  var mask:int=int(trauma.get("burn",0)) if i==ORDER.size() else int(trauma.get(ORDER[i]+"@cells",0))
  if mask==0:continue
  var at:=packet.size();packet.resize(at+9);packet.encode_u32(at,id);packet[at+4]=i;packet.encode_u32(at+5,mask)
func apply_wire(rows:Dictionary,fresh:bool)->void:
 var state:=trauma.duplicate();var splat:=Vector2.INF
 for idx in rows:
  if idx==ORDER.size():state["burn"]=clampi(int(rows[idx]),0,3);continue
  if idx<0 or idx>=ORDER.size():continue
  var key:=ORDER[idx]
  var value:int=int(rows[idx])
  if value==int(state.get(key+"@cells",0)):continue
  state[key+"@cells"]=value
  var art:=get_part(key)
  if not fresh and art and art.visible:splat=art.global_position
 actor.sync_trauma(state,false,Vector2.ZERO)
 if splat.is_finite() and not actor.is_dead:actor._spawn_localized_blood(splat,Vector2.ZERO,14.,false)
