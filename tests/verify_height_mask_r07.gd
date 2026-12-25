extends Node2D
## Actual height-aware visual meshes, one unchanged virtual light origin.
## Purely rendered beam orientation, no gameplay aim or item actions.
var checks:=0
var failures:=0
var output:=""
var samples:Array=[]
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;print("HEIGHT_MASK_FAIL ",msg)
func _ready()->void:
 output=OS.get_environment("BL_HEIGHT_DIAGNOSTIC")
 if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
 call_deferred("run")
func find_cast(root:Node,tag:String="")->Polygon2D:
 for n in get_tree().get_nodes_in_group(GameGroundShadow.GROUP):
  if not n is Polygon2D or not root.is_ancestor_of(n) or not n.has_meta("source_art"):continue
  var art:=n.get_meta("source_art") as Sprite2D
  if tag.is_empty() or tag in str(art.name).to_lower() or tag in art.texture.resource_path.to_lower():return n
 return null
func make_beam(pos:Vector2)->PointLight2D:
 var lamp:=PointLight2D.new();lamp.texture=GameGroundShadow.BEAM_ART;lamp.texture_scale=.88;lamp.offset=Vector2(140.8,0.);lamp.energy=1.
 add_child(lamp);lamp.global_position=pos;lamp.add_to_group(GameGroundShadow.CHEST_LIGHTS);return lamp
func beam_at(mat:ShaderMaterial,img:Image,p:Vector2)->float:
 var x:=Vector3(mat.get_shader_parameter("beam_uv_x"));var y:=Vector3(mat.get_shader_parameter("beam_uv_y"))
 var uv:=Vector2(x.x*p.x+x.y*p.y+x.z,y.x*p.x+y.y*p.y+y.z)
 if uv.x<0. or uv.y<0. or uv.x>=1. or uv.y>=1.:return 0.
 return smoothstep(.012,.30,img.get_pixel(clampi(int(uv.x*img.get_width()),0,img.get_width()-1),clampi(int(uv.y*img.get_height()),0,img.get_height()-1)).a*float(mat.get_shader_parameter("beam_energy")))
func mask_area(mask:Sprite2D)->float:
 var data:Dictionary=mask.get_meta("height_data");var img:Image=data.image
 var mat:=mask.material as ShaderMaterial;var beam:Image=(mat.get_shader_parameter("beam_texture") as Texture2D).get_image();var total:=0.
 for y in range(0,img.get_height(),2):
  for x in range(0,img.get_width(),2):
   var c:=img.get_pixel(x,y)
   if c.a<.02:continue
   var orig:=Vector2(data.source_min)+Vector2(c.r,c.g)/maxf(c.a,.001)*Vector2(data.source_extent)
   var q:=Vector2(data.origin)+Vector2(x+.5,y+.5)*float(data.unit)
   total+=c.a*minf(beam_at(mat,beam,orig),beam_at(mat,beam,q))
 return total
