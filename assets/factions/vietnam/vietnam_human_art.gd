extends RefCounted
## Original Delta vector assets. Each articulated part is cached independently.
## Geometry and role silhouettes are authored separately from player/S-7 art.
const INK:="#171712"
const COLORS:Dictionary={
 "vn_bamboo":["#706449","#a08c64","#4b4934","#403b30","#c0a57b"],
 "vn_shadow":["#454a3a","#6d7354","#292f28","#343629","#9e9271"],
 "vn_weaver":["#796e4e","#ad9a69","#4e4c34","#544932","#d1b680"],
 "vn_magpie":["#6b7561","#a1a78a","#485341","#635540","#ad9570"],
 "vn_thunder":["#534e3f","#85816a","#36372d","#3f4134","#8c8b73"],
 "vn_gong":["#8c6645","#b18b5d","#514634","#6d3e2f","#c4a06e"],
 "vn_elder":["#5a6c58","#899780","#374a39","#3b4a39","#b0aa83"]
}
static var _cache:Dictionary={}
static func path(d:String,fill:String)->String:return '<path d="'+d+'" fill="'+fill+'"/>'
static func line(d:String,stroke:String="#d7cc9d")->String:return '<path d="'+d+'" fill="none" stroke="'+stroke+'" stroke-width="1.25"/>'
static func _head(id:String,view:String,c:Array,habitat:int)->String:
 var back:bool=view.begins_with("back")
 var straight:bool=view in ["front","back"]
 var skin:="#deb08a";var shaded:="#b98663";var hair:="#342d24"
 var out:=""
 if straight:
  out=path("M5 10 10 5 24 6 29 11 27 27 23 30 9 29 5 25Z",hair if back else skin)
  out+=path("M5 11 10 8V26L23 30 9 29 5 25Z",hair if back else shaded)
  if not back:out+=path("M11 18H14V23H11Z",INK)+path("M22 18H25V23H22Z",INK)
 else:
  out=path("M3 10 17 4 30 10 29 25 15 31 3 24Z",hair if back else skin)
  out+=path("M3 10 13 14 15 31 3 24Z","#252722" if back else shaded)
  if not back:
   out+=path("M21 19 24 18 24 23 21 24Z",INK)
   if view!="side":out+=path("M15 22 17 21 17 26 15 27Z",INK)
   out+=path("M5 18 9 19 9 23 5 22Z","#bf906d")
 var cap:=""
 match id:
  "vn_bamboo":
   cap=path("M2 9 9 4 23 3 29 8 27 13 3 14Z",c[0])+path("M9 4 23 3 29 8 6 9Z",c[1])+path("M5 11 28 9 32 13 6 15Z",c[2])
  "vn_shadow":
   cap=path("M3 9 13 3 25 5 29 10 28 14 2 15Z",hair)+path("M3 12 16 15 29 10 29 15 16 19 2 16Z","#b6a77a")+path("M3 14 7 15 4 27 0 23Z","#8b805b")
  "vn_weaver":
   cap=path("M0 13 15 1 32 14 19 20 1 17Z","#9e8750")+path("M0 13 15 1 19 15Z","#d3bb80")+path("M15 1 32 14 19 20 19 15Z","#a78b55")+line("M6 13 15 5 25 13","#e2cd93")+line("M3 15 19 18 29 14","#6b5c3c")
  "vn_magpie":
   cap=path("M2 9 9 3 23 4 29 10 27 14 5 15Z","#59674e")+path("M9 3 23 4 29 10 7 10Z","#9ba17c")+path("M3 15 7 15 6 25 2 24Z","#9e8663")
  "vn_thunder":
   cap=path("M2 11 8 3 24 2 31 11 30 17 2 17Z","#777966")+path("M8 3 24 2 31 11 6 11Z","#a1a28b")+path("M2 14 30 14 30 17 2 17Z","#393e32")+path("M4 17 9 18 8 24 4 24Z","#575744")
  "vn_gong":
   cap=path("M4 9 14 3 26 5 30 10 29 13 3 15Z",hair)+path("M3 11 16 14 29 10 29 14 16 18 3 16Z","#976147")+path("M4 15 9 16 5 29 1 25Z","#854a37")
   if not back:out+=path("M17 25 23 24 23 28 18 29Z","#583529")
  "vn_elder":
   cap=path("M3 10 9 2 22 2 29 8 31 12 27 15 4 15Z","#526452")+path("M9 2 22 2 29 8 5 10Z","#8b9b7c")+path("M6 12 31 10 31 14 9 17Z","#364638")
   if not back:cap+=path("M19 11 22 12 21 15 18 14Z","#c0ac77")
 if habitat==2:cap+=path("M2 15 6 16 5 27 2 26Z","#46574b")
 if habitat==3:out+=path("M5 26 13 27 28 23 27 29 16 32 7 30Z","#78614e")+line("M8 29 16 30 24 26","#b59d7b")
 return out+cap
