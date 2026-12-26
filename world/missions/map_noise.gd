class_name MapNoise
extends RefCounted

## Deterministic noise and biome mask generator for Vietnam HD1-style missions.
## Uses Godot's built-in FastNoiseLite so identical seeds always produce identical maps
## across host and clients.

const MASK_SIZE: int = 256
const WORLD_SIZE: float = 4800.0

enum Biome {
	CLEARING = 0,
	RICE_PADDY = 1,
	JUNGLE = 2,
	SWAMP = 3,
	ROCKS = 4,
	VILLAGE = 5,
}


static func generate(seed_val: int, mask_size: int = MASK_SIZE) -> Dictionary:
	var height_noise := FastNoiseLite.new()
	height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	height_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	height_noise.fractal_octaves = 4
	height_noise.frequency = 0.012
	height_noise.seed = seed_val + 101

	var moisture_noise := FastNoiseLite.new()
	moisture_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	moisture_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	moisture_noise.fractal_octaves = 4
	moisture_noise.frequency = 0.010
	moisture_noise.seed = seed_val + 202

	var detail_noise := FastNoiseLite.new()
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	detail_noise.fractal_octaves = 3
	detail_noise.frequency = 0.030
	detail_noise.seed = seed_val + 303

	var height_img := Image.create(mask_size, mask_size, false, Image.FORMAT_L8)
	var moisture_img := Image.create(mask_size, mask_size, false, Image.FORMAT_L8)
	var detail_img := Image.create(mask_size, mask_size, false, Image.FORMAT_L8)
	var biome_img := Image.create(mask_size, mask_size, false, Image.FORMAT_L8)
	var splat_img := Image.create(mask_size, mask_size, false, Image.FORMAT_RGBA8)

	var biome_grid := PackedByteArray()
	biome_grid.resize(mask_size * mask_size)

	for y in range(mask_size):
		var fy := float(y)
		var row_offset := y * mask_size
		for x in range(mask_size):
			var fx := float(x)
			var h := clampf((height_noise.get_noise_2d(fx, fy) + 1.0) * 0.5, 0.0, 1.0)
			var m := clampf((moisture_noise.get_noise_2d(fx, fy) + 1.0) * 0.5, 0.0, 1.0)
			var d := clampf((detail_noise.get_noise_2d(fx, fy) + 1.0) * 0.5, 0.0, 1.0)

			height_img.set_pixel(x, y, Color(h, h, h, 1.0))
			moisture_img.set_pixel(x, y, Color(m, m, m, 1.0))
			detail_img.set_pixel(x, y, Color(d, d, d, 1.0))

			var b := _classify_biome(h, m)
			biome_grid[row_offset + x] = b
			biome_img.set_pixel(x, y, Color(float(b) / 255.0, 0.0, 0.0, 1.0))

			var splat := _biome_to_splat(b)
			splat_img.set_pixel(x, y, splat)

	var dominant := dominant_for(seed_val)
	biome_grid = _apply_cover(seed_val,mask_size,biome_grid,dominant,biome_img,splat_img)
	return {
		"dominant": dominant,
		"dominant_fraction": float(biome_grid.count(dominant)) / biome_grid.size(),
		"jungle_fraction":float(biome_grid.count(Biome.JUNGLE))/float(biome_grid.size()),
		"seed": seed_val,
		"mask_size": mask_size,
		"height": height_img,
		"moisture": moisture_img,
		"detail": detail_img,
		"biome": biome_img,
		"biome_grid": biome_grid,
		"splat": splat_img,
	}


const ROTATION := [Biome.RICE_PADDY, Biome.JUNGLE, Biome.SWAMP, Biome.ROCKS]
const NAMES := ["clearing","rice_paddy","jungle","swamp","rocks"]
const TITLES := ["Поляны","Рисовые поля","Джунгли","Болота","Скалы"]
const DOMINANT_TARGET := .70

static func dominant_for(seed_val:int) -> int:
	return ROTATION[posmod(seed_val,ROTATION.size())]

const SCORE_BINS:=512

