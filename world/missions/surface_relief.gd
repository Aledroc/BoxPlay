extends RefCounted

# One texel per two world units. The wheels use the same bilinear sampling as the ground.
const SIZE := 512
static var _field: Image
static var _texture: ImageTexture

static func field() -> Image:
	if not _field:
		var noise := FastNoiseLite.new()
		noise.frequency = .036
		noise.fractal_octaves = 2
		_field = noise.get_seamless_image(SIZE, SIZE, false, false, .15, false)
	return _field

static func bind_ground(material: ShaderMaterial) -> void:
	if not _texture:
		_texture = ImageTexture.create_from_image(field())
	material.set_shader_parameter("relief_tex", _texture)

static func height(point: Vector2) -> float:
	var image := field()
	var p := point * .5
	var corner := p.floor()
	var frac := p - corner
	var x := posmod(int(corner.x), SIZE)
	var y := posmod(int(corner.y), SIZE)
	var right := (x + 1) % SIZE
	var down := (y + 1) % SIZE
	var a := lerpf(image.get_pixel(x,y).r, image.get_pixel(right,y).r, frac.x)
	var b := lerpf(image.get_pixel(x,down).r, image.get_pixel(right,down).r, frac.x)
	return lerpf(a,b,frac.y) * 2. - 1.
