class_name DeltaTrapEffect
extends Node2D
## Purely fictional game status zone. Host alone checks game player HP.
const ART:=preload("res://assets/factions/vietnam/trap_marker.svg")
var visual_replica:=false
var remaining:=9.
var spent:=false
var closed:=false
var scan_left:=0.
var source_owner:Node2D
func _ready()->void:
 add_to_group("delta_game_traps")
func _process(delta:float)->void:
 remaining=maxf(0.,remaining-delta)
 if remaining<=0.:
  if not visual_replica:queue_free()
  return
 queue_redraw()
 if visual_replica or spent:return
 scan_left-=delta
 if scan_left>0.:return
 scan_left=.15
 for actor in CreatureBase.get_cached_living_players(get_tree()):
  if not is_instance_valid(actor) or actor.is_dead:continue
  if actor.global_position.distance_squared_to(global_position)>30.*30.:continue
  spent=true;remaining=.55
  actor.apply_status(DamageSystem.STATUS_SLOW,1.4,source_owner if is_instance_valid(source_owner) else null)
  preload("res://scripts/audio/vietnam_audio.gd").local_play(self,"trap",global_position)
  var nm:=get_node_or_null("/root/NetworkManager")
  if is_instance_valid(nm) and nm.is_host():nm.send_world_event("delta_action_sound",{"cue":"trap","pos":global_position})
  break
func close_game_marker()->bool:
 if visual_replica or spent or remaining<=0.:return false
 spent=true;closed=true;remaining=1.6;z_index=4;queue_redraw()
 return true
func _draw()->void:
 if closed:
  var tint:=Color("#a8c9a0",clampf(remaining/.35,0.,1.))
  draw_circle(Vector2.ZERO,11.,Color("#293529",.88))
  draw_arc(Vector2.ZERO,11.,0.,TAU,24,tint,1.3,true)
  draw_polyline(PackedVector2Array([Vector2(-5,0),Vector2(-1,4),Vector2(6,-5)]),tint,2.,true)
  var font:Font=VietnamTheme.FONT_BOLD
  var label:="ЗОНА ЗАКРЫТА"
  var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1.,10).x
  draw_rect(Rect2(Vector2(-width*.5-4.,-30.),Vector2(width+8.,14.)),Color("#25291f",.92))
  draw_string(font,Vector2(-width*.5,-19.),label,HORIZONTAL_ALIGNMENT_LEFT,-1,10,tint)
  return
 draw_texture_rect(ART,Rect2(Vector2(-17,-12),Vector2(34,24)),false,Color(1.,1.,1.,.55 if spent else 1.))
 if spent:
  draw_arc(Vector2.ZERO,14.,.2,2.4,14,Color("#b7a577",.40),1.2,true)
  return
 # A sparse boundary at the already-existing game status zone, and
 # six short lifetime marks. Spent marker drops its boundary immediately.
 var color:=Color("#c3a16f",.84)
 for i in 4:
  var angle:=PI*.25+float(i)*PI*.5
  var edge:=Vector2.from_angle(angle)*30.
  var tangent:=Vector2.from_angle(angle).orthogonal()*4.
  draw_line(edge-tangent,edge+tangent,color,1.4,true)
  draw_line(edge,edge-Vector2.from_angle(angle)*4.,color,1.4,true)
 var ticks:=ceili(6.*remaining/9.)
 for i in 6:
  var at:=Vector2(-13.+float(i)*5.,21.)
  draw_line(at,at+Vector2(3.,0.),color if i<ticks else Color("#5c5744",.7),1.7,true)
func network_visual_state()->PackedFloat32Array:return PackedFloat32Array([remaining,2. if closed else (1. if spent else 0.)])
func apply_network_presentation(state:PackedFloat32Array)->void:
 if state.size()!=2:return
 remaining=clampf(state[0],0.,9.);spent=state[1]>.5;closed=state[1]>1.5
 z_index=4 if closed else 0
 queue_redraw()
