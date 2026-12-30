extends RefCounted
# Original segmented artwork in the native 3/4, faceted Black Lotus style.
# Each part is generated once as SVG at 3x resolution and shared by every unit.
static var _cache:Dictionary={}
static var _flip_x:=1.0
const INK="#13110d"
const PALETTES={
 "sov_rifle":["#73674b","#98835c","#494633","#77735b","#a49b71"],
 "sov_scout":["#8a7651","#b09a68","#594e38","#9a8b63","#bcaa78"],
 "sov_radio":["#6b7156","#929675","#424937","#606a53","#929a7a"],
 "sov_guard":["#545c47","#818871","#383d31","#505a48","#838b71"],
 "sov_officer":["#797254","#a49c6f","#514c34","#625a40","#9f9263"]
}
static func _tex(k:String,body:String,wide:bool=false)->Texture2D:
 if _cache.has(k):return _cache[k]
 var img:=Image.new()
 var canvas:=' width="120" height="38" viewBox="0 0 120 38"' if wide else ' width="32" height="32" viewBox="0 0 32 32"'
 var svg:='<svg xmlns="http://www.w3.org/2000/svg"'+canvas+'><g stroke="'+INK+'" stroke-width="'+("2.0" if wide else "1.85")+'" stroke-linejoin="round" stroke-linecap="round">'+body+'</g></svg>'
 if img.load_svg_from_string(svg,3.0)!=OK:return null
 var t:=ImageTexture.create_from_image(img)
 _cache[k]=t
 return t
static func _p(d:String,fill:String)->String:
 return '<path d="'+d+'" fill="'+fill+'"/>'
