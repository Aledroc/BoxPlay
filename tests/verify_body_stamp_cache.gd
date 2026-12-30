extends Node
const CACHE:=preload("res://assets/characters/painted_surface_cache.gd")
func _ready()->void:run.call_deferred()
func run()->void:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
	var rng:=RandomNumberGenerator.new();rng.seed=712
	var count:=0
	var time:=Time.get_ticks_usec()
	for i in 200:
		var data:=PackedByteArray()
		for j in 18:
			var uv:=Vector2(rng.randf_range(.16,.84),rng.randf_range(.16,.84)) if j%3!=0 else Vector2(.42,.51)
			var before:=data
			data=CACHE.stamp(before,uv,j%5==1,Vector2(1.,1.+float(i%5)*.4),i%4,j%8)
			ctx.update(data)
			count+=1
	print("BODY_STAMP_PROFILE us=",Time.get_ticks_usec()-time," stamps=",count," digest=",ctx.finish().hex_encode())
	get_tree().quit(0)
