extends Node2D
const IDS:Array[String]=["sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer","sov_dog","sov_tank","sov_air","gijoe_ref","zombie_ref"]
const TITLES:Array[String]=["КЕДР / РЯДОВОЙ","ВИХРЬ / РАЗВЕДЧИК","РЯБЬ / СВЯЗИСТ","БАСТИОН / ТЯЖЁЛЫЙ","ВЫМПЕЛ / КОМАНДИР","СЛУЖЕБНАЯ СОБАКА","БЕРКУТ / ТАНК","СТРИЖ / САМОЛЁТ","ЭТАЛОН GIJOE","ЭТАЛОН ЗОМБИ"]
const GROUND:=Color("#857653")
var actors:Array[CreatureBase]=[]
var failures:=0
var checks:=0
var dst:=""
var heading:Label
func _ready()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("SOV_VISUAL "+msg)
func anchor(i:int)->Vector2:return Vector2(92+(i%5)*154,218+floori(i/5.)*234)
func _draw()->void:
 draw_rect(Rect2(0,0,800,600),Color("#151c14"))
 for i in IDS.size():
  var p:=anchor(i)
  draw_rect(Rect2(p.x-73,p.y-140,146,181),Color("#b4a577"))
  draw_rect(Rect2(p.x-71,p.y-138,142,177),GROUND)
func label(value:String,p:Vector2,w:float,sz:int)->Label:
 var l:=Label.new();l.text=value;l.position=p;l.size=Vector2(w,24);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 l.add_theme_font_size_override("font_size",sz);l.add_theme_color_override("font_color",Color("#f1e4bf"));l.add_theme_color_override("font_outline_color",Color("#242116"));l.add_theme_constant_override("outline_size",3)
 add_child(l);return l
