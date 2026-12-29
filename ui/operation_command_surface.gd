extends Control
## Black Lotus's own coherent field instrument. Reads authoritative presentation
## data and never changes gameplay or sends requests. The existing map/radio
## controllers remain responsible for actual interactions.
const F:FontFile=preload("res://assets/fonts/field/IBMPlexSans-Regular.ttf")
const B:FontFile=preload("res://assets/fonts/field/IBMPlexSans-Bold.ttf")
const CREAM:=Color("#f0e7cb")
const GOLD:=Color("#ddc58c")
const MUTED:=Color("#c1c3ad")
const GREEN:=Color("#a5c280")
const RED:=Color("#e9957c")
const DARK:=Color("#141b13")
var mission:Node
var source:Node
var reveal:=0.
var _a:=1.
var _refresh:=0.
var _slot_ttl:=0.
var _selection:=""
var _radio_state:=""
var _radio_reveal:=0.
var _art:Dictionary={}
var _strat_art:Dictionary={}
var _last_layout:Dictionary={}
func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func configure(world:Node,mission_hud:Node)->void:
 mission=world;source=mission_hud
 queue_redraw()

func _process(delta:float)->void:
 if not is_instance_valid(mission):return
 _slot_ttl=maxf(0.,_slot_ttl-delta)
 var p:PlayerEntity=mission._get_local_player()
 if is_instance_valid(p) and p.operation_slots_enabled:
  var signature:=str(p.operation_selected_slot)+str(p.operation_loadout_ids())+str(p.operation_grenade_selected)
  if not _selection.is_empty() and _selection!=signature and reveal>.99:_slot_ttl=1.35
  _selection=signature
 var radio_open:bool=is_instance_valid(mission.stratagem_controller) and (mission.stratagem_controller.menu_open or not mission.stratagem_controller.armed_stratagem_id.is_empty())
 var next_reveal:=move_toward(_radio_reveal,1. if radio_open else 0.,delta*7.)
 if absf(next_reveal-_radio_reveal)>.001:queue_redraw()
 _radio_reveal=next_reveal
 _refresh-=delta
 if _refresh<=0.:
  _refresh=.05;queue_redraw()

func set_reveal(value:float)->void:
 var next:=clampf(value,0.,1.)
 if absf(reveal-next)<.001:return
 reveal=next;queue_redraw()

func update_radio_state(controller:StratagemController)->void:
 var signature:="" if not is_instance_valid(controller) else str(controller.menu_open)+controller.armed_stratagem_id+str(controller.input_buffer)
 if signature!=_radio_state:
  _radio_state=signature;queue_redraw()

func _col(c:Color,alpha:float=1.)->Color:return Color(c,c.a*_a*alpha)
func _line(a:Vector2,b:Vector2,c:Color,width:float=1.)->void:draw_line(a,b,_col(c),width,true)
func _rect(r:Rect2,c:Color)->void:draw_rect(r,_col(c),true)
func _poly(points:PackedVector2Array,c:Color)->void:draw_colored_polygon(points,_col(c))
func _plate(r:Rect2,accent:Color=GOLD,opacity:float=.72)->void:
 # Small angled field plates, tuned to the content; no big opaque screen border.
 var x:=r.position.x;var y:=r.position.y;var w:=r.size.x;var h:=r.size.y
 _poly(PackedVector2Array([Vector2(x,y),Vector2(x+w-7,y),Vector2(x+w,y+7),Vector2(x+w,y+h),Vector2(x+7,y+h),Vector2(x,y+h-7)]),Color(DARK,opacity))
 _line(Vector2(x,y),Vector2(x+minf(w*.43,83.),y),Color(accent,.70),1.5)
 _line(Vector2(x,y+5),Vector2(x,y+minf(h-5,24.)),Color(accent,.55),2.)
