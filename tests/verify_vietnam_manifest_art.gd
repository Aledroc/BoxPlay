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
 if not ok:failures+=1;push_error("VIET_AUDIT_FAIL "+label)
func _ready()->void:run.call_deferred()
func _draw()->void:
 draw_rect(Rect2(0,0,1800,1200),Color("#6f634d"))
 for i in 8:
  draw_line(Vector2(15,100+i*132),Vector2(1770,100+i*132),Color("#b09d7a"),1.)
func run()->void:
 var args:=OS.get_cmdline_user_args()
 var scenario:=int(args[args.size()-1]) if not args.is_empty() else 1
 if scenario==1:
  for seed_value in [3,777,103,431,0x20000003,0x3ffffffc]:
   ck(FactionRegistry.from_seed(seed_value)==SovietFaction.INFECTED,"historic infected seed")
   var old:=SovietFaction.mark_seed(seed_value,true)
   ck(FactionRegistry.from_seed(old)==SovietFaction.SOVIET,"historic S-7 seed")
   var third:=FactionRegistry.mark_seed(seed_value,VietnamFaction.ID)
   ck(FactionRegistry.from_seed(third)==VietnamFaction.ID and (third&3)==(seed_value&3),"new side independent")
   ck(FactionRegistry.mark_seed(third,SovietFaction.INFECTED)==seed_value,"round trip")
  ck(VietnamFaction.eligible(1)==["vn_bamboo"],"first difficulty")
  ck(VietnamFaction.eligible(10).size()==7,"all roles")
  for i in 4:
   var seed_value:=FactionRegistry.mark_seed(776+i,VietnamFaction.ID)
   var summary:=MissionGenerator.generate_summary(seed_value,6)
   ck(summary.faction==VietnamFaction.ID and summary.region==VietnamFaction.REGION,"new front manifest")
   for station in summary.stations:ck(str(station.objective.id).begins_with("vn_"),"unique operation identity")
  var plan:=MissionGenerator.generate(FactionRegistry.mark_seed(777,VietnamFaction.ID),6,1)
  ck(plan.faction==VietnamFaction.ID and plan.enemy_pool.has("vn_gong"),"full plan uses new roster")
 elif scenario==2:
  var unique:Dictionary={}
  for id in VietnamFaction.IDS:
   for habitat in 4:
    for view in ["front","front3","side","back3","back"]:
     for part in ["head","torso","upper","fore","trouser","boot","equipment"]:
      var tex:=ART.texture(id,view,part,habitat)
      ck(is_instance_valid(tex) and tex.get_width()==96,id+" "+part)
      if part=="head" and habitat==0 and view=="front3":unique[tex.get_image().get_data().hex_encode()]=id
  ck(unique.size()==7,"seven original head silhouettes")
 else:
  get_viewport().size=Vector2i(1770,1100)
  var dirs:Array[Vector2]=[Vector2.DOWN,Vector2(.707,.707),Vector2.RIGHT,Vector2(.707,-.707),Vector2.UP,Vector2(-.707,-.707),Vector2.LEFT,Vector2(-.707,.707)]
  var font:=ThemeDB.fallback_font
  for r in VietnamFaction.IDS.size()+1:
   var role:String=VietnamFaction.IDS[r] if r<7 else "sov_rifle"
   var label:=Label.new();label.text=str(VietnamFaction.ROSTER.get(role,{"title":"С-7 · ЭТАЛОН"}).title);label.position=Vector2(12.,35.+r*132.);label.add_theme_font_override("font",font);label.add_theme_font_size_override("font_size",22);add_child(label)
   for i in dirs.size():
    var f:=Figure.new();f.role=role;f.direction=dirs[i];f.habitat=0;f.soviet=r==7
    f.position=Vector2(225.+i*198.,101.+r*132.);f.scale=Vector2.ONE*2.9;add_child(f)
  for i in 5:await get_tree().process_frame
  await RenderingServer.frame_post_draw
  var img:=get_viewport().get_texture().get_image()
  ck(img!=null and not img.is_empty(),"actual renderer frame")
  if img and not img.is_empty():
   var out:=OS.get_environment("STYLE_WORLD_OUTPUT")
   if out.is_empty():out=ProjectSettings.globalize_path("user://viet-review")
   DirAccess.make_dir_recursive_absolute(out)
   ck(img.save_png(out+"/delta_roster.png")==OK,"visual contact sheet")
 print("VIET_AUDIT_RESULT scenario=",scenario," checks=",checks," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
