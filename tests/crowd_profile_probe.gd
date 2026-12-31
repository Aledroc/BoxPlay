extends RefCounted
static var enabled:=false
static var total:Dictionary={}
static var calls:Dictionary={}
static func begin()->int:
	return Time.get_ticks_usec() if enabled else 0
static func end(label:String,start:int)->void:
	if start<=0:return
	total[label]=int(total.get(label,0))+Time.get_ticks_usec()-start
	calls[label]=int(calls.get(label,0))+1
static func report(frames:int)->void:
	var names:=total.keys()
	names.sort_custom(func(a,b):return total[a]>total[b])
	for label in names:
		print("CROWD_HOTSPOT ",label," inclusive_ms_per_frame=",float(total[label])/1000./frames," calls_per_frame=",float(calls[label])/frames)