static func _head(id:String,view:String,c:Array,habitat:int=0)->String:
 var back:=view=="back" or view=="back3"
 var front:=view=="front" or view=="back"
 var side:=view=="side"
 var skin:="#f3be8c"
 var side_skin:="#cd996a"
 var hair:="#46372b"
 var out:=""
 # The original heads use a chunky cube with one broad face and one shadow facet.
 # Front/back planes are symmetric, while side and diagonal each have a genuinely different face.
 if front:
  out=_p("M3 9 L8 4 24 4 29 9 29 25 24 30 8 30 3 25Z",skin if not back else hair)
  if not back:
   out+=_p("M8 21 H11 V25 H8Z","#12110e")+_p("M21 21 H24 V25 H21Z","#12110e")
  else:out+=_p("M3 24 L8 27 24 27 29 24 29 25 24 30 8 30 3 25Z",side_skin)
 else:
  var seam:=14 if side else 10
  out=_p("M2 9 L17 2 30 8 30 23 16 31 2 24Z",skin if not back else hair)
  out+=_p("M2 9 L%d 14 %d 30 2 24Z"%[seam,seam],side_skin if not back else "#302a23")
  if not back:
   out+=_p("M24 21 L27 19 27 24 24 26Z","#12110e")
   if not side:out+=_p("M16 23 L19 22 19 26 16 28Z","#12110e")
   out+=_p("M4 17 L8 18 8 23 4 22Z","#dea679")
 var cap_top:String=c[4]
 var cap_mid:String=c[3]
 var shade:String=c[2]
 var hat:=""
 if front:
  match id:
   "sov_scout":
    # Soft field cap, lower and asymmetrical; visible peak and hair.
    hat=_p("M3 9 L7 4 24 3 29 8 28 13 3 13Z",cap_mid)+_p("M7 4 L24 3 29 8 6 9Z",cap_top)+_p("M3 11 H29 L30 14 4 14Z",shade)
   "sov_radio":
    hat=_p("M2 9 L7 3 25 3 30 9 29 14 3 14Z",cap_mid)+_p("M7 3 L25 3 30 9 2 9Z",cap_top)+_p("M2 13 H6 V23 H3Z","#343327")+_p("M26 13 H30 L29 23 H26Z","#343327")
   "sov_guard":
    hat=_p("M1 10 L6 3 26 3 31 10 31 16 26 18 6 18 1 16Z",cap_mid)+_p("M6 3 L26 3 30 10 H2Z",cap_top)+_p("M2 13 H30 V16 H2Z",shade)
   "sov_officer":
    hat=_p("M2 10 L6 4 12 2 H23 L29 5 31 10 28 13 H4Z",cap_mid)+_p("M6 4 L12 2 H23 L29 5 22 8 H9Z",cap_top)+_p("M3 11 H29 L27 15 H5Z","#302d23")
    if not back:hat+=_p("M15 10 L18 9 20 11 18 13 15 12Z","#a94932")
   _:
    hat=_p("M1 10 L7 3 15 1 24 3 30 10 29 15 3 15Z",cap_mid)+_p("M6 3 L15 1 25 3 30 10 H2Z",cap_top)+_p("M2 13 H30 V16 H2Z",shade)
 else:
  match id:
   "sov_scout":
    hat=_p("M1 8 L16 1 29 6 31 11 16 17 1 12Z",cap_mid)+_p("M1 8 L16 1 29 6 15 12Z",cap_top)+_p("M15 14 L30 9 31 13 20 18 15 18Z",shade)
   "sov_radio":
    hat=_p("M1 8 L16 1 30 7 31 12 16 18 1 13Z",cap_mid)+_p("M1 8 L16 1 30 7 15 14Z",cap_top)+_p("M2 13 L7 15 7 24 2 22Z","#343327")
   "sov_guard":
    hat=_p("M1 9 L8 3 17 0 27 3 31 9 31 15 16 21 1 15Z",cap_mid)+_p("M1 9 L8 3 17 0 27 3 31 9 16 16Z",cap_top)+_p("M1 12 L16 17 31 11 31 15 16 21 1 15Z",shade)
   "sov_officer":
    hat=_p("M1 8 L16 1 27 3 31 8 30 12 15 18 1 13Z",cap_mid)+_p("M1 8 L16 1 27 3 31 8 15 13Z",cap_top)+_p("M15 15 L30 10 31 14 18 19 15 19Z","#302d23")
    if not back:hat+=_p("M23 13 L25 11 27 12 26 15 23 16Z","#a94932")
   _:
    hat=_p("M1 9 L7 3 17 0 27 4 31 10 30 15 16 21 1 15Z",cap_mid)+_p("M1 9 L7 3 17 0 27 4 31 10 16 15Z",cap_top)+_p("M1 12 L16 17 30 11 30 15 16 21 1 15Z",shade)
 # Rice-area rifle infantry wear a distinct soft field cap, while the
 # radio headset, heavy helmet and officer service hat remain role clues.
 if habitat==1 and id=="sov_rifle":
  if front:hat=_p("M2 9L6 4 25 3 30 8 28 12 3 13Z",cap_mid)+_p("M6 4L25 3 30 8 5 9Z",cap_top)+_p("M4 10L29 10 31 14 5 15Z",shade)
  else:hat=_p("M1 8L16 2 28 5 31 10 16 15 1 12Z",cap_mid)+_p("M1 8L16 2 28 5 16 11Z",cap_top)+_p("M15 12L30 8 32 12 17 18Z",shade)
 # Minimal light glint, not crosshatched microtexture. Keep bold game contour.
 if not front:
  hat+= '<path d="M5 8 L16 3 24 6" fill="none" stroke="#e1cf9e" stroke-width="1.7"/>'
 # Four authored clothing silhouettes. Preserve each unit's distinctive cap.
 var cloth:=""
 match habitat:
  1: # rice fields: rolled neck cloth and light stitched edge
   cloth=_p("M4 26 L10 27 24 26 29 24 27 30 9 31 4 29Z" if front else "M2 25 L13 27 27 22 29 26 16 31Z","#b6a573")
  2: # wetland: hanging rain flaps below headgear, keep the face exposed
   cloth=_p("M2 14 L6 15 7 28 3 26Z","#465343")
   if front:cloth+=_p("M26 15 L30 13 29 26 25 28Z","#53624d")
   else:cloth+=_p("M2 13 L7 15 8 26 3 24Z","#718067")
  3: # rocky districts: thick folded neck wrap and ear-side cloth
   cloth=_p("M3 25 L11 26 20 25 29 23 29 29 19 32 9 31 3 28Z" if front else "M2 23 L13 26 30 21 29 27 16 32 3 28Z","#6f6250")
   cloth+='<path d="M7 28 L15 29 24 26" fill="none" stroke="#ad9374" stroke-width="1.4"/>'
 return out+hat+cloth
