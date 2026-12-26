extends "res://tests/verify_jeep_arcade_motion.gd"
## Real arcade driving over different authored surface samples. The terrain
## fixture is synthetic; surface dispatch, graphics and physics are production.
class TestSky extends Node:
 var darkness:=0.
var sky:=TestSky.new()
var used:Dictionary={}
var puff_kinds:Dictionary={}
var mark_kinds:Dictionary={}
var max_marks:=0
var max_puffs:=0
func _ready()->void:
 add_child(sky);sky.add_to_group("mission_atmosphere")
 await super._ready()
 check(not car.toggle_headlights(passenger),"passenger cannot toggle driver control")
 check(car.toggle_headlights(driver),"driver can turn lamps on")
func footstep_surface_at(p:Vector2)->String:
 if p.x<260.:return "gravel"
 if p.x<515.:return "gravel"
 if p.x<770.:return "grass"
 if p.x<1030.:return "grass"
 if p.x<1300.:return "water"
 if p.x<1490.:return "wood"
 if p.x<1700.:return "gravel"
 return "grass"
func get_biome_at(p:Vector2)->String:
 if p.x>=260. and p.x<515.:return "shore"
 if p.x>=770. and p.x<1030.:return "swamp"
 if p.x>=1490. and p.x<1700.:return "rocks"
 return "clearing"
func _physics_process(dt:float)->void:
 if not go:return
 frames+=1;var t:=frames/60.
 var input:=Vector2.UP if t<7.7 else Vector2.ZERO
 sky.darkness=smoothstep(3.2,5.1,t)
 if frames==325:check(car.toggle_headlights(driver),"turn off at night")
 if frames==355:check(car.toggle_headlights(driver),"turn back on at night")
 car._drive(input,dt);car._sync_riders()
 car._trace.set_process(false);car._trace.advance(dt)
 used[car._effect_surface]=true
 for m in car._trace.marks:mark_kinds[m.s]=true
 for p in car._trace.puffs:puff_kinds[p.s]=true
 max_marks=maxi(max_marks,car._trace.marks.size());max_puffs=maxi(max_puffs,car._trace.puffs.size())
 if frames==310:check(car._headlamp.lamps[0].enabled and car._headlamp.lamps[1].enabled and car._headlamp.lamp.energy>.66,"lamps light dark fixture")
 if frames==353:check(not car.headlights_on and car._headlamp.lamps[0].energy<.04 and car._headlamp.lamps[1].energy<.04,"lamps fade out")
 if frames==399:check(car.headlights_on and car._headlamp.lamps[0].enabled and car._headlamp.lamps[1].enabled and car._headlamp.lamp.energy>.66,"lamps restored")
 if out:
  var f:=frame(t,input);f["darkness"]=sky.darkness;out.store_line(JSON.stringify(f))
 if frames<570:return
 go=false
 for s in ["gravel","sand","grass","mud","water","wood","rock"]:
  check(used.has(s),s+" physically traversed")
  if s!="wood":check(mark_kinds.has(s) and puff_kinds.has(s),s+" produces distinct trace")
 check(not mark_kinds.has("wood") and not puff_kinds.has("wood"),"no inappropriate dust/tread on bridge plank")
 check(max_marks<=car._trace.MAX_MARKS and max_puffs<=car._trace.MAX_PUFFS,"bounded visual pools")
 car._trace.advance(12.)
 check(car._trace.marks.is_empty() and car._trace.puffs.is_empty(),"old effects clear")
 if out:out.close()
 print("JEEP_SURFACE actual=",used," marks=",mark_kinds," puffs=",puff_kinds," caps=",max_marks,",",max_puffs," errors=",errors)
 get_tree().quit(0 if errors.is_empty() else 1)
