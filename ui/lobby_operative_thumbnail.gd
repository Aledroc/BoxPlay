extends RefCounted
## Existing neutral character portrait, sampled from the exact authored
## head part of the same direction as the full-body selection preview.
## No new artwork, generated face, hit-zone or movement code.
static var _entries:Dictionary={}
static var _textures:Dictionary={}

static func get_portrait(skin:String)->Texture2D:
	if _textures.has(skin):return _textures[skin]
	if _entries.is_empty():
		var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/skeletons/index.json"))
		if parsed is Dictionary:_entries=parsed.get("skins",{})
	var info:Dictionary=_entries.get(skin,{})
	var head:Dictionary=info.get("directions",{}).get("1",{}).get("head",{})
	if head.is_empty():return null
	var independent:=head.has("independent_rect")
	var region:Array=head.get("independent_rect" if independent else "rect",[])
	if region.size()!=4:return null
	var filename:=str(info.get("limb_atlas",info.get("atlas",""))) if independent else str(info.get("atlas",""))
	if filename.is_empty() or not ResourceLoader.exists(filename):return null
	var atlas:=load(filename) as Texture2D
	if not atlas:return null
	var icon:=AtlasTexture.new()
	icon.atlas=atlas
	icon.region=Rect2(float(region[0]),float(region[1]),float(region[2]),float(region[3]))
	icon.filter_clip=true
	_textures[skin]=icon
	return icon