static func _torso(id:String,view:String,c:Array,habitat:int=0)->String:
 var back:=view=="back" or view=="back3"
 var frontal:=view=="front" or view=="back"
 var s:=""
 if frontal:
  s=_p("M3 6 L8 1 24 1 29 6 29 27 25 30 7 30 3 27Z",c[0])+_p("M3 6 L8 1 24 1 29 6 23 8 9 8Z",c[1])
  if not back:s+=_p("M10 3 L16 10 22 3 21 8 16 14 11 8Z",c[2])
 else:
  s=_p("M2 6 L15 1 30 6 29 24 17 30 3 25Z",c[0])+_p("M2 6 L13 12 13 28 3 25Z",c[2])+_p("M2 6 L15 1 30 6 13 12Z",c[1])
  if not back:s+=_p("M15 6 L21 10 27 7 23 14 18 12Z",c[2])
 if back:
  if id=="sov_radio":s+=_p("M7 6 L25 5 27 24 16 28 5 24Z","#424b37")+_p("M8 8 L23 7 25 21 8 24Z","#8d9470")
  elif id=="sov_guard":s+=_p("M7 8 H25 V23 L16 27 7 23Z","#70765a")
  else:s+=_p("M7 8 L11 8 12 25 8 26Z","#39382a")+_p("M22 8 L26 8 24 25 20 26Z","#39382a")
 else:
  if id=="sov_guard":
   s+=_p("M5 8 L26 7 28 23 17 28 5 24Z","#3f4734")+_p("M8 11 L16 10 16 23 8 22Z","#a5aa80")+_p("M17 10 L25 9 26 22 17 23Z","#848b67")
  elif id=="sov_officer":
   s+=_p("M6 5 L12 11 16 20 19 11 26 5 24 12 17 23 14 23 8 12Z","#b1a77a")
   s+=_p("M22 15 L27 14 27 20 22 21Z",c[2])
  elif id=="sov_scout":
   s+=_p("M6 8 L10 7 27 22 24 25Z","#50432a")+_p("M5 18 L14 19 14 25 5 25Z","#b1a078")
  elif id=="sov_radio":
   s+=_p("M6 7 L10 8 11 24 7 24Z","#414837")+_p("M22 7 L26 7 26 24 22 25Z","#414837")
   s+=_p("M13 14 L20 13 20 20 13 21Z","#b4a57b")
  else:
   s+=_p("M6 8 L10 8 11 23 7 23Z","#52472f")+_p("M21 8 L25 7 25 23 21 24Z","#52472f")
   s+=_p("M13 15 L19 14 19 21 13 22Z","#b4a57b")
 # Extra seams and cloth panels are real shape layers, not a tint swap.
 match habitat:
  1:
   s+=_p("M4 12 L8 11 8 25 4 24Z","#b9a177")+_p("M23 17 L28 15 28 23 23 24Z","#a89267")
   s+='<path d="M6 17 L7 22 M24 19 L27 18" fill="none" stroke="#66593e" stroke-width="1.2"/>'
  2:
   s+=_p("M2 6 L8 2 12 6 8 16 2 14Z","#4d5a48")+_p("M21 5 L26 2 30 6 30 15 24 17Z","#64745b")
   s+=_p("M3 18 L7 17 9 26 4 28Z","#50614b")
  3:
   s+=_p("M3 7 L8 5 10 16 4 15Z","#78654f")+_p("M23 5 L29 6 29 17 24 16Z","#99866b")
   s+='<path d="M4 12 L9 11 M24 11 L29 12 M4 20 L8 22 M23 20 L28 18" fill="none" stroke="#514335" stroke-width="1.45"/>'
 s+=_p("M3 24 L16 27 29 23 29 27 16 31 3 28Z","#332b20")+_p("M14 26 L18 26 18 29 14 30Z","#e0c895")
 return s
