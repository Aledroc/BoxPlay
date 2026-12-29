extends RefCounted
## Wire IDs are append-only for protocol 60. Metadata is never assumed:
## packing compares the actual offer against the reconstructed dictionary,
## and sends an unfamiliar/changed offer intact as a fallback.
const VERSION:=1
const FIXED_RECORD:=11
const CATALOG: Array[Dictionary]=[
	{"key":"training_1","kind":"match","title":"ЛАБОРАТОРИЯ-4  /  УЧЕБНАЯ ПАНЕЛЬ 1"},
	{"key":"training_2","kind":"rotate","title":"ЛАБОРАТОРИЯ-4  /  УЧЕБНАЯ ПАНЕЛЬ 2"},
	{"key":"plane_start","kind":"restore","title":"РАНЧ ХЭНД  /  ОЧИСТКА БОРТОВОГО ЖУРНАЛА","record":["БОРТОВОЙ ЖУРНАЛ · ЛОТОС","АРХИВНАЯ ЗАПИСЬ СОХРАНЕНА","ПЕРЕДАТЬ ЛИСТ НА ЧТЕНИЕ"]},
	{"key":"plane_record","kind":"arcade","title":"ДЕЛЬТА-9  /  ЛЕНТА БОРТОВОЙ ЗАПИСИ"},
	{"key":"support_camp_signs","kind":"match","title":"ЛОТОС-СЕВЕР  /  ЛАГЕРНЫЕ ЗНАКИ"},
	{"key":"support_camp_journal","kind":"roster","title":"ЛОТОС-СЕВЕР  /  ЖУРНАЛ ЛАГЕРЯ"},
	{"key":"trace_mosaic","kind":"lines","title":"ЛАБОРАТОРИЯ-4  /  УСЛОВНЫЕ ОБРАЗЦЫ"},
	{"key":"trace_registry","kind":"timing","title":"ЛАБОРАТОРИЯ-4  /  ПЕЧАТИ РЕЗУЛЬТАТА"},
	{"key":"depot_archive_pages","kind":"digits","title":"АРХИВ  /  ПОРЯДОК СТРАНИЦ"},
	{"key":"depot_archive_receipt","kind":"roster","title":"АРХИВ  /  ПРИЁМ ВЕДОМОСТИ"},
	{"key":"route_waybill","kind":"path","title":"КАРТОТЕКА  /  ПУТЕВЫЕ ОТМЕТКИ"},
	{"key":"route_receipt","kind":"stamps","title":"КАРТОТЕКА  /  ПРИЁМ ЛИСТА"},
	{"key":"upload_note","kind":"shape","title":"АРХИВ  /  КОНТРОЛЬНАЯ ЗАПИСЬ"},
	{"key":"upload_stamp","kind":"timing","title":"АРХИВ  /  КОНТРОЛЬНЫЕ ПЕЧАТИ"},
	{"key":"dispatch_labels","kind":"ledger","title":"ПОЛЕВОЙ СТОЛ  /  СВЕРКА КВИТАНЦИЙ"},
	{"key":"dispatch_registry","kind":"stamps","title":"ПОЛЕВОЙ СТОЛ  /  ПОДТВЕРЖДЕНИЕ ЗАПИСИ"},
	{"key":"survey_map","kind":"map","title":"КАРТОТЕКА  /  ТРИ ПЛОЩАДКИ"},
	{"key":"survey_register","kind":"stamps","title":"КАРТОТЕКА  /  РЕЕСТР ПЛОЩАДОК"},
	{"key":"warehouse_stock","kind":"pack","title":"СКЛАД РАНЧ ХЭНД  /  РАСКЛАДКА ВЕДОМОСТИ"},
	{"key":"warehouse_register","kind":"inspect","title":"СКЛАД РАНЧ ХЭНД  /  ОСМОТР ПРЕДМЕТОВ","inspect_profile":"stock"},
	{"key":"commander_message","kind":"inspect","title":"АРХИВ  /  ОСМОТР НАЙДЕННЫХ ВЕЩЕЙ","inspect_profile":"archive"},
	{"key":"commander_archive","kind":"sort","title":"АРХИВ  /  ХРОНОЛОГИЯ ЗАПИСЕЙ"},
	{"key":"rescue_roster","kind":"roster","title":"ПОСТ СПАСЕНИЯ  /  ТАБЕЛЬ"},
	{"key":"rescue_receipt","kind":"ledger","title":"ПОСТ СПАСЕНИЯ  /  РЕЕСТР ВЕРНУВШИХСЯ"},
	{"key":"escort_waybill","kind":"map","title":"ЛОТОС-СЕВЕР  /  ПУТЕВОЙ ЛИСТ"},
	{"key":"escort_receipt","kind":"ledger","title":"ЛОТОС-СЕВЕР  /  ПРИЁМКА ГРУЗА"},
	{"key":"capture_roster","kind":"roster","title":"ЛОТОС-СЕВЕР  /  ТАБЕЛЬ ПОСТА"},
	{"key":"capture_register","kind":"echo","title":"ЛОТОС-СЕВЕР  /  РЕГИСТРАЦИЯ ПОСТА"},
	{"key":"search_0","kind":"restore","title":"АРХИВ  /  ОЧИСТКА ПОИСКОВОЙ ЗАПИСИ","record":["ПОЛЕВАЯ ВЫПИСКА · ДЕЛЬТА-9","ОТМЕТКИ ПОИСКА СОХРАНЕНЫ","ДАЛЕЕ — РАСШИФРОВКА СЕКТОРОВ"]},
	{"key":"search_1","kind":"grid","title":"АРХИВ  /  ПУТЕВЫЕ ЛИСТЫ","record":["ПОЛЕВАЯ ВЫПИСКА · ДЕЛЬТА-9","ОТМЕТКИ ПОИСКА СОХРАНЕНЫ","ДАЛЕЕ — РАСШИФРОВКА СЕКТОРОВ"]},
	{"key":"search_receipt","kind":"search_inventory","title":"АРХИВ  /  РЕЕСТР НАХОДОК"},
	{"key":"field_pages","kind":"restore","title":"КАРТОТЕКА  /  ОЧИСТКА ЖУРНАЛА","record":["ПОГОДНЫЙ ЖУРНАЛ · МУССОН","ПОЛЕВЫЕ НАБЛЮДЕНИЯ СОХРАНЕНЫ","ПЕРЕДАТЬ ЖУРНАЛ В КАРТОТЕКУ"]},
	{"key":"field_receipt","kind":"audit","title":"КАРТОТЕКА  /  РЕВИЗИЯ ЖУРНАЛА"},
	{"key":"medical_records","kind":"audit","title":"ЛАЗАРЕТ / РЕВИЗИЯ СПИСКА"},
	{"key":"mia_record","kind":"inspect","title":"ПОСТ СПАСЕНИЯ  /  ОСМОТР ВЕЩЕЙ ПАТРУЛЯ","inspect_profile":"patrol"},
	{"key":"mia_receipt","kind":"audit","title":"ПОСТ СПАСЕНИЯ  /  РЕВИЗИЯ ТАБЕЛЯ"},
	{"key":"cache_labels","kind":"pack","title":"РАНЧ ХЭНД  /  ВЕДОМОСТЬ СХРОНА"},
	{"key":"transcript_order","kind":"match","title":"АРХИВ  /  ПОРЯДОК ОТМЕТОК"},
	{"key":"transcript_receipt","kind":"arcade","title":"АРХИВ  /  СВЕРКА КАРТОЧКИ"},
	{"key":"waypost_route","kind":"map","title":"ПУТЕВОЙ ПОСТ / ЗАПИСЬ ГРАЖДАНСКОГО МАРШРУТА"},
	{"key":"rescue_manifest","kind":"rescue_manifest","title":"ПОСТ СПАСЕНИЯ  /  ВЕДОМОСТЬ ВОЗВРАТА"},
	{"key":"survey_chart","kind":"survey_chart","title":"КАРТОТЕКА  /  ПОЛЕВОЙ ПЛАНШЕТ"},
	{"key":"search_bearings","kind":"search_bearings","title":"АРХИВ  /  НАПРАВЛЕНИЯ ПОИСКА"},
	{"key":"commander_chronicle","kind":"chronicle","title":"АРХИВ  /  ХРОНОЛОГИЯ ЗАПИСЕЙ"},
	{"key":"escort_intake","kind":"escort_intake","title":"ЛОТОС-СЕВЕР  /  ПРИЁМКА ГРУЗА"},
	{"key":"escort_route_chart","kind":"escort_route_chart","title":"ЛОТОС-СЕВЕР  /  ПУТЕВОЙ ЛИСТ"},
	{"key":"dispatch_receipts","kind":"dispatch_receipts","title":"ПОЛЕВОЙ СТОЛ  /  РЕЕСТР СНАБЖЕНИЯ"},
]

