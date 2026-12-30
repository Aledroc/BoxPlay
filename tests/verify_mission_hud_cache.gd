extends Node2D
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if ok:print("HUD_CACHE PASS ",label)
 else:failures+=1;push_error("HUD_CACHE FAIL "+label)
func _ready()->void:run.call_deferred()
func run()->void:
 var hud:=preload("res://world/missions/mission_hud.tscn").instantiate()
 add_child(hud)
 hud.set_stations([{"index":0,"title":"ЦЕЛЬ","desc":"ЗАДАНИЕ"}])
 hud.set_optional_stations([{"title":"ПОЛЕВАЯ ПОЧТА","desc":"Доставить отчёт"}])
 hud.set_optional_state(0,false,"ОСМОТР",.4)
 var row:Dictionary=hud.optional_rows[0]
 ck(row.status.text=="ОСМОТР" and row.bar.visible and is_equal_approx(float(row.bar.value),40.),"initial visible optional state")
 var col:=Color("#d0bd7c")
 var t0:=Time.get_ticks_usec()
 for i in 2000:
  row.mark.set_mark("+",col,false)
  row.title.add_theme_color_override("font_color",col);row.status.add_theme_color_override("font_color",col)
  row.status.text="ОСМОТР";row.done=false;row.bar.visible=true;row.bar.value=40.
 var baseline:=Time.get_ticks_usec()-t0
 var t1:=Time.get_ticks_usec()
 for i in 2000:hud.set_optional_state(0,false,"ОСМОТР",.4)
 var cached:=Time.get_ticks_usec()-t1
 ck(row.status.text=="ОСМОТР" and row.bar.visible and is_equal_approx(float(row.bar.value),40.),"unchanged repeated updates preserve visuals")
 hud.set_optional_state(0,true,"ГОТОВО",1.)
 ck(row.done and row.status.text=="ГОТОВО" and not row.bar.visible,"completion redraws")
 hud.set_optional_state(0,false,"СНОВА",.8)
 ck(not row.done and row.status.text=="СНОВА" and row.bar.visible and is_equal_approx(float(row.bar.value),80.),"fresh state returns")
 hud.set_station_state(0,"active","40%")
 hud.set_station_progress(0,.64)
 ck(is_equal_approx(float(hud.station_rows[0].bar.value),64.) and hud.progress_label.text=="64%","primary progress")
 hud.set_active_desc("   Проверить   ")
 ck(hud.active_desc_label.text=="Проверить" and hud.active_desc_label.visible,"description update")
 hud.set_active_desc("")
 ck(not hud.active_desc_label.visible,"description clear")
 hud.set_timer(61.)
 ck(hud.timer_label.visible and hud.timer_label.text=="01:01","timer displays whole seconds")
 hud.set_timer(0.)
 ck(not hud.timer_label.visible,"timer expiry")
 print("HUD_CACHE_RESULT checks=",checks," baseline_us=",baseline," cached_us=",cached," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
