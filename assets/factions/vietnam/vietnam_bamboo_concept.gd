extends RefCounted
## QA-only A/B concept for Bamboo. Original SVG geometry; historical clothing
## references: Smithsonian NMAH 1272957 and AWM C389527, C389528, C114714.
## Not a unit capability, identity type or combat data.
static var _cache:Dictionary={}
const INK="#11110e"
static func p(d:String,c:String)->String:return '<path d="'+d+'" fill="'+c+'"/>'
static func f(d:String,c:String)->String:return '<path d="'+d+'" fill="'+c+'" stroke="none"/>'
static func l(d:String,c:String=INK,w:float=1.5)->String:return '<path d="'+d+'" fill="none" stroke="'+c+'" stroke-width="'+str(w)+'"/>'
static func _head(view:String)->String:
 var back:=view.begins_with("back")
 var straight:=view in ["front","back"]
 var side:=view=="side"
 var hair:="#332b24"
 var out:=""
 if straight:
  out=p("M3 9L9 3H23L29 9V25L24 30H8L3 25Z",hair if back else "#efb98b")
  if not back:
   out+=f("M5 10H8V25L11 28H8L5 24Z","#c89069")+f("M10 17H13V24H10Z M21 17H24V24H21Z",INK)
   out+=p("M3 9L9 3H23L29 9V14L24 11L20 13L16 10L11 15L7 12L3 15Z",hair)
  else:out+=f("M5 23L10 25L24 24L27 23V26L23 28H9L5 25Z","#aa7b58")
  out+=f("M7 8L10 4H23L26 8L16 10Z","#69533e")
 else:
  var x:=20 if side else (10 if not back else 19)
  out=p("M2 9L16 2L30 8V24L%d 31L2 24Z"%x,hair if back else "#f0b887")
  out+=f("M3 10L%d 14V29L3 23Z"%x,"#2b261f" if back else "#c88e64")
  if not back:
   if side:out+=f("M24 16L27 15V22L24 24Z",INK)
   else:out+=f("M24 16L27 15V22L24 23Z M14 20L17 19V26L14 27Z",INK)
   out+=p("M2 9L16 2L30 8V12L26 10L22 12L17 10L12 12L8 16L2 13Z",hair)
  out+=f("M4 9L16 4L27 8L15 10Z","#66503a")
 return out
static func _hat(concept:String,view:String)->String:
 var front:=view in ["front","back"]
 var back:=view.begins_with("back")
 var s:=""
 if concept=="A":
  # Broad, unmistakably conical straw nón lá. Brim is a true separate
  # projected art layer and extends far on BOTH sides of the head.
  if front:
   s=p("M1 22L10 13L16 2L22 13L31 22L30 26L23 29H8L2 26Z","#756238")
   s+=f("M2 22L10 13L16 3L15 23L7 25Z","#d7bd77")
   s+=f("M16 3L23 13L30 22L23 25L15 23Z","#a5894d")
   s+=f("M2 23L7 25L15 26L23 25L30 22L30 25L23 28H8L2 25Z","#9e8248")
   s+=l("M6 22L12 12 M18 9L25 22","#f3dfaa",1.3)
  else:
   s=p("M1 20L10 11L16 1L23 11L31 19L31 23L22 29L8 26L1 23Z","#76633a")
   s+=f("M2 20L10 11L16 2L14 22L7 24Z","#e0ca8d")+f("M16 2L23 11L30 19L21 25L14 22Z","#a68c51")
   s+=f("M2 21L8 24L21 27L30 20L30 23L22 28L8 25L2 23Z","#a68a4d")
   s+=l("M5 20L11 12 M20 9L26 19","#ebd5a0",1.4)
  if back:s+=l("M9 22L15 8","#685735",1.0)
 else:
  # Deep downturned tropical cloth-covered sun helmet (not a steel
  # helmet). Original graphic emblem; no real-world insignia.
  if front:
   s=p("M1 20L5 16L7 7L13 2H21L25 6L27 15L31 19L30 24L24 27L8 27L1 24Z","#5d6847")
   s+=f("M8 7L13 3H21L25 7L22 12H10Z","#a7ad80")
   s+=f("M2 19L8 16L10 13H23L26 16L30 19L26 23L9 24Z","#818e61")
   s+=f("M2 21L9 24H24L30 21V24L24 26L9 26L2 24Z","#59664b")
   if not back:s+='<circle cx="17" cy="12" r="2.1" fill="#c6bc83" stroke="#43513c" stroke-width="1"/>'
  else:
   s=p("M1 19L5 14L7 6L14 2L22 3L26 7L28 15L31 18L30 23L20 27L7 26L1 23Z","#5f6947")
   s+=f("M8 6L14 3L22 4L26 8L18 13L9 11Z","#a6ac80")
   s+=f("M2 19L7 15L9 12L15 14L26 9L28 17L30 19L20 24L7 23Z","#89966b")
   s+=f("M2 21L7 24L20 25L30 20V23L20 26L7 25L2 23Z","#536343")
   if not back:s+='<ellipse cx="22" cy="12" rx="1.8" ry="2.2" fill="#c6bc83" stroke="#43513c" stroke-width="1"/>'
  s+=l("M7 16L15 18L25 15","#c0c5a1",1.25)
 return s
