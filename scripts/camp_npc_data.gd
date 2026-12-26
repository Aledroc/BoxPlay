extends RefCounted
## Civilian and support staff in Black Lotus' outdoor camp. Each is a visible
## local person with a concrete history, not a reskinned selectable soldier.
const ACTORS:Dictionary={
 "camp_ember":{"name":"Уголёк","role":"Проводник · дежурный у костра","position":Vector2(207.,282.),"direction":7,"seated":true,"color":Color("b89a5f"),"lines":[
  {"speaker":"npc","mood":"warm","text":"До карантина я проводил рыбацкие лодки по Сонг-Бе. После крушения мы с местными семьями ушли на этот берег."},
  {"speaker":"player","mood":"quiet","text":"Давно здесь?"},
  {"speaker":"npc","mood":"quiet","text":"С марта. Счётчик помог вывезти детей, а я остался поддерживать огонь и показывать возвращающимся дорогу в лагерь."}]},
 "camp_signal":{"name":"Фара","role":"Радистка · пост связи","position":Vector2(267.,194.),"direction":3,"seated":false,"color":Color("99b18f"),"lines":[
  {"speaker":"npc","mood":"dry","text":"Я обслуживаю связь периметра. Во всём лагере у нас один рабочий резервный пост, поэтому на ночь я остаюсь возле станции."},
  {"speaker":"player","mood":"quiet","text":"Это запись?"},
  {"speaker":"npc","mood":"quiet","text":"Сейчас нет, это дежурный с северной вышки. Рябь показала мне, как сопоставлять повторяющиеся голоса из болот с сохранёнными записями. На зов без подтверждения мы не высылаем людей."}]},
 "camp_store":{"name":"Клёпка","role":"Квартирмейстер · склад и снабжение","position":Vector2(600.,182.),"direction":4,"seated":false,"color":Color("c3a979"),"lines":[
  {"speaker":"npc","mood":"amused","text":"Раньше я учитывал запасные части вертолётов. После аварии на складах появились ящики Лаборатории, но продукты и бинты всё ещё нужны живым."},
  {"speaker":"player","mood":"quiet","text":"А теперь?"},
  {"speaker":"npc","mood":"warm","text":"Я веду свой список вещей для эвакуированных. Картотека сверяет его с реальными накладными, а Шов чинит то, что мы не можем заменить. Так лагерь держится."}]}
}
static func get_actor(id:String)->Dictionary:return ACTORS.get(id,{})
