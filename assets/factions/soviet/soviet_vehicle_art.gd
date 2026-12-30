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
