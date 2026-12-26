extends RefCounted
## Pure costume artwork. No item ownership, protection statistics or gameplay.
const LOOSE:Texture2D=preload("res://assets/stratagems/vest_study/vest_loose.svg")
const FITTED:Texture2D=preload("res://assets/stratagems/vest_study/vest_fitting.svg")
const PARTS:Texture2D=preload("res://assets/stratagems/vest_study/vest_parts.svg")
static var frames:Dictionary={}
static func get_view(direction:int,row:int,fitted:bool)->Texture2D:
 var d:=posmod(direction,8);var r:=clampi(row,0,8)
 var key:=d+r*8+72*int(fitted)
 if not frames.has(key):
  var tex:=AtlasTexture.new();tex.atlas=FITTED if fitted else LOOSE
  tex.region=Rect2(d*176,r*164,176,164);tex.filter_clip=true;frames[key]=tex
 return frames[key]
static func anchor(direction:int,lateral:float,y:float,z:float=-10.)->Vector2:
 var a:=PI*.25*direction+(.31 if direction==0 else 0.)
 return Vector2(-lateral*sin(a)-z*cos(a),y*.96+(lateral*cos(a)-z*sin(a))*.36)*1.42

static func piece(direction:int,row:int,part:int)->Texture2D:
 var k:=(clampi(part,0,3)*9+clampi(row,0,8))*8+posmod(direction,8)
 var key:=144+k
 if not frames.has(key):
  var tex:=AtlasTexture.new();tex.atlas=PARTS
  tex.region=Rect2((k%16)*176,(k/16)*164,176,164);tex.filter_clip=true;frames[key]=tex
 return frames[key]
