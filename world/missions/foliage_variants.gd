extends RefCounted
## Pure rendering variation. Never consumes the placement RNG or moves
## a plant, changes the original gate ID, or changes a collision shape.
const ROOT="res://assets/missions/foliage/variants/"
const VARIANTS:Dictionary={
	"small_bush":["bush_twinleaf","bush_needleleaf"],
	"fern":["fern_split"],
	"bamboo_clump":["bamboo_angled"],
	"palm_grove":["palm_fan","palm_leaning"],
	"rocky_crag":["stone_slab","stone_split"],
	"rocky_boulder":["stone_moss","stone_split"],
}
const PATHS:Dictionary={
	"approved_bush.png":"small_bush","approved_fern.png":"fern",
	"approved_bamboo.png":"bamboo_clump","approved_palm.png":"palm_grove",
	"approved_stone.png":"rocky_boulder","rocky_boulder.png":"rocky_boulder",
	"rocky_crag.png":"rocky_crag","rocky_slab.png":"rocky_crag",
}
static func choice(base:String,pos:Vector2,seed_value:int)->String:
	var alternatives:Array=VARIANTS.get(base,[])
	if alternatives.is_empty():return ""
	# Original remains one of the visible choices. No RNG stream is touched.
	var native_weight:=alternatives.size()+1
	var n:=posmod(hash([seed_value,roundi(pos.x*8.),roundi(pos.y*8.),base]),native_weight+alternatives.size())
	return "" if n<native_weight else str(alternatives[n-native_weight])

static func prop_path(original:String,pos:Vector2,seed_value:int)->String:
	var base:String=PATHS.get(original.get_file(),"")
	var variant:=choice(base,pos,seed_value)
	return original if variant.is_empty() else ROOT+variant+".png"

static func split(source:Dictionary,gates:Dictionary,seed_value:int)->Dictionary:
	var types:Dictionary={};var mapping:Dictionary={}
	for base in source:
		var bucket:Dictionary=source[base]
		var transforms:Array=bucket.get("transforms",[])
		var colors:PackedColorArray=bucket.get("colors",PackedColorArray())
		var remap:Array=[]
		for i in transforms.size():
			var variant:=choice(base,transforms[i].origin,seed_value)
			var key:String=base if variant.is_empty() else base+"__"+variant
			if not types.has(key):types[key]={"transforms":[],"colors":[],"base":base,"texture":"" if variant.is_empty() else ROOT+variant+".png"}
			var dest:Dictionary=types[key]
			remap.append([key,dest.transforms.size()])
			dest.transforms.append(transforms[i])
			dest.colors.append(colors[i] if i<colors.size() else Color.WHITE)
		mapping[base]=remap
	for key in types:types[key].colors=PackedColorArray(types[key].colors)
	var full:Dictionary={};var first:Dictionary={}
	for id in gates:
		var all:Dictionary={};var partial:Dictionary={}
		for base in gates[id]:
			var original:PackedInt32Array=gates[id][base]
			for i in original.size():
				var slot:=int(original[i])
				if not mapping.has(base) or slot<0 or slot>=mapping[base].size():continue
				var dest:Array=mapping[base][slot];var key:String=dest[0];var index:int=dest[1]
				if not all.has(key):all[key]=PackedInt32Array()
				var list:PackedInt32Array=all[key];list.append(index);all[key]=list
				# Exactly the same original gate positions on first cut.
				if i%3==0:
					if not partial.has(key):partial[key]=PackedInt32Array()
					var partial_list:PackedInt32Array=partial[key];partial_list.append(index);partial[key]=partial_list
		full[id]=all;first[id]=partial
	return {"types":types,"gates":full,"first_gates":first}