func export_case(label:String,index:int,cast:Polygon2D,local:Polygon2D,lamp:PointLight2D,parts:Array)->void:
 if output.is_empty():return
 var art_data:Array=[]
 for i in parts.size():
  var art:=parts[i] as Sprite2D
  if not is_instance_valid(art) or not art.is_visible_in_tree() or not art.texture:continue
  var img:=GameGroundShadow._source(art).get_image();if not img:continue
  if art.flip_h:img.flip_x()
  if art.flip_v:img.flip_y()
  var file:="%s-%s-art-%d.png"%[label,index,i];img.save_png(output.path_join(file))
  var rect:=art.get_rect();var a:=art.to_global(rect.position);var b:=art.to_global(rect.position+Vector2(rect.size.x,0.));var c:=art.to_global(rect.position+Vector2(0.,rect.size.y))
  art_data.append({"file":file,"a":[a.x,a.y],"b":[b.x,b.y],"c":[c.x,c.y],"z":art.z_index})
 var sky_points:Array=[]
 var sky_shape:=cast.get_node_or_null("ActorFoundation") as Polygon2D
 var poly:=sky_shape if is_instance_valid(sky_shape) else cast
 for q in poly.polygon:
  var p:=poly.to_global(q);sky_points.append([p.x,p.y])
 var shade:=local.get_node_or_null("HeightAlphaProjection") as Sprite2D if is_instance_valid(local) else null
 var record:Dictionary={"label":label,"side":str(index),"images":art_data,"sky":sky_points,"sky_alpha":cast.modulate.a,"light":[lamp.global_position.x,lamp.global_position.y],"shadows":[],"local":sky_points}
 var sky_mesh:=cast.get_node_or_null("AlphaProjection") as MeshInstance2D
 if is_instance_valid(sky_mesh) and sky_mesh.mesh:
  var file:="%s-%d-sky.png"%[label,index];sky_mesh.texture.get_image().save_png(output.path_join(file))
  var arrays:=sky_mesh.mesh.surface_get_arrays(0);var positions:Array=[];var uvs:Array=[];var indices:Array=[]
  for vertex in arrays[Mesh.ARRAY_VERTEX]:
   var p:=sky_mesh.to_global(vertex);positions.append([p.x,p.y])
  for uv in arrays[Mesh.ARRAY_TEX_UV]:uvs.append([uv.x,uv.y])
  for idx in arrays[Mesh.ARRAY_INDEX]:indices.append(idx)
  record["shadows"].append({"file":file,"positions":positions,"uvs":uvs,"indices":indices,"bases":[],"alpha":cast.modulate.a,"kind":"sky"})
 if is_instance_valid(shade) and shade.has_meta("height_data"):
  var data:Dictionary=shade.get_meta("height_data");var mat:=shade.material as ShaderMaterial
  var filename:="%s-%d-height.png"%[label,index];(data.image as Image).save_png(output.path_join(filename))
  var beamfile:="%s-%d-beam.png"%[label,index];lamp.texture.get_image().save_png(output.path_join(beamfile))
  var inv:=lamp.global_transform.affine_inverse();var sz:=Vector2(lamp.texture.get_size())*lamp.texture_scale
  var rowsx:=Vector3(inv.x.x/sz.x,inv.y.x/sz.x,(inv.origin.x-lamp.offset.x)/sz.x+.5)
  var rowsy:=Vector3(inv.x.y/sz.y,inv.y.y/sz.y,(inv.origin.y-lamp.offset.y)/sz.y+.5)
  record["height_mask"]={"file":filename,"visible":local.visible,"origin":[data.origin.x,data.origin.y],"unit":data.unit,"source_min":[data.source_min.x,data.source_min.y],"source_extent":[data.source_extent.x,data.source_extent.y],"beam_file":beamfile,"x":[rowsx.x,rowsx.y,rowsx.z],"y":[rowsy.x,rowsy.y,rowsy.z],"energy":lamp.energy*2.,"height":data.height,"reach":data.reach,"supports":data.supports,"hits":data.support_hits,"build_usec":data.build_usec}
 else:
  var beamfile:="%s-%d-beam.png"%[label,index];lamp.texture.get_image().save_png(output.path_join(beamfile))
  var inv:=lamp.global_transform.affine_inverse();var sz:=Vector2(lamp.texture.get_size())*lamp.texture_scale
  record["height_mask"]={"visible":false,"beam_file":beamfile,"x":[inv.x.x/sz.x,inv.y.x/sz.x,(inv.origin.x-lamp.offset.x)/sz.x+.5],"y":[inv.x.y/sz.y,inv.y.y/sz.y,(inv.origin.y-lamp.offset.y)/sz.y+.5],"energy":lamp.energy*2.}
 samples.append(record)
