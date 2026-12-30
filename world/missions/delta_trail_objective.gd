class_name DeltaTrailObjective
extends MissionObjective
## Exclusive fictional route-record task. Three independent game checks;
## players can leave a running check and later collect its virtual record.
const IDLE:=preload("res://assets/factions/vietnam/trail_marker.svg")
const WORK:=preload("res://assets/factions/vietnam/trail_marker_work.svg")
const READY:=preload("res://assets/factions/vietnam/trail_marker_ready.svg")
const DESK:=preload("res://assets/factions/vietnam/trail_desk.svg")
var points:Array[Vector2]=[]
var props:Array[Sprite2D]=[]
var started:Array[bool]=[false,false,false]
var ready:Array[bool]=[false,false,false]
var received:Array[bool]=[false,false,false]
var timers:Array[float]=[0.,0.,0.]
const PROCESS_SECONDS:Array[float]=[5.,7.,6.]
func start()->void:
 time_limit=maxf(time_limit+120.,165.)
 checkpoint=zone
 for i in 3:
  var point:=Vector2.INF
  for radius in [105.,155.,220.,280.]:
   for n in 24:
    var candidate:=zone+Vector2.from_angle(float(n)*TAU/24.+float(i)*TAU/3.)*float(radius)
    if not mission.is_spawn_pos_walkable(candidate,14.):continue
    if points.any(func(at):return Vector2(at).distance_to(candidate)<75.):continue
    point=candidate;break
   if point.is_finite():break
  if not point.is_finite():point=zone
  points.append(point);props.append(_marker(point,IDLE))
 station_prop=_marker(zone,DESK)
 state["delta_records"]=0
func _marker(at:Vector2,tex:Texture2D)->Sprite2D:
 var prop:=mission.spawn_prop("samples",at) as Sprite2D
 prop.set_meta("mission_prop_objective",index)
 prop.texture=tex;prop.scale=Vector2.ONE*(43./float(tex.get_width()));prop.offset.y=-tex.get_height()*.26
 refresh_marker_shadow(prop)
 _spawned.append(prop);return prop
# The native shadow is derived from the actual replacement texture and its foot contact,
# not the sample pickup art originally used by the generic prop factory.
static func refresh_marker_shadow(prop:Sprite2D)->void:
 if not is_instance_valid(prop) or not prop.texture:return
 var signature:Array=[prop.texture.resource_path,prop.scale,prop.offset,prop.flip_h,prop.flip_v]
 if prop.get_meta("delta_shadow_signature",[])==signature:return
 prop.set_meta("delta_shadow_signature",signature)
 GameGroundShadow.clear(prop)
 prop.material=null
 GameGroundShadow.attach(prop,prop,"samples",-2)
func _near(at:Vector2)->bool:
 return mission.alive_players().any(func(actor):return is_instance_valid(actor) and actor.global_position.distance_to(at)<=44. and not actor.carrying_cargo)
func _start_check(i:int)->void:
 if started[i]:return
 started[i]=true;timers[i]=PROCESS_SECONDS[i];props[i].texture=WORK;refresh_marker_shadow(props[i])
 mission.notify_objective_message(self,"МЕТКА %d · ЧТЕНИЕ"%(i+1))
func tick(delta:float)->void:
 if done or failed:return
 elapsed+=delta
 if elapsed>=time_limit:fail("ВРЕМЯ ВЫШЛО",true);return
 if points.size()!=3:return
 for i in 3:
  if not mission.field_terminal_enabled() and not started[i] and _near(points[i]):_start_check(i)
  if started[i] and not ready[i]:
   timers[i]=maxf(0.,timers[i]-delta)
   if timers[i]<=0.:
    ready[i]=true;props[i].texture=READY;refresh_marker_shadow(props[i])
    mission.notify_objective_message(self,"МЕТКА %d · ЗАПИСЬ ГОТОВА"%(i+1))
  if ready[i] and not received[i] and _near(points[i]):
   received[i]=true;state["delta_records"]=received.count(true)
   mission.notify_objective_message(self,"ЗАПИСИ МАРШРУТА · %d/3"%int(state.delta_records))
 stage=received.count(true)
 if stage==3 and not mission.field_terminal_enabled() and _near(zone):_finish("delta_trail_complete")
 checkpoint=guidance_position()
func guidance_position()->Vector2:
 if points.size()!=3:return zone
 for i in 3:
  if not started[i] or (ready[i] and not received[i]):return points[i]
 return zone
func instruction()->String:
 if done:return "МАРШРУТ ВОССТАНОВЛЕН"
 if points.size()!=3:return "ПОДОЙДИТЕ К ПОЛЕВОМУ СТОЛУ"
 if received.count(true)==3:return "4/4 · Подтвердите маршрут на полевом столе"
 for i in 3:
  if not started[i]:return "[E] Прочитайте метку %d · найдено %d/3"%[i+1,received.count(true)]
 for i in 3:
  if ready[i] and not received[i]:return "Заберите запись %d · найдено %d/3"%[i+1,received.count(true)]
 return "ЧТЕНИЕ МЕТОК · Можно отойти"
func progress_ratio()->float:
 if done:return 1.
 var amount:=0.
 for i in 3:
  if started[i]:amount+=.08+.12*clampf(1.-timers[i]/PROCESS_SECONDS[i],0.,1.)
  if received[i]:amount+=.10
 return clampf(amount,0.,.9)
func field_terminal_offer()->Dictionary:
 if done or failed or not bool(state.get("started",false)) or points.size()!=3:return {}
 for i in 3:
  if not started[i]:return {"key":"vn_trail_%d"%i,"kind":["path","timing","digits"][i],"pos":points[i],"title":"Р-3 · МЕТКА %d / ЗАПИСЬ МАРШРУТА"%(i+1)}
 if received.count(true)==3:return {"key":"vn_trail_end","kind":"stamps","pos":zone,"title":"Р-3 · ПОЛЕВОЙ СТОЛ / ПОДТВЕРЖДЕНИЕ"}
 return {}
func confirm_field_terminal(key:String)->bool:
 if mission._is_lan_client():return true
 var offer:=field_terminal_offer()
 if offer.is_empty() or str(offer.key)!=key:return false
 if key=="vn_trail_end":_finish("delta_trail_complete");return true
 for i in 3:
  if key=="vn_trail_%d"%i:_start_check(i);return true
 return false