func _fit(value:String,max_width:float,font:Font,n:int)->String:
 if font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x<=max_width:return value
 var t:=value
 while t.length()>1 and font.get_string_size(t+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>max_width:t=t.left(t.length()-1)
 return t+"…"
func _text(pos:Vector2,value:String,n:int=13,color:Color=CREAM,bold:bool=false,width:float=-1,align:int=HORIZONTAL_ALIGNMENT_LEFT)->void:
 var f:Font=B if bold else F
 var t:=_fit(value,width,f,n) if width>0. else value
 draw_string_outline(f,pos,t,align,width,n,2,_col(Color("#101710"),.94))
 draw_string(f,pos,t,align,width,n,_col(color))
func _right(pos:Vector2,value:String,n:int=13,c:Color=CREAM,bold:bool=false)->void:
 var f:Font=B if bold else F
 _text(pos-Vector2(f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x,0),value,n,c,bold)
func _wrap(value:String,max_width:float,n:int,font:Font=F)->Array[String]:
 # Measure the exact face we draw. Never discard an instruction at a line cap.
 var out:Array[String]=[]
 for paragraph in value.split("\n"):
  var line:=""
  for word in paragraph.split(" ",false):
   var candidate:=(line+" "+word).strip_edges()
   if font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x<=max_width:
    line=candidate
    continue
   if not line.is_empty():out.append(line);line=""
   # Long unbroken strings still need to fit without losing characters.
   for i in word.length():
    var glyph:=word.substr(i,1)
    if not line.is_empty() and font.get_string_size(line+glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>max_width:
     out.append(line);line=""
    line+=glyph
  if not line.is_empty():out.append(line)
 return out
func _diamond(center:Vector2,r:float,c:Color,filled:bool=false)->void:
 var pts:=PackedVector2Array([center+Vector2(0,-r),center+Vector2(r,0),center+Vector2(0,r),center+Vector2(-r,0)])
 if filled:_poly(pts,c)
 else:
  pts.append(pts[0]);draw_polyline(pts,_col(c),1.5,true)
func _bar(r:Rect2,ratio:float,c:Color,segments:int=0)->void:
 _rect(r,Color("#080d09"))
 var inner:=r.grow(-1.)
 if inner.size.x<=0 or inner.size.y<=0:return
 if segments<=1:
  _rect(Rect2(inner.position,Vector2(inner.size.x*clampf(ratio,0.,1.),inner.size.y)),c)
 else:
  var gap:=2.;var sw:float=(inner.size.x-gap*float(segments-1))/float(segments)
  for i in segments:
   var amount:=clampf(ratio*segments-i,0.,1.)
   _rect(Rect2(inner.position+Vector2(i*(sw+gap),0),Vector2(sw,inner.size.y)),Color("#394233"))
   if amount>0.:_rect(Rect2(inner.position+Vector2(i*(sw+gap),0),Vector2(sw*amount,inner.size.y)),c)
func _health(p:PlayerEntity)->Color:
 var r:=p.health/maxf(1.,p.max_health)
 return RED if r<.30 else (GOLD if r<.62 else GREEN)
func _weapon_art(id:String)->Texture2D:
 if id.is_empty():return null
 if _art.has(id):return _art[id]
 var resolved:=WeaponData.resolve_id(id)
 for path in ["res://assets/utility/machete.svg" if id=="machete" else "", "res://assets/weapons/held_hd/"+id+".png","res://assets/weapons/held_hd/"+resolved+".png",WeaponData.get_icon_path(id)]:
  if not path.is_empty() and ResourceLoader.exists(path):
   _art[id]=load(path) as Texture2D;return _art[id]
 _art[id]=null
 return null
func _strat_icon(id:String)->Texture2D:
 if not _strat_art.has(id):_strat_art[id]=StratagemData.load_icon(id)
 return _strat_art[id]
func _icon(tex:Texture2D,r:Rect2,tint:Color=Color.WHITE)->void:
 if not is_instance_valid(tex):return
 var dims:=tex.get_size()
 if dims.x<=0 or dims.y<=0:return
 var s:=minf(r.size.x/dims.x,r.size.y/dims.y)
 var fit:=dims*s
 draw_texture_rect(tex,Rect2(r.get_center()-fit*.5,fit),false,_col(tint))
func _cross(p:Vector2,c:Color,n:float=8.)->void:
 _rect(Rect2(p-Vector2(n*.5,n*.16),Vector2(n,n*.32)),c)
 _rect(Rect2(p-Vector2(n*.16,n*.5),Vector2(n*.32,n)),c)
func _grenade(p:Vector2,c:Color)->void:
 _poly(PackedVector2Array([p+Vector2(-4,-2),p+Vector2(-2,-5),p+Vector2(3,-5),p+Vector2(5,-2),p+Vector2(5,5),p+Vector2(1,7),p+Vector2(-4,4)]),c)
 _line(p+Vector2(-1,-5),p+Vector2(-1,-8),c,2.)
 _line(p+Vector2(-1,-8),p+Vector2(4,-8),c,1.5)
func _arrow(center:Vector2,d:String,c:Color)->void:
 var v:=Vector2.UP
 match d:
  "D":v=Vector2.DOWN
  "L":v=Vector2.LEFT
  "R":v=Vector2.RIGHT
 var side:=v.orthogonal()
 _poly(PackedVector2Array([center+v*5,center-v*1+side*5,center-v*1+side*2,center-v*5+side*2,center-v*5-side*2,center-v*1-side*2,center-v*1-side*5]),c)
func _slot_mark(pos:Vector2,slot:int,c:Color)->void:
 _poly(PackedVector2Array([pos,pos+Vector2(19,0),pos+Vector2(19,13),pos+Vector2(15,17),pos+Vector2(0,17)]),c)
 draw_string(B,pos+Vector2(6,13),str(slot),HORIZONTAL_ALIGNMENT_LEFT,-1,12,_col(DARK))
func _local_weapon_id(p:PlayerEntity)->String:
 if p.operation_slots_enabled and p.operation_selected_slot==4:return "machete"
 return p.active_weapon.weapon_id if is_instance_valid(p.active_weapon) else ""
func _reserve_header()->void:
 var x:=14.;var y:=14.;var w:=174.
 _plate(Rect2(x,y,w,34.),GOLD,.58)
 var jammed:bool=mission.is_stratagems_blocked()
 _text(Vector2(x+8,y+13),"РАДИОСЕТЬ",9,MUTED,true)
 _text(Vector2(x+8,y+27),"СВЯЗЬ ПОДАВЛЕНА" if jammed else "CTRL · ВЫЗОВ",11,RED if jammed else CREAM,true,w-56.)
 _right(Vector2(x+w-7,y+14),"%d/%d"%[mission.reinforcements_left,mission.reinforcements_max],13,GREEN if mission.reinforcements_left>3 else RED,true)
 _right(Vector2(x+w-7,y+27),"РЕЗЕРВ",9,MUTED)
 _last_layout["radio_header"]=Rect2(x,y,w,34.)

func objective_bottom()->float:
 return maxf(133.,maxf(Rect2(_last_layout.get("objective",Rect2())).end.y,Rect2(_last_layout.get("side_brief",Rect2())).end.y)+8.)

func _near_task(p:PlayerEntity)->bool:
 if not is_instance_valid(p) or p.is_dead or p.airlift_active or mission.phase!="station":return false
 var i:int=mission.station_index
 if i<0 or i>=mission.objectives.size():return false
 var task:MissionObjective=mission.objectives[i]
 if task.done or task.failed:return false
 if task.mode=="rescue":
  var guide:Dictionary=mission.rescue_guidance(task,p)
  if not guide.is_empty() and not guide.owned.is_empty():return true
 if task.mode=="search":
  var guide:Dictionary=mission.search_guidance(task,p)
  if not guide.is_empty() and bool(guide.carrying):return true
 # The entrance ring is the existing server trigger; once the objective is
 # active, its confirmed route/cargo/convoy marker is also part of the task.
 # Never reveal its hidden instruction merely because another peer is near.
 var radius:float=mission.STATION_TRIGGER
 if p.global_position.distance_to(task.zone)<=radius:return true
 if bool(task.state.get("started",false)):
  return p.global_position.distance_to(_objective_target(p))<=radius
 return false

func _objective(p:PlayerEntity)->void:
 var map_open:bool=source._tactical_panel.visible
 var extraction:bool=mission.phase=="extraction"
 if not map_open and not extraction and not _near_task(p):return
 var w:=minf(238.,size.x*.30);var x:=size.x-w-14.;var y:=14.
 var title:String=source.active_task_label.text if is_instance_valid(source.active_task_label) else "ПРИКАЗ"
 var codename:=title
 var desc:String=source.active_desc_label.text if is_instance_valid(source.active_desc_label) else ""
 var station_count:String=source.station_count_label.text if is_instance_valid(source.station_count_label) else ""
 station_count=station_count.replace("ЗАДАНИЯ","").replace("ЦЕЛЬ","").strip_edges().trim_prefix("·").strip_edges()
 var extraction_timer:float=-1.
 if extraction:
  title="ЭВАКУАЦИЯ"
  desc=mission.extraction_order_text()
  if mission.extraction_state=="holding" or mission.extraction_heli_touchdown():extraction_timer=mission.extraction_timer
 elif title.is_empty() or title=="-":title="КОНТАКТ С ШТАБОМ"
 elif mission.station_index>=0 and mission.station_index<mission.objectives.size() and not desc.begins_with("Подойдите к месту задания"):
  var task:MissionObjective=mission.objectives[mission.station_index]
  if not desc.is_empty() and bool(task.state.get("started",false)):
   title=str(task.definition.get("title",title))
   if task.mode=="search":
    var guide:Dictionary=mission.search_guidance(task,p)
    if not guide.is_empty() and bool(guide.carrying):
     desc=desc.split("· сектора")[0].strip_edges()+" · к маяку; G — положить"
 if not map_open:
  _field_objective(title,desc,extraction,extraction_timer)
  return
 var lines:=_wrap(desc,w-28.,12)
 var title_width:=w-85. if map_open or extraction_timer>=0. else w-38.
 var title_lines:=_wrap(title.to_upper(),title_width,16,B)
 var title_extra:=maxi(0,title_lines.size()-1)*19.
 var frac:float=source.progress_bar.value/100. if is_instance_valid(source.progress_bar) else 0.
 var progress:=frac>.001 and frac<.999 and not extraction
 # The full objective title is shown below; the header is a short category,
 # not a second, truncated copy of that title.
 var header:="ОП. "+str(mission.mission_name).to_upper() if map_open else ("ПРИКАЗ · ЭВАКУАЦИЯ" if extraction else ("ЗАДАЧА · "+codename.to_upper() if codename!=title and not codename.is_empty() and codename!="-" else "ЗАДАЧА"))
 var task_timer:float=mission.current_task_timer() if not extraction else -1.
 var header_width:=w-70. if task_timer>0. else w-18.
 var header_lines:=_wrap(header,header_width,11,B)
 var header_extra:=maxi(0,header_lines.size()-1)*13.
 var height:=57.+header_extra+title_extra+maxi(lines.size(),1)*15.+(12. if progress else 0.)
 if map_open:height+=minf(source.station_rows.size(),4)*17.+12.
 var box:=Rect2(x,y,w,height)
 _plate(box,GOLD,.74)
 for i in header_lines.size():_text(Vector2(x+10,y+15.+i*13.),header_lines[i],11,MUTED,true,header_width)
 if task_timer>0.:
  var total:=ceili(task_timer)
  _right(Vector2(x+w-9,y+19),"%02d:%02d"%[total/60,total%60],20,CREAM,true)
  _last_layout["task_timer"]=Rect2(x+w-69,y+2,61.,22.)
 _line(Vector2(x+10,y+25+header_extra),Vector2(x+w-10,y+25+header_extra),Color(GOLD,.3))
 _diamond(Vector2(x+17,y+40+header_extra),6.,GOLD)
 for i in title_lines.size():_text(Vector2(x+29,y+45.+header_extra+i*19.),title_lines[i],16,CREAM,true,title_width)
 if extraction_timer>=0.:
  var total:=maxi(0,ceili(extraction_timer))
  _right(Vector2(x+w-10,y+44+header_extra),"%02d:%02d"%[total/60,total%60],15,MUTED if mission.extraction_state=="holding" and not mission.extraction_hold_has_squad() else GOLD,true)
 elif map_open:_right(Vector2(x+w-10,y+44+header_extra),station_count,12,GOLD,true)
 var yy:=y+61.+header_extra+title_extra
 for line in lines:
  _text(Vector2(x+12,yy),line,12,CREAM,false,w-22.);yy+=15.
 if progress:
  _bar(Rect2(x+12,yy-5,w-60,5),frac,GOLD)
  _right(Vector2(x+w-11,yy+1),"%d%%"%roundi(frac*100.),11,GOLD,true);yy+=12.
 if map_open:
  _line(Vector2(x+10,yy-3),Vector2(x+w-10,yy-3),Color(GOLD,.25));yy+=10.
  for i in source.station_rows.keys():
   var row:Dictionary=source.station_rows[i];var done:bool=row.get("done",false)
   var active:bool=int(i)==source._active_index and not done
   _diamond(Vector2(x+17,yy-4),4.,GREEN if done else GOLD if active else MUTED,done or active)
   _text(Vector2(x+28,yy),row.title.text,12,CREAM if active else MUTED,active,w-95)
   if not row.status.text.is_empty():_right(Vector2(x+w-10,yy),_fit(row.status.text,62,F,10),10,GREEN if done else MUTED)
   yy+=17.
 _last_layout["objective"]=box
 _last_layout["objective_lines"]=lines
 _last_layout["objective_title_lines"]=title_lines
# In motion the player's attention belongs to the world. The tablet is
# the intentional expanded view; only two action lines appear in the field.
func _field_objective(title:String,desc:String,extraction:bool,extraction_timer:float)->void:
 var w:=minf(218.,size.x*.29)
 var x:=size.x-w-14.;var y:=14.
 var timer:float=extraction_timer if extraction else mission.current_task_timer()
 var content_width:=w-20.
 var title_width:=content_width-(47. if timer>=0. else 0.)
 var title_all:=_wrap(title.to_upper(),title_width,13,B)
 var titles:Array[String]=title_all.slice(0,2)
 if title_all.size()>titles.size():
  titles[titles.size()-1]=_fit(titles.back()+"…",title_width,B,13)
 var full:=_wrap(desc,content_width,12,F)
 var lines:Array[String]=full.slice(0,2)
 var folded:=full.size()>lines.size() or title_all.size()>titles.size()
 if full.size()>lines.size():
  lines[lines.size()-1]=_fit(lines.back().trim_suffix(".")+"…",content_width,F,12)
 var frac:float=source.progress_bar.value/100. if is_instance_valid(source.progress_bar) else 0.
 var progress:=frac>.001 and frac<.999 and not extraction
 var height:=9.+maxi(1,titles.size())*15.+lines.size()*14.+(12. if folded else 0.)+(9. if progress else 0.)
 var box:=Rect2(x,y,w,height)
 _plate(box,GOLD,.62)
 var yy:=y+13.
 for line in titles:
  _text(Vector2(x+9,yy),line,13,CREAM,true,title_width);yy+=15.
 if timer>=0.:
  var total:=maxi(0,ceili(timer))
  _right(Vector2(x+w-8,y+14.),"%02d:%02d"%[total/60,total%60],12,GOLD,true)
  if not extraction:_last_layout["task_timer"]=Rect2(x+w-50,y+2,43.,15.)
 for line in lines:
  _text(Vector2(x+9,yy),line,12,CREAM,false,content_width);yy+=14.
 if progress:
  _bar(Rect2(x+9,yy-5,w-49,4),frac,GOLD)
  _right(Vector2(x+w-8,yy)," %d%%"%roundi(frac*100.),10,GOLD,true);yy+=9.
 if folded:_right(Vector2(x+w-8,yy-1.),"TAB · ПОДРОБНО",10,MUTED,true)
 _last_layout["objective"]=box
 _last_layout["objective_lines"]=lines
 _last_layout["objective_title_lines"]=titles
 _last_layout["objective_folded"]=folded
 _last_layout["objective_full_text"]=desc

func _objective_target(p:PlayerEntity)->Vector2:
 if mission.phase=="extraction":return mission.extraction_navigation_pos(p)
 var index:int=mission.station_index
 if index>=0 and index<mission.objectives.size() and mission.objectives[index].mode=="deliver":
  var guide:Dictionary=mission.dispatch_guidance(mission.objectives[index],p)
  if not guide.is_empty():return Vector2(guide.target)
 if index>=0 and index<mission.objectives.size() and mission.objectives[index].mode=="flag":
  var guide:Dictionary=mission.capture_guidance(mission.objectives[index],p)
  if not guide.is_empty():return Vector2(guide.target)
 if is_instance_valid(source.tactical_map):
  var data:Array=source.tactical_map.objective_data
  if index>=0 and index<data.size():return data[index].get("pos",p.global_position)
 if index>=0 and index<mission.objectives.size():return mission.objectives[index].zone
 return p.global_position
func _navigation_title()->String:
 if mission.phase=="extraction":
  if mission.reserve_extraction_available() and mission.extraction_navigation_pos(mission._get_local_player())==mission._console_at_pad(mission.landing_pos):return "Резервная эвакуация"
  return "Терминал эвакуации" if mission.extraction_state=="idle" else "Вертолёт"
 var i:int=mission.station_index
 if mission.phase=="station" and i>=0 and i<mission.objectives.size():
  if is_instance_valid(source.tactical_map):
   var data:Array=source.tactical_map.objective_data
   if i<data.size() and bool(data[i].get("terminal_ready",false)):
    return "Терминал · "+str(data[i].get("terminal_caption","")).capitalize()
  var task:MissionObjective=mission.objectives[i]
  if task.mode=="rescue":
   var guide:Dictionary=mission.rescue_guidance(task,mission._get_local_player())
   if not guide.is_empty():return str(guide.title)
  if task.mode=="search":
   var guide:Dictionary=mission.search_guidance(task,mission._get_local_player())
   if not guide.is_empty():return str(guide.title)
  if task.mode=="deliver":
   var guide:Dictionary=mission.dispatch_guidance(task,mission._get_local_player())
   if not guide.is_empty():return "Доставка · "+str(guide.title).to_lower()
  if task.mode=="flag":
   var guide:Dictionary=mission.capture_guidance(task,mission._get_local_player())
   if not guide.is_empty():return "Пост · "+str(guide.title).to_lower()
  return str(task.definition.get("title",mission._station_codename(i))).capitalize()
 return "Маршрут"
func _tracked_optional()->Dictionary:
 if not source.has_method("tracked_side") or mission.phase not in ["station","extraction"]:return {}
 if mission.phase=="extraction" and mission.extraction_state!="idle":return {}
 # A visible record currently being carried outranks the optional
 # selection only for delivery. Restore the user's own selection after.
 if is_instance_valid(source.tactical_map):
  for entry in source.tactical_map.objective_data:
   if bool(entry.get("delivery_active",false)):return entry
 var side:Dictionary=source.tracked_side()
 return source.tracked_find() if side.is_empty() else side

# Use the same observed map record for the local brief and auto-course.
# No selection is written: leaving the area restores the normal route.
func _nearby_optional(p:PlayerEntity)->Dictionary:
 if not is_instance_valid(p) or p.is_dead or p.airlift_active or not is_instance_valid(source.tactical_map):return {}
 var nearest:=180.
 var job:Dictionary={}
 for obj in source.tactical_map.objective_data:
  if not bool(obj.get("optional",false)) or (bool(obj.get("done",false)) and not bool(obj.get("resource_available",false))):continue
  var d:float=p.global_position.distance_to(Vector2(obj.pos))
  if d<nearest:nearest=d;job=obj
 return job

func _course_optional(p:PlayerEntity)->Dictionary:
 var selected:=_tracked_optional()
 if not selected.is_empty():
  return {} if bool(selected.get("background_processing",false)) else selected
 # During evac, manual optional selection remains possible while idle,
 # but an incidental nearby task must never divert the route.
 if mission.phase!="station" or p.carrying_cargo or _near_task(p) or not source.tracked_main().is_empty():return {}
 var job:=_nearby_optional(p)
 return {} if bool(job.get("background_processing",false)) else job

func _side_brief(p:PlayerEntity)->void:
 if mission.phase not in ["station","extraction"] or (mission.phase=="extraction" and mission.extraction_state!="idle"):return
 var job:=_tracked_optional()
 var map_open:bool=source._tactical_panel.visible
 if job.is_empty():job=_nearby_optional(p)
 if job.is_empty():return
 if not map_open and _last_layout.has("objective") and _tracked_optional().is_empty():return
 var w:=minf(238.,size.x*.30);var x:=size.x-w-14.
 var y:=Rect2(_last_layout.get("objective",Rect2())).end.y+8. if _last_layout.has("objective") else 14.
 var resource:=bool(job.get("resource_available",false))
 var finding:=bool(job.get("finding",false))
 var rest:=resource and str(job.get("resource_kind","stock"))=="rest"
 var benefit:="В привале: пауза новых волн" if rest else (str(job.get("benefit","")) if not resource else "")
 var title_lines:=_wrap(str(job.get("title",job.codename)).to_upper(),w-20.,13,B)
 var status_lines:=_wrap(str(job.get("status","")),w-20.,11,F)
 var benefit_lines:Array[String]=[]
 if map_open:benefit_lines=_wrap(benefit,w-20.,10,F)
 if not map_open and status_lines.size()>2:
  status_lines=status_lines.slice(0,2)
  status_lines[1]=_fit(status_lines[1]+"…",w-20.,F,11)
 var extra:=maxi(0,title_lines.size()-1)*16.+maxi(0,status_lines.size()-1)*14.+benefit_lines.size()*14.
 # At low resolutions the map already communicates selected route status.
 if map_open and y+62.+extra>source._tactical_panel.position.y-8.:return
 var box:=Rect2(x,y,w,62.+extra)
 var color:=Color("#d0bd7c")
 _plate(box,color,.78)
 _text(Vector2(x+10,y+13),"НАХОДКА" if finding else ("ПЕРЕДЫШКА" if rest else ("ПОЛЕВОЙ РЕСУРС" if resource else "ПОБОЧНАЯ ЦЕЛЬ")),9,color,true,w-70.)
 var stock_caption:="%dс"%int(job.get("resource_count",0)) if rest else "ЗАПАС %d/%d"%[int(job.get("resource_count",0)),int(job.get("resource_capacity",3))]
 _right(Vector2(x+w-9,y+13),("ПРИПАСЫ" if bool(job.get("finding_stock",false)) else "ТРОФЕЙ") if finding else (stock_caption if resource else ("+%d XP"%int(job.get("reward",0)) if int(job.get("reward",0))>=0 else "? XP")),10,color,true)
 var yy:=y+29.
 for line in title_lines:
  _text(Vector2(x+10,yy),line,13,CREAM,true,w-20.);yy+=16.
 for line in status_lines:
  _text(Vector2(x+10,yy-1.),line,11,CREAM,false,w-20.);yy+=14.
 for line in benefit_lines:
  _text(Vector2(x+10,yy-1.),line,10,color,false,w-20.);yy+=14.
 if not finding:_bar(Rect2(x+10,y+52+extra,w-20.,4.),float(job.get("resource_count",0))/maxf(1.,float(job.get("resource_capacity",3))) if resource else float(job.get("progress",0.)),color)
 _last_layout["side_brief"]=box

# True map-relative heading. North and south are no longer identical
# just because their horizontal coordinate is zero.
func route_bearing(target:Vector2)->Dictionary:
 var reached:=target.length_squared()<1.
 if reached:return {"reached":true,"degree":-1,"cardinal":"НА МЕСТЕ","direction":Vector2.ZERO}
 var dir:=target.normalized()
 var degree:=posmod(roundi(rad_to_deg(dir.angle())+90.),360)
 var cardinals:=["С","СВ","В","ЮВ","Ю","ЮЗ","З","СЗ"]
 return {"reached":false,"degree":degree,"cardinal":cardinals[posmod(roundi(float(degree)/45.),8)],"direction":dir}

func _course_record(p:PlayerEntity)->Dictionary:
 var tracked:=_course_optional(p)
 if tracked.is_empty() and mission.phase=="station" and not p.carrying_cargo:
  tracked=source.tracked_main()
 return tracked

func _bearing(p:PlayerEntity)->void:
 var x:=size.x*.5;var top:=14.;var w:=minf(280.,size.x*.31)
 var r:=Rect2(x-w*.5,top,w,38)
 _plate(r,GOLD,.58)
 var tracked:=_course_record(p)
 var main_selected:=int(tracked.get("main_index",-1))>=0
 var title:=_navigation_title() if tracked.is_empty() else ("Терминал · "+str(tracked.get("terminal_caption","")).capitalize() if bool(tracked.get("terminal_ready",false)) else str(tracked.codename).capitalize())
 var route_color:=GOLD if tracked.is_empty() else Color("#d0bd7c")
 var target:Vector2=(Vector2(tracked.pos) if not tracked.is_empty() else _objective_target(p))-p.global_position
 var bearing_record:=route_bearing(target)
 var dir:Vector2=bearing_record.direction
 var reached:bool=bearing_record.reached
 var has_route:bool=not tracked.is_empty() or mission.phase=="extraction" or (mission.phase=="station" and mission.station_index>=0 and mission.station_index<mission.objectives.size())
 var heading:="%s %03d°"%[bearing_record.cardinal,int(bearing_record.degree)] if not reached else "НА МЕСТЕ"
 if not has_route:heading="ОЖИДАНИЕ"
 _text(Vector2(r.position.x+9,top+12),"КУРС · НАХ." if bool(tracked.get("finding",false)) else ("КУРС · ОСН." if main_selected else ("КУРС · ПОБОЧ." if not tracked.is_empty() else "КУРС")),10,MUTED,true,w*.36)
 _right(Vector2(r.end.x-9,top+12),heading,11,route_color,true)
 # A map-aligned dial with a two-dimensional arrow, readable independent
 # of player aim/facing direction. Up on screen is north on the map.
 var dial:=Vector2(x,top+12.)
 draw_arc(dial,9.5,0.,TAU,32,_col(Color(MUTED,.65)),1.,true)
 for v in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
  _line(dial+v*7.,dial+v*10.,MUTED,1.)
 if not has_route:
  _line(dial+Vector2(-3,0),dial+Vector2(3,0),MUTED,1.)
 elif reached:
  _diamond(dial,4.,route_color,true)
 else:
  var tip:=dial+dir*9.
  var back:=dial-dir*5.
  var wing:=Vector2(-dir.y,dir.x)*4.
  _line(dial-dir*7.,dial+dir*3.,route_color,2.)
  _poly(PackedVector2Array([tip,back+wing,dial+dir*1.,back-wing]),route_color)
 var distance:="%d ед."%roundi(target.length()) if has_route else "—"
 _text(Vector2(r.position.x+9,top+31),title,12,CREAM,true,w-90.)
 _right(Vector2(r.end.x-9,top+31),distance,12,route_color,true)
 _last_layout["navigation_side_index"]=int(tracked.get("side_index",-1))
 _last_layout["navigation_main_index"]=int(tracked.get("main_index",-1))
 _last_layout["navigation_title"]=title
 _last_layout["navigation_distance"]=roundi(target.length())
 _last_layout["navigation_bearing"]=int(bearing_record.degree)
 _last_layout["navigation_direction"]=dir
 _last_layout["navigation_cardinal"]=str(bearing_record.cardinal)
 _last_layout["navigation_at_target"]=reached and has_route
 for teammate in mission.players:
  if not is_instance_valid(teammate) or teammate==p or teammate.is_dead:continue
  var relative:Vector2=teammate.global_position-p.global_position
  if relative.length_squared()<1.:continue
  draw_circle(dial+relative.normalized()*14.,2.,_col(teammate.get_slot_color()),true)
 _last_layout["bearing"]=r

# Only generic legacy display words are translated. Proper model names,
# user callsigns, inventory IDs and saved values stay unchanged.
func _display_item_name(name:String)->String:
 var names:Dictionary={"pistol":"Пистолет","shotgun":"Дробовик","grenade":"Граната","barrel":"Бочка","wall":"Стена","rocket":"Ракетница","mine":"Мина","railgun":"Рельсотрон","m2a1 flamethrower":"Огнемёт M2A1"}
 return str(names.get(name.to_lower(),name))
func _display_player(name:String)->String:
 if name=="Player":return "Игрок"
 if name.begins_with("Player ") and name.substr(7).is_valid_int():return "Игрок "+name.substr(7)
 return name
func _squad_status(p:PlayerEntity)->Rect2:
 var list:Array[PlayerEntity]=[]
 for each in mission.players:
  if is_instance_valid(each) and each!=p:list.append(each)
 var r:=Rect2(14.,size.y-14.-78.,218.,78.)
 var y:=r.position.y-list.size()*24.-(8. if not list.is_empty() else 0.)
 for other in list:
  var row:=Rect2(r.position.x,y,r.size.x,21.)
  var tint:Color=other.get_slot_color()
  _plate(row,tint,.54)
  _slot_mark(row.position+Vector2(4,2),other.player_index,tint)
  _text(row.position+Vector2(29,13.),_display_player(str(other.player_name)),12,CREAM,true,88.)
  if other.is_dead or other.airlift_active:
   _right(Vector2(row.end.x-7,row.position.y+14.),"В ПУТИ" if other.airlift_active else "ПОГИБ",11,GOLD if other.airlift_active else RED,true)
  else:
   _icon(_weapon_art(_local_weapon_id(other)),Rect2(row.position+Vector2(117,1),Vector2(34,17)))
   _bar(Rect2(row.position+Vector2(156,7),Vector2(row.size.x-164,8)),other.health/maxf(1.,other.max_health),_health(other),4)
  y+=24.
 var c:=p.get_slot_color()
 _plate(r,c,.78)
 _slot_mark(r.position+Vector2(8,7),p.player_index,c)
 _text(r.position+Vector2(33,19),_display_player(str(p.player_name)).to_upper(),12,CREAM,true,88.)
 _right(Vector2(r.end.x-8,r.position.y+19),"ОПЕРАТИВНИК",10,MUTED)
 var wid:=_local_weapon_id(p)
 var weapon_name:="МАЧЕТЕ" if wid=="machete" else (_display_item_name(p.active_weapon.weapon_name).to_upper() if is_instance_valid(p.active_weapon) else "БЕЗ СНАРЯЖЕНИЯ")
 _icon(_weapon_art(wid),Rect2(r.position+Vector2(9,24),Vector2(65,30)))
 _text(r.position+Vector2(76,32),("%d  "%p.operation_selected_slot if p.operation_slots_enabled else "")+weapon_name,12,MUTED,true,r.size.x-86.)
 var readout:="ЛКМ" if wid=="machete" else "—"
 var detail:=""
 if is_instance_valid(p.active_weapon):
  var weapon:WeaponBase=p.active_weapon
  if weapon.is_reloading:readout="ПЕРЕЗАРЯДКА"
  elif weapon.uses_magazines():
   readout="%d/%d"%[weapon.mag_ammo,weapon.mag_size]
   detail="× %d"%weapon.magazines_left if weapon.magazines_left>=0 else "∞"
  else:readout=str(weapon.ammo) if weapon.ammo<WeaponBase.INFINITE_AMMO else "∞"
 _text(r.position+Vector2(76,51),readout,18 if not weapon_name=="МАЧЕТЕ" else 15,RED if p.is_dead else CREAM,true,r.size.x-86.)
 if not detail.is_empty():_right(Vector2(r.end.x-9,r.position.y+48),detail,13,GOLD,true)
 _cross(r.position+Vector2(15,64),GREEN,10.)
 _text(r.position+Vector2(24,68),"%d/%d"%[p.medkits,PlayerEntity.MAX_MEDKITS],12,CREAM,true)
 _grenade(r.position+Vector2(65,63),GOLD)
 var grenade_count:="—"
 if p.operation_slots_enabled and is_instance_valid(p.operation_grenade):grenade_count=str(p.operation_grenade.ammo)
 _text(r.position+Vector2(74,68),grenade_count,12,CREAM,true)
 _text(r.position+Vector2(105,68),"%d"%roundi(p.health),12,_health(p),true)
 _bar(Rect2(r.position+Vector2(133,60),Vector2(r.size.x-142,9)),p.health/maxf(1.,p.max_health),_health(p),6)
 var total:=Rect2(r.position.x,r.position.y-list.size()*24.-(8. if not list.is_empty() else 0.),r.size.x,r.size.y+list.size()*24.+(8. if not list.is_empty() else 0.))
 _last_layout["squad"]=total
 return total

func _slot_strip(p:PlayerEntity,squad:Rect2)->void:
 if not p.operation_slots_enabled or (_slot_ttl<=0. and not p.operation_grenade_selected):return
 var prev:=_a
 if not p.operation_grenade_selected:_a*=smoothstep(0.,.26,_slot_ttl)
 var ids:=p.operation_loadout_ids();var counts:=p.operation_loadout_ammo()
 var x:=squad.end.x+10.;var y:=size.y-14.-48.
 for i in 5:
  var row:=Rect2(x+i*46.,y,43.,48.)
  var current:bool=(i<4 and not p.operation_grenade_selected and p.operation_selected_slot==i+1) or (i==4 and p.operation_grenade_selected)
  _plate(row,GOLD if current else MUTED,.82 if current else .52)
  _text(row.position+Vector2(4,12),str(i+1) if i<4 else "G",10,GOLD if current else MUTED,true)
  var id:String=str(ids[i]) if i<3 else ("machete" if i==3 else str(ids[3]))
  _icon(_weapon_art(id),Rect2(row.position+Vector2(4,12),Vector2(35,21)))
  var amount:="ЛКМ" if i==3 else ("—" if id.is_empty() else str(counts[i] if i<3 else counts[3]))
  _text(row.position+Vector2(4,42),amount,10,CREAM,true)
 if p.operation_grenade_selected:
  var note:=Rect2(x,y-22.,227.,20.)
  _plate(note,GOLD,.86)
  _text(note.position+Vector2(7,14),"ЛКМ: накопить/бросить · ПКМ отменить" if not mission._is_lan_client() else "G: ЛКМ подтвердить · ПКМ отменить",10,CREAM,true,216.)
  _last_layout["inventory_confirmation"]=note
 _a=prev
 _last_layout["slots"]=Rect2(x,y,227.,48.)

func _radio(squad:Rect2)->void:
 var c:StratagemController=mission.stratagem_controller
 if not is_instance_valid(c):return
 var armed:=not c.armed_stratagem_id.is_empty()
 if not armed and not c.menu_open:return
 var w:=minf(269.,size.x*.37)
 var ids:Array[String]=[c.armed_stratagem_id] if armed else c.slots
 var row_h:=27.;var h:=24.+row_h*ids.size()*_radio_reveal
 var y:=62.
 var box:=Rect2(14.,y,w,h)
 _plate(box,GOLD,.84)
 _text(box.position+Vector2(10,16),"ВЫЗОВ ПОДГОТОВЛЕН" if armed else "РАДИО · КОМАНДЫ",12,GOLD,true)
 _right(Vector2(box.end.x-7,box.position.y+16),"ЛКМ / ПКМ" if armed else "CTRL",11,MUTED,true)
 for i in ids.size():
  var exposed:=clampf(_radio_reveal*ids.size()-i,0.,1.)
  if exposed<.98:continue
  var id:String=ids[i];var def:=StratagemData.get_stratagem(id)
  var avail:Dictionary=c.is_stratagem_available(id,mission)
  var usable:=bool(avail.get("ok",false))
  var combo:Array=def.get("combo",[])
  var valid_prefix:bool=usable and StratagemController._is_prefix(c.input_buffer,combo)
  var active:=armed or valid_prefix
  var color:=StratagemData.category_color(id)
  var row:=Rect2(box.position+Vector2(5,24.+i*row_h),Vector2(w-10.,25.))
  _rect(row,Color("#263024") if active else Color(DARK,.52))
  _rect(Rect2(row.position,Vector2(3,row.size.y)),color if active else color.darkened(.42))
  _icon(_strat_icon(id),Rect2(row.position+Vector2(6,2),Vector2(21,21)),Color.WHITE if active else Color(.65,.65,.65))
  var name:String=source._radio_short_name(id,str(def.get("name",id)))
  _text(row.position+Vector2(31,16),name,12,CREAM if active else MUTED,true,w-136.)
  if armed:
   _right(row.end-Vector2(7,8),"БРОСОК",11,GOLD,true)
  elif not usable:
   _right(row.end-Vector2(7,8),str(avail.get("reason","ОЖИДАНИЕ")),11,MUTED)
  else:
   for j in combo.size():
    var point:=Vector2(row.end.x-10.-(combo.size()-1-j)*14.,row.position.y+12.)
    var matched:=j<c.input_buffer.size() and valid_prefix
    _rect(Rect2(point-Vector2(6,6),Vector2(12,12)),Color(GOLD,.29) if matched else Color("#4b5344"))
    _arrow(point,str(combo[j]),GOLD if matched else CREAM if active else MUTED)
 _last_layout["radio"]=box

func _condition(p:PlayerEntity)->void:
 var words:Array[String]=[]
 if p.is_dead:words.append("ПОГИБ" if not p.airlift_active else "ПОДКРЕПЛЕНИЕ В ПУТИ")
 if p.is_poisoned():words.append("ОТРАВЛЕНИЕ")
 if p.is_stunned():words.append("ОГЛУШЕНИЕ")
 if p.is_healing:words.append("ЛЕЧЕНИЕ")
 if p.carrying_cargo:words.append("ГРУЗ · G СБРОС")
 if p.is_crouching:words.append("ПРИСЕД")
 if p.health<p.max_health*.25 and not p.is_dead:words.append("КРИТИЧЕСКОЕ ЗДОРОВЬЕ")
 var x:=size.x*.5
 if not words.is_empty():
  var str_words:="  ·  ".join(words)
  var left:=Rect2(_last_layout.get("squad",Rect2())).end.x+10.
  var right:=size.x-14.
  var width:=minf(minf(340.,right-left),B.get_string_size(str_words,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+20.)
  var lines:=_wrap(str_words,width-20.,12,B)
  var height:=9.+15.*lines.size()
  var center:=clampf(x,left+width*.5,right-width*.5)
  var slot_visible:=p.operation_slots_enabled and (_slot_ttl>0. or p.operation_grenade_selected)
  var bottom:=size.y-(88. if p.operation_grenade_selected and slot_visible else (69. if slot_visible else 18.))
  var box:=Rect2(center-width*.5,bottom-height,width,height)
  _plate(box,RED,.63)
  for i in lines.size():_text(box.position+Vector2(10,15.+i*15.),lines[i],12,CREAM,true,width-20.)
  _last_layout["condition"]=box
  _last_layout["condition_lines"]=lines
 if p.stamina<p.max_stamina*.98 and not p.is_dead:
  _bar(Rect2(x-66.,size.y-12.,132.,4.),p.stamina/maxf(1.,p.max_stamina),GOLD)

func _alerts()->void:
 if source._messages.is_empty():return
 var value:=""
 # The newest ordinary instruction supersedes the older stage; urgent
 # notices retain priority without exposing a stale route instruction.
 for i in range(source._messages.size()-1,-1,-1):
  var entry:Dictionary=source._messages[i]
  if not is_instance_valid(entry.node):continue
  var text:String=entry.node.text
  if "ТРЕВОГА" in text or "ЭВАКУАЦ" in text or "ПОДКРЕПЛЕНИ" in text:
   value=text;break
  elif value.is_empty():
   # Do not echo the visible stage instruction across the centre of play.
   var active_desc:String=source.active_desc_label.text.strip_edges() if is_instance_valid(source.active_desc_label) else ""
   if _last_layout.has("objective") and active_desc.length()>5 and text.contains(active_desc):continue
   value=text
 if value.is_empty():return
 var warning:bool="ТРЕВОГА" in value or "ЯД" in value or "УГРОЗА" in value
 var color:=RED if warning else GOLD
 var left:=14.
 var right:=size.x-14.
 if _last_layout.has("radio"):left=Rect2(_last_layout.radio).end.x+8.
 if _last_layout.has("objective"):right=Rect2(_last_layout.objective).position.x-8.
 var avail:=maxf(145.,right-left)
 var w:=minf(minf(size.x*.43,avail),maxf(145.,B.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+28.))
 var lines:=_wrap(value,w-26.,11,B)
 var center:=clampf(size.x*.5,left+w*.5,right-w*.5) if right-left>=w else size.x*.5
 var box:=Rect2(center-w*.5,82. if is_instance_valid(source._modifier_banner) and source._modifier_banner.visible else 58.,w,6.+13.*maxi(1,lines.size()))
 _plate(box,color,.60)
 _diamond(box.position+Vector2(9,10),3.5,color,true)
 for i in lines.size():_text(box.position+Vector2(17,12.+13.*i),lines[i],11,CREAM,true,w-26.)
 _last_layout["alerts"]=box
 _last_layout["alert_lines"]=lines

func _draw()->void:
 if not is_instance_valid(mission) or not is_instance_valid(source):return
 var p:PlayerEntity=mission._get_local_player()
 if not is_instance_valid(p):return
 _last_layout.clear();_a=1.
 if reveal>.001:
  _a=smoothstep(0.,1.,reveal)
  _objective(p)
  _side_brief(p)
  _bearing(p)
  _a=smoothstep(.10,1.,reveal)
  var squad:=_squad_status(p)
  _condition(p)
  _slot_strip(p,squad)
  _a=smoothstep(.22,1.,reveal)
  _reserve_header()
  _radio(squad)
 _a=1.
 _alerts()
