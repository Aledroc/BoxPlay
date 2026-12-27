extends RefCounted
## Local +X is the nozzle axis. All bands share a travelling centreline.
const HOT := [Color("ff501e42"),Color("ba3216"),Color("f45b19"),Color("ffad26"),Color("ffe974"),Color("fffbd9")]
const BLUE := [Color("319fff48"),Color("255496"),Color("2788ed"),Color("42ccff"),Color("a2f5ff"),Color("f4ffff")]
const SPANS := [1.05,1.,.96,.89,.76,.53]
const SCALES_Y := [1.52,1.,.88,.65,.38,.16]
static var _jet_points := PackedVector2Array()
static var _tongue_points := PackedVector2Array()

static func draw_jet(c:CanvasItem, tip:Vector2, reach:float, time:float, blue:=false, strength:=1.) -> void:
	if strength<.01 or reach<2.:return
	var colors := BLUE if blue else HOT
	var length := reach*(.94+.035*sin(19.*time)+.025*sin(34.*time))
	var width := minf(30.,reach*.19)
	var phase := time*16.
	if _jet_points.size() != 40:
		_jet_points.resize(40)
	for layer in 6:
		var span:float = SPANS[layer]
		var scale_y:float = SCALES_Y[layer]
		for k in 40:
			var side := -1. if k<20 else 1.
			var u := float(k if k<20 else 39-k)/19.
			var x := u*span
			var wave := 17.*x-phase
			var bend := x*(.17*sin(wave*.58)+.09*sin(wave*1.6))
			var ripple := 1.+.21*sin(wave+side*2.)+.15*sin(wave*2.35+side+layer*.47)
			var envelope := (.085+pow(u,1.22))* (1.-.94*smoothstep(.72,1.,u))
			_jet_points[k] = tip+Vector2(x*length,width*(bend+side*envelope*ripple*scale_y))
		var ink:Color=colors[layer]
		c.draw_colored_polygon(_jet_points,Color(ink,ink.a*strength))
	# Split tongues peel away from the core, then turn into drifting embers.
	if _tongue_points.size() != 4:
		_tongue_points.resize(4)
	for i in 10:
		var u := fposmod(time*(1.34+.09*(i%4))+i*.618,1.)
		var side := 1. if i%2 else -1.
		var p := tip+Vector2(length*(.22+.85*u),side*width*(.12+u*(.65+.14*(i%5))))
		var axis := Vector2(1.,side*(.21+.18*sin(phase+i)))
		var r := width*(.024+.14*(1.-u))
		var tail := p-axis*r*6.
		var normal := axis.orthogonal()*r
		var tint:Color=colors[2+i%3]
		_tongue_points[0] = tail
		_tongue_points[1] = p+normal
		_tongue_points[2] = p+axis*r*2.
		_tongue_points[3] = p-normal
		c.draw_colored_polygon(_tongue_points,Color(tint,strength*(1.-smoothstep(.72,1.,u))))
