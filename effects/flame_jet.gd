extends RefCounted
## Local +X is the nozzle axis. All bands share a travelling centreline.
const HOT := [Color("ff501e42"),Color("ba3216"),Color("f45b19"),Color("ffad26"),Color("ffe974"),Color("fffbd9")]
const BLUE := [Color("319fff48"),Color("255496"),Color("2788ed"),Color("42ccff"),Color("a2f5ff"),Color("f4ffff")]

static func draw_jet(c:CanvasItem, tip:Vector2, reach:float, time:float, blue:=false, strength:=1.) -> void:
	if strength<.01 or reach<2.:return
	var colors := BLUE if blue else HOT
	var length := reach*(.94+.035*sin(19.*time)+.025*sin(34.*time))
	var width := minf(30.,reach*.19)
	var phase := time*16.
	for layer in 6:
		var points := PackedVector2Array()
		var span := [1.05,1.,.96,.89,.76,.53][layer] as float
		var scale_y := [1.52,1.,.88,.65,.38,.16][layer] as float
		for k in 50:
			var side := -1. if k<25 else 1.
			var u := float(k if k<25 else 49-k)/24.
			var x := u*span
			var wave := 17.*x-phase
			var bend := x*(.17*sin(wave*.58)+.09*sin(wave*1.6))
			var ripple := 1.+.21*sin(wave+side*2.)+.15*sin(wave*2.35+side+layer*.47)
			var envelope := (.085+pow(u,1.22))* (1.-.94*smoothstep(.72,1.,u))
			points.append(tip+Vector2(x*length,width*(bend+side*envelope*ripple*scale_y)))
		var ink:Color=colors[layer]
		c.draw_colored_polygon(points,Color(ink,ink.a*strength))
	# Split tongues peel away from the core, then turn into drifting embers.
	for i in 16:
		var u := fposmod(time*(1.34+.09*(i%4))+i*.618,1.)
		var side := 1. if i%2 else -1.
		var p := tip+Vector2(length*(.22+.85*u),side*width*(.12+u*(.65+.14*(i%5))))
		var axis := Vector2(1.,side*(.21+.18*sin(phase+i)))
		var r := width*(.024+.14*(1.-u))
		var tail := p-axis*r*6.
		var normal := axis.orthogonal()*r
		var tint:Color=colors[2+i%3]
		c.draw_colored_polygon(PackedVector2Array([tail,p+normal,p+axis*r*2.,p-normal]),Color(tint,strength*(1.-smoothstep(.72,1.,u))))
