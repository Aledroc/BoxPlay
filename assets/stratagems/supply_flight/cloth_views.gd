extends RefCounted
## Original loose-pack perspective atlas shared by costume studies.
const FIELD_PACK:Texture2D=preload("res://assets/stratagems/supply_flight/field_canvas_pack_turnaround.svg")
static var field_views:Dictionary={}
static func loose_view(direction:int)->Texture2D:
 var k:=posmod(direction,8)
 if not field_views.has(k):
  var tex:=AtlasTexture.new();tex.atlas=FIELD_PACK;tex.region=Rect2(k*240,0,240,220);tex.filter_clip=true;field_views[k]=tex
 return field_views[k]
