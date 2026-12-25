extends Node
# Presentation only: render-tree sprite transforms and authorized existing
# textures. No item actions, projectiles, aiming or physics are exercised.
var dst:=""
var exported:Dictionary={}
var records:Array=[]
func _ready()->void:
 dst=OS.get_environment("BL_POSE_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://held-art-qa")
 DirAccess.make_dir_recursive_absolute(dst+"/textures")
 run.call_deferred()
func pair(v:Vector2)->Array:return [v.x,v.y]
func rgba(c:Color)->Array:return [c.r,c.g,c.b,c.a]
func visit(node:Node,parent_z:int,parent_mod:Color,rows:Array)->void:
 var z:=parent_z
 var inherited:=parent_mod
 if node is CanvasItem:
  var canvas:=node as CanvasItem
  z=canvas.z_index+parent_z if canvas.z_as_relative else canvas.z_index
  inherited=parent_mod*canvas.modulate
 if node is Sprite2D:
  var spr:=node as Sprite2D
  if spr.is_visible_in_tree() and is_instance_valid(spr.texture):
   var id:=str(spr.texture.get_instance_id())
   if not exported.has(id):
    var im:=spr.texture.get_image()
    if im and not im.is_empty():
     if im.is_compressed():im.decompress()
     var path:="textures/"+id+".png"
     if im.save_png(dst+"/"+path)==OK:exported[id]=path
   if exported.has(id):
    var tx:=spr.global_transform
    var r:=spr.get_rect()
    rows.append({"name":str(spr.name),"ancestor":str(spr.get_parent().name),"path":exported[id],"z":z,"order":rows.size(),"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"x":pair(tx.x),"y":pair(tx.y),"origin":pair(tx.origin),"flip_h":spr.flip_h,"flip_v":spr.flip_v,"color":rgba(inherited*spr.self_modulate)})
 for child in node.get_children():visit(child,z,inherited,rows)
func run()->void:
 var combos:=[["gijoe","m1911"],["boxhead","m16a1"],["swat","uzi"]]
 var all_heroes:=OS.get_cmdline_user_args().has("--all-heroes")
 var stances:Array=["idle","walk","crouch","run"]
 var octants:Array=range(8)
 if all_heroes:
  combos=[]
  var skins:=["boxhead","gijoe","bond","swat","bambo","chief","gordon","mando","deadpool","rambo","robocop","kratos","leon","boykisser"]
  var art:=["m1911","m16a1","uzi"]
  for i in skins.size():combos.append([skins[i],art[i%art.size()]])
  stances=["idle"];octants=[1]
 for combo in combos:
  var actor:=load("res://entities/player.tscn").instantiate() as PlayerEntity
  actor.skin_id=combo[0];actor.use_mouse_aim=false
  add_child(actor);actor.set_physics_process(false)
  var item:=MissionWorld._make_weapon(combo[1])
  if item:actor.equip_weapon(item)
  if not is_instance_valid(item):
   print("POSE no item ",combo);get_tree().quit(1);return
  actor.select_weapon_index(actor.weapons.find(item))
  var vis=actor.visual_root
  var rig=vis._body_rig
  for stance in stances:
   actor.is_crouching=stance=="crouch";actor.is_sprinting=stance=="run"
   var speed:=0. if stance=="idle" else 64. if stance=="crouch" else 192. if stance=="run" else 128.
   for octant in octants:
    actor.facing_direction=Vector2.from_angle(float(octant)*PI/4.)
    actor.velocity=actor.facing_direction*speed
    for i in 12:vis._sync_visuals(.05)
    var rows:Array=[]
    visit(vis,0,Color.WHITE,rows)
    var pose:Dictionary=rig.held_visual_pose()
    var art:Sprite2D=vis._weapon_sprite
    var used:Rect2i=art.texture.get_image().get_used_rect() if art.texture else Rect2i()
    var pal1:Vector2=rig._palm_world("left")
    var pal2:Vector2=rig._palm_world("right")
    records.append({"label":combo[0]+" / "+combo[1],"skin":combo[0],"item":combo[1],"stance":stance,"direction":octant,"rows":rows,"grip_error":float(pose.get("grip_error",0.)),"palm_l":pair(pal1),"palm_r":pair(pal2),"texture_rect":[used.position.x,used.position.y,used.size.x,used.size.y],"texture_size":pair(Vector2(art.texture.get_size())) if art.texture else [0,0]})
  actor.queue_free()
  await get_tree().process_frame
 var f:=FileAccess.open(dst+"/poses.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(records));f.close()
 print("POSE_EXPORT records=",records.size()," textures=",exported.size())
 get_tree().quit(0)