static func _limb(part:String,c:Array,far:bool)->String:
 var base:String=c[2] if far else c[0]
 if part=="upper":
  return _p("M5 5 L15 1 27 5 27 24 16 30 5 25Z",base)+_p("M5 5 L15 1 27 5 16 10Z",c[1])+_p("M5 5 L16 10 16 30 5 25Z",c[2])+'<path d="M7 14L13 18 M7 19L13 23" stroke="#ded0a9" stroke-width="2.1"/>'
 if part=="fore":
  return _p("M6 3 L17 1 27 5 27 19 16 24 6 20Z",base)+_p("M6 3 L17 1 27 5 16 9Z",c[1])+_p("M6 20 L16 24 27 19 27 27 19 31 7 28Z","#efbf91")+_p("M6 20 L16 24 16 30 7 28Z","#bd8d66")
 if part=="boot":
  return _p("M3 5 L18 2 27 8 30 23 17 30 2 25Z","#2b2b26")+_p("M3 5 L18 2 27 8 17 12Z","#726957")+_p("M2 23 L17 27 30 21 30 25 17 31 2 27Z","#151510")
 return _p("M4 4 L16 1 28 5 28 26 16 31 4 27Z",base)+_p("M4 4 L16 1 28 5 16 9Z",c[0])+_p("M4 4 L16 9 16 31 4 27Z",c[2])
static func _habitat_limb_detail(part:String,habitat:int)->String:
 if habitat==0 or part in ["boot","equipment"]:return ""
 match habitat:
  1:
   if part=="upper":return _p("M5 22 L16 25 27 22 27 27 16 30 5 25Z","#c0a877")
   if part=="fore":return _p("M6 14 L16 17 27 14 27 19 16 24 6 20Z","#dbab7d")
   return _p("M5 24 L16 27 28 24 28 28 16 31 5 28Z","#b6a173")
  2:
   if part=="upper":return _p("M5 19 L16 22 27 18 27 25 16 29 5 25Z","#465647")
   if part=="fore":return _p("M6 15 L16 18 27 14 27 19 16 24 6 20Z","#435440")
   return _p("M4 18 L16 21 28 18 28 26 16 31 4 27Z","#414f43")
  3:
   if part=="upper":return _p("M7 11 L15 10 23 12 23 20 16 22 7 18Z","#9a8265")
   if part=="fore":return _p("M8 9 L17 8 25 10 24 17 16 20 8 17Z","#8b745a")
   return _p("M7 12 L16 14 25 12 25 21 16 25 7 22Z","#867157")
 return ""
# Broad native cloth silhouettes are drawn behind approved role gear.
# Four-view polygon families preserve the existing segmented joints.
static func _habitat_outer(part:String,view:String,c:Array)->String:
 var profile:=view=="side"
 var back:=view in ["back","back3"]
 match part:
  "rain_cape":
   if profile:return _p("M5 4L18 1 28 7 28 21 24 31 11 28 4 20Z","#485642")+_p("M7 5L18 1 27 7 17 13Z","#84916d")+_p("M4 20L17 24 24 31 11 28Z","#354639")
   return _p("M2 6L10 2 22 2 30 7 31 22 25 30 16 28 7 31 1 23Z","#465744")+_p("M2 6L10 2 22 2 30 7 23 12 9 12Z","#85946e")+_p("M2 22L8 18 7 31 1 23Z M24 18L31 22 25 30 24 27Z","#344435")+('<path d="M10 11L13 28M22 11L20 28" fill="none" stroke="#64745a" stroke-width="1.5"/>' if back else "")
  "rain_hood":
   return _p("M2 11L7 3 19 1 29 9 31 24 25 31 5 29 1 22Z","#52654d")+_p("M2 11L7 3 19 1 29 9 18 11 8 13Z","#8b9875")+_p("M1 22L6 17 7 29 1 24Z M25 17L31 22 25 31 23 25Z","#354837")
  "rock_coat":
   return _p("M4 5L14 1 25 4 29 10 30 25 24 31 16 27 7 31 2 25Z","#79684f")+_p("M4 5L14 1 25 4 29 10 18 13 6 11Z","#aa9774")+_p("M2 25L7 31 16 27 24 31 30 25 29 21 16 24 3 21Z","#534638")+('<path d="M6 13L10 24M13 13L15 25M22 13L20 24M27 13L25 24" fill="none" stroke="#5d503e" stroke-width="1.7"/>' if back else '<path d="M8 19L13 21M20 21L25 19" fill="none" stroke="#b09b75" stroke-width="1.8"/>')
  "rice_waist":
   return _p("M3 9L13 4 28 10 28 22 18 28 3 22Z","#b9a375")+_p("M3 9L13 4 28 10 17 15Z","#e0c895")+_p("M17 15L28 10 28 22 18 28Z","#897957")+_p("M5 12L15 17 15 21 5 16Z","#86734d")
 return ""
