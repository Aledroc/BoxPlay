extends RefCounted
## Pure visual perspective atlas; one object with the original same-face contact points.
const ATLAS:Texture2D=preload("res://assets/stratagems/supply_flight/field_canvas_pack_hand_views.svg")
const LOOSE:Texture2D=preload("res://assets/stratagems/supply_flight/field_canvas_pack_loose_views.svg")
static var cache:Dictionary={}
static func choose(theta_degrees:float,pitch_degrees:float)->Vector2i:
 return Vector2i(posmod(roundi(theta_degrees/15.),24),clampi(roundi(pitch_degrees/6.)+2,0,4))
static func frame(view:Vector2i,show_loops:bool=false)->Texture2D:
 var k:=view.y*24+view.x
 var cache_key:=k+120*int(show_loops)
 if not cache.has(cache_key):
  var tex:=AtlasTexture.new();tex.atlas=LOOSE if show_loops else ATLAS
  tex.region=Rect2((k%10)*192,(k/10)*180,192,180);tex.filter_clip=true;cache[cache_key]=tex
 return cache[cache_key]
static func anchor(view:Vector2i,which:int,upper:bool)->Vector2:
 var theta:=deg_to_rad(view.x*15.);var pitch:=deg_to_rad((view.y-2)*6.)
 var x:=-11.6 if which==0 else 11.3
 var dy:=(7. if upper else 36.)-23.
 var dz:=11.4-23.5
 var yp:=dy*cos(pitch)-dz*sin(pitch);var zp:=dy*sin(pitch)+dz*cos(pitch)
 return Vector2(-x*sin(theta)-zp*cos(theta),yp*.96+(x*cos(theta)-zp*sin(theta))*.36)*1.32
