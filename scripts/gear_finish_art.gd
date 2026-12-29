class_name GearFinishArt
extends RefCounted
## Purely cosmetic game illustration selection. No item properties, gameplay
## statistics, collision, actions, or network actor state are modified.
const ART_DIR:="res://assets/weapons/finishes/"
const SUPPORTED:={"ithaca_37":true,"m16a1":true,"m1911":true,"m3_grease_gun":true}
const NAMES:={"base":"ШТАТНАЯ","a1":"A I · ПОЛЕВАЯ ТКАНЬ","a2":"A II · ЛИСТВА","a3":"A III · ЛОТОС",
  "b1":"Б I · ЛАК","b2":"Б II · ПОЛОСЫ","b3":"Б III · ЭМБЛЕМА",
  "c1":"В I · ЁЛОЧКА","c2":"В II · ЗИГЗАГ","c3":"В III · МЕДНАЯ ЗВЕЗДА"}
static var _cache:Dictionary={}
static var _selection_cache:Dictionary={}
static func canonical(id:String)->String:
	var key:=WeaponData.resolve_id(id)
	return "ithaca_37" if key=="shotgun" else key

static func supports(id:String)->bool:
	return SUPPORTED.has(canonical(id))

static func storage_key(id:String)->String:
	return UpgradeManager.storage_key(canonical(id),"weapon")

static func path_for(id:String,finish:String)->String:
	if not supports(id) or finish=="base" or not NAMES.has(finish):return ""
	return ART_DIR+canonical(id)+"_"+finish+".png"

static func choices(id:String)->Array[String]:
	var result:Array[String]=["base"]
	if not supports(id):return result
	for branch in UpgradeManager.get_branches(canonical(id),"weapon"):
		for tier in range(1,mini(3,branch.get("tiers",[]).size())+1):
			var finish:=str(branch.get("id",""))+str(tier)
			var path:=path_for(id,finish)
			if not path.is_empty() and ResourceLoader.exists(path):result.append(finish)
	return result

static func unlocked(id:String,finish:String)->bool:
	if finish=="base":return true
	if not supports(id) or finish.length()!=2 or not choices(id).has(finish):return false
	var active:=UpgradeManager.get_selected_branch(canonical(id),"weapon")
	var level:=UpgradeManager.get_level(canonical(id),"weapon")
	return finish.substr(0,1)==active and finish.substr(1).to_int()<=level

static func _save()->Node:
	var tree:=Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("SaveData") if tree else null

static func selected(id:String)->String:
	if not supports(id):return "base"
	var sd:=_save()
	if not sd:return "base"
	var key:=storage_key(id)
	var item:=str(sd.get_gear_finish(key))
	if item=="base":return "base"
	# Reading the cosmetic choice every frame must not recreate texture
	# resources or enumerate the branch catalog every frame.
	var stamp:=[item,sd.get_upgrade_level(key),sd.get_upgrade_level(canonical(id)),sd.get_upgrade_branch(key)]
	var cached:Dictionary=_selection_cache.get(key,{})
	if cached.get("stamp",[])==stamp:return str(cached.get("finish","base"))
	var finish:=item if unlocked(id,item) else "base"
	_selection_cache[key]={"stamp":stamp,"finish":finish}
	return finish

static func select(id:String,finish:String,persist:bool=true)->bool:
	if not supports(id) or not unlocked(id,finish):return false
	var sd:=_save()
	if not sd:return false
	return bool(sd.set_gear_finish(storage_key(id),finish,persist))

static func texture_for(id:String,finish:String)->Texture2D:
	var path:=path_for(id,finish)
	if path.is_empty():return null
	if not _cache.has(path):_cache[path]=load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[path] as Texture2D

static func selected_texture(id:String)->Texture2D:
	return texture_for(id,selected(id))

static func label(finish:String)->String:
	return str(NAMES.get(finish,"ШТАТНАЯ"))