static func _shirt(concept:String,view:String)->String:
 var back:=view.begins_with("back")
 var front:=view in ["front","back"]
 var base:="#363931" if concept=="A" else "#aa9a73"
 var light:="#686a54" if concept=="A" else "#dac9a0"
 var shade:="#222720" if concept=="A" else "#72694d"
 var out:=""
 if front:
  out=p("M3 7L8 2H24L29 7L27 18L31 27L24 30L16 28L8 31L1 27L4 18Z",base)
  out+=f("M4 7L8 3H24L28 7L22 10H10Z",light)
  out+=f("M5 10L8 12L7 26L3 27L5 18Z",shade)+f("M23 18L28 20V26L24 28L21 27Z",shade)
  if not back:out+=l("M16 8V26",INK,1.3)+f("M15 14H17V16H15Z M15 22H17V24H15Z","#e0cc9e")
 else:
  out=p("M2 6L14 1L29 6L27 17L31 25L24 29L13 31L2 26L5 17Z",base)
  out+=f("M3 7L13 12V29L3 25L6 17Z",shade)+f("M3 6L14 2L28 6L13 10Z",light)
  if not back:out+=l("M22 9L21 28",INK,1.2)+f("M20 14L23 13V15L20 16Z M20 22L22 21V23L20 24Z","#e0cc9e")
 if not back:
  if concept=="B":
   out+=p("M5 12L11 12V19L5 18Z","#897c5a")+f("M6 13H10V15H6Z","#d4c396")
   out+=p("M24 12L28 11V17L24 19Z","#897c5a")
  else:out+=p("M22 14L28 12L27 18L22 20Z","#47493a")
 # Slender sling remains part of shirt not a combat rig; cloth tail and
 # bag are independent decoration and can be seen around the held prop.
 out+=p("M6 4L10 4L28 24L25 27L3 9Z","#8d7952" if concept=="A" else "#726349")
 return out
static func _scarf(concept:String,view:String)->String:
 var fill:="#d7ccae" if concept=="A" else "#b8b9ac"
 var dark:="#41453b" if concept=="A" else "#52574e"
 var back:=view.begins_with("back")
 var s:=p("M5 3L12 8L22 6L27 3L29 8L21 12L12 13L5 10Z",fill)
 # Checks are bold, few and flat, not a microtexture. Long angular
 # tail stays on LEFT/SIDE above the satchel and away from the held object.
 s+=p("M6 8L13 12L10 20L8 31L1 26L4 17Z" if not back else "M10 10L17 11L17 19L12 31L6 26L9 20Z",fill)
 s+=f("M8 6L11 8L10 11L7 9Z M15 9L18 8L19 11L16 12Z M23 6L26 5L27 8L24 9Z",dark)
 if back:s+=f("M11 12L15 13L14 17L10 16Z M13 19L17 20L15 24L11 23Z M8 24L12 25L10 29L7 27Z",dark)
 else:s+=f("M7 11L11 13L9 17L5 15Z M6 18L10 20L8 24L4 22Z M2 23L6 25L4 28L2 26Z",dark)
 s+=l("M7 27L10 28","#ece0bc",1.15)
 return s
