extends "res://tests/verify_jeep_arcade_motion.gd"
## Rotating an inert game vehicle for a visual layer/contact sheet. No weapon, encounter or driving efficacy test.
var directions:Dictionary={}
func _ready()->void:
 super._ready()
 for slot in [3,4]:
  var rider:PlayerEntity=preload("res://entities/player.tscn").instantiate()
  rider.player_index=slot;rider.skin_id="boxhead" if slot==3 else "rambo"
  add_child(rider);rider.global_position=car.global_position+Vector2(-10.,0.)
  check(car.enter(rider),"rear sitter seats in visual fixture")
func _physics_process(dt:float)->void:
 if not go:return
 frames+=1;var a:=float(frames-1)*TAU/360.
 car.rotation=a;car._view.rotation=-a
 car._art.drive(Vector2.from_angle(a),0.);car._sync_riders();car._update_headlamp(dt)
 var art=car._art;var cell:int=art.turn_cell;var painted:=float(cell)*TAU/64.
 directions[cell]=true
 check(art.heading==posmod(roundi(float(cell)*8./64.),8),"one heading quantizer for all cabin assets")
 var previous:={true:-INF,false:-INF}
 for node in art.get_children():
  if node==art._base:continue
  if node is Sprite2D and node in art._tires:
   var i:int=art._tires.find(node);var center:Vector2=art.AXLES[i].rotated(painted)
   var near:bool=(i>=2)==(sin(painted)>0.) if absf(cos(painted))<.01 else (i%2==1)==(cos(painted)>0.)
   check(center.y>=float(previous[near])-.001,"ascending physical flank wheel depth")
   previous[near]=center.y
   check(node.position.distance_to(Vector2(center.x,center.y*.5-12.12))<.001,"wheel anchored in authored frame")
 for actor in car.riders:
  if not is_instance_valid(actor):continue
  var rig=actor.visual_root._body_rig
  if not is_instance_valid(rig) or not rig.is_configured():continue
  var tex:=car._rider_texture(rig,"head") as AtlasTexture
  var info:Dictionary=rig._skin_data["directions"][str(art.heading)]["head"]
  var rc:Array=info["independent_rect"] if info.has("independent_rect") else info["rect"]
  check(tex!=null and tex.region==Rect2(rc[0],rc[1],rc[2],rc[3]),"seated head fetched from body angle, not stale rig")
 if out:out.store_line(JSON.stringify(frame(frames/60.,Vector2.ZERO)))
 if frames<360:return
 check(car.riders.filter(func(r):return is_instance_valid(r)).size()==4,"four occupied seats")
 check(directions.size()==64,"all native cells reached through a complete turn")
 if out:out.close()
 print("JEEP_TURN_LAYERS frames=",frames," cells=",directions.size()," errors=",errors)
 get_tree().quit(0 if errors.is_empty() else 1)