static func _torso(id:String,view:String,c:Array,habitat:int)->String:
 var back:=view.begins_with("back")
 var body:=path("M4 5 12 1 25 4 30 10 27 27 22 31 7 29 3 25Z",c[0])
 body+=path("M4 5 12 1 25 4 30 10 12 12Z",c[1])+path("M4 5 12 12 11 29 7 29 3 25Z",c[2])
 if habitat==2:
  body+=path("M4 5 12 1 25 4 30 10 29 18 22 14 15 18 3 15Z","#536857")+line("M5 8 12 5 24 7","#a6a583")
 if habitat==3:
  body+=path("M4 15 27 16 27 28 22 31 7 29 3 25Z","#6d5f4c")+line("M9 20 9 27","#b2a081")
 if not back:
  body+=path("M12 5 17 8 23 6 22 11 16 13 11 10Z",c[3])+line("M16 12 16 27",c[3])+path("M4 24 27 24 27 28 5 28Z",c[3])
  match id:
   "vn_bamboo":body+=path("M19 14 27 14 26 21 20 21Z","#928368")+line("M21 16 25 16",c[2])
   "vn_shadow":body+=path("M7 6 25 18 21 22 5 11Z","#484c38")
   "vn_weaver":body+=path("M7 6 26 23 22 26 4 10Z","#b39a69")+path("M18 18 27 19 27 26 18 25Z","#806e4b")
   "vn_magpie":body+=path("M7 14 15 14 15 22 7 22Z","#b2a78a")+path("M17 14 26 14 26 23 17 22Z","#989b81")
   "vn_thunder":body+=path("M6 8 27 9 27 24 6 24Z","#6a6b55")+path("M8 11 16 10 16 21 8 22Z","#8c8d70")+path("M18 10 25 11 25 21 18 21Z","#747762")
   "vn_gong":body+=path("M4 13 27 20 25 24 4 17Z","#8f5639")+path("M7 21 15 20 16 26 7 27Z","#b18e5d")
   "vn_elder":body+=path("M7 8 25 9 25 28 7 28Z","#70806b")+path("M16 10 24 10 24 18 16 18Z","#a6a687")
 else:
  body+=path("M9 7 25 8 25 24 8 23Z",c[3])+line("M12 11 22 11",c[1])
 if habitat==1:body+=path("M7 26 27 26 25 31 6 30Z","#aa9a73")
 return body
