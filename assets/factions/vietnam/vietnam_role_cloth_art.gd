extends RefCounted
## Six independent cloth silhouettes, following owner-approved Bamboo A.
## Original shapes, clothing-era reference only. No combat or identity data.
static var _cache:Dictionary={}
const INK="#11110e"
const COLORS={
 "vn_shadow":["#303332","#5c6860","#252a27","#4c5549","#d0c7a6","#535a4e"],
 "vn_weaver":["#846b46","#bda678","#59492e","#705d3c","#e7d4a3","#a48b56"],
 "vn_magpie":["#6b7654","#a8b084","#435139","#576744","#c2c8a4","#788b61"],
 "vn_thunder":["#556044","#909972","#343d2c","#606e4a","#bebc99","#a0a785"],
 "vn_gong":["#644434","#99704f","#392b24","#80472f","#d1a888","#a8724d"],
 "vn_elder":["#93805d","#cbb68b","#665842","#6d654b","#ead7ad","#b5a278"]
}
const PANTS={
 "vn_shadow":["#3b423e","#677167","#282f2b"],
 "vn_weaver":["#504a37","#837359","#363527"],
 "vn_magpie":["#535e45","#85906d","#364331"],
 "vn_thunder":["#525b43","#858e6a","#333c2d"],
 "vn_gong":["#403e33","#706956","#2b2b22"],
 "vn_elder":["#6a6249","#a39472","#494333"]
}
static func p(d:String,c:String)->String:return '<path d="'+d+'" fill="'+c+'"/>'
static func f(d:String,c:String)->String:return '<path d="'+d+'" fill="'+c+'" stroke="none"/>'
static func l(d:String,c:String=INK,w:float=1.5)->String:return '<path d="'+d+'" fill="none" stroke="'+c+'" stroke-width="'+str(w)+'"/>'
static func _head(id:String,view:String,c:Array)->String:
 var back:=view.begins_with("back");var straight:=view in ["front","back"];var side:=view=="side"
 var elderly:=id=="vn_elder";var hair:="#554f43" if elderly else ("#453629" if id=="vn_gong" else "#302b24")
 var skin:="#dfb083" if elderly else "#efba89"
 var shade:="#c18d65" if elderly else "#cd9368"
 var out:=""
 if straight:
  out=p("M3 9L9 3H23L29 9V25L24 30H8L3 25Z",hair if back else skin)
  if not back:out+=f("M5 10H8V25L11 28H8L5 24Z",shade)+f("M9 17H12V24H9Z M21 17H24V24H21Z",INK)
  else:out+=f("M5 23H10L24 25 27 23V26L23 28H9L5 25Z","#aa7b58")
 else:
  var x:=20 if side else (10 if not back else 19)
  out=p("M2 9L16 2L30 8V24L%d 31L2 24Z"%x,hair if back else skin)
  out+=f("M3 10L%d 14V29L3 23Z"%x,"#302922" if back else shade)
  if not back:
   if side:out+=f("M23 16L26 15V22L23 24Z",INK)
   else:out+=f("M24 16L27 15V22L24 24Z M14 20L17 19V26L14 27Z",INK)
   out+=f("M4 17L7 18V23L4 22Z","#ba805b")
 # Hair silhouettes are distinct by actual hairstyle, never exaggerated eyes.
 match id:
  "vn_shadow":
   out+=p("M2 9L7 4L12 2L23 4L29 8L30 13L26 10L21 14L18 10L13 13L9 18L6 13L2 15Z",hair)
   out+=f("M4 9L11 4L23 5L17 9Z","#625845")+l("M5 11L9 8 M6 13L10 11","#7a6950",1.3)
  "vn_gong":
   # Shorter swept crop and conspicuous folded rust scarf at the crown.
   # The cloth edge stays above the eyes; the small knot is at the side/back.
   out+=p("M2 9L7 4L17 2L25 4L29 8L30 12L27 14L23 10L18 13L12 10L8 16L3 13Z",hair)
   out+=f("M4 8L9 5L17 3L25 6L18 9Z","#876244")
   if straight:
    out+=p("M2 10L9 12H23L30 9L30 13L23 15H9L2 14Z","#a75c3d")
    out+=f("M3 11L9 13H23L29 11V12L23 14H9Z","#d09768")
   else:
    out+=p("M2 10L13 13L29 9V13L13 16L2 14Z","#a75c3d")
    out+=f("M3 11L13 14L28 10V12L13 15L3 13Z","#d09768")
   out+=p("M2 12L7 14L9 18L6 19L6 25L2 22L3 18L1 16Z","#904b32")
   out+=f("M3 15L6 16L6 20L3 19Z","#c78659")
  "vn_elder":
   out+=p("M2 9L8 3L17 2L28 7L29 13L25 11L21 13L17 10L12 13L8 16L3 14Z",hair)
   out+=f("M5 9L9 5L18 4L25 8L15 10Z","#928676")
   if not back:out+=f("M18 25L21 23 23 24 22 26 19 27Z","#766050")
   # Asymmetric folded cloth is a high crown band and not a face mask.
   out+=p("M2 9L8 4L16 2L27 5L30 10L28 13L15 15L3 12Z","#6b5c42")
   out+=f("M4 8L9 5L16 3L27 6L28 9L15 12Z","#bca67a")+p("M3 12L7 14L8 20L4 18L1 15Z","#8b7b52")
  _:
   if straight:out+=p("M3 9L9 3H23L29 9V13L24 11L20 13L16 10L11 15L7 12L3 14Z",hair)+f("M7 8L10 4H23L26 8L16 10Z","#66503a")
   else:out+=p("M2 9L16 2L30 8V12L26 10L22 12L17 10L12 12L8 16L2 13Z",hair)+f("M4 9L16 4L27 8L15 10Z","#66503a")
 return out
