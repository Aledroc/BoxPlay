extends Node2D
## A small, world-anchored patch of disrupted soil. Native hard planes,
## irregular debris and short translucent dust; no glowing ring or actor art.
var duration:=1.22
var age:=0.
var extent:=1.
var soil:=Color("#77603d")
var light_soil:=Color("#ad8d58")
var dark_soil:=Color("#493b29")
var dust:=Color("#b7a074")
var seed_phase:=0.
var actor:CreatureBase
var reveal_kind:="ground"
var _chips:Array[Dictionary]=[]
var _edge:=PackedVector2Array()

func setup(biome:String,position_seed:Vector2,scale_factor:float,seconds:float,phase:float,kind:String="ground")->void:
 reveal_kind=kind
 duration=maxf(.1,seconds);age=clampf(phase,0.,1.)*duration;extent=clampf(scale_factor,.8,1.65)
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash("%d:%d"%[roundi(position_seed.x),roundi(position_seed.y)])
 seed_phase=rng.randf()*TAU
 match biome:
  "swamp":soil=Color("#665640");light_soil=Color("#8d7450");dark_soil=Color("#40392c");dust=Color("#8d795c")
  "rocks":soil=Color("#807359");light_soil=Color("#b1a181");dark_soil=Color("#514b3c");dust=Color("#b8aa8a")
  "shore","rice_paddy":soil=Color("#947b4e");light_soil=Color("#c1a06a");dark_soil=Color("#5f4b34");dust=Color("#c5ad7f")
 if reveal_kind=="nest":
  extent*=1.25
  soil=Color("#554539");light_soil=Color("#a29465");dark_soil=Color("#302c25");dust=Color("#968b69")
 for i in 12:
  var a:=TAU*float(i)/12.+seed_phase
  _edge.append(Vector2(cos(a)*14.,sin(a)*7.)*rng.randf_range(.74,1.15))
 for i in 8:
  var a:=TAU*float(i)/8.+rng.randf_range(-.24,.24)+seed_phase
  _chips.append({"direction":Vector2(cos(a),sin(a)*.56),"size":rng.randf_range(2.,4.7),"distance":rng.randf_range(16.,30.),"height":rng.randf_range(6.,15.),"life":rng.randf_range(.48,.8),"delay":rng.randf_range(.08,.27),"spin":rng.randf_range(-1.9,1.9)})
 queue_redraw()

func _process(delta:float)->void:
 if is_instance_valid(actor) and actor.is_ground_emerging():age=maxf(age,actor.ground_emerge_progress()*duration)
 else:age=maxf(age,duration)+delta
 if age>=duration+.65:queue_free();return
 queue_redraw()

func _draw()->void:
 if _edge.is_empty():return
 var p:=clampf(age/duration,0.,1.)
 var fade:=1.-smoothstep(duration+.1,duration+.65,age)
 if reveal_kind=="water":
  _draw_water(p,fade)
  return
 var opening:=.28+.72*smoothstep(0.,.31,p)
 var shape:=PackedVector2Array()
 for point in _edge:shape.append(point*extent*opening)
 draw_colored_polygon(shape,Color(dark_soil,.78*fade))
 var inset:=PackedVector2Array()
 for point in shape:inset.append(point*.82+Vector2(0,-1.2)*extent)
 draw_colored_polygon(inset,Color(soil,.88*fade))
 for i in [0,2,4,7,9]:
  var a:Vector2=shape[i];var b:Vector2=shape[(i+1)%shape.size()]
  var c:=a.lerp(b,.55)*.76
  draw_colored_polygon(PackedVector2Array([a,b,c]),Color(light_soil,.86*fade))
  if p<.45:
   draw_polyline(PackedVector2Array([c,a,a*1.12]),Color(dark_soil,.85*fade),1.2,true)
 if reveal_kind=="nest":
  # Broad, uneven exposed crust around the boss, not a neon halo.
  for i in [0,2,4,6,9,11]:
   var a:=shape[i]*1.18
   var b:=shape[(i+1)%shape.size()]*1.1
   var tip:=a.lerp(b,.55)*1.16+Vector2(0,-2.)*extent
   draw_colored_polygon(PackedVector2Array([a,b,tip]),Color(dark_soil,.84*fade))
   draw_polyline(PackedVector2Array([a,tip,b]),Color(light_soil,.65*fade),1.2,true)
 # Every chunk is an irregular miniature faceted clod, not a circle.
 for i in _chips.size():
  var chip:=_chips[i]
  var t:=clampf((p-float(chip.delay))/float(chip.life),0.,1.)
  if p<float(chip.delay) or t>=1.:continue
  var direction:Vector2=chip.direction
  var travel:=direction*(5.+float(chip.distance)*t)*extent
  var up:float=sin(t*PI)*float(chip.height)*extent
  var center:=travel-Vector2(0,up)
  var sz:=float(chip.size)*extent*(.65 if reveal_kind=="nest" else 1.)
  var rot:=float(chip.spin)*t+seed_phase
  var points:=PackedVector2Array()
  for v:Vector2 in [Vector2(-1,-.3),Vector2(-.2,-1),Vector2(.86,-.52),Vector2(.66,.65),Vector2(-.46,.75)]:
   points.append(center+v.rotated(rot)*sz)
  var a:=1.-smoothstep(.72,1.,t)
  draw_colored_polygon(points,Color(soil,a))
  draw_colored_polygon(PackedVector2Array([points[0],points[1],points[2],center]),Color(light_soil,a))
  points.append(points[0]);draw_polyline(points,Color(dark_soil,a),1.15,true)
 # Small drifting dusty silhouettes in the same ochre rather than green UI rings.
 var cloud:=smoothstep(.10,.3,p)*(1.-smoothstep(.62,1.,p))
 for i in 4:
  var a:=seed_phase+TAU*float(i)/4.
  var center:=Vector2(cos(a)*17.,sin(a)*8.)*extent*p-Vector2(0,3.+p*11.)
  var r:float=(3.5+5.*p)*extent
  var pts:=PackedVector2Array()
  for j in 7:
   var theta:=TAU*float(j)/7.+a
   pts.append(center+Vector2(cos(theta),sin(theta)*.62)*r*(.8+.2*sin(float(j)*2.1+a)))
  draw_colored_polygon(pts,Color(dust,.22*cloud))


# Elliptical wake and small faceted water droplets in the same world layer.
func _draw_water(p:float,fade:float)->void:
 for i in 3:
  var age_ring:=clampf(p*1.65-float(i)*.19,0.,1.)
  if age_ring<=0. or age_ring>=1.:continue
  var radius:=lerpf(7.,32.,age_ring)*extent
  var wave:=PackedVector2Array()
  for j in 17:
   var a:=TAU*float(j)/16.+seed_phase
   wave.append(Vector2(cos(a)*radius,sin(a)*radius*.46))
  draw_polyline(wave,Color(.64,.77,.68,(1.-age_ring)*.57*fade),1.25,true)
 for chip in _chips:
  var t:=clampf((p-float(chip.delay))/float(chip.life),0.,1.)
  if p<float(chip.delay) or t>=1.:continue
  var d:Vector2=chip.direction
  var pos:=d*(5.+float(chip.distance)*t)*extent-Vector2(0,sin(t*PI)*float(chip.height)*extent)
  var size:=float(chip.size)*extent*.64
  draw_colored_polygon(PackedVector2Array([pos+Vector2(0,-size),pos+Vector2(size*.65,.1*size),pos+Vector2(0,size*.75),pos-Vector2(size*.65,-.1*size)]),Color(.64,.82,.77,(1.-smoothstep(.72,1.,t))*.84))
