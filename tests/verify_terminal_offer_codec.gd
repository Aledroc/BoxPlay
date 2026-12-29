extends Node
## One data-integrity scenario for the append-only catalog and fallbacks.
const CODEC:=preload("res://world/missions/field_terminal_wire.gd")

func _ready()->void:
	var nm:=get_node("/root/NetworkManager")
	var offers:Dictionary={}
	for i in CODEC.CATALOG.size():
		var offer:Dictionary=CODEC.CATALOG[i].duplicate(true)
		offer["pos"]=Vector2(1200.378+i*13.425,3120.676-i*9.234)
		if i%2==0:offer["stage"]=i%4
		if offer.key=="transcript_order":offer["target"]=[2,0,3]
		if offer.key=="rescue_manifest":offer["target"]=[1,0,1]
		if offer.key=="survey_chart":offer["target"]=[13,40,67]
		if offer.key=="search_bearings":offer["target"]=[130,126,126,129,128,128]
		if offer.key=="commander_chronicle":offer["target"]=[3,0,5]
		if offer.key=="escort_intake":offer["target"]=[1]
		if offer.key=="dispatch_receipts":offer["target"]=[0,1,2]
		if offer.key=="escort_route_chart":
			offer["road"]=PackedVector2Array([Vector2(123,456),Vector2(400,500),Vector2(900,1500)])
			offer["target"]=[hash(offer.road),0,1]
		offers[i]=offer
	# A modified future metadata value, unknown key and non-byte dynamic
	# value must all survive without trying to apply the static catalog.
	var changed:Dictionary=CODEC.CATALOG[0].duplicate(true)
	changed["pos"]=Vector2(101.125,103.75);changed["title"]="ИЗМЕНЁННОЕ НАЗВАНИЕ"
	offers[47]=changed
	offers[48]={"key":"future_record","kind":"new_game","pos":Vector2(500.25,250.125),"title":"БУДУЩАЯ ЗАПИСЬ","other":[1,2]}
	var dynamic:Dictionary=CODEC.CATALOG[1].duplicate(true)
	dynamic["pos"]=Vector2(101,202);dynamic["target"]=[256]
	offers[49]=dynamic
	var ms:Dictionary={"fto":offers,"ftb":13,"phase":"station"}
	var packed:Dictionary=CODEC.pack_state(ms)
	var decoded:Variant=CODEC.unpack_state(packed)
	var checked:bool=CODEC.CATALOG.size()==47 and packed.has("ftc") and packed.get("fto",{}).size()==4 and decoded is Dictionary and decoded==ms
	var old:Dictionary=CODEC.pack_state({"fto":{48:offers[48]}})
	checked=checked and not old.has("ftc") and CODEC.unpack_state(old)==old
	var truncated:Dictionary=packed.duplicate(true);truncated.ftc.resize(5)
	var invalid:Dictionary=packed.duplicate(true);invalid.ftc[0]=255
	checked=checked and CODEC.unpack_state(truncated)==null and CODEC.unpack_state(invalid)==null
	var snapshot:Dictionary={"k":"mission","tk":1,"en":[],"ob":[],"ms":ms}
	var before:Variant=nm.encode_snapshot_wire(snapshot,-1,false)
	var after:Variant=nm.encode_snapshot_wire(snapshot)
	var readback:Variant=nm.decode_snapshot_wire(after)
	checked=checked and readback is Dictionary and readback.ms==ms and nm.decode_snapshot_wire(before).ms==ms
	var before_bytes:=var_to_bytes(before).size();var after_bytes:=var_to_bytes(after).size()
	checked=checked and after_bytes<before_bytes
	# A nearly empty replica still has long restoration metadata. Once
	# removed, the compact bytes fall below the normal compression gate.
	var short_offers:Dictionary={}
	for i in [2,27,32]:
		short_offers[i]=offers[i]
	var short_snap:Dictionary={"k":"mission","tk":2,"en":[],"ob":[],"ms":{"fto":short_offers}}
	var short_before:=var_to_bytes(nm.encode_snapshot_wire(short_snap,-1,false)).size()
	var short_wire:Variant=nm.encode_snapshot_wire(short_snap)
	var short_after:=var_to_bytes(short_wire).size()
	checked=checked and short_after<short_before and nm.decode_snapshot_wire(short_wire).ms==short_snap.ms
	print("TERMINAL_CODEC smaller_scene before=",short_before," after=",short_after)
	print("TERMINAL_CODEC catalog=",CODEC.CATALOG.size()," preserved_fallbacks=",packed.get("fto",{}).size()," offers_raw_before=",var_to_bytes(ms.fto).size()," offers_raw_after=",var_to_bytes(packed).size()," wire_before=",before_bytes," wire_after=",after_bytes," exact=",checked)
	get_tree().quit(0 if checked else 1)
