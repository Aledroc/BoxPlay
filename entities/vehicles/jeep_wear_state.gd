class_name JeepWearState
extends RefCounted
## Pure appearance. No vehicle health, physics, hit or other gameplay state
## is modified by this renderer's values.
const CLEAR:=0
const STAINED:=1
const CRACKED:=2
var dirt:=0.
var grime_color:=Color("#957b54")
var front_stains:=[0.,0.]
var rear_stains:=[0.,0.]
var chips:=[0.,0.]
var lens:=[CLEAR,CLEAR]

func travel(distance:float,surface:String)->void:
	var rate:=.00058
	var material:=Color("#7c7251")
	match surface:
		"gravel":rate=.00125;material=Color("#b0966a")
		"sand":rate=.00165;material=Color("#bca078")
		"mud":rate=.0031;material=Color("#735039")
		"water":rate=.00088;material=Color("#82694c")
		"rock":rate=.00102;material=Color("#8f8775")
		"wood":rate=.00005;material=Color("#a59065")
	var pickup:float=minf(.96-dirt,(.96-dirt)*(1.-exp(-absf(distance)*rate)))
	if pickup<=.00001:return
	grime_color=grime_color.lerp(material,clampf(pickup/(dirt+pickup)*1.6,0.,1.))
	dirt=clampf(dirt+pickup,0.,.96)

func age(dt:float)->void:
	for i in 2:
		front_stains[i]=move_toward(float(front_stains[i]),0.,dt*.008)
		rear_stains[i]=move_toward(float(rear_stains[i]),0.,dt*.008)
		if lens[i]==STAINED and front_stains[i]<.13:lens[i]=CLEAR

# This consumes only a presentation sample from the existing game's event.
# No collision calculation or actual hit decision lives in this resource.
func cosmetic_contact(local_point:Vector2,marked:bool)->void:
	var i:=0 if local_point.y<0. else 1
	chips[i]=minf(1.,float(chips[i])+.18)
	if not marked:return
	if local_point.x>=8.:
		front_stains[i]=minf(1.,float(front_stains[i])+.55)
		if local_point.x>24. and absf(local_point.y)>7.:
			if lens[i]==CLEAR:lens[i]=STAINED
			elif lens[i]==STAINED:lens[i]=CRACKED
	else:rear_stains[i]=minf(1.,float(rear_stains[i])+.49)

func snapshot()->PackedFloat32Array:
	return PackedFloat32Array([dirt,grime_color.r,grime_color.g,grime_color.b,float(front_stains[0]),float(front_stains[1]),float(rear_stains[0]),float(rear_stains[1]),float(chips[0]),float(chips[1]),float(lens[0]),float(lens[1])])

func apply_snapshot(data:PackedFloat32Array)->void:
	if data.size()!=12:return
	for x in data:
		if not is_finite(x):return
	dirt=clampf(data[0],0.,.96)
	grime_color=Color(clampf(data[1],0.,1.),clampf(data[2],0.,1.),clampf(data[3],0.,1.))
	for i in 2:
		front_stains[i]=clampf(data[4+i],0.,1.);rear_stains[i]=clampf(data[6+i],0.,1.)
		chips[i]=clampf(data[8+i],0.,1.);lens[i]=clampi(roundi(data[10+i]),CLEAR,CRACKED)

func visual_key()->PackedInt32Array:
	var values:=PackedInt32Array()
	for n in snapshot():values.append(roundi(n*48.))
	return values
