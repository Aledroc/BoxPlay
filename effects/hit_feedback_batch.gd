extends Node
## One render-only tint scheduler per arena. Frequent feedback refreshes
## an existing visual pulse rather than restarting hundreds of Tweens.
const STEP:=1./30.
const HOLD:=.065
const FADE:=.15
const PEAK:=.78
var active:Dictionary={}
var _accumulated:=0.

func _ready()->void:set_process(false)

func kick(visual:CanvasItem)->void:
 if not is_instance_valid(visual) or not visual.is_visible_in_tree():return
 var id:=visual.get_instance_id()
 if active.has(id):
  var entry:Dictionary=active[id]
  entry.hold=HOLD
  entry.strength=maxf(float(entry.strength),PEAK*.85)
  return
 var base:=visual.modulate
 active[id]={"visual":visual,"base":base,"hold":HOLD,"strength":PEAK}
 _apply(visual,base,PEAK)
 set_process(true)

func _apply(visual:CanvasItem,base:Color,strength:float)->void:
 # Modulate the authored palette, never alpha. A restrained sustained
 # colour response reads much better than repeated white/red flashing.
 var warm:=Color(base.r*1.22,base.g*.52,base.b*.48,base.a)
 visual.modulate=base.lerp(warm,strength)

func cancel(visual:CanvasItem)->void:
 if not is_instance_valid(visual):return
 var id:=visual.get_instance_id()
 if not active.has(id):return
 visual.modulate=active[id].base
 active.erase(id)
 if active.is_empty():_accumulated=0.;set_process(false)

func _process(delta:float)->void:
 _accumulated+=delta
 if _accumulated<STEP:return
 var dt:=_accumulated
 _accumulated=0.
 for id in active.keys():
  var entry:Dictionary=active[id]
  if not is_instance_valid(entry.visual):
   active.erase(id);continue
  var visual:CanvasItem=entry.visual
  if visual.is_queued_for_deletion():
   active.erase(id);continue
  # Only the last visual event extends the hold; no queued flashes.
  var hold:=float(entry.hold)
  entry.hold=maxf(0.,hold-dt)
  entry.strength=move_toward(float(entry.strength),0.,maxf(0.,dt-hold)*PEAK/FADE)
  if float(entry.strength)<=.001:
   visual.modulate=entry.base;active.erase(id)
  else:_apply(visual,entry.base,float(entry.strength))
 if active.is_empty():set_process(false)
