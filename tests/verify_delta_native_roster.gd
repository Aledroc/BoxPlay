extends Node2D
const ART=preload("res://assets/factions/vietnam/vietnam_human_art.gd")
const SOV=preload("res://assets/factions/soviet/soviet_human_art.gd")
var failures:=0
var checks:=0
class Figure extends Node2D:
 var role:String
 var direction:Vector2
 var habitat:int
 var soviet:=false
 func _draw()->void:
  if soviet:SOV.render(self,role,habitat,direction,.0,0.,0.,0.,false)
  else:ART.render(self,role,habitat,direction,.0,0.,0.,0.,false)
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("DELTA_NATIVE_ROSTER_FAIL "+label)
func _ready()->void:run.call_deferred()
func _draw()->void:
 draw_rect(Rect2(0,0,1000,620),Color("#6f634d"))
 for i in 8:
  draw_line(Vector2(8,62+i*67),Vector2(955,62+i*67),Color("#b09d7a"),1.)
func run()->void:
 var args:=OS.get_cmdline_user_args()
 var scenario:=int(args[args.size()-1]) if not args.is_empty() else 1
 if scenario==1:
  var unique:Dictionary={}
  var hats:=["vn_bamboo","vn_weaver","vn_magpie","vn_thunder"]
  for id in VietnamFaction.IDS:
   for habitat in 4:
    for view in ["front","front3","side","back3","back"]:
     var key:=""
     for part in ["head","torso","upper","fore","trouser","boot","equipment","scarf"]:
      key="shin_left" if part=="trouser" else part
      var tex:=ART.presented_texture(id,view,part,key,habitat)
      ck(is_instance_valid(tex) and tex.get_width()==96,id+" "+part)
      if part=="equipment":ck(tex==ART.texture(id,view,part,habitat),"existing prop texture exact")
     if id in hats:ck(is_instance_valid(ART.presented_texture(id,view,"hat","rain_hood",habitat)),"separate hat "+id)
     if habitat==0 and view=="front3":
      var signature:=ART.presented_texture(id,view,"head","head",0).get_image().get_data().hex_encode()+ART.presented_texture(id,view,"torso","torso",0).get_image().get_data().hex_encode()
      if id in hats:signature+=ART.presented_texture(id,view,"hat","rain_hood",0).get_image().get_data().hex_encode()
      unique[signature]=id
  ck(unique.size()==7,"seven independent role silhouettes")
  var approved=load("res://assets/factions/vietnam/vietnam_bamboo_concept.gd")
  for view in ["front","front3","side","back3","back"]:
   for part in ["head","torso","upper","fore","trouser","boot","hat","scarf","role_outer"]:
    var key:String="shin_left" if part=="trouser" else str(part)
    ck(ART.presented_texture("vn_bamboo",view,part,key,0)==approved.texture("A",view,part,key,0),"approved A texture unchanged "+part)
 else:
  get_viewport().size=Vector2i(1770,1100)
  var dirs:Array[Vector2]=[Vector2.DOWN,Vector2(.707,.707),Vector2.RIGHT,Vector2(.707,-.707),Vector2.UP,Vector2(-.707,-.707),Vector2.LEFT,Vector2(-.707,.707)]
  var font:=ThemeDB.fallback_font
  var figures:Array[Figure]=[]
  var labels:Array[Label]=[]
  for r in VietnamFaction.IDS.size()+1:
   var role:String=VietnamFaction.IDS[r] if r<7 else "sov_rifle"
   var label:=Label.new();label.text=str(VietnamFaction.ROSTER.get(role,{"title":"С-7 · ЭТАЛОН"}).title);label.position=Vector2(9.,22.+r*67.);label.add_theme_font_override("font",font);label.add_theme_font_size_override("font_size",11);add_child(label);labels.append(label)
   for i in dirs.size():
    var f:=Figure.new();f.role=role;f.direction=dirs[i];f.habitat=0;f.soviet=r==7
    f.position=Vector2(122.+i*108.,61.+r*67.);f.scale=Vector2.ONE*1.35;add_child(f);figures.append(f)
  for i in 5:await get_tree().process_frame
  await RenderingServer.frame_post_draw
  var img:=get_viewport().get_texture().get_image()
  ck(img!=null and not img.is_empty(),"actual renderer frame")
  if img and not img.is_empty():
   var out:=OS.get_environment("STYLE_WORLD_OUTPUT")
   if out.is_empty():out=ProjectSettings.globalize_path("user://viet-review")
   DirAccess.make_dir_recursive_absolute(out)
   ck(img.save_png(out+"/delta_roster.png")==OK,"visual contact sheet")
   # Same draw entry, each of four habitats from front and rear diagonal.
   for r in VietnamFaction.IDS.size()+1:
    for i in dirs.size():
     var f:=figures[r*dirs.size()+i]
     f.habitat=i%4;f.direction=Vector2(.707,.707) if i<4 else Vector2(.707,-.707);f.queue_redraw()
   for i in 4:await get_tree().process_frame
   await RenderingServer.frame_post_draw
   var variants:=get_viewport().get_texture().get_image()
   ck(variants!=null and not variants.is_empty() and variants.save_png(out+"/delta_habitats.png")==OK,"four habitat geometry render")
 print("DELTA_NATIVE_ROSTER_RESULT scenario=",scenario," checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
