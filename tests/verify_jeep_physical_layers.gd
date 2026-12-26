extends "res://tests/verify_jeep_turn_layers.gd"
## Pure game artwork fixture. All four players sit in an inert jeep.
## Clean/worn presentation of identical physical-layer poses; no encounters.
var clean:=PackedFloat32Array()
var worn:=PackedFloat32Array()
var paired:FileAccess
var slot_nodes:=PackedStringArray()
func _ready()->void:
 super._ready()
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--paired="):paired=FileAccess.open(arg.trim_prefix("--paired="),FileAccess.WRITE)
 var paint:=JeepWearState.new();clean=paint.snapshot()
 for i in 12:paint.travel(250.,"mud" if i%2==0 else "gravel")
 paint.cosmetic_contact(Vector2(51.,-17.),true);paint.cosmetic_contact(Vector2(-45.,17.),true)
 worn=paint.snapshot()
func visual_frame()->Dictionary:
 var f:=frame(float(frames-1)/60.,Vector2.ZERO)
 var art=car._art
 f["wear"]=Array(car._wear.snapshot());f["order"]=[];f["anchors"]=[];f["wear_passes"]=[]
 for i in 4:f.anchors.append(vec(art.rider_anchor(i)))
 for node in art.get_children():
  f.order.append(str(node.name))
  if node in art._wear_nodes.values():
   f.wear_passes.append({"pass":node.pass_name,"x":affine(node.global_transform,car.global_position)})
 return f
func _physics_process(dt:float)->void:
 if not go:return
 frames+=1;var a:=float(frames-1)*TAU/360.
 car.rotation=a;car._view.rotation=-a
 car._art.drive(Vector2.from_angle(a),0.);car._sync_riders();car._update_headlamp(dt)
 var art=car._art;var cell:int=art.turn_cell;var painted:=float(cell)*TAU/64.
 directions[cell]=true
 var positions:={}
 for node in art.get_children():positions[str(node.name)]=node.get_index()
 check(art._part_nodes.size()==13,"thirteen physical surfaces including independent nose bumper")
 check(positions["cushions"]<positions["Interior"],"pelvis rests above cushions")
 check(positions["floor"]<positions["Interior"],"floor behind occupant")
 var far:=[];var depths:=[]
 for i in 4:
  var hub:Vector2=art.AXLES[i].rotated(painted)
  depths.append(Vector2(hub.y+float(i)*.00001,i))
  var n:Sprite2D=art._part_nodes["fender_%d"%i]
  check(art._tires[i].get_index()<n.get_index(),"each wheel painted before its own arch")
  check(n.get_index()+1==art._wear_nodes["fender_%d"%i].get_index(),"unchanged wear belongs to this physical fender")
  check(n.position==art._front.position and is_equal_approx(n.rotation,art._front.rotation),"one camera/body transformation")
 depths.sort()
 for j in 4:
  var idx:=int(depths[j].y)
  var near:bool=(idx>=2)==(sin(painted)>0.) if absf(cos(painted))<.01 else (idx%2==1)==(cos(painted)>0.)
  check((art._tires[idx].get_index()<art.cabin.get_index())==not near,"physical flank wheel/cabin order")
  check((art._part_nodes["fender_%d"%idx].get_index()<art.cabin.get_index())==not near,"physical flank arch/cabin order")
 var nose_near:=sin(painted)>=-.00001
 check((positions["hood"]>positions["Interior"])==nose_near,"bonnet occludes proper side of cabin")
 check((positions["bumper_front"]>positions["hood"])==nose_near,"low front bumper is behind the enclosing bonnet from the rear")
 check((positions["bumper_front"]>positions["floor"])==nose_near,"same front bumper obeys far/near floor occlusion")
 check((positions["windscreen"]>positions["Interior"])==nose_near,"glass and cabin have matching order")
 check(positions["screen_post"]>positions["Interior"],"solid near windscreen upright remains in front of cabin")
 check((positions["rear_body"]<positions["Interior"])==nose_near,"rear body occludes appropriate direction")
 check(car.riders.filter(func(r):return is_instance_valid(r)).size()==4,"four occupied seats")
 car._wear.apply_snapshot(clean);art.refresh_wear()
 if out:out.store_line(JSON.stringify(visual_frame()))
 if paired:
  car._wear.apply_snapshot(worn);art.refresh_wear();paired.store_line(JSON.stringify(visual_frame()))
 if frames<360:return
 check(directions.size()==64,"all native cells reached through a complete turn")
 if out:out.close()
 if paired:paired.close()
 print("JEEP_PHYSICAL_LAYERS frames=",frames," cells=",directions.size()," errors=",errors)
 get_tree().quit(0 if errors.is_empty() else 1)