static func _equipment(id:String)->String:
 # Stylized carried in-game object; role-readable profiles, no shared reskin.
 match id:
  "sov_radio":return _p("M2 16 L20 10 26 12 26 17 19 19 20 22 14 23 12 20 2 24Z","#4d5242")+_p("M4 16L20 12 23 13 7 19Z","#a59a70")
  "sov_officer":return _p("M5 13 L24 10 28 13 26 18 17 20 16 28 11 28 10 21 5 20Z","#4e4b39")+_p("M5 13L24 10 27 13 9 17Z","#98906a")
  "sov_guard":return _p("M1 15 L10 11 22 8 29 10 31 16 24 20 18 20 18 27 12 28 10 23 2 25Z","#4a4b38")+_p("M2 15 L22 9 29 10 11 19Z","#8a8b69")+_p("M16 20 L25 18 25 25 17 28Z","#777855")
  "sov_scout":return _p("M1 17 L23 10 30 12 30 15 23 17 17 20 16 25 12 25 10 22 1 25Z","#66553b")+_p("M1 17L23 10 30 12 10 19Z","#aa986f")
  _:return _p("M1 16 L20 10 30 11 31 15 21 18 17 22 18 28 13 29 11 23 2 25Z","#53513b")+_p("M2 16 L20 11 29 12 9 19Z","#9a8a62")
static func _outer(part:String,c:Array)->String:
 match part:
  "radio_pack":
   return _p("M4 13 L22 10 29 15 29 28 11 31 4 26Z","#484c3c")+_p("M4 13 L11 18 11 31 4 26Z","#363a2e")+_p("M11 18 L29 15 29 28 11 31Z","#777e60")+_p("M4 13 L22 10 29 15 11 18Z","#a4aa83")+_p("M7 13 L7 2 10 1 11 14Z","#474e3c")+_p("M15 20 L25 18 25 25 15 27Z","#a9a77f")
  "scout_bag":
   return _p("M3 9 L23 6 29 11 27 26 10 29 3 25Z","#6f5c3c")+_p("M3 9 L10 15 10 29 3 25Z","#493e2b")+_p("M3 9 L23 6 29 11 10 15Z","#b29b6c")+_p("M7 12 L25 10 27 18 15 23 8 19Z","#94794e")+_p("M15 18 L19 18 19 23 15 24Z","#c0b27e")
  "officer_coat":
   return _p("M2 5 L16 2 30 5 27 24 20 29 15 23 9 29 3 25Z",c[0])+_p("M2 5 L11 10 11 26 9 29 3 25Z",c[2])+_p("M16 5 L17 22 20 29 27 24 30 5 25 10Z",c[1])
  "officer_board":
   return _p("M3 7 L24 3 29 9 29 26 8 30 3 25Z","#79684a")+_p("M8 9 L24 6 26 23 10 27Z","#b4a57a")+_p("M10 13 L22 11 M10 17 L22 15 M11 21 L23 19","none")
  "rifle_pouch":
   return _p("M3 9 L24 6 29 12 27 25 9 29 3 23Z","#544b32")+_p("M3 9 L9 14 9 29 3 23Z","#393528")+_p("M9 14 L29 12 27 25 9 29Z","#99845b")+_p("M11 15 L26 13 25 18 12 21Z","#b5a071")
  _:
   return _p("M4 4 L25 1 30 9 28 25 10 30 3 24Z","#444b38")+_p("M4 4 L10 12 10 30 3 24Z","#303427")+_p("M10 12 L30 9 28 25 10 30Z","#788064")