func verify_static(cast:Polygon2D,label:String)->Dictionary:
 if not is_instance_valid(cast):ck(false,label+" source");return {}
 var art:=cast.get_meta("source_art") as Sprite2D
 var ground:Vector2=cast.get_parent().to_global(cast.get_meta("shadow_ground_anchor"))
 var lamp:=make_beam(ground-Vector2(92.,12.));await get_tree().process_frame
 GameGroundShadow.apply_phase(get_tree(),450.,true)
 var sky_xf:=cast.transform;var sky_alpha:=cast.modulate.a;var values:Array[float]=[];var first_texture:=0;var evidence:Dictionary={};var build_ms:=0.
 for i in 9:
  lamp.rotation=lerpf(-1.0,1.0,float(i)/8.)
  GameGroundShadow._light_frame=-1;var before:=Time.get_ticks_usec();GameGroundShadow._update_static_art(cast);build_ms=maxf(build_ms,float(Time.get_ticks_usec()-before)*.001)
  var local:=cast.get_meta("local_art_cast") as Polygon2D if cast.has_meta("local_art_cast") else null
  ck(cast.transform.is_equal_approx(sky_xf) and is_equal_approx(cast.modulate.a,sky_alpha),label+" stable sky at visual beam angle "+str(i))
  if is_instance_valid(local) and local.visible:
   var mask:=local.get_node_or_null("HeightAlphaProjection") as Sprite2D
   if is_instance_valid(mask) and mask.has_meta("height_data"):
    var data:Dictionary=mask.get_meta("height_data");var tid:=mask.texture.get_instance_id()
    if first_texture==0:first_texture=tid;evidence=data;ck(data.base_error<.001 and int(data.support_hits)>=int(data.supports)*.80 and float(data.reach)>10.,label+" actual alpha mask includes whole lower support and distant upper shape")
    ck(tid==first_texture,label+" fixed origin does not rebuild or move entire local silhouette when beam rotates")
    values.append(mask_area(mask))
   else:values.append(0.)
  else:values.append(0.)
  export_case(label,i,cast,local,lamp,[art])
 ck(values.size()==9 and values.max()>3. and values.min()<values.max()*.12,label+" only lit ground-column/receiver portion shows actual computed mask")
 print("HEIGHT_MASK ",label," mask=",values," cached_update_max_ms=",build_ms," first_build_ms=",float(evidence.get("build_usec",0))*.001," supports=",evidence.get("supports",0)," hits=",evidence.get("support_hits",0)," height=",evidence.get("height",0.)," opaque_reach=",evidence.get("reach",0.))
 lamp.queue_free();await get_tree().process_frame;GameGroundShadow._light_frame=-1;GameGroundShadow._update_static_art(cast)
 return evidence