static func _bag(concept:String,view:String)->String:
 var light:="#c1a477" if concept=="A" else "#c4b38a"
 var mid:="#91764c" if concept=="A" else "#837b5c"
 return p("M4 9L10 4L23 6L29 12L28 22L21 28L8 30L3 23Z",mid)+f("M5 10L10 6L23 8L27 12L19 17L8 15Z",light)+f("M4 17L9 21L9 28L4 23Z","#5a4b33")+l("M7 10L12 12L22 10","#e0ca98",1.5)+l("M9 17L18 19L25 15","#52452f",1.4)
static func _limb(part:String,key:String,concept:String,far:bool,habitat:int)->String:
 var dark:="#272a24" if concept=="A" else "#6c6148"
 var cloth:="#393b32" if concept=="A" else "#a59772"
 var light:="#686a50" if concept=="A" else "#d7c49b"
 var skin:="#efb888" if not far else "#c18a61"
 var pants:="#424238" if concept=="A" else "#626449"
 var pants_dark:="#2b3026" if concept=="A" else "#3d4533"
 var pants_light:="#797362" if concept=="A" else "#939474"
 match part:
  "upper":
   if concept=="A":
    return p("M3 5L15 1L28 5L28 18L16 23L4 19Z",cloth)+f("M4 5L15 2L27 5L16 10Z",light)+f("M4 7L16 11V21L5 18Z",dark)+p("M4 19L16 23L28 18V25L16 31L4 26Z",skin)
   return p("M3 5L15 1L28 5L28 24L16 30L4 25Z",cloth)+f("M4 5L15 2L27 5L16 10Z",light)+f("M4 7L16 11V28L5 24Z",dark)
  "fore":
   if concept=="A":return p("M7 3L17 1L26 5V24L21 31L13 30L6 24Z",skin)+f("M7 5L17 9V28L13 27L7 23Z","#ba805b")
   return p("M4 3L16 1L28 5L27 18L16 23L5 19Z",cloth)+f("M5 3L16 2L27 5L16 10Z",light)+f("M5 5L16 10V21L6 18Z",dark)+p("M5 19L16 23L27 18V26L22 31L13 30L5 27Z",skin)
  "trouser":
   if key.begins_with("shin") and concept=="A":
    # cropped broad cloth cuff; clearly exposed calf, not an unexplained cut/error
    return p("M6 2L25 3L24 25L17 31L9 28Z",skin)+f("M7 4L15 7L14 28L9 27Z","#bb825c")+p("M2 4L16 1L30 4L29 13L16 18L2 14Z",pants)+f("M3 4L16 2L29 4L16 9Z",pants_light)+f("M3 6L16 10V16L3 13Z",pants_dark)
   return p("M1 5L15 1L31 5L29 27L15 31L1 27Z",pants)+f("M3 5L15 2L29 5L15 10Z",pants_light)+f("M3 7L15 11L14 29L3 26Z",pants_dark)+f("M24 12L25 22L17 28L18 22Z",pants_dark)
  "boot":
   return p("M2 6L17 2L28 7L30 22L18 29L2 25Z","#312d25")+f("M4 7L17 4L26 8L18 15L4 12Z",skin)+p("M3 12L17 16L27 10L28 15L18 20L3 17Z","#554a38")+f("M4 19L17 23L27 17V21L17 25L4 23Z",skin)+f("M3 23L17 27L29 21V25L17 29L3 26Z","#161b15")
 return ""
static func texture(concept:String,view:String,part:String,key:String,habitat:int,far:bool=false)->Texture2D:
 var k:="%s:%s:%s:%s:%s:%s"%[concept,view,part,key,habitat,far]
 if _cache.has(k):return _cache[k]
 var body:=""
 match part:
  "head":body=_head(view)
  "hat":body=_hat(concept,view)
  "scarf":body=_scarf(concept,view)
  "torso":body=_shirt(concept,view)
  "role_outer":body=_bag(concept,view)
  "upper","fore","trouser","boot":body=_limb(part,key,concept,far,habitat)
  _:return null
 if body.is_empty():return null
 var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g stroke="'+INK+'" stroke-width="'+("1.45" if part=="hat" or part=="scarf" else "2.25")+'" stroke-linecap="round" stroke-linejoin="round">'+body+'</g></svg>'
 var img:=Image.new()
 if img.load_svg_from_string(svg,3.)!=OK:return null
 var tex:=ImageTexture.create_from_image(img);_cache[k]=tex
 return tex