static func _hat(id:String,view:String)->String:
 var front:=view in ["front","back"];var back:=view.begins_with("back")
 var out:=""
 match id:
  "vn_weaver":
   # Low woven basket-crown / level sun brim, deliberately NOT nón lá.
   # Broad horizontal silhouette and flat-topped rounded facets distinguish
   # it from the tall triangular approved Bamboo hat in a 45px actor.
   if front:
    out=p("M1 17L4 13L7 5L11 2H23L27 5L29 13L31 17L30 22L23 25H8L1 22Z","#76623e")
    out+=f("M7 6L11 3H23L26 6L24 9H10Z","#d4ba7e")+f("M7 7L10 10H24L27 7L28 14L23 17H9L5 14Z","#a58a56")
    out+=p("M1 17L8 15H24L31 17L30 21L23 24H8L1 21Z","#b59b64")
    out+=f("M3 18L9 17H23L29 18L23 21H8Z","#e2ce94")
    out+=l("M10 10L10 15 M17 10V15 M23 10L24 15","#e1cc94",1.3)+l("M5 19H26","#7a653e",1.0)
   else:
    out=p("M1 16L5 12L8 5L14 2L24 3L28 7L29 12L31 16L31 21L21 26L8 24L1 21Z","#75623e")
    out+=f("M8 5L14 3L24 4L27 7L18 11L8 9Z","#dac48c")+f("M8 8L18 12L27 8L29 14L19 19L6 15Z","#ae915b")
    out+=p("M1 16L7 14L19 17L28 13L31 16L30 21L21 25L8 23L1 20Z","#b69c67")
    out+=f("M3 16L8 16L19 19L28 15L29 17L20 22L8 21Z","#e2ce94")
    out+=l("M10 9L10 15 M16 12L16 17 M23 10L24 15","#dfcb94",1.25)+l("M5 19L20 22L27 18","#78643e",1.0)
  "vn_magpie":
   # Soft folded brim floppy on one side, visibly textile not a rigid cap.
   if front:
    out=p("M1 19L5 15L8 7L14 4L23 4L26 9L25 15L31 17L30 23L20 26L9 24L1 23Z","#556744")
    out+=f("M8 8L14 5H23L25 9L21 13L9 12Z","#a6b084")+f("M2 19L9 17L25 15L30 17L27 21L19 24L9 22Z","#80925e")
   else:
    out=p("M1 18L6 13L9 6L16 3L25 6L27 10L27 15L31 17L30 22L19 27L7 24L1 22Z","#526545")
    out+=f("M10 6L16 4L25 7L26 10L17 13L9 11Z","#a9b48a")+f("M2 18L7 14L17 15L27 13L30 17L28 21L19 25L7 23Z","#809265")
   out+=l("M8 16L17 18L25 15","#c2cca2",1.4)
  "vn_thunder":
   # Dark woven field shade, squat angular cone, no helmet or badge.
   # The taller, wide straw A and pale low Weaver shade stay distinct.
   if front:
    out=p("M1 21L6 15L13 5L18 3L24 9L31 20L30 25L22 28L8 27L1 24Z","#414b35")
    out+=f("M2 21L7 15L13 6L18 4L15 22L7 24Z","#8d8961")+f("M18 4L24 10L30 20L22 24L15 22Z","#655c3e")
    out+=f("M2 22L8 25L22 26L30 21L29 24L22 27L8 26L2 24Z","#535638")
   else:
    out=p("M1 20L7 13L15 4L19 3L26 11L31 19L31 23L21 28L8 25L1 23Z","#465138")
    out+=f("M2 20L8 13L15 5L19 4L16 22L7 24Z","#92916a")+f("M19 4L26 11L30 19L21 25L16 22Z","#6d6947")
    out+=f("M2 21L8 24L21 27L30 20L30 23L21 27L8 25L2 23Z","#535b3d")
   out+=l("M6 20L13 11 M20 9L25 20","#c4b789",1.3)+l("M8 23L17 25L25 22","#767451",1.1)
 return out