static func _limb(part:String,id:String,c:Array,habitat:int,far:bool)->String:
 var cloth:String=c[2] if far else c[0]
 var lit:String=c[0] if far else c[1]
 match part:
  "upper":
   var s:=path("M7 3 23 4 27 10 23 24 8 24 5 11Z",cloth)+path("M7 3 23 4 27 10 9 12Z",lit)
   if id in ["vn_gong","vn_shadow"] or habitat==1:s+=path("M7 14 24 14 23 24 8 24Z","#bd8f6e")
   return s
  "fore":return path("M7 3 23 4 25 19 21 27 10 28 6 19Z",cloth)+path("M7 3 23 4 24 12 8 12Z",lit)+path("M8 20 23 19 21 27 10 28Z","#dfae84")
  "trouser":
   var s:=path("M6 2 24 3 26 10 22 29 8 29 4 10Z",cloth)+path("M6 2 24 3 26 10 10 12Z",lit)+line("M9 14 9 24",c[2])
   if habitat==1:s+=path("M7 24 23 23 22 29 8 29Z","#b9a170")
   if habitat==2:s+=path("M7 21 24 21 22 29 8 29Z","#4d5a48")
   return s
  "boot":
   if id in ["vn_shadow","vn_weaver","vn_gong"]:
    return path("M4 9 20 4 29 12 28 23 5 24 2 17Z","#6b5d45")+path("M5 10 19 6 27 12 15 16Z","#bea17a")+path("M5 15 26 10 28 15 7 21Z","#50432e")+path("M4 21 28 20 28 25 4 26Z","#3f382b")
   return path("M5 5 20 3 28 10 30 22 6 27 2 19Z","#48473a")+path("M5 5 20 3 28 10 12 14Z","#77725a")+path("M3 21 29 18 30 23 6 27Z","#312e25")
 return ""
static func _accessory(id:String,c:Array)->String:
 # Independent, stylized nontechnical prop silhouettes for digital roles.
 match id:
  "vn_weaver":return path("M3 8 21 3 29 11 28 25 11 29 3 23Z","#857450")+path("M3 8 21 3 29 11 11 16Z","#b49b6a")+line("M7 15 12 19 25 13",c[2])+line("M9 20 12 23 25 18",c[2])
  "vn_magpie":return path("M3 11 12 4 28 8 29 25 11 29 3 23Z","#596b57")+path("M3 11 12 4 28 8 12 17Z","#93a086")+path("M20 5 21 1 24 1 24 8Z","#46483a")
  "vn_elder":return path("M4 6 27 3 29 25 8 29Z","#746b52")+path("M8 8 24 6 26 21 10 24Z","#c3b28b")+line("M12 12 23 10","#7c7459")+line("M13 16 22 14","#7c7459")
  "vn_gong":return path("M4 25 24 5 28 8 7 28Z","#a38a5e")+path("M20 5 25 1 31 5 29 13 23 15 18 10Z","#a76346")+path("M21 6 25 2 30 6 25 9Z","#d59b68")
  "vn_thunder":return path("M2 10 11 5 28 7 31 14 23 22 6 22 2 18Z","#53513b")+path("M2 10 11 5 28 7 31 14 10 14Z","#8d8869")
  _:return path("M2 11 11 7 26 8 30 14 24 18 4 19Z","#65573d")+path("M2 11 11 7 26 8 30 14 11 14Z","#a08b61")
static func texture(id:String,view:String,part:String,habitat:int,far:bool=false)->Texture2D:
 var k:="%s:%s:%s:%s:%s"%[id,view,part,habitat,far]
 if _cache.has(k):return _cache[k]
 var c:Array=COLORS.get(id,COLORS["vn_bamboo"]);var body:=""
 match part:
  "head":body=_head(id,view,c,habitat)
  "torso":body=_torso(id,view,c,habitat)
  "equipment":body=_accessory(id,c)
  _:body=_limb(part,id,c,habitat,far)
 if body.is_empty():return null
 var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g stroke="'+INK+'" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">'+body+'</g></svg>'
 var img:=Image.new()
 if img.load_svg_from_string(svg,3.)!=OK:return null
 var tex:=ImageTexture.create_from_image(img);_cache[k]=tex
 return tex
static func _part(n:Node2D,id:String,variant:int,view:String,part:String,key:String,p:Vector2,size:Vector2,angle:float,flip:float,far:bool=false)->void:
 var tex:=texture(id,view,part,variant,far)
 if not tex:return
 if n.has_method("present_part"):n.present_part(key,tex,p,size,angle,flip)
 else:
  n.draw_set_transform(p*.83,angle,Vector2(flip,1.)*.83)
  n.draw_texture_rect(tex,Rect2(-size*.5,size),false)
