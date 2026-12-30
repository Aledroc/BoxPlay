extends RefCounted
## Original Delta vector assets. Each articulated part is cached independently.
## Geometry and role silhouettes are authored separately from player/S-7 art.
const INK:="#11110e"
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
static func facet(d:String,fill:String)->String:return '<path d="'+d+'" fill="'+fill+'" stroke="none"/>'
static func seam(d:String,stroke:String=INK,width:float=1.35)->String:return '<path d="'+d+'" fill="none" stroke="'+stroke+'" stroke-width="'+str(width)+'"/>'
static func _head(id:String,view:String,c:Array,habitat:int)->String:
 var back:=view.begins_with("back")
 var straight:=view in ["front","back"]
 var side:=view=="side"
 var skin:="#efb887";var shade:="#c18a61";var hair:="#392e24"
 if id=="vn_elder":skin="#d8a57b";shade="#aa7958";hair="#625d4c"
 var face:=hair if back else skin
 var shadow:="#2d2821" if back else shade
 var body:=""
 if straight:
  body=path("M3 9L9 3H23L29 9V25L24 30H8L3 25Z",face)
  body+=path("M3 9L9 3H23L29 9L23 12H9Z",hair)
  body+=facet("M5 11H9V26L13 28H9L5 24Z",shadow)
  if not back:body+=facet("M9 17H12V23H9Z M21 17H24V23H21Z",INK)
  else:body+=facet("M5 23H10L24 25 27 23V26L23 28H9L5 25Z","#9d7253")
 else:
  var x:=20 if side else (13 if view=="front3" else 19)
  body=path("M2 9L16 2L30 8V24L%d 31L2 24Z"%x,face)
  body+=path("M2 9L%d 15V31L2 24Z"%x,shadow)
  body+=path("M2 9L16 2L30 8L%d 15Z"%x,hair)
  if not back:
   if side:body+=facet("M24 17L27 16V23L24 24Z",INK)
   else:body+=facet("M24 17L27 16V22L24 23Z M16 21L18 20V25L16 26Z",INK)
   body+=facet("M4 17L8 19V24L5 23Z","#d39b72")
  elif id=="vn_elder":body+=facet("M4 22L%d 28 28 23V25L%d 29 4 25Z"%[x,x],"#a88362")
 if id=="vn_elder" and not back:
  body+=facet("M13 25L16 24 19 25 22 24V27L16 28 13 27Z","#6d6050")
 var cap:=""
 var top:String=c[1]
 var mid:String=c[0]
 var dark:String=c[2]
 # Every distinct helmet, headwrap and hair cut has a visible crown top plane.
 if id=="vn_bamboo":
  if straight:
   cap=path("M1 11L4 5L10 2H22L28 5L31 11V16L25 18H7L1 16Z",mid)+path("M4 5L10 2H22L28 5L30 10L23 12H9L2 10Z",top)+path("M1 13L9 14H23L31 12V16L25 18H7L1 16Z",dark)
   cap+=seam("M8 5L12 3H21","#dfcda0",1.25)
  else:
   cap=path("M1 10L6 4L15 1L25 3L31 9V14L17 21L1 15Z",mid)+path("M1 10L6 4L15 1L25 3L31 9L17 15Z",top)+path("M1 13L17 17L31 11V15L17 21L1 16Z",dark)
   cap+=seam("M7 6L15 3L24 5","#e4d1a2",1.5)
 elif id=="vn_shadow":
  # Black angular short hair, low folded cloth and one asymmetric long tail.
  cap=path("M2 10L8 3L18 2L28 6L30 13L26 18L22 12L17 15L12 12L8 19L3 15Z",hair)
  cap+=facet("M4 9L13 4L24 6L17 9Z","#665742")
  cap+=path("M2 11L12 13L29 10V14L13 17L2 15Z","#bca472")
  cap+=path("M5 14L10 17L7 29L2 26Z","#8b7451")+seam("M4 13L12 15L24 13","#e7cf9f",1.1)
 elif id=="vn_weaver":
  # Different silhouette, broad angular woven hat, deliberately not the native worker asset.
  cap=path("M1 13L8 6L15 1L23 7L31 14V17L21 23L3 19Z","#72603a")
  cap+=facet("M2 13L8 6L15 1L16 16L7 17Z","#e0ca89")+facet("M15 1L23 7L30 14L20 18L16 16Z","#b69a58")
  cap+=path("M1 14L8 17L20 19L31 14V17L21 23L3 19Z","#97804a")
  cap+=seam("M6 13L12 7 M19 6L25 13","#e8d8a3",1.45)
  if not back:cap+=seam("M9 19L10 27L14 30L23 25","#473829",1.25)
 elif id=="vn_magpie":
  if straight:
   cap=path("M3 10L8 3L22 2L28 7L30 12L26 15H5Z","#556148")+path("M8 3L22 2L28 7L23 11H7L3 10Z","#a7ad80")
   cap+=path("M3 12L29 10L31 15L8 18Z","#454c35")
  else:
   cap=path("M1 9L15 1L26 5L30 10L29 14L15 19L2 15Z","#66704e")+path("M1 9L15 1L26 5L30 10L15 14Z","#abb384")
   cap+=path("M15 14L29 11L32 14L30 17L16 21Z","#414933")
  cap+=path("M4 15L8 17V25L4 24Z","#a78b63")
 elif id=="vn_thunder":
  if straight:
   cap=path("M1 11L6 3H26L31 11V18L24 20H8L1 18Z","#757762")
   cap+=path("M1 11L6 3H26L31 11L24 14H8Z","#a9aa88")+path("M1 14L8 17H24L31 14V18L24 20H8L1 18Z","#383c30")
  else:
   cap=path("M1 11L5 4L16 1L27 4L31 10V17L17 23L1 17Z","#777964")
   cap+=path("M1 11L5 4L16 1L27 4L31 10L17 16Z","#b0b191")+path("M1 14L17 19L31 12V17L17 23L1 17Z","#3f4334")
  cap+=path("M4 17L8 19V27L5 25Z","#494639")
  cap+=seam("M8 5L16 3 24 6","#e3d8ac",1.5)
 elif id=="vn_gong":
  # Distinct unhelmeted angular crop, rich cloth band and trailing knot.
  cap=path("M2 10L7 4L20 3L29 7L30 13L26 16L21 12L17 16L12 12L7 18L2 15Z",hair)
  cap+=facet("M4 9L9 5L20 4L27 8L14 10Z","#73503b")
  cap+=path("M2 11L13 14L28 11V15L13 18L2 16Z","#955539")
  cap+=path("M3 14L8 17L7 24L3 31L1 26Z","#753e2c")+seam("M5 13L13 15L24 13","#d1a07a",1.2)
 else:
  # Narrow officer soft crown and distinct long face with aged sideburn.
  if straight:cap=path("M2 9L7 3L25 2L30 8L28 14H4Z","#526451")+path("M7 3L25 2L30 8L23 10H6Z","#a3ad80")+path("M3 11H28L30 15L7 17Z","#344533")
  else:cap=path("M1 9L15 1L26 3L30 8L28 14L15 19L2 14Z","#526451")+path("M1 9L15 1L26 3L30 8L15 14Z","#a3ad80")+path("M15 15L29 10L31 14L18 20Z","#344533")
  if not back:cap+=facet("M20 11L23 10L24 13L21 14Z","#d4b87b")
  cap+=path("M4 15L8 17V24L5 23Z","#716c54")
 # Biomes alter the actual silhouette: rice neckcloth, wet ear flap, rocky wrap.
 if habitat==1:
  body+=path("M4 26L9 27L23 25L28 23V28L21 31H9Z" if straight else "M3 25L12 28L29 23V28L16 31Z","#c3ae77")
 if habitat==2:
  cap+=path("M1 14L6 17L8 29L2 27Z","#495b47")
  if straight:cap+=path("M26 17L30 14V26L26 29Z","#637259")
  else:cap+=facet("M2 17L5 19L6 25L3 24Z","#98a07c")
 if habitat==3:
  body+=path("M3 24L10 26L22 24L29 22V28L20 32L9 30Z","#79654c")
  body+=seam("M7 27L14 29L23 26","#c9ac83",1.4)
 return body+cap
