extends RefCounted
## Original loose-pack perspective atlas shared by costume studies.
const FIELD_PACK:Texture2D=preload("res://assets/stratagems/supply_flight/field_canvas_pack_turnaround.svg")
static var field_views:Dictionary={}
const LOOSE:Dictionary={"prc25":FIELD_PACK,"pack_supply":preload("res://assets/stratagems/supply_flight/loose_supply_turnaround.svg"),"pack_medical":preload("res://assets/stratagems/supply_flight/loose_medical_turnaround.svg"),"pack_repair":preload("res://assets/stratagems/supply_flight/loose_repair_turnaround.svg"),"pack_survey":preload("res://assets/stratagems/supply_flight/loose_survey_turnaround.svg"),"pack_courier":preload("res://assets/stratagems/supply_flight/loose_courier_turnaround.svg"),"pack_screen":preload("res://assets/stratagems/supply_flight/loose_screen_turnaround.svg")}
static func loose_view(direction:int,id:String="prc25")->Texture2D:
 var oct:=posmod(direction,8)
 var k:="%s:%d"%[id,oct]
 if not field_views.has(k):
  var tex:=AtlasTexture.new();tex.atlas=LOOSE.get(id,FIELD_PACK);tex.region=Rect2(oct*240,0,240,220);tex.filter_clip=true;field_views[k]=tex
 return field_views[k]
