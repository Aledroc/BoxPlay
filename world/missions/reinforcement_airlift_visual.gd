extends Node2D
## Runs only presentation of the fictional reinforcement flight. No revival,
## health, AI, input, or physics is performed by this visual node.
const CONTACT:Texture2D=preload("res://assets/characters/contact_shadow.svg")
const ROTOR:=preload("res://assets/missions/heli_rotor_visual.gd")
const HELI_VIEWS:=preload("res://assets/missions/heli_views.gd")
const APPROACH:=1.7
const LOWER:=1.15
const STAGGER:=.18
const LEAVE:=.9
const HOVER:=126.
var aircraft:Sprite2D
var shadow:Sprite2D
var _ladder_lines:Array=[]

func _ready()->void:
 physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
 z_index=22
 shadow=Sprite2D.new();shadow.texture=CONTACT;shadow.z_as_relative=false;shadow.z_index=-10;add_child(shadow)
 aircraft=Sprite2D.new();HELI_VIEWS.apply_view(aircraft,1);aircraft.z_as_relative=false;aircraft.z_index=24;add_child(aircraft);aircraft.add_child(ROTOR.new())

static func touchdown_time(index:int)->float:
 return APPROACH+LOWER+float(index)*STAGGER

static func end_time(count:int)->float:
 return touchdown_time(maxi(0,count-1))+LEAVE

func present(center:Vector2,age:float,slots:Array[int],spots:Dictionary,landed_mask:int,world:Node)->void:
 var hover:=center+Vector2(0,-HOVER)
 var approach:=smoothstep(0.,APPROACH,age)
 var exit:=smoothstep(touchdown_time(maxi(0,slots.size()-1)),end_time(slots.size()),age)
 var heading:=posmod(roundi(center.x+center.y),8)
 var flow:=Vector2.from_angle(float(heading)*PI/4.)
 var exit_heading:=posmod(heading+2,8)
 var exit_dir:=Vector2.from_angle(float(exit_heading)*PI/4.)
 var heli:=(hover-flow*320.+Vector2(0,-150)).lerp(hover,approach)+(exit_dir*230.+Vector2(0,-210))*exit
 var hover_heading:=posmod(heading+1,8) if heading in [2,6] else heading
 var draw_heading:=exit_heading if exit>.01 else (hover_heading if approach>.85 else heading)
 HELI_VIEWS.apply_view(aircraft,draw_heading)
 aircraft.position=heli
 world.present_airlift_wind(Vector2(heli.x,center.y),approach*(1.-exit))
 var sky:=GameGroundShadow.current_sky()
 shadow.position=Vector2(heli.x,center.y)+Vector2(sky.direction)*(16.+HOVER*.18)*float(sky.length)
 shadow.scale=Vector2(.94,.58);shadow.modulate.a=.38*float(sky.strength)
 _ladder_lines.clear()
 for i in slots.size():
  var slot:=slots[i]
  var p:PlayerEntity=world._get_player_by_index(slot)
  if not is_instance_valid(p) or bool(landed_mask&(1<<(slot-1))):continue
  var ground:Vector2=spots[slot]
  var lane:=float(i)-float(slots.size()-1)*.5
  var anchor:=heli+HELI_VIEWS.door_anchor(draw_heading,i+1,false)
  var t:=smoothstep(APPROACH+float(i)*STAGGER,touchdown_time(i),age)
  var foot:Vector2=(anchor+Vector2(lane*13.,66.+float(i)*17.)).lerp(ground,t)
  foot.x+=sin(age*4.+lane)*4.*(1.-t)
  p.set_airlift_visual(ground,foot-ground,Vector2(.30 if lane>=0 else -.30,.95),true)
  p.z_index=28
  var grip:=foot+Vector2(0,-32)
  if is_instance_valid(p.visual_root):
   var rig=p.visual_root.get("_body_rig")
   if is_instance_valid(rig) and rig.is_configured():
    var rendered_grip:Vector2=p.visual_root.to_global(rig.hand_anchor(p.facing_direction))
    if rendered_grip.distance_to(foot)<65.:grip=rendered_grip
  var bottom:=foot+Vector2(0,2.)
  _ladder_lines.append([anchor,grip,bottom])
 queue_redraw()

func _draw()->void:
 for chain in _ladder_lines:
  var a:Vector2=chain[0];var b:Vector2=chain[1];var c:Vector2=chain[2]
  var width:=Vector2(6.5,0.)
  for sign in [-1.,1.]:
   var side:Vector2=width*float(sign)
   draw_polyline(PackedVector2Array([a+side,b+side,c+side]),Color("#262a21"),3.,true)
   draw_polyline(PackedVector2Array([a+side,b+side,c+side]),Color("#d2b988"),1.1,true)
  for n in range(1,10):
   var t:=float(n)/10.
   var pt:=a.lerp(b,t*2.) if t<.5 else b.lerp(c,(t-.5)*2.)
   draw_line(pt-width,pt+width,Color("#3a392b"),2.6,true)
   draw_line(pt-width,pt+width,Color("#b7a074"),.9,true)
