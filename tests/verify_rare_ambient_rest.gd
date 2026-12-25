extends Node
## Fictional game rhythm state only. No enemy or equipment actions.
class ClockWorld extends Node:
 var phase:String="station"
var checks:=0
var failures:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(msg)
func _ready()->void:
 var w:=ClockWorld.new();add_child(w)
 var witness:=Node2D.new();w.add_child(witness)
 var total_rests:=0
 var min_gap:=INF;var max_gap:=0.
 var duration_samples:Array[float]=[]
 for seed:int in [13,22,777,1414,2026]:
  var d:=SpawnDirector.new();d.setup({"seed":seed},2)
  ck(d.phase==d.PHASE_CALM and not d.ambient_rest_active(),"short original intro is not the rare lull")
  var last_finish:=0.0;var was_rest:=false;var time:=0.0
  for i in 1680:
   time+=.5
   var previous:=d._rest_pressure_elapsed
   var threshold:=d._rest_pressure_threshold
   d._tick_pacing(.5,w,[])
   var rest:=d.ambient_rest_active()
   if rest and not was_rest:
    total_rests+=1
    ck(previous+.5>=threshold,"normal rest cannot start early")
    ck(d.phase_timer>=15. and d.phase_timer<=25.,"rest art clock range")
    ck(is_instance_valid(witness) and witness.get_parent()==w,"existing scene object not changed")
    duration_samples.append(d.phase_timer)
    if last_finish>0.:
     var gap:=time-last_finish
     min_gap=minf(min_gap,gap);max_gap=maxf(max_gap,gap)
     ck(gap>=95.,"at least 95 seconds of ordinary pacing")
   elif was_rest and not rest:
    ck(d.phase==d.PHASE_BUILDUP,"return directly to active buildup, no double calm")
    last_finish=time
   was_rest=rest
  ck(total_rests>0,"rare rests occur")
 ck(total_rests>=15 and total_rests<=40,"rare but not absent over five 14-minute clocks")
 ck(max_gap>min_gap+10.,"varying intervals")
 var d:=SpawnDirector.new();d.setup({"seed":777},2);d.phase=d.PHASE_PEAK;d.phase_timer=.1
 d.squad_stress=.9;d._rest_pressure_elapsed=20.;d._tick_pacing(.5,w,[])
 ck(not d.ambient_rest_active(),"stress is not an unlimited rest trigger")
 d.phase=d.PHASE_PEAK;d.phase_timer=.1;d._rest_pressure_elapsed=65.;d._tick_pacing(.5,w,[])
 ck(d.ambient_rest_active(),"stressed squad may receive relief after sustained game pressure")
 d.trigger_alarm_peak(Vector2.ZERO)
 ck(not d.ambient_rest_active() and d.phase==d.PHASE_PEAK,"explicit scripted world event takes priority")
 d.phase=d.PHASE_RELAX;d.phase_timer=19.;w.phase="landing"
 d._tick_pacing(5.,w,[])
 ck(d.phase_timer==19.,"not consumed in cinematic phase")
 print("REST_RESULT checks=",checks," failures=",failures," lulls=",total_rests," gap_min=",min_gap," gap_max=",max_gap," durations=",duration_samples)
 get_tree().quit(1 if failures else 0)