static func _torso(id:String,view:String,c:Array,habitat:int)->String:
 var back:=view.begins_with("back")
 var frontal:=view in ["front","back"]
 var profile:=view=="side"
 var l:int=18 if profile else (12 if not frontal else 16)
 var body:=""
 var bottom:=30 if id=="vn_elder" else 28
 # A native angular shirt body, top shoulder plane and vertical side panel.
 if frontal:
  body=path("M2 7L8 1H24L30 7V%dL24 31H8L2 %dZ"%[bottom,bottom],c[0])
  body+=path("M2 7L8 1H24L30 7L23 10H9Z",c[1])
  body+=facet("M4 9L8 10V26L5 27Z",c[2])
 else:
  body=path("M2 6L14 1L30 6V%dL%d 31L2 25Z"%[bottom,l],c[0])
  body+=path("M2 6L%d 11V31L2 25Z"%l,c[2])
  body+=path("M2 6L14 1L30 6L%d 11Z"%l,c[1])
 if not back:
  if frontal:
   body+=path("M9 4L16 10L23 4L22 11L16 15L10 11Z",c[2])+seam("M16 14V25",INK,1.35)
  else:
   body+=path("M15 5L21 10L28 7L24 15L18 12Z",c[2])+seam("M23 15L22 24",INK,1.35)
  match id:
   "vn_bamboo":
    body+=path("M6 10L10 12L11 25L6 24Z","#51442e")
    body+=path("M20 13L27 12L27 21L20 22Z","#a39466")+seam("M21 15L26 14","#dfcca1",1.35)
   "vn_shadow":
    body+=path("M5 8L10 7L27 21L24 25L5 12Z","#63543b")
    body+=path("M5 20L12 21V27L5 26Z","#4a4432")
   "vn_weaver":
    body+=path("M5 7L9 6L28 22L25 26L3 11Z","#bda572")
    body+=path("M18 18L28 16V25L19 28Z","#8a7047")+facet("M19 19L27 18L26 21L19 22Z","#ceb981")
   "vn_magpie":
    body+=path("M5 9L9 7L12 25L8 27Z M23 7L27 9L26 24L21 26Z","#514832")
    body+=path("M12 15L20 14L20 22L12 23Z","#b6ac8a")+seam("M13 17L19 16","#e4d4a9",1.25)
   "vn_thunder":
    body+=path("M4 9L26 8L29 24L17 28L4 25Z","#494b36")
    body+=path("M6 11L15 11L15 23L6 22Z","#95916a")+path("M17 11L26 10L27 23L17 24Z","#757b56")
    body+=seam("M8 14H13 M19 14L24 13","#dcca9b",1.5)
   "vn_gong":
    body+=path("M4 9L28 18L27 23L3 15Z","#874f34")
    body+=path("M5 20L13 21L13 26L5 25Z","#c3a16b")
   "vn_elder":
    body+=path("M5 7L12 12L17 22L21 12L27 6L25 14L18 26L14 25L7 14Z","#c0af86")
    body+=path("M21 16L27 14V21L21 23Z","#53624a")+seam("M22 17L25 16","#e1cf9d",1.35)
 else:
  if id=="vn_magpie":
   body+=path("M6 10L23 7L27 12L27 24L16 29L6 25Z","#4a5942")+path("M9 12L22 10L24 15L9 18Z","#9da47c")+path("M9 20L23 18V23L10 26Z","#758267")
  elif id=="vn_weaver":
   body+=path("M5 10L24 7L28 13V24L17 28L5 24Z","#7c6947")+path("M6 12L24 9L27 14L15 18Z","#b8a074")+seam("M8 19L14 21L25 16 M10 23L15 25L25 21","#5b4b35",1.35)
  elif id=="vn_thunder":
   body+=path("M6 8L26 7V23L16 28L6 24Z","#5b6046")+path("M8 10L24 9V15L8 17Z","#9a976c")
  else:
   body+=path("M6 8L11 9L12 25L7 26Z M22 8L26 7L25 24L20 26Z","#4e4733")
   if id=="vn_gong":body+=path("M5 9L29 20L25 24L3 13Z","#92593d")
 # Native broad selective shoulder light and sturdy waist seam. No tiny noise/checkerboard.
 body+=seam("M5 6L10 3L15 3" if frontal else "M5 5L14 2L23 5","#dfcfaa",1.7)
 if habitat==1:
  body+=path("M3 21L8 21L9 28L3 26Z M23 21L29 19V26L23 28Z","#bba16c")
 if habitat==2:
  body+=path("M2 6L8 2L12 7L8 17L2 14Z","#53634b")+path("M23 4L29 6L31 15L25 17Z","#69785c")
  body+=facet("M4 7L9 5L8 12L4 12Z","#a2a27d")
 if habitat==3:
  body+=path("M3 6L10 4L12 14L5 17L2 13Z","#927756")+path("M22 4L29 6V16L24 18Z","#a68c67")
  body+=seam("M5 8L9 12 M24 8L28 12","#d9c49b",1.6)
 body+=path("M3 25L16 28L29 23V27L16 31L3 29Z","#3a3023")
 body+=path("M14 27L18 26V30L14 31Z","#d9b685")
 return body
