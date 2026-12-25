extends Node2D
## Presentation of already-running fictional mission areas. This node
## contains no hazard simulation, damage, pathing, or new audio.
const CLOUD:Texture2D=preload("res://assets/effects/smoke_cloud.png")
var zone_kind:=0 # 0: greenish mist; 1: existing warm fire artwork
var radius:=1.0
var _drift:Sprite2D
var _mist:Sprite2D
var _phase:=0.0

func _ready()->void:
 add_to_group("modifier_zone_visual")
 z_index=1
 if zone_kind==0:
  _mist=_make_cloud(Color(.82,.92,.49,.43),1.85)
  _drift=_make_cloud(Color(.72,.84,.42,.29),1.54)
  _drift.position=Vector2(7,-12)
 else:
  var fire:=EnvironmentFire.new()
  fire.fire_size=maxf(12.,radius*.34)
  fire.burn_duration=1000000.0
  add_child(fire)
  # Ground flames must not erase the operative's silhouette when standing
  # in the area. Keep the existing light and animation below actor art.
  fire.z_index=1
 queue_redraw()

func _make_cloud(color:Color,width_factor:float)->Sprite2D:
 var s:=Sprite2D.new()
 s.texture=CLOUD
 s.scale=Vector2.ONE*(radius*width_factor/maxf(1.,CLOUD.get_width()))
 s.modulate=color
 s.z_index=5
 add_child(s)
 return s

func _process(delta:float)->void:
 _phase+=delta
 if is_instance_valid(_mist):
  _mist.rotation=sin(_phase*.33)*.16
  _drift.rotation=-_phase*.11
  _drift.position=Vector2(7+sin(_phase*.61)*8.,-10+cos(_phase*.44)*4.)

func _draw()->void:
 # Quiet, accurate footprint so the effect never obscures the operative's
 # readable silhouette or suggests a smaller affected game area.
 var tint:=Color(.50,.62,.22,.12) if zone_kind==0 else Color(.77,.33,.13,.12)
 var rim:=Color(.80,.86,.46,.43) if zone_kind==0 else Color(.95,.60,.25,.43)
 draw_circle(Vector2.ZERO,radius,tint)
 for i in 12:
  var a:=float(i)*TAU/12.
  draw_arc(Vector2.ZERO,radius,a,a+TAU/17.,6,rim,1.4,true)

func network_visual_state()->PackedFloat32Array:
 return PackedFloat32Array([zone_kind,radius])