static func _catalog_index(key:String)->int:
	for i in CATALOG.size():
		if CATALOG[i].key==key:return i
	return -1

# Only the position and optional stage/target vary per offer. Exact
# floating point positions are retained; unlike other replica fields,
# terminal coordinates determine local input availability.
static func pack_state(ms:Dictionary)->Dictionary:
	var offers:Variant=ms.get("fto",null)
	if not offers is Dictionary or offers.is_empty():return ms
	var packet:=PackedByteArray([VERSION])
	var fallback:Dictionary={}
	for idx in offers:
		var offer:Variant=offers[idx]
		if not idx is int or int(idx)<0 or int(idx)>255 or not offer is Dictionary:
			fallback[idx]=offer;continue
		var code:=_catalog_index(str(offer.get("key","")))
		if code<0 or not offer.get("pos") is Vector2:
			fallback[idx]=offer;continue
		var pos:Vector2=offer.pos
		if not pos.is_finite():fallback[idx]=offer;continue
		var reconstructed:Dictionary=CATALOG[code].duplicate(true)
		reconstructed["pos"]=pos
		var flags:=0
		if offer.has("stage"):
			if not offer.stage is int or int(offer.stage)<0 or int(offer.stage)>255:
				fallback[idx]=offer;continue
			flags|=1;reconstructed["stage"]=offer.stage
		if offer.has("target"):
			if not offer.target is Array or offer.target.size()>255:
				fallback[idx]=offer;continue
			var valid:=true
			for v in offer.target:
				if not v is int or int(v)<0 or int(v)>255:valid=false;break
			if not valid:fallback[idx]=offer;continue
			flags|=2;reconstructed["target"]=offer.target
		# If gameplay metadata changes, do not strip it silently.
		if reconstructed!=offer:fallback[idx]=offer;continue
		var off:=packet.size();packet.resize(off+FIXED_RECORD)
		packet[off]=int(idx);packet[off+1]=code;packet[off+2]=flags
		packet.encode_float(off+3,pos.x);packet.encode_float(off+7,pos.y)
		# Guard against any future double-precision build silently altering a position.
		if Vector2(packet.decode_float(off+3),packet.decode_float(off+7))!=pos:
			packet.resize(off);fallback[idx]=offer;continue
		if flags&1:packet.append(int(offer.stage))
		if flags&2:
			packet.append(offer.target.size())
			for v in offer.target:packet.append(int(v))
	if packet.size()==1:return ms
	var compact:=ms.duplicate(false)
	compact.erase("fto");compact["ftc"]=packet
	if not fallback.is_empty():compact["fto"]=fallback
	return compact