static func _scarf(id:String,view:String,c:Array)->String:
 var back:=view.begins_with("back");var fill:String=c[4];var dark:String=c[3]
 var out:=""
 match id:
  "vn_shadow":
   out=p("M5 3L13 7L27 4L28 8L18 12L7 9Z","#b4b6a0")+p("M7 8L13 11L10 22L6 26L3 20Z","#a9ac94")
   out+=f("M8 6L11 7L10 10L7 8Z M17 9L20 8L21 10L18 11Z M6 14L10 15L9 18L5 17Z","#5a6355")
  "vn_weaver":
   out=p("M4 3L13 8L23 6L28 3L29 9L20 13L9 11L4 8Z","#d7c6a0")+p("M7 9L13 13L10 26L4 29L2 23Z","#bdac83")
   out+=f("M7 6L10 8L9 11L6 9Z M16 9L19 8L20 11L17 12Z M6 15L10 16L9 19L5 18Z M4 22L8 23L7 26L3 25Z","#8a7350")
  "vn_magpie":
   out=p("M5 3L12 7L22 5L28 3L29 8L20 13L9 11L5 8Z","#a4ad7e")+p("M9 10L15 12L13 19L8 23L5 18Z","#75875c")
   out+=l("M8 6L14 9L24 6","#d1d8ae",1.3)
  "vn_thunder":
   out=p("M6 3L13 7L22 5L27 3L29 7L21 12L11 11L6 8Z","#8c9270")
   out+=f("M8 5L13 8L21 7L25 5L23 8L13 10Z","#c0c5a0")
  "vn_gong":
   out=p("M4 3L13 8L23 6L28 3L29 9L20 13L9 11L4 8Z","#b47750")
   out+=p("M7 9L13 12L11 20L7 31L1 26L4 17Z" if not back else "M10 10L17 11L17 19L12 31L6 26L9 20Z","#98603f")
   out+=f("M7 6L10 8L9 11L6 9Z M16 9L19 8L20 11L17 12Z M7 14L11 16L9 19L5 17Z M4 22L8 23L7 26L3 25Z","#552f25")
  "vn_elder":
   out=p("M4 3L13 8L23 6L28 3L29 9L20 13L9 11L4 8Z","#dfd0a8")
   out+=p("M7 9L13 12L12 22L7 30L2 25L4 17Z","#b6a477")
   out+=l("M6 15L10 17 M4 23L8 25","#e5d6ad",1.4)
 return out
