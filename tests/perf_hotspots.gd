extends RefCounted
static var enabled:=false
static var freeze_enemy_pose:=false
static var totals:Dictionary={}
static var counts:Dictionary={}
static func reset()->void:
	totals.clear();counts.clear()
static func begin()->int:
	return Time.get_ticks_usec() if enabled else 0
static func finish(key:String,start:int)->void:
	if not enabled or start==0:return
	totals[key]=int(totals.get(key,0))+Time.get_ticks_usec()-start
	counts[key]=int(counts.get(key,0))+1
static func report(frames:int)->void:
	for key in totals:
		print("HOTSPOT ",key," ms_per_frame=",float(totals[key])/maxi(1,frames)/1000.," calls_per_frame=",float(counts[key])/maxi(1,frames))