static func _draw(n:Node2D,id:String,variant:int,view:String,part:String,p:Vector2,size:Vector2,angle:float=0.,far:bool=false,key:String="")->void:
 var habitat:=clampi(variant,0,3)
 var changed:=part in ["head","torso","upper","fore","trouser","rain_cape","rain_hood","rock_coat","rice_waist"]
 var variant_key:=habitat if changed else 0
 var k:="%s_%s_%s_%s_%s"%[id,variant_key,view,part,far]
 if _cache.has(k):
  _present(n,key if not key.is_empty() else part,_cache[k],p,size,angle)
  return
 var c:Array=PALETTES.get(id,PALETTES["sov_rifle"]).duplicate()
 if changed and habitat>0:
  var target:=Color("#bdab76") if habitat==1 else (Color("#3f5142") if habitat==2 else Color("#76634f"))
  c[0]="#"+Color(str(c[0])).lerp(target,.48).to_html(false)
  c[1]="#"+Color(str(c[1])).lerp(target.lightened(.20),.42).to_html(false)
 var body:=""
 match part:
  "head":body=_head(id,view,c,habitat)
  "torso":body=_torso(id,view,c,habitat)
  "equipment":body=_equipment(id)
  "rain_cape","rain_hood","rock_coat","rice_waist":body=_habitat_outer(part,view,c)
  "radio_pack","scout_bag","officer_coat","officer_board","rifle_pouch","guard_pad":body=_outer(part,c)
  _:body=_limb(part,c,far)+_habitat_limb_detail(part,habitat)
 var t:=_tex(k,body)
 if t:_present(n,key if not key.is_empty() else part,t,p,size,angle)
static func _present(n:Node2D,key:String,t:Texture2D,p:Vector2,size:Vector2,angle:float)->void:
 if n.has_method("present_part"):
  n.present_part(key,t,p,size,angle,_flip_x)
 else:
  n.draw_set_transform(p*.83,angle,Vector2(_flip_x,1.)*.83)
  n.draw_texture_rect(t,Rect2(-size*.5,size),false)
