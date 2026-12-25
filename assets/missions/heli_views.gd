extends RefCounted
## Eight independently authored drawings of the same fictional transport.
## Direction order follows screen-space clockwise octants (E, SE, S, SW,
## W, NW, N, NE). Every frame shares identical rotor and ground anchors.
const SCALE:=.36
const PATHS:Array[String]=[
 "res://assets/missions/heli_views/heli_e.png",
 "res://assets/missions/heli_views/heli_se.png",
 "res://assets/missions/heli_views/heli_s.png",
 "res://assets/missions/heli_views/heli_sw.png",
 "res://assets/missions/heli_views/heli_w.png",
 "res://assets/missions/heli_views/heli_nw.png",
 "res://assets/missions/heli_views/heli_n.png",
 "res://assets/missions/heli_views/heli_ne.png"]
static var _textures:Array[Texture2D]=[]
static func prepare()->void:
 if _textures.size()==8:return
 for path in PATHS:_textures.append(load(path) as Texture2D)
# Illustrative screen-space cabin openings, calibrated to visible apertures.
const DOOR:Array[Vector2]=[Vector2(5,16),Vector2(-10,15),Vector2(15,18),Vector2(6,14),Vector2(-4,15),Vector2(-14,11),Vector2(16,12),Vector2(15,16)]
static func apply_view(sprite:Sprite2D,heading:int)->void:
 var index:=posmod(heading,8)
 prepare()
 if _textures[index] and sprite.texture!=_textures[index]:sprite.texture=_textures[index]
 sprite.scale=Vector2.ONE*SCALE
 sprite.set_meta("heli_octant",index)
static func heading_from(direction:Vector2)->int:
 return posmod(roundi(direction.angle()/(PI*.25)),8)
static func door_anchor(index:int,slot:int,far:bool=false)->Vector2:
 var octant:=posmod(index,8)
 # Face-on art shows two side openings, not a door in the windshield.
 if octant in [2,6]:
  var side:float=-1.0 if slot%2==1 else 1.0
  return Vector2(side*(13.0 if far else 17.0),(2.0 if far else 9.0) if octant==2 else (-1.0 if far else 7.0))
 var near:=DOOR[octant]
 var lane:float=-5.0 if slot%2==1 else 5.0
 # Far doors are behind the cabin silhouette, not beyond the tail.
 return near+Vector2(lane,0.) if not far else Vector2(-near.x*.60+lane,near.y-9.)
