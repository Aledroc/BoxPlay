extends Node
const VARIANTS:=preload("res://world/missions/foliage_variants.gd")
func _ready()->void:run.call_deferred()
func run()->void:
	var source:Dictionary={}
	var gates:Dictionary={1:{}}
	var expected:Dictionary={}
	for base in VARIANTS.VARIANTS:
		var transforms:Array=[];var colors:=PackedColorArray()
		for i in 45:
			var pos:=Vector2(i*21+40,40+source.size()*100)
			transforms.append(Transform2D(.012,pos))
			colors.append(Color(.91,.93,.87,1.))
			expected[pos]=[base,transforms[-1],colors[-1]]
		source[base]={"transforms":transforms,"colors":colors}
		gates[1][base]=PackedInt32Array([0,1,2,3,4,5,6,7,8])
	var split:=VARIANTS.split(source,gates,77)
	var same:=VARIANTS.split(source,gates,77)
	var count:=0;var seen:Dictionary={};var ok:=split==same
	var by_base:Dictionary={}
	for key in split.types:
		var bucket:Dictionary=split.types[key]
		var art:String=bucket.texture
		if not art.is_empty():
			var tex:Texture2D=load(art)
			ok=ok and is_instance_valid(tex) and tex.get_width()>0 and tex.get_height()>0
			by_base[bucket.base]=int(by_base.get(bucket.base,0))+1
		for i in bucket.transforms.size():
			var xf:Transform2D=bucket.transforms[i]
			ok=ok and expected.get(xf.origin,[])==[bucket.base,xf,bucket.colors[i]] and not seen.has(xf.origin)
			seen[xf.origin]=true;count+=1
	var full:Dictionary={};var first:Dictionary={}
	for key in split.gates[1]:
		for i in split.gates[1][key]:full[split.types[key].transforms[i].origin]=true
	for key in split.first_gates[1]:
		for i in split.first_gates[1][key]:first[split.types[key].transforms[i].origin]=true
	for base in source:
		ok=ok and by_base.get(base,0)==VARIANTS.VARIANTS[base].size()
		for i in 9:
			var p:Vector2=source[base].transforms[i].origin
			ok=ok and full.has(p) and (first.has(p)==(i%3==0))
	var total:=source.size()*45
	ok=ok and count==total and full.size()==source.size()*9 and first.size()==source.size()*3
	print("FOLIAGE_VARIANTS deterministic=",split==same," count=",count," variants=",by_base," remapped=",full.size()," first_cut=",first.size()," pass=",ok)
	get_tree().quit(0 if ok else 1)
