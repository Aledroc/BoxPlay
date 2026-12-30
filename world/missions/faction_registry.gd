class_name FactionRegistry
extends RefCounted
## Keep every historical 31-bit seed unchanged. The new flag is above that
## range; Godot RPC uses a signed 64-bit Variant integer for mission seed.
const VIETNAM_FLAG:=0x100000000
static func from_seed(value:int)->String:
 if value&VIETNAM_FLAG:return VietnamFaction.ID
 return SovietFaction.from_seed(value)
static func mark_seed(value:int,faction:String)->int:
 var clean:int=value&~(VIETNAM_FLAG|SovietFaction.FLAG)
 if faction==VietnamFaction.ID:return clean|VIETNAM_FLAG
 if faction==SovietFaction.SOVIET:return clean|SovietFaction.FLAG
 return clean
static func region_name(faction:String)->String:
 return VietnamFaction.REGION if faction==VietnamFaction.ID else SovietFaction.region_name(faction)
static func title(faction:String)->String:
 return VietnamFaction.TITLE if faction==VietnamFaction.ID else SovietFaction.title(faction)
static func operation_pool(faction:String)->Array[Dictionary]:
 if faction==VietnamFaction.ID:return VietnamFaction.operation_pool()
 if faction==SovietFaction.SOVIET:return SovietFaction.operation_pool()
 return MissionTypes.OBJECTIVES.duplicate(true)