func run()->void:
 GameGroundShadow.force_sync_masks=true
 var l:=load("res://world/lobby_world.tscn").instantiate() as LobbyWorld;add_child(l);l.set_physics_process(false)
 var camp:=l.current_room as LobbyVietnamRoom;camp.set_process(false)
 for n in get_tree().get_nodes_in_group(GameGroundShadow.ART_LIGHTS):n.enabled=false
 for p in l.players:
  if p is PlayerEntity:p.get_node("ChestFlashlight").set_process(false);p.get_node("ChestFlashlight").lamp.enabled=false
 var tower:=await verify_static(find_cast(camp,"prop_tower"),"tower")
 var hero:=l._get_local_player();var vis:=hero.visual_root;vis.set_process(false);hero.set_physics_process(false);hero.velocity=Vector2.ZERO;hero.facing_direction=Vector2.DOWN;vis._sync_visuals(.2)
 var a_cast:=vis._actor_sky_shadow as Polygon2D;var ground:Vector2=a_cast.get_parent().to_global(Vector2(a_cast.get_meta("shadow_ground_anchor")))
 var lamp:=make_beam(ground-Vector2(65.,10.));GameGroundShadow.apply_phase(get_tree(),450.,true)
 var sky_xf:=a_cast.transform;var sky_alpha:=a_cast.modulate.a;var count:=0
 for i in 9:
  lamp.rotation=lerpf(-1.,1.,float(i)/8.);GameGroundShadow._light_frame=-1
  var sc:Vector2=a_cast.get_meta("cast_scale")
  GameGroundShadow.update_actor_art_light(a_cast,vis._body_rig,vis._body_rig.illustration_sprites(),vis._illustration_light,sc.y,sc.x,a_cast.get_meta("shadow_ground_anchor"),false)
  var local:=a_cast.get_meta("local_art_cast") as Polygon2D if a_cast.has_meta("local_art_cast") else null
  ck(a_cast.transform.is_equal_approx(sky_xf) and is_equal_approx(a_cast.modulate.a,sky_alpha),"hero celestial stable "+str(i))
  if is_instance_valid(local) and local.visible:
   var mask:=local.get_node_or_null("HeightAlphaProjection") as Sprite2D
   if is_instance_valid(mask) and mask.texture:count+=1
  export_case("hero",i,a_cast,local,lamp,vis._body_rig.illustration_sprites())
 ck(count>0 and (a_cast.get_node("ActorFoundation") as Polygon2D).antialiased,"hero actual one filled height mask, no border")
 lamp.queue_free();l.queue_free();await get_tree().process_frame
 var m:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld;m.mission_seed=777;m.difficulty_index=1;add_child(m);m.set_process(false);m.set_physics_process(false)
 var room:=m.current_room as MissionStripRoom
 for p in m.players:
  if p is PlayerEntity:p.get_node("ChestFlashlight").set_process(false);p.get_node("ChestFlashlight").lamp.enabled=false
 var bush:=await verify_static(find_cast(room,"bush"),"bush")
 if bush.is_empty():bush=await verify_static(find_cast(room),"bush-fallback")
 ck(not tower.is_empty() and not bush.is_empty() and float(tower.height)>float(bush.height) and float(tower.reach)>float(bush.reach),"taller real artwork projects a farther silhouette, not the footprint alone")
 # Exercise the production asynchronous path on a fresh actual caster.
 GameGroundShadow.force_sync_masks=false
 var async_cast:=find_cast(room,"rock")
 if not is_instance_valid(async_cast):async_cast=find_cast(room)
 if is_instance_valid(async_cast):
  var old:=async_cast.get_meta("local_art_cast") as Polygon2D if async_cast.has_meta("local_art_cast") else null
  if is_instance_valid(old):old.free();async_cast.remove_meta("local_art_cast")
  var g:Vector2=async_cast.get_parent().to_global(Vector2(async_cast.get_meta("shadow_ground_anchor")))
  var test_light:=make_beam(g-Vector2(70.,0.));await get_tree().process_frame
  GameGroundShadow._light_frame=-1;var started:=Time.get_ticks_usec();GameGroundShadow._update_static_art(async_cast);var enqueue_ms:=float(Time.get_ticks_usec()-started)*.001
  var completed:=false
  for i in 80:
   await get_tree().create_timer(.025).timeout
   GameGroundShadow._light_frame=-1;GameGroundShadow._update_static_art(async_cast)
   var local:=async_cast.get_meta("local_art_cast") as Polygon2D if async_cast.has_meta("local_art_cast") else null
   var mask:=local.get_node_or_null("HeightAlphaProjection") as Sprite2D if is_instance_valid(local) else null
   if is_instance_valid(mask) and mask.has_meta("height_data") and mask.texture:
    completed=true;break
  ck(completed and enqueue_ms<12.,"actual background worker completes alpha raster without blocking the main scene")
  print("HEIGHT_ASYNC completed=",completed," enqueue_ms=",enqueue_ms)
  test_light.queue_free()
 if not output.is_empty():
  var file:=FileAccess.open(output.path_join("diagnostic.json"),FileAccess.WRITE)
  if file:file.store_string(JSON.stringify(samples))
 print("HEIGHT_MASK_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