# Restore the public mission dictionary before the ordinary mission
# snapshot handler sees it, including old full snapshots and fallbacks.
static func unpack_state(ms:Dictionary)->Variant:
	if not ms.has("ftc"):return ms
	if not ms.ftc is PackedByteArray:return null
	var packet:PackedByteArray=ms.ftc
	if packet.size()<1 or int(packet[0])!=VERSION:return null
	var old:Variant=ms.get("fto",{})
	if not old is Dictionary:return null
	var offers:Dictionary=old.duplicate(true)
	var off:=1
	while off<packet.size():
		if off+FIXED_RECORD>packet.size():return null
		var idx:=int(packet[off]);var code:=int(packet[off+1]);var flags:=int(packet[off+2])
		if code>=CATALOG.size() or flags>3 or offers.has(idx):return null
		var offer:Dictionary=CATALOG[code].duplicate(true)
		var pos:=Vector2(packet.decode_float(off+3),packet.decode_float(off+7))
		if not pos.is_finite():return null
		offer["pos"]=pos;off+=FIXED_RECORD
		if flags&1:
			if off>=packet.size():return null
			offer["stage"]=int(packet[off]);off+=1
		if flags&2:
			if off>=packet.size():return null
			var count:=int(packet[off]);off+=1
			if off+count>packet.size():return null
			var target:Array=[]
			for i in count:target.append(int(packet[off+i]))
			offer["target"]=target;off+=count
		offers[idx]=offer
	var restored:=ms.duplicate(false)
	restored.erase("ftc");restored["fto"]=offers
	return restored
