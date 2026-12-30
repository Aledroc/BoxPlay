extends RefCounted
# Original segmented artwork in the native 3/4, faceted Black Lotus style.
# Each part is generated once as SVG at 3x resolution and shared by every unit.
static var _cache:Dictionary={}
static var _flip_x:=1.0
const INK="#241f17"
const PALETTES={
 "sov_rifle":["#73674b","#98835c","#494633","#77735b","#a49b71"],
 "sov_scout":["#8a7651","#b09a68","#594e38","#9a8b63","#bcaa78"],
 "sov_radio":["#6b7156","#929675","#424937","#606a53","#929a7a"],
 "sov_guard":["#545c47","#818871","#383d31","#505a48","#838b71"],
 "sov_officer":["#797254","#a49c6f","#514c34","#625a40","#9f9263"]
}
static func _tex(k:String,body:String)->Texture2D:
 if _cache.has(k):return _cache[k]
 var img:=Image.new()
 var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g stroke="'+INK+'" stroke-width="1.7" stroke-linejoin="round" stroke-linecap="round">'+body+'</g></svg>'
 if img.load_svg_from_string(svg,3.0)!=OK:return null
 var t:=ImageTexture.create_from_image(img)
 _cache[k]=t
 return t
static func _p(d:String,fill:String)->String:
 return '<path d="'+d+'" fill="'+fill+'"/>'
static func _head(id:String,view:String,c:Array)->String:
 var back:=view=="back" or view=="back3"
 var side:=view!="front" and view!="back"
 var face:=_p("M4 10 L17 5 28 11 28 24 16 31 4 25Z","#c29b70" if not back else "#554936")
 face+=_p("M4 10 L16 15 16 31 4 25Z","#a47d54" if not back else "#443d2d")
 face+=_p("M16 15 L28 11 28 24 16 31Z","#dbb787" if not back else "#695b43")
 if not back:
  if side:face+=_p("M21 19 L24 18 24 23 21 24 Z","#201e19")+_p("M7 17 L11 19 10 23 7 22Z","#bf9366")
  else:face+=_p("M8 19 L11 20 11 24 8 23Z","#201e19")+_p("M21 19 L24 18 24 22 21 23Z","#201e19")
 var hat:=""
 match id:
  "sov_scout":
   hat=_p("M3 9 L11 2 22 3 30 10 27 16 15 17 2 13Z",c[3])+_p("M2 13 L15 17 28 13 31 17 22 20 14 18Z",c[2])+_p("M11 3L22 4 26 9 15 11Z",c[4])
  "sov_radio":
   hat=_p("M2 10 L9 3 23 3 30 10 27 17 16 18 3 15Z",c[3])+_p("M9 3 L22 4 26 10 16 12Z",c[4])+_p("M2 15 L7 14 9 24 4 25Z","#39392f")+_p("M26 14 L30 13 30 24 25 25Z","#39392f")
  "sov_guard":
   hat=_p("M1 9 L9 2 23 2 31 9 31 17 22 21 16 18 9 21 1 16Z",c[3])+_p("M9 2 L23 3 28 9 16 12 4 10Z",c[4])+_p("M3 13 L10 14 10 22 3 19Z",c[2])
  "sov_officer":
   hat=_p("M2 10 L8 3 23 3 30 9 27 16 15 19 2 15Z",c[3])+_p("M8 3 L22 4 27 9 15 12 4 9Z",c[4])+_p("M3 13 L15 16 28 12 26 18 15 21 3 17Z","#403b2b")
   if not back:hat+=_p("M15 10 L18 7 21 9 20 13 16 14Z","#9f533f")
  _:
   hat=_p("M2 10 L9 2 23 2 30 10 29 16 16 19 3 15Z",c[3])+_p("M9 2 L23 3 28 10 16 13 4 10Z",c[4])+_p("M3 13 L16 17 28 13 28 16 16 20 3 16Z",c[2])
 return face+hat