static func _limb(part:String,id:String,c:Array,habitat:int,far:bool)->String:
 var cloth:String=c[2] if far else c[0]
 var lit:String=c[0] if far else c[1]
 var dark:String=c[2]
 var skin:="#e5b181" if not far else "#b98762"
 match part:
  "upper":
   var s:=path("M4 5L15 1L27 5V24L16 30L4 25Z",cloth)+path("M4 5L15 1L27 5L16 11Z",lit)+path("M4 5L16 11V30L4 25Z",dark)
   if id in ["vn_gong","vn_shadow","vn_weaver"] or habitat==1:
    s+=path("M4 18L16 23L27 17V22L16 28L4 23Z","#b29b6b")+path("M4 23L16 28L27 22V26L16 31L4 27Z",skin)
   elif id=="vn_thunder":s+=path("M5 7L16 12L26 7V18L16 24L5 19Z","#787c5d")
   s+=seam("M7 11L12 14 M7 16L12 19","#dfcca2",1.8)
   return s
  "fore":
   var out:=path("M5 3L16 1L27 5V20L16 25L5 20Z",cloth)+path("M5 3L16 1L27 5L16 10Z",lit)+path("M5 3L16 10V25L5 20Z",dark)
   out+=path("M5 19L16 24L27 19V26L22 31L13 30L5 27Z",skin)+facet("M6 22L15 25V29L7 26Z","#b98762")
   if id in ["vn_shadow","vn_gong"]:out+=facet("M7 13L26 10V18L16 23L7 19Z",skin)
   if id=="vn_thunder":out+=path("M5 11L16 15L26 10V17L16 22L5 18Z","#8f8b62")
   return out
  "trouser":
   var out:=path("M3 4L16 1L29 5V26L15 31L3 26Z",cloth)+path("M3 4L16 1L29 5L15 10Z",lit)+path("M3 4L15 10V31L3 26Z",dark)
   if habitat==1:out+=path("M4 23L15 27L28 21V26L15 31L4 27Z","#b7a16e")
   elif habitat==2:out+=path("M4 21L15 25L28 20V26L15 31L4 27Z","#485943")
   elif habitat==3:out+=path("M5 11L14 14L26 10V19L15 23L5 19Z","#897358")
   if id in ["vn_shadow","vn_weaver","vn_gong"]:out+=facet("M16 27L27 23V26L16 29Z","#c49c71")
   return out
  "boot":
   if id in ["vn_shadow","vn_weaver","vn_gong"]:
    return path("M2 5L17 2L28 7L30 22L18 29L2 25Z","#4e4230")+path("M3 7L17 4L26 8L18 15L3 12Z",skin)+path("M3 12L17 16L27 10L28 15L18 21L3 17Z","#534330")+facet("M4 19L17 23L27 18V21L17 25L4 23Z",skin)+path("M2 23L17 27L30 21V26L17 31L2 27Z","#302a21")
   return path("M2 5L17 2L28 7L30 23L17 30L2 26Z","#33352d")+path("M2 5L17 2L28 7L17 13Z","#7d795c")+path("M2 5L17 13V30L2 26Z","#292c25")+path("M2 23L17 27L30 21V26L17 31L2 27Z","#1d201b")+seam("M19 15L26 12 M20 19L27 16","#c6bd92",1.6)
 return ""
