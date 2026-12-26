extends "res://tests/verify_jeep_road_fx.gd"
## Pure visual/game-state fixture. Apparent contact locations are supplied
## directly to the decorative state; no attack, impact collision or damage
## function is exercised in this test.
const WEAR:=preload("res://entities/vehicles/jeep_wear_state.gd")
var initial_health:=0.
var previous_dirt:=0.
var peak_dirt:=0.
var parked_dirt:=-1.
var appearance_samples:Array[PackedFloat32Array]=[]
var pose_views:FileAccess

func _ready()->void:
 await super._ready()
 initial_health=car.health
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--wear-views="):pose_views=FileAccess.open(a.trim_prefix("--wear-views="),FileAccess.WRITE)
 appearance_samples.append(car._wear.snapshot())
 var state:=WEAR.new()
 state.travel(300.,"gravel");var dry:=state.dirt
 state.travel(300.,"mud")
 check(dry>.08 and state.dirt>dry,"long muddy travel adds stronger visual grime")
 var before:=state.dirt;state.age(36.)
 check(state.dirt==before,"dirt persists while waiting")
 state.cosmetic_contact(Vector2(50.,-17.),true);check(state.lens==[WEAR.STAINED,WEAR.CLEAR],"first nose decoration is one stained lens")
 state.cosmetic_contact(Vector2(50.,-17.),true);check(state.lens==[WEAR.CRACKED,WEAR.CLEAR],"second abstract mark leaves that lens dark cracked")
 state.cosmetic_contact(Vector2(-28.,18.),true);check(state.rear_stains[1]>.2 and state.lens[1]==WEAR.CLEAR,"rear mark cannot change a different front lens")
 var peer:=WEAR.new();peer.apply_snapshot(state.snapshot())
 check(peer.visual_key()==state.visual_key(),"compact appearance round-trip")
 check(WEAR.new().dirt==0. and WEAR.new().lens==[WEAR.CLEAR,WEAR.CLEAR],"new vehicle clean state")
func _physics_process(dt:float)->void:
 if not go:return
 frames+=1;var t:=frames/60.
 var input:=Vector2.UP if t<7.7 else (Vector2(.85,-1.).normalized() if t>9.5 and t<12.5 else Vector2.ZERO)
 sky.darkness=smoothstep(3.2,5.1,t)
 if frames==163:car._wear.cosmetic_contact(Vector2(51.,-17.),true)
 if frames==224:car._wear.cosmetic_contact(Vector2(51.,17.),true)
 if frames==248:car._wear.cosmetic_contact(Vector2(51.,17.),true)
 if frames==290:car._wear.cosmetic_contact(Vector2(-42.,-18.),true)
 car._drive(input,dt);car._sync_riders()
 car._trace.set_process(false);car._trace.advance(dt)
 check(car._wear.dirt+0.00001>=previous_dirt,"continuous monotone accumulation");previous_dirt=car._wear.dirt;peak_dirt=maxf(peak_dirt,car._wear.dirt)
 if frames==195:
  check(car._wear.lens[0]==WEAR.STAINED and car._wear.lens[1]==WEAR.CLEAR,"left stain only")
  check(car._headlamp.lamps[0].enabled and car._headlamp.lamps[0].color.r>car._headlamp.lamps[0].color.g*1.4,"left visual tint")
 if frames==285:
  check(car._wear.lens[1]==WEAR.CRACKED and not car._headlamp.lamps[1].enabled and car._headlamp.lamps[0].enabled,"right broken lens only")
 if t>8.85 and t<=9.5 and car.velocity.length()<.05 and parked_dirt<0.:parked_dirt=car._wear.dirt
 if parked_dirt>=0. and t<=9.5:check(absf(parked_dirt-car._wear.dirt)<.00001,"parked grime stable")
 if frames in [85,165,285,490]:appearance_samples.append(car._wear.snapshot())
 if out:out.store_line(JSON.stringify(wear_frame(t,input)))
 if frames<840:return
 go=false
 check(peak_dirt>.75 and peak_dirt<=.96,"bounded real distance accumulation")
 check(car.health==initial_health,"decorative samples never affect actual vehicle health")
 if out:out.close()
 if pose_views:
  # Display the *recorded* appearance states on the normal production art
  # poses after the actual drive. No game impact is invoked.
  var saved:=car._wear.snapshot()
  var cases:=[[0,8],[1,8],[4,8],[2,8],[3,16],[4,40]]
  for n in cases.size():
   var selected:int=cases[n][0];var angle:=float(cases[n][1])*TAU/64.
   var presentation:=appearance_samples[selected].duplicate()
   if n==2:
    # Clearly isolate the already recorded dirt layer in one comparison
    # view; the actual drive state is restored after the proof.
    for i in range(4,12):presentation[i]=0.
   car._wear.apply_snapshot(presentation)
   car.rotation=angle;car._view.rotation=-angle
   car._art.drive(Vector2.from_angle(angle),0.);car._art.refresh_wear();car._update_headlamp(.5);car._sync_riders()
   await get_tree().physics_frame
   var sample:=wear_frame(0.,Vector2.ZERO);sample["case"]=n
   pose_views.store_line(JSON.stringify(sample))
  pose_views.close();car._wear.apply_snapshot(saved)
 print("JEEP_WEAR dirt=",peak_dirt," lens=",car._wear.lens," marks=",car._wear.front_stains," rear=",car._wear.rear_stains," hp=",car.health," errors=",errors)
 get_tree().quit(0 if errors.is_empty() else 1)

func wear_frame(t:float,input:Vector2)->Dictionary:
 var f:=frame(t,input);f["darkness"]=sky.darkness;f["wear"]=Array(car._wear.snapshot())
 for i in 2:
  var light:PointLight2D=car._headlamp.lamps[i]
  f.headlamp.beams[i]["rgb"]=[light.color.r,light.color.g,light.color.b]
 return f
