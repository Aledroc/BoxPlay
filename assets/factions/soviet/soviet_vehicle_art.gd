extends RefCounted
## Purely cosmetic directional game art; no gameplay, collision, or AI inputs.
## Five genuinely projected master views + symmetric reflection = eight headings.
const ROOT := "res://assets/factions/soviet/vehicle_directional/"
const VIEWS := ["side","diag_front","front","diag_front","side","diag_back","back","diag_back"]
static var _cache: Dictionary = {}
static func sample(direction: Vector2) -> Dictionary:
 var d := direction.normalized() if direction.length_squared() > .001 else Vector2.RIGHT
 var sector := posmod(roundi(d.angle()/(PI*.25)),8)
 return {"view":VIEWS[sector],"flip":sector in [3,4,5],"sector":sector}
static func _tex(name:String)->Texture2D:
 if not _cache.has(name): _cache[name]=load(ROOT+name+".svg")
 return _cache[name]
static func draw_tank(canvas:Node2D,direction:Vector2,phase:float,moving:bool)->void:
 var f:=sample(direction)
 var view:String=f.view
 var art:=_tex("tank_"+view)
 if art==null:return
 var mirror:float=-1. if f.flip else 1.
 var stride:=fposmod(phase,TAU)
 var bob:float=absf(sin(stride))*.45 if moving else 0.
 canvas.draw_set_transform(Vector2(0.,-bob),0.,Vector2(mirror,1.))
 var box:=Rect2(-112.5,-143.75,225.,187.5)
 canvas.draw_texture_rect(art,box,false)
 if moving:
  var frame:=posmod(floori(stride/TAU*6.),6)
  var motion:=_tex("tank_"+view+"_motion_"+str(frame))
  if motion!=null:canvas.draw_texture_rect(motion,box,false)
 canvas.draw_set_transform(Vector2.ZERO)
static func draw_air(canvas:Node2D,direction:Vector2,clock:float,moving:bool)->void:
 var f:=sample(direction)
 var art:=_tex("air_"+str(f.view))
 if art==null:return
 var mirror:float=-1. if f.flip else 1.
 # Only gentle exterior banking/bob: eight projected frames, not a rotated side image.
 var bank:=sin(clock*2.7)*.018 if moving else 0.
 var bob:=sin(clock*3.1)*1.6 if moving else 0.
 canvas.draw_set_transform(Vector2(0.,-95.+bob),bank,Vector2(mirror,1.))
 canvas.draw_texture_rect(art,Rect2(-101.,-101.,202.,202.),false)
 canvas.draw_set_transform(Vector2.ZERO)

# Annotation positions measured from the approved illustrated pixels in each
# projected frame. UI and transient decorative effect only.
const TANK_ART_TOP={"side":-92.72,"diag_front":-96.46,"front":-93.69,"back":-119.02,"diag_back":-107.97}
const TANK_VISUAL_TIP={"side":Vector2(82.50,-75.21),"diag_front":Vector2(58.34,-46.04),"front":Vector2(0.,-33.96),"back":Vector2(0.,-116.46),"diag_back":Vector2(58.34,-104.38)}
static func tank_top_y(direction:Vector2)->float:
 return float(TANK_ART_TOP[sample(direction).view])
static func tank_visual_anchor(direction:Vector2,phase:float,moving:bool)->Vector2:
 var f:=sample(direction)
 var p:Vector2=TANK_VISUAL_TIP[f.view]
 if f.flip:p.x=-p.x
 if moving:p.y-=absf(sin(fposmod(phase,TAU)))*.45
 return p