static func _weaver_shirt(view:String,habitat:int)->String:
 var back:=view.begins_with("back");var front:=view in ["front","back"]
 # Wide pale loose overshirt with visible split hem, independent of A's
 # charcoal short cotton shirt. Frayed edge is a broad native polygon.
 var out:=""
 if front:
  out=p("M2 6L8 2H23L30 6L28 16L31 27L24 31L17 27L12 31L3 28L4 17Z","#a0885d")
  out+=f("M3 7L8 3H23L29 7L23 10H10Z","#d6bd8b")+f("M3 9L9 12L7 27L3 26L5 18Z","#6d583a")
  out+=p("M8 22L17 24L26 21L27 26L22 30L16 27L11 30L7 27Z","#5c4c34")
  if not back:out+=l("M16 8V23","#4b3b29",1.35)+p("M20 13L27 13L26 19L20 20Z","#b69c6d")
 else:
  out=p("M2 6L14 1L30 6L27 17L31 25L25 30L17 28L12 31L2 26L5 17Z","#a0885d")
  out+=f("M3 7L13 12V29L3 25L6 17Z","#6d583a")+f("M3 6L14 2L29 6L13 10Z","#d6bd8b")
  out+=p("M13 24L26 19L29 22L25 29L17 27L12 30Z","#5c4c34")
  if not back:out+=l("M22 9L21 24","#4b3b29",1.35)+p("M24 13L28 12L27 18L24 19Z","#b69c6d")
 # A long woven sling for the separate basket, not a modern vest.
 out+=p("M5 6L9 5L28 24L24 28L2 11Z","#79603c")+l("M7 8L24 25","#bc9b66",1.25)
 if habitat==1:out+=f("M4 18L8 20L7 25L4 24Z","#c3a876")
 if habitat==2:out+=f("M3 7L9 5L12 10L8 15L3 12Z","#778160")
 if habitat==3:out+=f("M3 10L10 8L11 14L5 15Z","#927756")
 return out
static func _gong_shirt(view:String,habitat:int)->String:
 var back:=view.begins_with("back");var front:=view in ["front","back"]
 # Short warm-brown folded tunic; high waist and dark trousers visible.
 # Different hem and neck treatment from the Shadow's long blue-black shirt.
 var out:=""
 if front:
  out=p("M3 6L9 2H23L29 6L27 15L28 22L22 26H10L3 23L5 15Z","#674837")
  out+=f("M4 6L9 3H23L28 6L21 10H11Z","#a47a54")+f("M4 9L10 12L8 22L4 22Z","#3f2d25")
  out+=p("M4 21H27L27 25L21 28H10L4 25Z","#b89761")
  if not back:out+=p("M8 5L14 9L23 6L22 10L14 13L8 9Z","#c49c69")
 else:
  out=p("M2 6L14 2L29 6L27 15L29 22L23 26L12 28L2 23L4 15Z","#674837")
  out+=f("M3 7L13 11V26L3 22L5 15Z","#3f2d25")+f("M3 6L14 3L28 6L13 10Z","#a47a54")
  out+=p("M3 21L13 24L28 20V23L23 27L12 29L3 25Z","#b89761")
  if not back:out+=p("M13 6L21 9L27 6L24 11L19 12L14 9Z","#c49c69")
 if not back:
  out+=l("M16 10V21" if front else "M22 11L21 21","#493226",1.3)
  out+=f("M15 15H17V17H15Z" if front else "M20 16L23 15V17L20 18Z","#d7bd85")
 else:out+=p("M5 6L10 5L25 21L22 25L3 10Z","#925f3e")
 if habitat==1:out+=f("M4 17L8 18L7 21L4 20Z","#bba06d")
 if habitat==2:out+=f("M3 7L9 5L11 10L7 13L3 11Z","#737a59")
 if habitat==3:out+=f("M4 9L10 7V14L5 15Z","#937452")
 return out