static func render(n:Node2D,id:String,variant:int,d:Vector2,walk:float,bob:float,attack:float,reload:float,role_active:bool=false)->void:
 var view:="front"
 if d.y<-.6:view="back" if absf(d.x)<.28 else "back3"
 elif absf(d.x)>.86:view="side"
 elif absf(d.x)>.28:view="front3"
 var flip:=-1. if d.x<0. else 1.
 var back:=view.begins_with("back");var profile:=view=="side";var diag:=view in ["front3","back3"]
 var width:=.84 if profile else (.94 if diag else 1.)
 var far_side:="left" if back!=(flip<0.) else "right";var near_side:="right" if far_side=="left" else "left"
 var dy:=bob*.55-(2.3 if role_active and id=="vn_weaver" else 0.);var yaw:=1.4 if profile else .8 if diag else 0.
 var torso_w:=(19.4 if id=="vn_thunder" else (16.2 if id in ["vn_shadow","vn_gong"] else 17.6))*width
 var stride:=1.2 if id=="vn_gong" else .8 if profile else 1.
 for i in [0,1]:
  var far:bool=i==0
  var side:=far_side if far else near_side
  var x:=(-4.2 if far else 4.2)*width+yaw*.3
  var step:=walk*(1. if far else -1.)*stride
  var lift:=maxf(0.,step)*2.1
  var depth:=(-1.5 if far else .9) if profile or diag else 0.
  var hip:=Vector2(x*flip,-12.5-dy+depth)
  var foot:=Vector2(x*flip,-1.7+depth)+Vector2(d.x*3.1*step,d.y*2.7*step-lift)
  var knee:=hip.lerp(foot,.54)+Vector2(d.x*step*.75,-lift*.18)
  _part(n,id,variant,view,"trouser","thigh_"+side,hip.lerp(knee,.5),Vector2(7.7*width,8.5),(knee-hip).angle()-PI*.5,flip,far)
  _part(n,id,variant,view,"trouser","shin_"+side,knee.lerp(foot,.47),Vector2(7.2*width,7.7),(foot-knee).angle()-PI*.5,flip,far)
  _part(n,id,variant,view,"boot","foot_"+side,foot,Vector2(8.5 if profile else 7.8,5.6),.08*flip*step,flip,far)
 var far_x:=(-7.0*width+yaw*.2)*flip;var near_x:=(7.1*width+yaw*.2)*flip
 var arm_lift:=sin(reload*9.)*2. if reload>0. else absf(walk)*.5
 if role_active:arm_lift+=2.2
 var arm_w:=9. if id=="vn_thunder" else 7.7
 _part(n,id,variant,view,"upper","upper_arm_"+far_side,Vector2(far_x,-20.-dy),Vector2(arm_w,9.5),-.18*flip,flip,true)
 _part(n,id,variant,view,"fore","forearm_"+far_side,Vector2(far_x+2.7*flip,-15.5-dy-arm_lift),Vector2(7.2,8.5),-.68*flip,flip,true)
 _part(n,id,variant,view,"torso","torso",Vector2(yaw*.3*flip,-19.5-dy),Vector2(torso_w,14.4),0.,flip)
 var head_w:=24.7 if id=="vn_weaver" else 21.3
 _part(n,id,variant,view,"head","head",Vector2(yaw*.5*flip,-33.5-dy),Vector2(head_w,21.1),-.05*flip*attack,flip)
 _part(n,id,variant,view,"upper","upper_arm_"+near_side,Vector2(near_x,-19.4-dy),Vector2(arm_w,9.5),.17*flip,flip)
 if not back or id in ["vn_magpie","vn_weaver"]:
  var prop_pos:=Vector2((5.5+yaw*.4+attack)*flip,-17.5-dy-arm_lift)
  var prop_size:=Vector2(16.5,12.) if id in ["vn_weaver","vn_magpie","vn_elder"] else (Vector2(20.,15.) if id=="vn_gong" else Vector2(18.,9.))
  _part(n,id,variant,view,"equipment","equipment",prop_pos,prop_size,-.15*flip,flip)
 _part(n,id,variant,view,"fore","forearm_"+near_side,Vector2((5.6+yaw*.3+attack)*flip,-15.-dy-arm_lift+walk*.35),Vector2(7.1,8.),.68*flip,flip)
 if not n.has_method("present_part"):n.draw_set_transform(Vector2.ZERO)