func run()->void:
 dst=OS.get_environment("BL_SOV_VISUAL_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://soviet-style")
 DirAccess.make_dir_recursive_absolute(dst)
 var cam:=Camera2D.new();cam.position=Vector2(400,300);cam.zoom=get_viewport().get_visible_rect().size/Vector2(800,600);add_child(cam);cam.make_current()
 heading=label("BLACK LOTUS / СРАВНЕНИЕ СО СТИЛЕМ",Vector2(0,10),800,17)
 for i in IDS.size():
  var id:=IDS[i]
  var packed:=load("res://entities/player.tscn" if id=="gijoe_ref" else ("res://entities/zombie.tscn" if id=="zombie_ref" else "res://entities/soviet_unit.tscn")) as PackedScene
  var p:=packed.instantiate() as CreatureBase
  if id.begins_with("sov_"):p.set("role_id",id)
  if p is PlayerEntity:p.skin_id="gijoe";p.use_mouse_aim=false
  p.position=anchor(i);p.set_meta("gait_visual_id",200+i);p.set_meta("appearance_biome",2)
  add_child(p);p.set_physics_process(false);p.set_process(false);p.reset_physics_interpolation()
  if p is PlayerEntity:
   for path in ["NameLabel","ColorIndicator"]:
    var ui:=p.get_node_or_null(path) as CanvasItem
    if ui:ui.hide()
  ck(is_instance_valid(p.visual_root),"real VisualRoot "+id)
  actors.append(p);label(TITLES[i],anchor(i)+Vector2(-72,17),144,10)
 for d in 5:
  var direction:Vector2=[Vector2.DOWN,Vector2.RIGHT,Vector2.UP,Vector2(.707,.707),Vector2(.707,-.707)][d]
  var name:String=["front","side","back","diag_front","diag_back"][d]
  heading.text="BLACK LOTUS / "+["СПЕРЕДИ","СБОКУ","СЗАДИ","ТРИ ЧЕТВЕРТИ","СЗАДИ ТРИ ЧЕТВЕРТИ"][d]+" / ОДИН МАСШТАБ"
  for p in actors:p.facing_direction=direction;p.velocity=Vector2.ZERO
  for n in 10:await get_tree().process_frame
  var image:Image=await capture(name)
  if image==null:get_tree().quit(1);return
  var ref:Dictionary=profile(image,8)
  var shapes:Dictionary={}
  for i in IDS.size():
   var data:=profile(image,i)
   ck(int(data.count)>60,"visible art "+IDS[i]+" "+name)
   print("SOV_BOUNDS ",IDS[i]," ",name," ",data.rect," occupancy=",data.count," feet=",data.feet)
   if i<5:
    var ratio:float=float(data.rect.size.y)/maxf(1.,float(ref.rect.size.y))
    ck(ratio>.50 and ratio<1.90,"human scale "+IDS[i]+" "+str(ratio))
    shapes[data.shape]=true
    if d==0:ck(data.feet[0]>2 and data.feet[1]>2,"front lower silhouette "+IDS[i])
  ck(shapes.size()>=4,"distinct human silhouettes "+name)
  if d==0:
   for i in 7:actors[i].velocity=direction*75.
   for n in 4:await get_tree().process_frame
   var ga:Image=await capture("front_gait_a")
   for n in 7:await get_tree().process_frame
   var gb:Image=await capture("front_gait_b")
   if ga and gb:
    var varied:=0
    for i in 6:
     if profile(ga,i).shape!=profile(gb,i).shape:varied+=1
    ck(varied>=4,"visible locomotion")
   for p in actors:p.velocity=Vector2.ZERO
   for i in 7:
    var e:=actors[i] as SovietUnit;e.tell_left=e.tell_duration*.5;e.visual_root._attack_anim_timer=.22
   await capture("attack")
   for i in 8:actors[i].set("tell_left",0.)
 # Render the actual shared operation screen, with the separate selected region.
 for actor in actors:actor.hide()
 var screen:=load("res://screens/screen_operation.tscn").instantiate() as ScreenOperation
 var ui:=CanvasLayer.new();add_child(ui);ui.add_child(screen);screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var options:Array=[]
 for index in 4:
  var seed:=SovietFaction.mark_seed(700+index,true)
  var summary:=MissionGenerator.generate_summary(seed,5)
  options.append({"name":summary.name,"difficulty":5,"difficulty_title":"КАПИТАН","stations":summary.station_count,"seed":seed})
 screen.set_difficulty(5);screen.open_operation(options,true);screen.set_selected_mission(0)
 for n in 10:await get_tree().process_frame
 ck(screen._front_buttons[1].button_pressed and screen._board_art.texture.resource_path.contains("region_map"),"real region switch")
 ck(screen._op_modifiers_label.text.contains("СОВЕТСКИЕ"),"faction in operation briefing")
 await capture("region")
 print("SOV_VISUAL_RESULT failures=",failures," checks=",checks," output=",dst)
 get_tree().quit(0 if failures==0 else 1)
func capture(name:String)->Image:
 await get_tree().process_frame;await RenderingServer.frame_post_draw
 var image:=get_viewport().get_texture().get_image()
 if not image or image.is_empty():ck(false,"missing renderer "+name);return null
 ck(image.save_png(dst+"/"+name+".png")==OK,"framebuffer "+name)
 if image.get_size()!=Vector2i(800,600):image.resize(800,600,Image.INTERPOLATE_LANCZOS)
 return image
func profile(image:Image,index:int)->Dictionary:
 var p:=Vector2i(anchor(index))
 var left:=p.x-69;var right:=p.x+69;var top:=p.y-136;var bottom:=p.y+15
 var first:=Vector2i(800,600);var last:=Vector2i.ZERO;var hits:=0;var feet:=[0,0];var mask:=PackedByteArray();mask.resize((right-left)*(bottom-top))
 for y in range(top,bottom):
  for x in range(left,right):
   var c:=image.get_pixel(x,y)
   var difference:=absf(c.r-GROUND.r)+absf(c.g-GROUND.g)+absf(c.b-GROUND.b)
   if difference<.14:continue
   mask[(y-top)*(right-left)+x-left]=1;hits+=1
   first.x=mini(first.x,x);first.y=mini(first.y,y);last.x=maxi(last.x,x);last.y=maxi(last.y,y)
   if y>=p.y-11 and y<=p.y+5 and c.v>.16 and absi(x-p.x)>2 and absi(x-p.x)<18:feet[0 if x<p.x else 1]+=1
 var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(mask)
 return {"count":hits,"rect":Rect2i(first,last-first+Vector2i.ONE) if hits>0 else Rect2i(),"shape":ctx.finish().hex_encode(),"feet":feet}