static func render(n:Node2D,id:String,variant:int,d:Vector2,walk:float,bob:float,attack:float,reload:float,role_active:bool=false)->void:
 var view:="front"
 if d.y<-.6:view="back" if absf(d.x)<.28 else "back3"
 elif absf(d.x)>.86:view="side"
 elif absf(d.x)>.28:view="front3"
 var mirror:=d.x<0.
 var sign_x:=-1. if mirror else 1.
 _flip_x=sign_x
 var back:=view=="back" or view=="back3"
 var far_side:="left" if back!=mirror else "right"
 var near_side:="right" if far_side=="left" else "left"
 if n.has_method("present_part"):n.get_parent().set_meta("soviet_near_side",near_side)
 var profile:=view=="side"
 var diag:=view=="front3" or view=="back3"
 var yaw:=2.0 if profile else (1.3 if diag else 0.)
 var width:=.84 if profile else (.94 if diag else 1.)
 var dy:=bob*.55
 if role_active and id=="sov_guard":dy-=2.2
 var lean:=attack*.9
 var stride_scale:=.7 if profile else 1.
 # Weather layers are behind both independently articulated legs.
 if variant==2:_draw(n,id,variant,view,"rain_cape",Vector2(0,-17.-dy),Vector2(25.5*width,20.5))
 if variant==3:_draw(n,id,variant,view,"rock_coat",Vector2(0,-14.5-dy),Vector2(23.5*width,19.5))
 # Game movement projects the foot stride along the facing direction.
 # In front/back views the step is depth, not a sideways shuffle.
 # Keep a planted far foot and a lifted near foot independent of torso bob.
 for i in [0,1]:
  var far:bool=i==0
  var side:=far_side if far else near_side
  var x:float=(-4.1 if far else 4.1)*width+yaw*.3
  var step:float=walk*(1. if far else -1.)*stride_scale
  var lift:float=maxf(0.,step)*2.1
  var perspective:float=(-1.5 if far else .9) if profile or diag else 0.
  var hip:=Vector2(x*sign_x,-12.5-dy+perspective)
  var foot:=Vector2((x+(1.2 if profile else (.5 if diag else 0.)))*sign_x,-1.7+perspective)
  foot+=Vector2(d.x*3.1*step,d.y*2.7*step-lift)
  var knee:=hip.lerp(foot,.53)+Vector2(d.x*step*.8,-lift*.18)
  var upper_angle:float=(knee-hip).angle()-PI*.5
  var lower_angle:float=(foot-knee).angle()-PI*.5
  _draw(n,id,variant,view,"trouser",hip.lerp(knee,.50),Vector2(7.7*width,8.5),upper_angle,far,"thigh_"+side)
  _draw(n,id,variant,view,"trouser",knee.lerp(foot,.47),Vector2(7.2*width,7.7),lower_angle,far,"shin_"+side)
  _draw(n,id,variant,view,"boot",foot,Vector2(8.7 if profile else 7.8,5.6),.08*sign_x*step,far,"foot_"+side)
 var far_x:float=(-7.*width+yaw*.3)*sign_x
 var near_x:float=(7.5*width+yaw*.3)*sign_x
 var arm_lift:float=sin(reload*9.)*2. if reload>0. else absf(walk)*.5
 if role_active and id=="sov_officer":arm_lift+=2.4
 var fore_swing:float=walk*.38
 var shoulder_y:float=-20.-dy
 var torso_w:float=17.5*width
 var arm_w:float=8.1
 if variant==2:arm_w+=.65
 if variant==3:arm_w+=.95
 if id=="sov_guard":
  torso_w+=2.0
  arm_w+=1.25
  far_x-=sign_x*.7
  near_x+=sign_x*.8
 # Separate carry items define silhouettes, not overlay tint changes.
 if id=="sov_radio":
  var pack_x:float=(-8.8 if not back else -6.0)*sign_x
  _draw(n,id,variant,view,"radio_pack",Vector2(pack_x,-27.-dy),Vector2(13.5,23.5))
 _draw(n,id,variant,view,"upper",Vector2(far_x,shoulder_y-(1.4 if profile else (.4 if diag else 0.))),Vector2(arm_w*(.83 if profile else 1.),8.1 if variant==1 else 9.5),-.18*sign_x,true,"upper_arm_"+far_side)
 _draw(n,id,variant,view,"fore",Vector2(far_x+(3.8 if profile else 2.)*sign_x,-15.5-dy-arm_lift-fore_swing),Vector2(7.2,8.5),-.68*sign_x,true,"forearm_"+far_side)
 if id=="sov_officer":
  _draw(n,id,variant,view,"officer_coat",Vector2(yaw*.3*sign_x,-12.5-dy),Vector2(17.2*width,10.))
 _draw(n,id,variant,view,"torso",Vector2(yaw*.3*sign_x,-19.5-dy),Vector2(torso_w,14.4))
 if variant==2:_draw(n,id,variant,view,"rain_hood",Vector2(yaw*.5*sign_x,-33.5-dy),Vector2(24.8,24.8))
 _draw(n,id,variant,view,"head",Vector2(yaw*.5*sign_x,-33.5-dy),Vector2(20.3 if profile else (21.5 if diag else 21.3),21.1))
 if id=="sov_guard":
  _draw(n,id,variant,view,"guard_pad",Vector2(near_x,shoulder_y-2.),Vector2(10.2,8.7),.12*sign_x)
 if id=="sov_scout":
  _draw(n,id,variant,view,"scout_bag",Vector2((-8.5+(.7 if back else 0.))*sign_x,-14.-dy),Vector2(9.4,10.3),-.12*sign_x)
 if variant==1:_draw(n,id,variant,view,"rice_waist",Vector2((-7.6 if not back else 7.)*sign_x,-11.4-dy),Vector2(9.2,7.5),-.12*sign_x)
 if id=="sov_rifle":
  _draw(n,id,variant,view,"rifle_pouch",Vector2((-6.4 if not back else 6.4)*sign_x,-13.7-dy),Vector2(7.7,8.5))
 _draw(n,id,variant,view,"upper",Vector2(near_x,shoulder_y+.6),Vector2(arm_w,8.1 if variant==1 else 9.5),.17*sign_x,false,"upper_arm_"+near_side)
 if not back:
  if id=="sov_officer":
   _draw(n,id,variant,view,"officer_board",Vector2((-3.8+lean)*sign_x,-19.-dy-arm_lift),Vector2(8.5,10.),-.13*sign_x)
  var gear_w:float=21.5 if id=="sov_guard" else (20. if id=="sov_rifle" else (19.8 if id=="sov_scout" else 15.2))
  var gear_x:float=(4.8+yaw*.55+lean)*sign_x
  _draw(n,id,variant,view,"equipment",Vector2(gear_x,-17.5-dy-arm_lift),Vector2(gear_w,10.4),(-.19 if diag else -.04)*sign_x)
 var near_hand_x:float=(5.4+yaw*.35+lean)*sign_x
 _draw(n,id,variant,view,"fore",Vector2(near_hand_x,-15.0-dy-arm_lift+fore_swing),Vector2(7.0,8.0),(.88 if profile else .68)*sign_x,false,"forearm_"+near_side)
 if not n.has_method("present_part"):n.draw_set_transform(Vector2.ZERO)