static func _torso(id:String,view:String,c:Array)->String:
 var back:=view=="back" or view=="back3"
 var s:=_p("M3 5 L12 1 20 2 29 7 28 25 16 30 4 25Z",c[0])+_p("M3 5 L13 10 13 27 4 25Z",c[2])+_p("M13 10 L29 7 28 25 13 30Z",c[0])+_p("M4 5 L12 2 20 2 29 7 13 10Z",c[1])
 if back:
  match id:
   "sov_radio":s+=_p("M7 6 L24 5 27 23 11 27 5 23Z","#50594b")+_p("M11 9 L24 8 24 17 11 20Z","#929879")+_p("M21 3 L22 0 24 0 24 13 22 13Z","#363a2e")
   "sov_guard":s+=_p("M6 4 L24 5 27 25 16 29 5 24Z","#474d3a")+_p("M7 10 L25 10 25 23 7 23Z","#747a5d")+_p("M11 10L11 23 M19 10L19 23","none")
   "sov_scout":s+=_p("M6 16 L23 11 27 22 16 28 6 24Z","#877551")
   _:s+=_p("M6 7 L10 8 12 25 8 26Z","#39382a")+_p("M23 7 L27 7 24 25 20 26Z","#39382a")
 else:
  if id=="sov_guard":s+=_p("M5 8 L25 7 29 22 18 28 5 24Z","#424a38")+_p("M8 11 L16 10 16 23 8 22Z","#858b6c")+_p("M17 10 L25 9 26 22 17 23Z","#787e60")
  elif id=="sov_officer":s+=_p("M6 6 L12 14 26 7 19 14 16 24 12 23 12 14Z","#c0af7b")+_p("M22 14 L27 13 27 19 22 20Z","#938365")
  elif id=="sov_scout":s+=_p("M6 8 L11 7 26 23 23 26Z","#484331")+_p("M4 18 L13 19 13 26 5 25Z","#a69562")
  elif id=="sov_radio":s+=_p("M6 7 L11 8 11 25 6 24Z","#414837")+_p("M22 7 L27 7 27 24 22 25Z","#414837")+_p("M13 13 L20 12 20 21 13 22Z","#a69f78")
  else:s+=_p("M7 8 L11 9 12 24 8 23Z","#4d4934")+_p("M20 8 L25 8 23 24 19 25Z","#4d4934")+_p("M13 14 L20 13 20 22 13 23Z","#b29d6c")
 s+=_p("M4 23 L16 26 28 22 28 26 16 31 4 28Z","#4d4731")+_p("M14 25 L18 25 18 28 14 29Z","#bcae7d")
 return s
static func _limb(part:String,c:Array,far:bool)->String:
 var base:String=c[2] if far else c[0]
 if part=="upper":return _p("M3 5 L12 1 27 5 29 23 18 30 5 26Z",base)+_p("M3 5 L12 11 12 27 5 26Z",c[2])+_p("M3 5 L12 1 27 5 12 11Z",c[1])+_p("M13 12L27 8 28 14 13 18Z",c[0])
 if part=="fore":return _p("M5 4 L16 1 28 5 27 20 16 25 5 20Z",base)+_p("M5 4 L15 9 15 23 5 20Z",c[2])+_p("M5 20 L16 25 27 20 26 28 17 31 7 28Z","#c9a477")+_p("M7 22 L12 24 12 29 7 28Z","#9d7850")
 if part=="boot":return _p("M3 7 L18 3 26 8 29 22 17 30 2 25Z","#35342b")+_p("M3 7 L17 12 17 30 2 25Z","#24251e")+_p("M3 7 L18 3 26 8 17 12Z","#6c6651")+_p("M2 23 L17 27 29 20 29 25 17 31 2 27Z","#292921")
 return _p("M3 3 L15 1 29 4 27 28 15 31 3 27Z",base)+_p("M3 3 L12 8 12 30 3 27Z",c[2])+_p("M3 3 L15 1 29 4 12 8Z",c[1])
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
static func _draw(n:Node2D,id:String,variant:int,view:String,part:String,p:Vector2,size:Vector2,angle:float=0.,far:bool=false)->void:
 var k:="%s_%s_%s_%s_%s"%[id,variant%2,view,part,far]
 if _cache.has(k):
  n.draw_set_transform(p,angle,Vector2(_flip_x,1.))
  n.draw_texture_rect(_cache[k],Rect2(-size*.5,size),false)
  return
 var c:Array=PALETTES.get(id,PALETTES["sov_rifle"]).duplicate()
 if variant%2==1:
  c[0]="#897958"
  c[1]="#ad9a72"
 var body:=""
 match part:
  "head":body=_head(id,view,c)
  "torso":body=_torso(id,view,c)
  "equipment":body=_equipment(id)
  "radio_pack","scout_bag","officer_coat","officer_board","rifle_pouch","guard_pad":body=_outer(part,c)
  _:body=_limb(part,c,far)
 var t:=_tex(k,body)
 if t:
  n.draw_set_transform(p,angle,Vector2(_flip_x,1.))
  n.draw_texture_rect(t,Rect2(-size*.5,size),false)