static func _apply_cover(seed_val:int,size:int,grid:PackedByteArray,dominant:int,biome_img:Image,splat_img:Image)->PackedByteArray:
	var noise:=FastNoiseLite.new();noise.seed=seed_val^0x4C71;noise.frequency=.014;noise.fractal_octaves=2
	var border:=FastNoiseLite.new();border.seed=seed_val^0x732A;border.frequency=.035;border.fractal_octaves=2
	var buckets:Array[PackedInt32Array]=[]
	for i in SCORE_BINS:buckets.append(PackedInt32Array())
	var forced:=0
	var target:=roundi(float(size*size)*DOMINANT_TARGET)
	for y in size:
		for x in size:
			var idx:=y*size+x
			var original:=int(grid[idx])
			var edge:=mini(mini(x,y),mini(size-1-x,size-1-y))
			var border_depth:=float(size)*.050+border.get_noise_2d(float(x),float(y))*float(size)*.012
			if float(edge)<=border_depth:
				grid[idx]=dominant
				forced+=1
				continue
			# Rank connected regions, preserving native secondary habitats first.
			if original == dominant:
				grid[idx] = Biome.CLEARING
			var affinity := .14 if original == dominant else (.05 if original == Biome.CLEARING else 0.)
			var score := noise.get_noise_2d(x,y)*.43 + .42 + affinity
			var bin := clampi(floori(score*SCORE_BINS),0,SCORE_BINS-1)
			buckets[bin].append(idx)
	var need:=maxi(0,target-forced)
	for bin in range(SCORE_BINS-1,-1,-1):
		for idx in buckets[bin]:
			if need<=0:break
			grid[idx]=dominant
			need-=1
		if need<=0:break
	for y in size:
		for x in size:
			var b:=int(grid[y*size+x])
			biome_img.set_pixel(x,y,Color(float(b)/255.,0.,0.,1.))
			splat_img.set_pixel(x,y,_biome_to_splat(b))
	return grid

static func _classify_biome(h: float, m: float) -> int:
	if h > 0.68:
		return Biome.ROCKS
	if m > 0.66 and h < 0.50:
		return Biome.SWAMP
	if h < 0.44 and m >= 0.42 and m <= 0.66:
		return Biome.RICE_PADDY
	if m > 0.52:
		return Biome.JUNGLE
	return Biome.CLEARING


static func _biome_to_splat(b: int) -> Color:
	match b:
		Biome.CLEARING:
			return Color(0.80, 0.10, 0.10, 0.0)
		Biome.JUNGLE:
			return Color(0.20, 0.05, 0.75, 0.0)
		Biome.RICE_PADDY:
			return Color(0.25, 0.10, 0.15, 0.50)
		Biome.SWAMP:
			return Color(0.05, 0.05, 0.20, 0.70)
		Biome.ROCKS:
			return Color(0.15, 0.55, 0.30, 0.0)
		_:
			return Color(0.80, 0.10, 0.10, 0.0)


static func _world_to_mask(world_pos: Vector2, mask_size: int, world_size: float) -> Vector2i:
	var u := world_pos.x / maxf(world_size, 1.0)
	var v := world_pos.y / maxf(world_size, 1.0)
	var mx := clampi(int(floor(u * float(mask_size))), 0, mask_size - 1)
	var my := clampi(int(floor(v * float(mask_size))), 0, mask_size - 1)
	return Vector2i(mx, my)


static func sample_biome(data: Dictionary, world_pos: Vector2, world_size: float = WORLD_SIZE) -> int:
	var mask_size: int = int(data.get("mask_size", MASK_SIZE))
	var grid: PackedByteArray = data["biome_grid"]
	var p := _world_to_mask(world_pos, mask_size, world_size)
	return int(grid[p.y * mask_size + p.x])


static func sample_height(data: Dictionary, world_pos: Vector2, world_size: float = WORLD_SIZE) -> float:
	var mask_size: int = int(data.get("mask_size", MASK_SIZE))
	var img: Image = data["height"]
	var p := _world_to_mask(world_pos, mask_size, world_size)
	return img.get_pixel(p.x, p.y).r


static func sample_moisture(data: Dictionary, world_pos: Vector2, world_size: float = WORLD_SIZE) -> float:
	var mask_size: int = int(data.get("mask_size", MASK_SIZE))
	var img: Image = data["moisture"]
	var p := _world_to_mask(world_pos, mask_size, world_size)
	return img.get_pixel(p.x, p.y).r


static func is_swamp_water(data: Dictionary, world_pos: Vector2, world_size: float = WORLD_SIZE) -> bool:
	return sample_moisture(data, world_pos, world_size) > 0.72 and sample_height(data, world_pos, world_size) < 0.46
