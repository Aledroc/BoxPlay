extends Node
## Six native wearable props; check the real pickup/fit lifecycle and
## all eight projected body/strap textures. Optional sprite-transform
## export is a diagnostic composition rather than a GPU screenshot.
const WEAR=preload("res://assets/stratagems/supply_flight/back_carry.gd")
const CLOTH=preload("res://assets/stratagems/supply_flight/cloth_views.gd")
var failures:=0
var dst:=""
var exported:Dictionary={}
var records:Array=[]
func check(ok:bool,msg:String)->void:
 print("SUPPORT_FIT ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func pair(v:Vector2)->Array:return [v.x,v.y]
func rgba(c:Color)->Array:return [c.r,c.g,c.b,c.a]
func visit(node:Node,parent_z:int,parent_mod:Color,origin:Vector2,rows:Array)->void:
 var z:=parent_z
 var tint:=parent_mod
 if node is CanvasItem:
  z=node.z_index+parent_z if node.z_as_relative else node.z_index
  tint=parent_mod*node.modulate
 if node is Sprite2D and node.is_visible_in_tree() and is_instance_valid(node.texture):
  var id:=str(node.texture.get_instance_id())
  if not exported.has(id):
   var im:Image=node.texture.get_image()
   if im and not im.is_empty():
    if im.is_compressed():im.decompress()
    if im.save_png(dst+"/textures/"+id+".png")==OK:exported[id]="textures/"+id+".png"
  if exported.has(id):
   var tx:Transform2D=node.global_transform
   var r:Rect2=node.get_rect()
   rows.append({"name":str(node.name),"path":exported[id],"z":z,"order":rows.size(),"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"x":pair(tx.x),"y":pair(tx.y),"origin":pair(tx.origin-origin),"flip_h":node.flip_h,"flip_v":node.flip_v,"color":rgba(tint*node.self_modulate)})
 if node is Line2D and node.is_visible_in_tree() and node.points.size()>1:
  var points:Array=[]
  for point in node.points:points.append(pair(node.to_global(point)-origin))
  rows.append({"name":str(node.name),"line":points,"z":z,"order":rows.size(),"width":node.width*node.global_scale.x,"color":rgba(tint*node.self_modulate*node.default_color)})
 for child in node.get_children():visit(child,z,tint,origin,rows)
func export_pose(p:PlayerEntity,id:String,stage:String)->void:
 if dst.is_empty():return
 var rows:Array=[]
 visit(p.visual_root,0,Color.WHITE,p.global_position,rows)
 records.append({"id":id,"stage":stage,"rows":rows})
func step(v:Node2D,seconds:float)->void:
 for i in roundi(seconds*30.):v._sync_visuals(1./30.)
func run()->void:
 dst=OS.get_environment("BL_PACK_ART_OUTPUT")
 if not dst.is_empty():DirAccess.make_dir_recursive_absolute(dst+"/textures")
 var kinds:Array=WEAR.FAMILY.keys();kinds.erase("prc25")
 var masks:Dictionary={}
 for id in kinds:
  var ok:=true
  for oct in 8:
   var body:=WEAR.cel(oct,0,id).get_image()
   var straps:=WEAR.cel(oct,1,id).get_image()
   var loose:=CLOTH.loose_view(oct,id).get_image()
   var r:=body.get_used_rect()
   var l:=loose.get_used_rect()
   ok=ok and r.position.x>0 and r.position.y>0 and r.end.x<128 and r.end.y<128 and l.position.x>0 and l.position.y>0 and l.end.x<240 and l.end.y<220 and straps.get_used_rect().has_area()
   if oct==6:masks[hash(body.get_data())]=true
  check(ok,"eight unclipped worn/hand-held projections and straps: "+id)
 check(masks.size()==6,"six distinct rear drawings")
 var nm:=get_node("/root/NetworkManager");nm.operation_slot_layout=true
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.strict_operation_slots=true;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false;p.use_mouse_aim=false;p.skin_id="gijoe"
 var v:=p.visual_root;v.set_process(false);var mgr:=w.field_packs
 var origin:=w.landing_pos+Vector2(140,0)
 for i in kinds.size():
  var id:String=kinds[i]
  var spot:=origin+Vector2.from_angle(i*TAU/6.)*90.
  var uid:int=mgr.deliver(id,spot,{})
  p.global_position=mgr.packs[uid].pos;p.facing_direction=Vector2.LEFT;p.velocity=Vector2.ZERO;v._sync_visuals(.04)
  var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
  step(v,.43)
  var board:Node2D=v._backwear_board
  var ok:bool=mgr._owned(p.player_index)==uid and p.is_fitting_backwear() and is_instance_valid(board) and board.pack_id==id and board.bag.visible and board.bag.texture.atlas==CLOTH.LOOSE[id]
  if not ok:check(false,"actual E pickup starts fitting: "+id);get_tree().quit(1);return
  export_pose(p,id,"bend")
  step(v,.93);export_pose(p,id,"shoulder")
  step(v,1.15)
  ok=not p.is_fitting_backwear() and board.wear.visible and not board.bag.visible and board.wear.current==id
  for oct in 8:
   p.facing_direction=Vector2.from_angle(oct*PI/4.)
   v._sync_visuals(.12)
   ok=ok and board.wear.rendered_direction==oct and board.wear.texture.atlas==WEAR.PACKS[id] and board.wear.straps.texture.atlas==WEAR.PACKS[id]
   var torso:Sprite2D=v._body_rig.get_part("torso")
   ok=ok and board.wear.z_index==torso.z_index+(1 if oct in [5,6,7] else -1)
   if oct in [0,5,6,7]:export_pose(p,id,"worn_"+str(oct))
  check(ok,"actual E fitting reaches eight fitted views with correct depth: "+id)
  mgr.drop_for(p);v._sync_visuals(.04)
  # Retain clean field state for the next independent pickup.
  mgr.packs.erase(uid);mgr._sync_art()
 # The legacy skin has its own measured shoulder spacing and foot
 # lanes. Exercise actual pickups in all eight directions, alternating
 # the six physical packs. No shared-layout flag is changed.
 for skin in ["chief","deadpool"]:
  p.skin_id=skin;v.character_skin="auto";v._sync_visuals(.04)
  var legacy_ok:=true
  var max_contact:=0.
  var max_foot:=0.
  var max_step:=0.
  for oct in 8:
   var name:String=kinds[oct%kinds.size()]
   var id:int=mgr.deliver(name,origin,{})
   p.global_position=mgr.packs[id].pos;p.facing_direction=Vector2.from_angle(oct*PI/4.)
   v._sync_visuals(.04)
   var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
   step(v,.18)
   var board:Node2D=v._backwear_board
   var started:bool=mgr._owned(p.player_index)==id and not v._body_rig.uses_reference_pose() and p.is_fitting_backwear() and is_instance_valid(board) and board.legacy_fitting and board.bag.visible
   if not started:
    check(false,"legacy starts actual pickup pose: "+skin+" oct "+str(oct));get_tree().quit(1);return
   var previous_bag:Vector2=board.bag.global_position
   for i in 65:
    step(v,1./30.)
    if v.is_fitting_backwear():
     max_foot=maxf(max_foot,board.legacy_foot_error)
     if board.bag.visible:max_step=maxf(max_step,board.bag.global_position.distance_to(previous_bag))
     previous_bag=board.bag.global_position
     if v._backwear_age>1.44 and oct not in [5,6,7]:
      for line in board.strands:legacy_ok=legacy_ok and (not line.visible or line.z_index<v._body_rig.get_part("torso").z_index)
     if v._backwear_age>.50 and v._backwear_age<1.34:max_contact=maxf(max_contact,board.legacy_contact_error)
     for part in v._body_rig.ORDER:
      var art:Sprite2D=v._body_rig.get_part(part)
      legacy_ok=legacy_ok and is_instance_valid(art) and art.is_visible_in_tree() and art.texture!=null
     if oct in [0,2,5,6] and i in [9,20,34,48,58]:
      export_pose(p,skin+"_"+str(oct),str(i))
   step(v,.22)
   legacy_ok=legacy_ok and not p.is_fitting_backwear() and board.wear.visible and not board.bag.visible and board.wear.rendered_direction==oct
   if oct in [0,2,5,6]:export_pose(p,skin+"_"+str(oct),"fitted")
   mgr.drop_for(p);v._sync_visuals(.04);mgr.packs.erase(id);mgr._sync_art()
  print("LEGACY_FIT ",skin," max_palm_contact=",max_contact," max_planted_ankle_error=",max_foot," max_pack_step=",max_step)
  check(legacy_ok and max_contact<.15 and max_foot<.6 and max_step<3.8,"legacy "+skin+" all octants; fitted art, palm contacts and planted ankles")
 if not dst.is_empty():
  var f:=FileAccess.open(dst+"/poses.json",FileAccess.WRITE);f.store_string(JSON.stringify(records));f.close()
 print("SUPPORT_FIT_RESULT failures=",failures," poses=",records.size())
 get_tree().quit(1 if failures else 0)