static func render(n:Node2D,id:String,variant:int,d:Vector2,walk:float,bob:float,attack:float,reload:float)->void:
 var view:="front"
 if d.y<-.6:view="back" if absf(d.x)<.28 else "back3"
 elif absf(d.x)>.86:view="side"
 elif absf(d.x)>.28:view="front3"
 var mirror:=d.x<0.
 var sign_x:=-1. if mirror else 1.
 _flip_x=sign_x
 var back:=view=="back" or view=="back3"
 var profile:=view=="side"
 var diag:=view=="front3" or view=="back3"
 var yaw:=3.2 if profile else (1.6 if diag else 0.)
 var width:=.76 if profile else (.91 if diag else 1.)
 var dy:=bob*.55
 var lean:=attack*.9
 var stride_scale:=.7 if profile else 1.
 # Far shoulder and leg are foreshortened; near foot is lower in the oblique views.
 for i in [0,1]:
  var far:bool=i==0
  var x:float=(-3.8 if far else 4.1)*width+yaw*.3
  var stride:float=walk*(1. if far else -1.)*3.*stride_scale
  var lift:float=maxf(0.,stride)*.45
  var perspective:float=(-1.5 if far else .9) if profile or diag else 0.
  var shoe_x:float=x+stride+(1.6 if profile else (.75 if diag else 0.))
  _draw(n,id,variant,view,"trouser",Vector2(x*sign_x,-12.-dy+perspective),Vector2(7.5*width,9.),stride*.09*sign_x,far)
  _draw(n,id,variant,view,"trouser",Vector2((x+stride*.45)*sign_x,-6.8-lift+perspective),Vector2(6.7*width,8.),stride*.12*sign_x,far)
  _draw(n,id,variant,view,"boot",Vector2(shoe_x*sign_x,-1.7-lift+perspective),Vector2(8.7 if profile else 7.8,5.6),.10*sign_x if profile else 0.,far)
 var far_x:float=(-7.*width+yaw*.3)*sign_x
 var near_x:float=(7.5*width+yaw*.3)*sign_x
 var arm_lift:float=sin(reload*9.)*2. if reload>0. else 0.
 var shoulder_y:float=-24.-dy
 var torso_w:float=16.8*width
 var arm_w:float=7.7
 if id=="sov_guard":
  torso_w+=2.0
  arm_w+=1.25
  far_x-=sign_x*.7
  near_x+=sign_x*.8
 # Separate carry items define silhouettes, not overlay tint changes.
 if id=="sov_radio":
  var pack_x:float=(-8.8 if not back else -6.0)*sign_x
  _draw(n,id,variant,view,"radio_pack",Vector2(pack_x,-31.-dy),Vector2(13.5,26.5))
 _draw(n,id,variant,view,"upper",Vector2(far_x,shoulder_y-(1.4 if profile else (.4 if diag else 0.))),Vector2(arm_w*(.83 if profile else 1.),9.5),-.18*sign_x,true)
 _draw(n,id,variant,view,"fore",Vector2(far_x+(3.8 if profile else 2.)*sign_x,-19.-dy-arm_lift),Vector2(7.2,8.5),-.68*sign_x,true)
 if id=="sov_officer":
  _draw(n,id,variant,view,"officer_coat",Vector2(yaw*.3*sign_x,-15.-dy),Vector2(16.7*width,12.))
 _draw(n,id,variant,view,"torso",Vector2(yaw*.3*sign_x,-24.-dy),Vector2(torso_w,17.2))
 _draw(n,id,variant,view,"head",Vector2(yaw*.7*sign_x,-38.-dy),Vector2(13.7 if profile else (14.8 if diag else 15.7),16.9))
 if id=="sov_guard":
  _draw(n,id,variant,view,"guard_pad",Vector2(near_x,shoulder_y-2.),Vector2(10.2,8.7),.12*sign_x)
 if id=="sov_scout":
  _draw(n,id,variant,view,"scout_bag",Vector2((-8.5+(.7 if back else 0.))*sign_x,-17.-dy),Vector2(9.4,10.3),-.12*sign_x)
 if id=="sov_rifle":
  _draw(n,id,variant,view,"rifle_pouch",Vector2((-6.4 if not back else 6.4)*sign_x,-17.5-dy),Vector2(7.7,8.5))
 _draw(n,id,variant,view,"upper",Vector2(near_x,shoulder_y+.6),Vector2(arm_w,9.5),.17*sign_x)
 if not back:
  if id=="sov_officer":
   _draw(n,id,variant,view,"officer_board",Vector2((-3.8+lean)*sign_x,-19.-dy-arm_lift),Vector2(8.5,10.),-.13*sign_x)
  var gear_w:float=21.5 if id=="sov_guard" else (20. if id=="sov_rifle" else (19.8 if id=="sov_scout" else 15.2))
  var gear_x:float=(4.8+yaw*.55+lean)*sign_x
  _draw(n,id,variant,view,"equipment",Vector2(gear_x,-21.-dy-arm_lift),Vector2(gear_w,10.4),(-.19 if diag else -.04)*sign_x)
 var near_hand_x:float=(5.4+yaw*.35+lean)*sign_x
 _draw(n,id,variant,view,"fore",Vector2(near_hand_x,-18.7-dy-arm_lift),Vector2(7.0,8.0),(.88 if profile else .68)*sign_x)
 n.draw_set_transform(Vector2.ZERO)
