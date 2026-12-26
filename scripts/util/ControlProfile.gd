class_name ControlProfile
extends RefCounted

## Personal keyboard aliases for actions already registered by the game.
## Hard-wired contextual and mouse shortcuts are shown separately in UI,
## not falsely advertised as configurable. Existing game actions are not
## redefined here, and Q/E remain reserved as requested by the designer.
const SPECS:Array[Dictionary]=[
	{"id":"p1_move_up","label":"Движение вперёд","group":"ДВИЖЕНИЕ","default":KEY_W},
	{"id":"p1_move_down","label":"Движение назад","group":"ДВИЖЕНИЕ","default":KEY_S},
	{"id":"p1_move_left","label":"Движение влево","group":"ДВИЖЕНИЕ","default":KEY_A},
	{"id":"p1_move_right","label":"Движение вправо","group":"ДВИЖЕНИЕ","default":KEY_D},
	{"id":"p1_sprint","label":"Спринт","group":"ДВИЖЕНИЕ","default":KEY_SHIFT},
	{"id":"p1_crouch","label":"Присесть / встать","group":"ДВИЖЕНИЕ","default":KEY_C},
	{"id":"p1_dive","label":"Нырок","group":"ДВИЖЕНИЕ","default":KEY_SPACE},
	{"id":"p1_medkit","label":"Аптечка","group":"ДЕЙСТВИЯ","default":KEY_F},
	{"id":"p1_clear_brush","label":"Расчистить заросли","group":"ДЕЙСТВИЯ","default":KEY_V},
	{"id":"p1_reload","label":"Перезарядка","group":"ДЕЙСТВИЯ","default":KEY_R},
	{"id":"p1_next_weapon","label":"Следующий слот · клавиша","group":"ДЕЙСТВИЯ","default":KEY_NONE,"optional":true},
	{"id":"p1_prev_weapon","label":"Предыдущий слот · клавиша","group":"ДЕЙСТВИЯ","default":KEY_NONE,"optional":true},
	{"id":"game_pause","label":"Пауза · дополнительная","group":"ДЕЙСТВИЯ","default":KEY_P,"note":"Esc остаётся"},
	{"id":"jeep_radio_toggle","label":"Джип · радио вкл./выкл.","group":"ТРАНСПОРТ","default":KEY_J,"optional":true},
	{"id":"jeep_radio_next","label":"Джип · следующая запись","group":"ТРАНСПОРТ","default":KEY_N,"optional":true},
	{"id":"jeep_headlights","label":"Джип · фары","group":"ТРАНСПОРТ","default":KEY_H,"optional":true},
	{"id":"p1_fire","label":"Клавиатурный режим · действие","group":"ДОП. КЛАВИАТУРА","default":KEY_SPACE,"note":"В режиме мыши ЛКМ фиксирована"},
	{"id":"p2_move_up","label":"Игрок 2 · вперёд","group":"ДОП. КЛАВИАТУРА","default":KEY_UP},
	{"id":"p2_move_down","label":"Игрок 2 · назад","group":"ДОП. КЛАВИАТУРА","default":KEY_DOWN},
	{"id":"p2_move_left","label":"Игрок 2 · влево","group":"ДОП. КЛАВИАТУРА","default":KEY_LEFT},
	{"id":"p2_move_right","label":"Игрок 2 · вправо","group":"ДОП. КЛАВИАТУРА","default":KEY_RIGHT},
	{"id":"p2_fire","label":"Игрок 2 · действие","group":"ДОП. КЛАВИАТУРА","default":KEY_SLASH},
	{"id":"p2_next_weapon","label":"Игрок 2 · следующий слот","group":"ДОП. КЛАВИАТУРА","default":KEY_PERIOD,"optional":true},
	{"id":"p2_prev_weapon","label":"Игрок 2 · предыдущий слот","group":"ДОП. КЛАВИАТУРА","default":KEY_COMMA,"optional":true},
	{"id":"p2_clear_brush","label":"Игрок 2 · заросли","group":"ДОП. КЛАВИАТУРА","default":KEY_K},
]
const FIXED:Array[Array]=[
	["Взаимодействие в мире","E"],
	["Карта операции","Tab / M"],
	["Радио и навигация в нём","Ctrl + WASD / стрелки"],
	["Выбор гранаты","G"],
	["Выкладка в лагере","L"],
	["Разделы лагеря / наблюдение","Q / E · ← / →"],
	["Слоты операции / прокрутка","1–4 / колесо"],
	["Мышь / пинг","ЛКМ / ПКМ / СКМ"],
	["Закрыть окно / пауза","Esc"],
]
const RESERVED:Dictionary={
	KEY_Q:"разделы / наблюдение",KEY_E:"взаимодействие / наблюдение",KEY_TAB:"карта",KEY_M:"карта",
	KEY_CTRL:"радио",KEY_G:"выбор гранаты",KEY_L:"выкладка",KEY_ESCAPE:"закрытие окна / пауза",
	KEY_LEFT:"стрелки / наблюдение",KEY_RIGHT:"стрелки / наблюдение",KEY_UP:"вторичная навигация",KEY_DOWN:"вторичная навигация",
	KEY_0:"фиксированный цифровой слот",KEY_1:"фиксированный цифровой слот",KEY_2:"фиксированный цифровой слот",KEY_3:"фиксированный цифровой слот",KEY_4:"фиксированный цифровой слот",KEY_5:"фиксированный цифровой слот",KEY_6:"фиксированный цифровой слот",KEY_7:"фиксированный цифровой слот",KEY_8:"фиксированный цифровой слот",KEY_9:"фиксированный цифровой слот",
}
const LEGACY_FIELDS:Array[String]=["p1_key_move_up","p1_key_move_down","p1_key_move_left","p1_key_move_right","p1_key_shoot","p1_key_next_weapon","p1_key_prev_weapon","p2_key_move_up","p2_key_move_down","p2_key_move_left","p2_key_move_right","p2_key_shoot","p2_key_next_weapon","p2_key_prev_weapon"]

static func spec(id:String)->Dictionary:
	for row in SPECS:
		if str(row.id)==id:return row
	return {}

static func key_label(key:int)->String:
	if key==KEY_NONE:return "Не назначено"
	var name:=OS.get_keycode_string(key)
	return name if not name.is_empty() else "Неизвестная клавиша"

static func reserved_reason(id:String,key:int)->String:
	if id.begins_with("p2_move_") and key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:return ""
	return str(RESERVED.get(key,""))

static func key_allowed(id:String,key:int)->bool:
	var row:=spec(id)
	if row.is_empty():return false
	if key==KEY_NONE:return bool(row.get("optional",false))
	if key<=0 or key>=KEY_UNKNOWN or not reserved_reason(id,key).is_empty():return false
	var name:=OS.get_keycode_string(key)
	return not name.is_empty() and name!= "Unknown"

static func contextual_duplicate(a:String,b:String,key:int)->bool:
	# Existing SPACE is both legacy keyboard-mode action and dive in the
	# mouse mode. Preserve that intentional historic alias, not new clashes.
	return key==KEY_SPACE and ((a=="p1_fire" and b=="p1_dive") or (a=="p1_dive" and b=="p1_fire"))

static func sanitize(raw:Variant)->Dictionary:
	var out:Dictionary={}
	if not raw is Dictionary:return out
	for id in raw:
		if raw[id] is int and key_allowed(str(id),int(raw[id])):out[str(id)]=int(raw[id])
	return out
