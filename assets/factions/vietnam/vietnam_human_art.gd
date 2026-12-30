extends RefCounted
## Original Delta vector assets. Each articulated part is cached independently.
## Geometry and role silhouettes are authored separately from player/S-7 art.
const BAMBOO_CONCEPT=preload("res://assets/factions/vietnam/vietnam_bamboo_concept.gd")
const ROLE_CLOTH=preload("res://assets/factions/vietnam/vietnam_role_cloth_art.gd")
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
# Clothing-only palette. References are cut/cloth, not ethnicity or copied uniforms:
# Smithsonian NMAH 1272957 (black cotton top, checked scarf), AWM C389527
# (collarless long shirt with side splits), C389528 (loose charcoal trousers),
# C114714 (rubber sandals), C993357 (period soft-brim hat form).
# The seven digital role props use the original COLORS unchanged.
const CLOTH_COLORS:Dictionary={
 "vn_bamboo":["#33382f","#63654d","#252a24","#554e3e","#ab9e75"],
 "vn_shadow":["#292e31","#515b57","#202323","#403c35","#9f987e"],
 "vn_weaver":["#8b7450","#b6a075","#594c35","#4a4432","#cbb583"],
 "vn_magpie":["#6d7655","#9da782","#454d36","#5b543b","#b1a97b"],
 "vn_thunder":["#5a6545","#89906b","#353e30","#4c5138","#a0a17a"],
 "vn_gong":["#3b342c","#68594a","#292720","#7d5339","#c2a277"],
 "vn_elder":["#75634a","#a69a72","#514c38","#564f37","#c0b38b"]
}
const TROUSERS:Dictionary={
 "vn_bamboo":["#33382f","#555a47","#242820"],
 "vn_shadow":["#343837","#60645b","#232726"],
 "vn_weaver":["#4f4c38","#777052","#393829"],
 "vn_magpie":["#535d43","#738061","#333d30"],
 "vn_thunder":["#596044","#828464","#333d2b"],
 "vn_gong":["#403e32","#6e6550","#2b2b22"],
 "vn_elder":["#615c45","#91846a","#484431"]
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
 var skin:="#f3bd8e";var shade:="#d3996d";var hair:="#392e24"
 if id=="vn_elder":skin="#e2af83";shade="#c58f64";hair="#625d4c"
 var face:=hair if back else skin
 var shadow:="#302922" if back else shade
 var body:=""
 # The native head is a compact cube. One uninterrupted skin plane
 # beneath a high crown; never a separate eye-bar / chin-bar.
 if straight:
  body=path("M3 9L9 3H23L29 9V25L24 30H8L3 25Z",face)
  body+=facet("M5 10H8V25L11 28H8L5 24Z",shadow)
  if not back:body+=facet("M9 17H12V24H9Z M21 17H24V24H21Z",INK)
  else:body+=facet("M5 23H10L24 25 27 23V26L23 28H9L5 25Z","#aa7b58")
 else:
  var x:=20 if side else (10 if view=="front3" else 19)
  body=path("M2 9L16 2L30 8V24L%d 31L2 24Z"%x,face)
  body+=facet("M3 10L%d 14V29L3 23Z"%x,shadow)
  if not back:
   if side:body+=facet("M23 16L26 15V22L23 24Z",INK)
   else:body+=facet("M24 16L27 15V22L24 24Z M14 20L17 19V26L14 27Z",INK)
   body+=facet("M4 17L7 18V23L4 22Z","#ba805b")
  elif id=="vn_elder":body+=facet("M4 22L%d 28 28 23V25L%d 29 4 25Z"%[x,x],"#a88362")
 if id=="vn_elder" and not back:
  body+=facet("M18 25L21 23 23 24 22 26 19 27Z","#766050")
 var cap:=""
 var top:String=c[1]
 var mid:String=c[0]
 var dark:String=c[2]
 # Single bold helmet outline, unoutlined light and shadow planes.
 # The lower edge remains above both eyes in all five authored views.
 if id=="vn_bamboo":
  # Broad charcoal cotton sun hat, flattened crown and floppy cloth brim.
  cap=path("M1 11L4 6L10 3L22 3L27 6L31 11L30 15L22 18L9 16L1 15Z","#444b38")
  cap+=facet("M5 8L10 4L22 4L26 7L24 10L10 11Z","#92916a")
  cap+=facet("M2 12L9 13L23 14L30 11L29 14L22 16L8 15L2 14Z","#6e7150")
  cap+=seam("M8 6L15 4L22 5","#d9c99d",1.3)
 elif id=="vn_shadow":
  # Uncovered angular short hair; eyes and cheek left unobstructed.
  if straight:cap=path("M3 9L9 3H23L29 9V14L24 12L22 15L18 11L14 12L11 17L7 12L3 15Z","#302d29")
  else:cap=path("M2 9L16 2L30 8V13L26 10L23 13L19 10L14 11L10 18L6 13L2 15Z","#302d29")
  cap+=facet("M5 8L16 4L25 7L17 10Z","#66584a")
  cap+=seam("M5 10L9 7 M6 13L10 10","#75634e",1.35)
 elif id=="vn_weaver":
  # Tall genuine cone in silhouette, not a helmet with a small triangle.
  cap=path("M0 13L8 7L15 0L23 7L32 13L31 16L21 18L10 17L1 16Z","#817047")
  cap+=facet("M2 13L8 7L15 1L16 14L8 15Z","#e0ca89")+facet("M15 1L23 7L30 13L21 16L16 14Z","#b69a58")
  cap+=facet("M2 14L10 16L21 17L30 14L30 15L21 17L10 16Z","#9e8148")
  cap+=seam("M6 12L12 5 M19 6L25 12","#e8d8a3",1.45)
 elif id=="vn_magpie":
  # Soft olive cap with wide drooping brim and short crease, no hard helmet.
  if straight:
   cap=path("M1 11L5 6L9 3L24 3L28 7L31 10L30 14L25 16L8 15L1 14Z","#5f6b4c")
   cap+=facet("M6 7L9 4L24 4L27 8L22 10H9Z","#a7ad80")
   cap+=facet("M2 11L9 12L24 13L30 11L29 14L25 15L8 14Z","#829066")
  else:
   cap=path("M1 10L5 6L15 1L26 4L30 9L32 12L28 15L17 17L1 14Z","#66704e")
   cap+=facet("M4 8L15 2L26 5L28 9L16 12Z","#abb384")
   cap+=facet("M1 11L15 14L29 10L30 12L28 14L17 16L2 13Z","#88936b")
 elif id=="vn_thunder":
  # The only stiff helmet in the seven silhouettes.
  if straight:
   cap=path("M1 10L6 3H26L31 10V14L24 16H8L1 14Z","#757762")
   cap+=facet("M3 10L7 4H25L29 10L24 12H8Z","#a9aa88")
   cap+=facet("M2 12L8 14H24L30 12V14L24 15H8L2 14Z","#575b43")
  else:
   cap=path("M1 9L5 4L16 1L27 4L31 9V13L15 17L1 13Z","#777964")
   cap+=facet("M3 9L6 5L16 2L27 5L29 9L15 14Z","#b0b191")
   cap+=facet("M2 11L15 15L30 10V13L15 16L2 13Z","#596047")
  cap+=seam("M8 5L16 3 24 6","#e3d8ac",1.5)
 elif id=="vn_gong":
  # Different bare hair: taller broken side part, tapered front fringe.
  if straight:cap=path("M3 8L8 3L17 1L25 5L29 9L28 15L23 11L18 16L16 11L12 14L9 18L4 15Z","#433326")
  else:cap=path("M2 9L7 4L18 1L27 5L30 10L27 14L22 11L18 16L15 10L10 16L7 18L2 14Z","#433326")
  cap+=facet("M5 8L9 4L18 3L26 7L15 9Z","#795c41")
  cap+=seam("M6 10L10 7 M7 13L12 10","#9b7955",1.3)
 else:
  # Narrow fabric headwrap, not an officer's service cap.
  cap=path("M2 9L7 4L16 2L27 5L30 10L28 13L15 16L3 13Z","#655c42")
  cap+=facet("M4 8L8 5L16 3L27 6L28 9L15 12Z","#b7a577")
  cap+=facet("M3 11L15 14L28 10L28 12L15 15L3 13Z","#a18d60")
  cap+=path("M3 12L7 14L8 19L4 18L1 15Z","#8b7b52")
  cap+=seam("M7 7L15 5L24 7","#e0cd9d",1.4)
 # Wide hats are larger relative to the head rather than occupying its face.
 if id in ["vn_bamboo","vn_weaver","vn_magpie"]:
  body='<g transform="translate(2 0) scale(.875 1)">'+body+'</g>'
 # Biome specifics stay behind the open face: cloth tails at the ear;
 # cuffs and chest drape live on the separate torso, not across the chin.
 if habitat==1:cap+=path("M1 14L5 15L5 25L2 23Z","#c3ae77")
 if habitat==2:cap+=path("M1 13L5 15L5 25L2 24Z","#495b47")
 if habitat==3:cap+=path("M1 14L5 15L5 26L2 24Z","#927756")
 return body+cap
static func _neck_scarf(id:String,view:String)->String:
 if id not in ["vn_bamboo","vn_gong","vn_elder"]:return ""
 var back:=view.begins_with("back")
 var front:=view in ["front","back"]
 var fill:="#d7c7a6" if id=="vn_bamboo" else ("#9a6547" if id=="vn_gong" else "#e2d0aa")
 var dark:="#565345" if id=="vn_bamboo" else ("#5f3c2c" if id=="vn_gong" else "#928160")
 var s:=""
 if front:
  s=path("M8 3L16 7L24 3L25 7L16 12L7 7Z",fill)
  if not back:s+=path("M13 10L17 11L21 18L17 21L13 16Z",fill)
  s+=facet("M10 5L13 6L12 9L9 8Z M17 8L21 6L22 8L18 10Z",dark)
 else:
  s=path("M6 4L14 6L25 3L27 6L18 11L8 9Z",fill)
  if not back:s+=path("M17 10L21 8L23 16L19 20L16 15Z",fill)
  s+=facet("M8 5L11 6L11 8L8 7Z M16 7L19 6L20 9L17 10Z",dark)
 if id=="vn_bamboo" and not back:
  s+=facet("M15 12L18 11L19 14L16 15Z M17 16L20 15L20 18L17 19Z",dark)
 return s
static func _torso(id:String,view:String,c:Array,habitat:int)->String:
 var back:=view.begins_with("back")
 var frontal:=view in ["front","back"]
 var profile:=view=="side"
 var l:int=18 if profile else 12
 var body:=""
 # Loose unarmored cotton shirts: soft angular drapes and divided hem,
 # no shared modern belt/vest or repeating rectangular shoulder pads.
 if frontal:
  body=path("M3 6L9 1H23L29 6L28 16L31 27L23 30L16 28L9 31L1 28L4 17Z",c[0])
  body+=facet("M3 6L9 2H23L28 6L23 9H9Z",c[1])
  body+=facet("M4 9L8 11L7 26L3 27L5 17Z",c[2])
  body+=facet("M6 24L13 26L16 28L9 29L4 27Z",c[2])
 else:
  body=path("M2 6L14 1L29 6L27 16L31 24L26 29L%d 31L2 26L4 16Z"%l,c[0])
  body+=facet("M3 7L%d 11L%d 29L3 25L5 17Z"%[l,l],c[2])
  body+=facet("M3 6L14 2L28 6L%d 10Z"%l,c[1])
  body+=facet("M14 24L20 23L24 26L28 23L26 28L%d 29Z"%l,c[2])
 if not back:
  if id in ["vn_bamboo","vn_shadow","vn_gong"]:
   # Collarless cotton. One placket and a small patch pocket, no plate carrier.
   if frontal:
    body+=seam("M16 8V26",INK,1.3)+facet("M15 16H17V18H15Z M15 23H17V25H15Z","#b9aa89")
    body+=path("M20 14L27 13L26 20L20 20Z",c[2])+facet("M21 15L26 14V16L21 17Z",c[1])
   else:
    body+=seam("M22 9L21 27",INK,1.3)+facet("M21 15L23 14V16L21 17Z M20 23L22 22V24L20 25Z","#b9aa89")
    body+=path("M24 13L28 12L27 18L24 19Z",c[2])
  elif id=="vn_weaver":
   body+=path("M5 7L9 6L27 23L24 27L3 11Z","#8c714a")
   body+=seam("M14 18L12 25 M23 16L25 22",c[2],1.2)
  elif id=="vn_magpie":
   body+=path("M7 5L10 4L24 25L21 27L4 9Z","#827453")
   body+=path("M20 13L27 12L26 19L20 20Z","#576344")
   body+=seam("M21 15L26 14","#a9b084",1.1)
  elif id=="vn_thunder":
   # A thicker shirt with two flap pockets, not modern layered armor.
   body+=path("M8 5L16 11L24 5L23 10L16 14L10 10Z",c[2])
   body+=path("M5 13L13 14V22L5 21Z M19 13L27 12V21L19 23Z",c[2])
   body+=facet("M6 14L12 15V17L6 16Z M20 14L26 13V16L20 17Z",c[1])
   body+=seam("M16 13V26",INK,1.15)
  else:
   body+=path("M9 4L16 8L24 4L23 10L16 12L10 9Z","#9a8b63")
   body+=seam("M16 12V27",INK,1.3)
   body+=path("M20 17L27 16V23L20 24Z","#635b43")
 else:
  if id=="vn_magpie":
   body+=path("M8 5L11 7L22 26L18 28L5 9Z","#827453")
  elif id=="vn_weaver":body+=path("M5 7L9 6L27 23L24 27L3 11Z","#8c714a")
  else:body+=facet("M6 11L12 15L10 22L5 16Z",c[2])+facet("M23 15L28 12L26 22L23 25Z",c[2])
 # Selective broad native ink/cream plane, not a military shoulder board.
 body+=seam("M5 5L10 3" if frontal else "M5 5L13 2","#b4a988",1.5)
 if habitat==1:
  body+=facet("M3 19L8 21L7 28L3 27Z M26 19L29 23L26 27L23 28Z","#9a8255")
 if habitat==2:
  body+=path("M2 6L8 2L12 7L8 14L2 11Z","#53634b")+path("M23 4L29 6L31 14L25 15Z","#69785c")
 if habitat==3:
  body+=path("M3 6L10 4L12 14L5 16L2 13Z","#927756")+path("M22 4L29 6V16L24 18Z","#a68c67")
 body+=_neck_scarf(id,view)
 return body
static func _limb(part:String,id:String,c:Array,habitat:int,far:bool)->String:
 var cloth:String=c[2] if far else c[0]
 var lit:String=c[0] if far else c[1]
 var dark:String=c[2]
 var skin:="#efb887" if not far else "#c28d62"
 var rolled:=id in ["vn_shadow","vn_gong","vn_weaver"]
 var pants:Array=TROUSERS[id]
 match part:
  "upper":
   var s:=path("M3 5L15 1L28 5L29 23L16 29L4 25Z",cloth)+facet("M4 5L15 2L27 5L16 10Z",lit)+facet("M4 7L16 11V27L5 24Z",dark)
   if rolled or habitat==1:
    s+=path("M4 18L16 22L28 17V22L16 26L4 23Z",lit)+path("M4 23L16 26L28 22V26L16 31L4 27Z",skin)
   return s
  "fore":
   if rolled:
    return path("M7 3L17 1L26 5V24L21 31L13 30L6 24Z",skin)+facet("M7 5L17 9V28L13 27L7 23Z","#bb825d")+facet("M18 5L24 5L24 11L18 13Z","#f4c596")
   var out:=path("M4 3L16 1L28 5L27 20L16 25L5 20Z",cloth)+facet("M5 3L16 2L27 5L16 10Z",lit)+facet("M5 5L16 10V23L6 19Z",dark)
   out+=path("M5 20L16 24L27 19V26L22 31L13 30L5 27Z",skin)+facet("M6 22L15 25V29L7 26Z","#b98762")
   return out
  "trouser":
   # Broad loose fabric, close to the native polygon limb silhouette,
   # no repeating modern panel seams. Different cloth independent of shirt.
   var base:String=pants[2] if far else pants[0]
   var thigh:=path("M2 5L16 1L30 5L29 28L16 31L2 28Z",base)+facet("M3 5L16 2L29 5L16 10Z",pants[1])+facet("M3 7L16 11L14 30L3 27Z",pants[2])+facet("M22 11L25 22L20 27L17 28Z",pants[2])
   if habitat==1 or rolled:thigh+=facet("M3 25L15 28L28 24V27L16 30L3 27Z","#99845c")
   if habitat==2:thigh+=facet("M3 24L16 27L28 22V27L16 30L3 27Z","#485943")
   if habitat==3:thigh+=facet("M5 12L12 14L10 22L5 19Z","#8a7355")
   return thigh
  "boot":
   # Five distinct light-clothed silhouettes use dark rubber sandals.
   if id!="vn_thunder":
    return path("M2 5L17 2L28 7L30 22L18 29L2 25Z","#302c25")+facet("M4 7L17 4L26 8L18 15L4 12Z",skin)+path("M3 12L17 16L27 10L28 14L18 20L3 17Z","#524738")+facet("M4 19L17 23L27 17V21L17 25L4 23Z",skin)+facet("M3 23L17 27L29 21V25L17 29L3 26Z","#191b17")
   return path("M2 5L17 2L28 7L30 23L17 30L2 26Z","#33352d")+path("M2 5L17 2L28 7L17 13Z","#7d795c")+facet("M3 7L17 13V28L3 25Z","#292c25")+facet("M3 24L17 27L29 21V25L17 29L3 26Z","#1d201b")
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
   # Soft sagging cloth bags replace the old hard rectangle silhouettes.
   match id:
    "vn_bamboo":
     return path("M4 9L13 4L23 6L29 11L27 23L20 29L8 28L3 22Z","#766745")+facet("M5 10L13 6L23 8L27 12L19 17L8 16Z","#b39c6d")+facet("M5 17L9 20L9 27L4 22Z","#51432d")+seam("M9 16L18 18L25 13","#615035",1.45)
    "vn_shadow":
     return path("M5 7L17 4L26 9L29 15L25 27L14 29L5 24L2 15Z","#534c36")+facet("M6 8L17 6L25 10L27 15L15 18L5 15Z","#8c7855")+facet("M6 17L14 21L14 28L6 24Z","#39392a")+seam("M12 14L16 12L21 14","#b3a477",1.25)
    "vn_weaver":
     return path("M3 9L10 4L23 5L29 11L28 22L20 29L7 27L2 20Z","#92764c")+facet("M5 9L12 6L23 7L27 12L18 16L8 15Z","#d3b478")+facet("M5 17L10 18V26L4 21Z","#59432b")+seam("M9 19L18 21L25 17 M11 23L18 25L25 21","#c0a472",1.3)
    "vn_magpie":
     return path("M7 5L18 2L26 5L29 11L29 24L23 29L13 31L4 27L2 18L4 10Z","#536347")+facet("M5 10L8 6L18 4L26 7L27 11L17 15L7 14Z","#a0a77c")+facet("M4 16L10 19L12 29L5 26Z","#354336")+seam("M13 17L18 20L25 17","#87946c",1.5)+facet("M19 21L25 19L24 24L19 26Z","#aea77d")
    "vn_thunder":
     return path("M5 7L17 2L27 6L28 21L19 29L5 24Z","#69664a")+facet("M6 7L17 4L26 7L19 13Z","#a9a77d")+facet("M5 9L18 15V27L6 23Z","#444532")
    "vn_elder":
     return path("M3 5L14 1L27 5L29 23L25 31L16 26L8 31L2 24Z","#756549")+facet("M4 5L14 2L26 6L16 11Z","#a69772")+facet("M4 7L16 12V26L8 29L3 24Z","#484833")+seam("M19 11L17 25","#bcad81",1.35)
    _:
     return path("M4 9L13 4L24 7L29 13L25 26L17 29L6 25L2 17Z","#77553a")+facet("M5 10L13 6L24 8L27 13L18 17L7 15Z","#ba9666")+facet("M4 17L10 20L10 26L4 23Z","#523b2b")+seam("M10 15L17 18L24 14","#c19e73",1.3)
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
 var c:Array=(COLORS if part=="equipment" else CLOTH_COLORS).get(id,CLOTH_COLORS["vn_bamboo"]);var body:=""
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
static func presented_texture(id:String,view:String,part:String,key:String,variant:int,far:bool=false)->Texture2D:
 var tex:Texture2D
 # Owner-approved A is the ordinary Bamboo. Other six use original clothing.
 # The visual prop texture retains exactly the old path and palette.
 if part!="equipment":
  if id=="vn_bamboo":tex=BAMBOO_CONCEPT.texture("A",view,part,key,variant,far)
  else:tex=ROLE_CLOTH.texture(id,view,part,key,variant,far)
 if tex==null:tex=texture(id,view,part,variant,far)
 return tex
static func _part(n:Node2D,id:String,variant:int,view:String,part:String,key:String,p:Vector2,size:Vector2,angle:float,flip:float,far:bool=false)->void:
 var tex:=presented_texture(id,view,part,key,variant,far)
 if not tex:return
 if n.has_method("present_part"):n.present_part(key,tex,p,size,angle,flip)
 else:
  n.draw_set_transform(p*.83,angle,Vector2(flip,1.)*.83)
  n.draw_texture_rect(tex,Rect2(-size*.5,size),false)
static func render(n:Node2D,id:String,variant:int,d:Vector2,walk:float,bob:float,attack:float,reload:float,role_active:bool=false,pose_kind:String="",pose_amount:float=0.)->void:
 var wide_hat:=id in ["vn_bamboo","vn_weaver","vn_magpie","vn_thunder"]
 var view:="front"
 if d.y<-.6:view="back" if absf(d.x)<.28 else "back3"
 elif absf(d.x)>.86:view="side"
 elif absf(d.x)>.28:view="front3"
 var flip:=-1. if d.x<0. else 1.
 var back:=view.begins_with("back");var profile:=view=="side";var diag:=view in ["front3","back3"]
 var width:=.84 if profile else (.94 if diag else 1.)
 var far_side:="left" if back!=(flip<0.) else "right";var near_side:="right" if far_side=="left" else "left"
 var dy:=bob*.55-(2.3 if role_active and id=="vn_weaver" else 0.);var yaw:=1.4 if profile else .8 if diag else 0.
 # The 12 part sizes are unchanged. Only the already-articulated pose differs.
 if id=="vn_thunder" and pose_kind=="guard":dy-=2.2*pose_amount
 if id=="vn_gong" and pose_kind=="gong":dy+=.8*pose_amount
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
 if id=="vn_thunder" and pose_kind=="guard":arm_lift-=1.6*pose_amount
 if id=="vn_gong" and pose_kind=="gong":arm_lift+=3.*pose_amount
 var reach:=pose_amount if id=="vn_shadow" and pose_kind=="tree" else 0.
 var arm_w:=9. if id=="vn_thunder" else 7.7
 if id=="vn_weaver":_part(n,id,variant,view,"role_outer","role_outer",Vector2((-10.4 if not back else -8.7)*flip,-19.2-dy),Vector2(14.5,19.),-.10*flip,flip)
 if id=="vn_magpie":_part(n,id,variant,view,"role_outer","role_outer",Vector2(-8.1*flip,-23.-dy),Vector2(12.,18.5),-.04*flip,flip)
 if id=="vn_elder":_part(n,id,variant,view,"role_outer","role_outer",Vector2(yaw*.3*flip,-12.5-dy),Vector2(20.*width,11.),0.,flip)
 _part(n,id,variant,view,"upper","upper_arm_"+far_side,Vector2(far_x,-20.-dy-2.5*reach),Vector2(arm_w,9.5),(-.18-.48*reach)*flip,flip,true)
 _part(n,id,variant,view,"fore","forearm_"+far_side,Vector2(far_x+(2.7-2.*reach)*flip,-15.5-dy-arm_lift-5.0*reach),Vector2(7.2,8.5),(-.68-.80*reach)*flip,flip,true)
 _part(n,id,variant,view,"torso","torso",Vector2(yaw*.3*flip,-19.5-dy),Vector2(torso_w,14.4),0.,flip)
 var head_w:=24.7 if id=="vn_weaver" else 21.3
 if variant==2 and not wide_hat:_part(n,id,variant,view,"wet_cowl","rain_hood",Vector2(yaw*.5*flip,-33.5-dy),Vector2(head_w+3.4,24.5),0.,flip)
 _part(n,id,variant,view,"head","head",Vector2(yaw*.5*flip,-33.5-dy),Vector2(head_w,21.1),-.05*flip*attack,flip)
 if wide_hat:
  var hat_size:=Vector2(38.,22.) if id=="vn_bamboo" else (Vector2(35.,15.5) if id=="vn_weaver" else (Vector2(30.,14.5) if id=="vn_magpie" else Vector2(34.,18.)))
  var hat_y:=-44. if id=="vn_bamboo" else (-42.0 if id=="vn_weaver" else (-41.8 if id=="vn_magpie" else -43.0))
  _part(n,id,variant,view,"hat","rain_hood",Vector2(yaw*.5*flip,hat_y-dy),hat_size,-.05*flip*attack,flip)
 if id in ["vn_bamboo","vn_shadow","vn_gong"]:
  var offset_x:float=-8.5 if id=="vn_shadow" else (-9.8 if id=="vn_weaver" else -7.5)
  var bag_size:=Vector2(11.5,12.5) if id=="vn_weaver" else Vector2(9.,10.5)
  if id=="vn_bamboo":offset_x=-10.3;bag_size=Vector2(11.5,13.)
  _part(n,id,variant,view,"role_outer","role_outer",Vector2(offset_x*flip,-12.8-dy),bag_size,-.08*flip,flip)
 if variant==1:_part(n,id,variant,view,"rice_sash","rice_sash",Vector2(7.5*flip,-11.9-dy),Vector2(8.7,8.5),.09*flip,flip)
 _part(n,id,variant,view,"upper","upper_arm_"+near_side,Vector2(near_x,-19.4-dy),Vector2(arm_w,9.5),.17*flip,flip)
 if not back or id in ["vn_magpie","vn_weaver"]:
  var prop_pos:=Vector2((5.5+yaw*.4+attack)*flip,-17.5-dy-arm_lift)
  var prop_size:=Vector2(16.5,12.) if id in ["vn_weaver","vn_magpie","vn_elder"] else (Vector2(20.,15.) if id=="vn_gong" else Vector2(18.,9.))
  _part(n,id,variant,view,"equipment","equipment",prop_pos,prop_size,-.15*flip,flip)
 _part(n,id,variant,view,"fore","forearm_"+near_side,Vector2((5.6+yaw*.3+attack)*flip,-15.-dy-arm_lift+walk*.35),Vector2(7.1,8.),.68*flip,flip)
 var scarf_size:=Vector2(18.,13.4) if id in ["vn_bamboo","vn_gong","vn_elder"] else (Vector2(14.5,10.5) if id=="vn_weaver" else Vector2(13.5,9.5))
 var scarf_x:=-4.6 if id in ["vn_bamboo","vn_gong","vn_elder"] else -3.1
 _part(n,id,variant,view,"scarf","bamboo_scarf",Vector2(scarf_x*flip,-19.2-dy),scarf_size,0.,flip)
 if not n.has_method("present_part"):n.draw_set_transform(Vector2.ZERO)