static func _outer_cloth(part:String,id:String,view:String,c:Array)->String:
 var back:=view.begins_with("back")
 var profile:=view=="side"
 var diag:=view in ["front3","back3"]
 match part:
  "wet_mantle":
   # Short layered rain mantle, separated central body panel; exposed lower legs.
   if profile:return path("M6 4L17 1L28 6L29 21L23 29L15 25L6 31L3 24Z","#415640")+path("M6 4L17 1L28 6L17 12Z","#9aa680")+facet("M5 8L12 12L9 27L5 24Z","#2b3d2c")+seam("M10 15L12 25 M20 12L20 26","#6e805b",1.3)
   return path("M2 7L9 2L22 1L30 7L31 24L24 30L16 25L8 31L1 24Z","#43563f")+path("M2 7L9 2L22 1L30 7L23 12L9 13Z","#929c74")+facet("M2 15L8 19L8 29L2 24Z M25 17L30 16L30 23L24 28Z","#2f422e")+seam("M10 13L12 25 M22 13L20 25","#6f805e",1.5)
  "wet_cowl":
   return path("M2 10L7 3L17 1L27 6L31 13V25L24 30L23 22L17 14L10 22L8 30L1 26Z","#465d48")+facet("M3 10L8 4L17 2L26 7L20 10L9 13Z","#8b9b74")+facet("M3 18L6 21L7 27L3 25Z","#304a35")
  "rock_jacket":
   var s:=path("M3 5L12 1L25 4L29 10L30 25L25 31L17 26L8 31L2 24Z","#7c664d")+path("M3 5L12 1L25 4L29 10L17 13Z","#b19a75")
   s+=path("M2 21L8 24L17 21L29 20V26L25 31L17 26L8 31L2 24Z","#554432")
   s+=seam("M6 13L9 25 M23 13L25 26","#b59d76",1.6)
   return s
  "rice_sash":
   return path("M3 7L14 3L28 8L28 23L18 29L3 23Z","#997c4e")+path("M3 7L14 3L28 8L17 15Z","#e0c58d")+path("M3 12L17 16L26 12V18L17 23L3 18Z","#b19a68")+path("M3 20L17 25L28 20V24L18 29L3 23Z","#625439")
  "role_outer":
   match id:
    "vn_bamboo":
     # Broad canvas belt pouch, common field clothing.
     return path("M3 8L21 5L28 11L27 25L10 29L3 23Z","#74613f")+path("M3 8L21 5L28 11L10 15Z","#b59d69")+path("M3 8L10 15V29L3 23Z","#51442c")+path("M10 15L28 11L26 18L10 21Z","#ceb17b")+facet("M17 17L20 16V21L17 22Z","#5a4a33")
    "vn_shadow":
     return path("M2 10L24 4L29 9L25 26L10 30L3 25Z","#403d2c")+path("M2 10L24 4L29 9L10 17Z","#827251")+path("M3 12L10 17V30L3 25Z","#292c21")+seam("M13 18L23 15 M13 24L22 21","#b1a075",1.5)
    "vn_weaver":
     return path("M2 9L23 4L29 10L28 24L12 30L3 24Z","#6e5736")+path("M2 9L23 4L29 10L12 15Z","#d3b478")+path("M2 9L12 15V30L3 24Z","#59432b")+path("M12 15L29 10L28 24L12 30Z","#9e8051")+seam("M14 19L26 15 M14 23L25 19","#e8cc92",1.35)
    "vn_magpie":
     return path("M3 6L20 2L28 8L28 26L12 31L3 25Z","#394c39")+path("M3 6L20 2L28 8L12 13Z","#a7af84")+path("M3 6L12 13V31L3 25Z","#354336")+path("M12 13L28 8L28 16L12 21Z","#77886a")+path("M15 23L26 19V24L15 28Z","#b3ab83")
    "vn_thunder":
     return path("M2 6L15 1L29 7L30 22L18 29L2 24Z","#4d4e38")+path("M2 6L15 1L29 7L18 13Z","#a9a77d")+path("M2 6L18 13V29L2 24Z","#424531")+path("M18 15L29 9V17L18 23Z","#7f8259")
    "vn_elder":
     return path("M3 5L14 1L27 5L29 23L25 31L16 26L8 31L2 24Z","#52664c")+path("M3 5L14 1L27 5L16 11Z","#a9af86")+path("M3 5L16 11V26L8 31L2 24Z","#344b37")+seam("M19 11L17 25 M25 14L23 23","#c7bb8e",1.4)
    _:
     return path("M3 8L23 4L29 10L27 25L10 30L3 24Z","#644a33")+path("M3 8L23 4L29 10L10 15Z","#b88b60")+path("M10 15L29 10L27 25L10 30Z","#85553a")+seam("M13 19L25 14","#d2b282",1.7)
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
  "wet_mantle","wet_cowl","rock_jacket","rice_sash","role_outer":body=_outer_cloth(part,id,view,c)
  _:body=_limb(part,id,c,habitat,far)
 if body.is_empty():return null
 var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g stroke="'+("#171712" if part=="equipment" else INK)+'" stroke-width="'+("1.7" if part=="equipment" else "2.25")+'" stroke-linecap="round" stroke-linejoin="round">'+body+'</g></svg>'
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
 if variant==2:_part(n,id,variant,view,"wet_mantle","wet_mantle",Vector2(0,-17.-dy),Vector2(25.5*width,20.),0.,flip)
 if variant==3:_part(n,id,variant,view,"rock_jacket","rock_jacket",Vector2(0,-14.-dy),Vector2(24.*width,19.5),0.,flip)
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
 if id=="vn_magpie":_part(n,id,variant,view,"role_outer","role_outer",Vector2(-8.1*flip,-23.-dy),Vector2(12.,18.5),-.04*flip,flip)
 if id=="vn_elder":_part(n,id,variant,view,"role_outer","role_outer",Vector2(yaw*.3*flip,-12.5-dy),Vector2(20.*width,11.),0.,flip)
 if id=="vn_thunder":_part(n,id,variant,view,"role_outer","role_outer",Vector2(far_x,-20.-dy),Vector2(10.,10.4),.1*flip,flip,true)
 _part(n,id,variant,view,"upper","upper_arm_"+far_side,Vector2(far_x,-20.-dy),Vector2(arm_w,9.5),-.18*flip,flip,true)
 _part(n,id,variant,view,"fore","forearm_"+far_side,Vector2(far_x+2.7*flip,-15.5-dy-arm_lift),Vector2(7.2,8.5),-.68*flip,flip,true)
 _part(n,id,variant,view,"torso","torso",Vector2(yaw*.3*flip,-19.5-dy),Vector2(torso_w,14.4),0.,flip)
 var head_w:=24.7 if id=="vn_weaver" else 21.3
 if variant==2:_part(n,id,variant,view,"wet_cowl","rain_hood",Vector2(yaw*.5*flip,-33.5-dy),Vector2(head_w+3.4,24.5),0.,flip)
 _part(n,id,variant,view,"head","head",Vector2(yaw*.5*flip,-33.5-dy),Vector2(head_w,21.1),-.05*flip*attack,flip)
 if id in ["vn_bamboo","vn_shadow","vn_weaver","vn_gong"]:
  var offset_x:float=-8.5 if id=="vn_shadow" else (-9.8 if id=="vn_weaver" else -7.5)
  var bag_size:=Vector2(11.5,12.5) if id=="vn_weaver" else Vector2(9.,10.5)
  _part(n,id,variant,view,"role_outer","role_outer",Vector2(offset_x*flip,-12.8-dy),bag_size,-.08*flip,flip)
 if variant==1:_part(n,id,variant,view,"rice_sash","rice_sash",Vector2(7.5*flip,-11.9-dy),Vector2(8.7,8.5),.09*flip,flip)
 _part(n,id,variant,view,"upper","upper_arm_"+near_side,Vector2(near_x,-19.4-dy),Vector2(arm_w,9.5),.17*flip,flip)
 if not back or id in ["vn_magpie","vn_weaver"]:
  var prop_pos:=Vector2((5.5+yaw*.4+attack)*flip,-17.5-dy-arm_lift)
  var prop_size:=Vector2(16.5,12.) if id in ["vn_weaver","vn_magpie","vn_elder"] else (Vector2(20.,15.) if id=="vn_gong" else Vector2(18.,9.))
  _part(n,id,variant,view,"equipment","equipment",prop_pos,prop_size,-.15*flip,flip)
 _part(n,id,variant,view,"fore","forearm_"+near_side,Vector2((5.6+yaw*.3+attack)*flip,-15.-dy-arm_lift+walk*.35),Vector2(7.1,8.),.68*flip,flip)
 if not n.has_method("present_part"):n.draw_set_transform(Vector2.ZERO)