static func _torso(id:String,view:String,c:Array,habitat:int)->String:
 if id=="vn_weaver":return _weaver_shirt(view,habitat)
 if id=="vn_gong":return _gong_shirt(view,habitat)
 var back:=view.begins_with("back");var front:=view in ["front","back"]
 var base:String=c[0];var light:String=c[1];var shade:String=c[2]
 var long:=id=="vn_elder";var loose:=id in ["vn_weaver","vn_gong","vn_elder"]
 var out:=""
 if front:
  out=p("M3 6L9 1H23L29 6L27 17L31 27L23 30L16 28L8 31L1 27L4 17Z" if loose else "M3 7L8 2H24L29 7L27 18L29 26L23 29H9L3 27L5 17Z",base)
  out+=f("M4 7L8 3H24L28 7L22 10H10Z",light)+f("M5 10L8 12L7 26L3 27L5 18Z",shade)+f("M23 18L28 20V26L24 28L21 27Z",shade)
 else:
  out=p("M2 6L14 1L29 6L27 17L31 25L24 29L13 31L2 26L5 17Z" if loose else "M3 6L14 1L29 6L27 17L29 24L13 30L3 25L5 16Z",base)
  out+=f("M3 7L13 12V29L3 25L6 17Z",shade)+f("M3 6L14 2L28 6L13 10Z",light)
 if not back:
  if id in ["vn_shadow","vn_gong","vn_elder"]:
   out+=l("M16 8V26" if front else "M22 9L21 28",INK,1.3)
   out+=f("M15 14H17V16H15Z M15 22H17V24H15Z" if front else "M20 14L23 13V15L20 16Z M20 22L22 21V23L20 24Z","#d2c39d")
   if id=="vn_elder":out+=p("M22 14L28 12L27 21L22 22Z","#71674e")
  elif id=="vn_weaver":
   out+=p("M5 6L9 5L28 24L24 28L2 11Z","#765d3a")+l("M5 19L10 22 M20 16L25 23",shade,1.4)
  elif id=="vn_magpie":
   out+=p("M6 5L10 4L24 25L21 27L4 9Z","#827453")+p("M20 13L27 12L26 21L20 22Z","#526346")+f("M21 14L26 13V16L21 17Z","#aeb78c")
  else:
   out+=p("M8 5L16 11L24 5L23 10L16 14L10 10Z",shade)+l("M16 13V26",INK,1.35)
   out+=p("M5 13L13 14V22L5 20Z M19 13L27 12V21L19 22Z",shade)+f("M6 14L12 15V17L6 16Z M20 14L26 13V16L20 17Z",light)
 else:
  if id in ["vn_weaver","vn_magpie","vn_shadow","vn_gong"]:out+=p("M5 6L9 5L28 24L24 28L2 11Z","#827453")
  else:out+=f("M6 11L12 15L10 22L5 16Z M23 15L28 12L26 22L23 25Z",shade)
 if habitat==1:out+=f("M3 19L8 21L7 28L3 27Z M26 19L29 23L26 27L23 28Z","#9a8255")
 if habitat==2:out+=f("M3 8L9 5L12 9L8 14L3 12Z M24 6L29 8L30 15L25 14Z","#68795b")
 if habitat==3:out+=f("M3 11L10 8L11 14L5 16Z M23 9L28 8V16L24 18Z","#927756")
 return out
static func _limb(part:String,key:String,id:String,c:Array,habitat:int,far:bool)->String:
 var rolled:=id in ["vn_shadow","vn_gong","vn_weaver"]
 var skin:="#efb888" if not far else "#c28d62"
 var base:String=c[2] if far else c[0];var light:String=c[0] if far else c[1];var dark:String=c[2]
 var pants:Array=PANTS[id]
 match part:
  "upper":
   var s:=p("M3 5L15 1L28 5L28 18L16 23L4 19Z" if rolled else "M3 5L15 1L28 5L28 24L16 30L4 25Z",base)
   s+=f("M4 5L15 2L27 5L16 10Z",light)+f("M4 7L16 11V21L5 18Z",dark)
   if rolled or habitat==1:s+=p("M4 19L16 23L28 18V25L16 31L4 26Z",skin)
   return s
  "fore":
   if rolled:return p("M7 3L17 1L26 5V24L21 31L13 30L6 24Z",skin)+f("M7 5L17 9V28L13 27L7 23Z","#bb825d")
   return p("M4 3L16 1L28 5L27 18L16 23L5 19Z",base)+f("M5 3L16 2L27 5L16 10Z",light)+f("M5 5L16 10V21L6 18Z",dark)+p("M5 19L16 23L27 18V26L22 31L13 30L5 27Z",skin)
  "trouser":
   var cut:=id in ["vn_shadow","vn_weaver","vn_gong"] and key.begins_with("shin")
   if cut:
    return p("M6 2L25 3L24 25L17 31L9 28Z",skin)+f("M7 4L15 7L14 28L9 27Z","#bb825c")+p("M2 4L16 1L30 4L29 13L16 18L2 14Z",pants[0])+f("M3 4L16 2L29 4L16 9Z",pants[1])+f("M3 6L16 10V16L3 13Z",pants[2])
   var out:=p("M1 5L15 1L31 5L29 27L15 31L1 27Z",pants[0])+f("M3 5L15 2L29 5L15 10Z",pants[1])+f("M3 7L15 11L14 29L3 26Z",pants[2])+f("M24 12L25 22L17 28L18 22Z",pants[2])
   if habitat==1:out+=f("M3 24L15 27L28 24V27L16 30L3 27Z","#99845c")
   elif habitat==2:out+=f("M3 24L16 27L28 22V27L16 30L3 27Z","#485943")
   elif habitat==3:out+=f("M5 12L12 14L10 22L5 19Z","#8a7355")
   return out
  "boot":
   if id=="vn_thunder":return p("M2 5L17 2L28 7L30 23L17 30L2 26Z","#33352d")+f("M3 5L17 3L27 7L17 13Z","#7d795c")+f("M3 7L17 13V28L3 25Z","#292c25")+f("M3 24L17 27L29 21V25L17 29L3 26Z","#1d201b")
   return p("M2 6L17 2L28 7L30 22L18 29L2 25Z","#312d25")+f("M4 7L17 4L26 8L18 15L4 12Z",skin)+p("M3 12L17 16L27 10L28 15L18 20L3 17Z","#554a38")+f("M4 19L17 23L27 17V21L17 25L4 23Z",skin)+f("M3 23L17 27L29 21V25L17 29L3 26Z","#161b15")
 return ""
