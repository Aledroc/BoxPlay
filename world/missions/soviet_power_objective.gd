class_name SovietPowerObjective
extends MissionObjective
## Exclusive fictional regional power-site objective. The two abstract
## game checks process independently and never model real circuitry.
const ART=[
 [preload("res://assets/factions/soviet/power/a_idle.svg"),preload("res://assets/factions/soviet/power/a_work.svg"),preload("res://assets/factions/soviet/power/a_ready.svg")],
 [preload("res://assets/factions/soviet/power/b_idle.svg"),preload("res://assets/factions/soviet/power/b_work.svg"),preload("res://assets/factions/soviet/power/b_ready.svg")]
]
const CENTER_ART=[preload("res://assets/factions/soviet/power/center_idle.svg"),preload("res://assets/factions/soviet/power/center_ready.svg")]
const PROCESS_SECONDS:Array[float]=[9.,11.]
var points:Array[Vector2]=[]
var panels:Array[Sprite2D]=[]
var started:Array[bool]=[false,false]
var ready:Array[bool]=[false,false]
var received:Array[bool]=[false,false]
var timers:Array[float]=[0.,0.]
func start()->void:
 time_limit=maxf(time_limit+135.,180.)
 checkpoint=zone
 var site:Dictionary=mission.plan.get("mission_sites",{}).get(index,{})
 var site_points:Array=site.get("stage_points",[])
 for i in 2:
  var point:=Vector2.INF
  if site_points.size()>=2 and mission.is_spawn_pos_walkable(Vector2(site_points[i]),12.):point=Vector2(site_points[i])
  if not point.is_finite():
   for radius in [100.,155.,220.,280.]:
    for n in 24:
     var candidate:=zone+Vector2.from_angle(float(n)*TAU/24.+float(i)*PI)*float(radius)
     if not mission.is_spawn_pos_walkable(candidate,14.):continue
     if points.any(func(at):return Vector2(at).distance_to(candidate)<85.):continue
     point=candidate;break
    if point.is_finite():break
  if not point.is_finite():point=zone
  points.append(point)
  panels.append(_make_panel(point,ART[i][0]))
 station_prop=_make_panel(zone,CENTER_ART[0])
 state["power_complete"]=0
func _make_panel(at:Vector2,tex:Texture2D)->Sprite2D:
 var prop:=mission.spawn_prop("samples",at+Vector2(0,-20.)) as Sprite2D
 prop.set_meta("mission_prop_objective",index)
 prop.texture=tex;prop.scale=Vector2.ONE*(52./float(tex.get_width()));prop.offset.y=-tex.get_height()*.28
 _spawned.append(prop);return prop
func _operator_near(at:Vector2)->bool:
 return mission.alive_players().any(func(actor):return is_instance_valid(actor) and actor.global_position.distance_to(at)<=44. and not actor.carrying_cargo)
func _start_check(i:int)->void:
 if started[i]:return
 started[i]=true;timers[i]=PROCESS_SECONDS[i]
 if is_instance_valid(panels[i]):panels[i].texture=ART[i][1]
 mission.notify_objective_message(self,"МОДУЛЬ "+("А" if i==0 else "Б")+" · ОБРАБОТКА")
func tick(delta:float)->void:
 if done or failed:return
 elapsed+=delta
 if elapsed>=time_limit:fail("ВРЕМЯ ВЫШЛО",true);return
 if points.size()!=2:return
 for i in 2:
  if not mission.field_terminal_enabled() and not started[i] and _operator_near(points[i]):_start_check(i)
  if started[i] and not ready[i]:
   timers[i]=maxf(0.,timers[i]-delta)
   if timers[i]<=0.:
    ready[i]=true;panels[i].texture=ART[i][2]
    mission.notify_objective_message(self,"ОТЧЁТ "+("А" if i==0 else "Б")+" ГОТОВ")
  if ready[i] and not received[i] and _operator_near(points[i]):
   received[i]=true
   state["power_complete"]=int(received[0])+int(received[1])
   mission.notify_objective_message(self,"ОТЧЁТЫ · %d/2"%int(state.power_complete))
 if received[0] and received[1]:
  stage=3
  if is_instance_valid(station_prop):(station_prop as Sprite2D).texture=CENTER_ART[1]
  if not mission.field_terminal_enabled() and _operator_near(zone):_finish("power_receipt")
 elif started[0] and started[1]:stage=2
 elif started[0]:stage=1
 else:stage=0
 checkpoint=guidance_position()
func guidance_position()->Vector2:
 if points.size()!=2:return zone
 for i in 2:
  if not started[i]:return points[i]
 for i in 2:
  if ready[i] and not received[i]:return points[i]
 return zone
func instruction()->String:
 if done:return "ПОДСТАНЦИЯ ВОССТАНОВЛЕНА"
 if points.size()!=2:return "ПОДОЙДИТЕ К ПОДСТАНЦИИ"
 if received[0] and received[1]:return "3/3 · [E] подпишите акт у центральной панели" if mission.field_terminal_enabled() else "3/3 · подойдите к центральной панели"
 for i in 2:
  if not started[i]:return ("[E] " if mission.field_terminal_enabled() else "Подойдите · ")+"запустите модуль "+("А" if i==0 else "Б")+" · обработка идёт без вас"
 for i in 2:
  if ready[i] and not received[i]:
   return "Заберите отчёт "+("А" if i==0 else "Б")+" · подойдите к модулю · получено %d/2"%(int(received[0])+int(received[1]))
 return "Обработка А: %dс · Б: %dс · можно отойти"%[ceili(timers[0]),ceili(timers[1])]
func progress_ratio()->float:
 if done:return 1.
 var value:=0.
 for i in 2:
  if started[i]:value+=.10+.20*clampf(1.-timers[i]/PROCESS_SECONDS[i],0.,1.)
  if received[i]:value+=.15
 return clampf(value,0.,.90)
func field_terminal_offer()->Dictionary:
 if done or failed or not bool(state.get("started",false)) or points.size()!=2:return {}
 if not started[0]:
  return {"key":"sov_power_a","kind":"restore","pos":points[0],"title":"С-7 · ПОДСТАНЦИЯ / ЖУРНАЛ МОДУЛЯ А","record":["МОДУЛЬ А · С-7","ПРОВЕРКА ЗАПИСИ","ЗАПУСТИТЬ ОБРАБОТКУ"]}
 if not started[1]:
  return {"key":"sov_power_b","kind":"timing","pos":points[1],"title":"С-7 · ПОДСТАНЦИЯ / КОНТРОЛЬНЫЕ ИНДИКАТОРЫ Б"}
 if received[0] and received[1]:
  var evidence:Array=[]
  for i in 2:
   if received[i]:evidence.append(i)
  return {"key":"sov_power_receipt","kind":"sov_power_receipt","pos":zone,"title":"С-7 · ПОДСТАНЦИЯ / ИТОГОВЫЙ АКТ","target":evidence}
 return {}
func confirm_field_terminal(key:String)->bool:
 if mission._is_lan_client():return true
 var offer:=field_terminal_offer()
 if offer.is_empty() or str(offer.key)!=key:return false
 match key:
  "sov_power_a":_start_check(0)
  "sov_power_b":_start_check(1)
  "sov_power_receipt":_finish("power_receipt")
  _:return false
 return true