static func _outer(id:String,c:Array)->String:
 match id:
  "vn_shadow":
   return p("M5 7L17 4L26 9L29 15L25 27L14 29L5 24L2 15Z","#534c36")+f("M6 8L17 6L25 10L27 15L15 18L5 15Z","#8c7855")+f("M6 17L14 21L14 28L6 24Z","#39392a")+l("M12 14L16 12L21 14","#b3a477",1.25)
  "vn_weaver":
   # Large rounded woven basket with a rolled cloth at the mouth.
   # Bold broad weave bands read in the actual game, not tiny hatch noise.
   return p("M4 8L10 3L23 3L28 8L29 22L25 29L9 31L3 24Z","#82653d")+p("M3 8L10 3L23 3L29 8L24 13L9 14Z","#d1b680")+f("M4 10L9 15V29L4 23Z","#54432a")+f("M9 15L28 10L28 21L24 28L9 29Z","#ac8850")+p("M6 17L11 20L27 15V18L11 24L6 21Z","#d0ad6d")+p("M7 24L12 26L26 21L25 24L12 29L7 27Z","#d0ad6d")+l("M13 15V27 M22 13L21 24","#6c5232",1.35)+p("M5 7L9 2L23 1L29 4L27 9L11 11Z","#cfc3a2")+f("M7 6L10 3L23 2L27 4L22 7L10 9Z","#f0dfb8")+p("M19 3L23 2L25 7L21 8Z","#8b7854")
  "vn_magpie":
   return p("M7 5L18 2L26 5L29 11L29 24L23 29L13 31L4 27L2 18L4 10Z","#536347")+f("M5 10L8 6L18 4L26 7L27 11L17 15L7 14Z","#a0a77c")+f("M4 16L10 19L12 29L5 26Z","#354336")+l("M13 17L18 20L25 17","#87946c",1.5)+f("M19 21L25 19L24 24L19 26Z","#aea77d")
  "vn_gong":
   return p("M4 9L13 4L24 7L29 13L25 26L17 29L6 25L2 17Z","#77553a")+f("M5 10L13 6L24 8L27 13L18 17L7 15Z","#ba9666")+f("M4 17L10 20L10 26L4 23Z","#523b2b")+l("M10 15L17 18L24 14","#c19e73",1.3)
  "vn_elder":
   return p("M3 5L14 1L27 5L29 23L25 31L16 26L8 31L2 24Z","#756549")+f("M4 5L14 2L26 6L16 11Z","#a69772")+f("M4 7L16 12V26L8 29L3 24Z","#484833")+l("M19 11L17 25","#bcad81",1.35)
 return ""
static func texture(id:String,view:String,part:String,key:String,habitat:int,far:bool=false)->Texture2D:
 var k:="%s:%s:%s:%s:%s:%s"%[id,view,part,key,habitat,far]
 if _cache.has(k):return _cache[k]
 if not COLORS.has(id):return null
 var c:Array=COLORS[id];var body:=""
 match part:
  "head":body=_head(id,view,c)
  "hat":body=_hat(id,view)
  "scarf":body=_scarf(id,view,c)
  "torso":body=_torso(id,view,c,habitat)
  "role_outer":body=_outer(id,c)
  "upper","fore","trouser","boot":body=_limb(part,key,id,c,habitat,far)
  _:return null
 if body.is_empty():return null
 var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g stroke="'+INK+'" stroke-width="'+("1.45" if part=="hat" or part=="scarf" else "2.25")+'" stroke-linecap="round" stroke-linejoin="round">'+body+'</g></svg>'
 var img:=Image.new()
 if img.load_svg_from_string(svg,3.)!=OK:return null
 var tex:=ImageTexture.create_from_image(img);_cache[k]=tex
 return tex
