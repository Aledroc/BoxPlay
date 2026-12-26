class_name OysterLoreData
extends RefCounted

## Данные для кинематографических диалогов, напитков и QoL-бонусов шатра «Голубая устрица».

const MAX_MUGS_PER_LOBBY := 3

const NPCS := [
	{
		"id": "counter",
		"name": "Счётчик",
		"role": "Бармен · учётчик пирса",
		"color": Color("c9a24b"),
		"accent": Color("6e5224"),
		"voice_direction": "Низкий сухой голос, пожилой; сдержанная ирония, длинные паузы; теплота появляется постепенно.",
		"chapters": [
			{
				"title": "I · Доска без имён",
				"lines": [
					{
						"speaker": "npc",
						"mood": "dry",
						"text": "Садись, {PLAYER}. На этой доске нет фамилий. Только количество ушедших и вернувшихся."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "А те, кто не вернулся?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Для штаба — ни одной потери. Для меня — пустой табурет. Запомни разницу."
					}
				]
			},
			{
				"title": "II · Банка с жетонами",
				"lines": [
					{
						"speaker": "npc",
						"mood": "warm",
						"text": "Рад видеть тебя живым. Слышишь, как звенит банка под стойкой?"
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Патроны?"
					},
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "Жетоны. Я сохраняю их, хотя приказано отправлять всё в Лабораторию-4. У каждого был человек, который ждал его домой."
					}
				]
			},
			{
				"title": "III · Счёт, которого нет",
				"lines": [
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "Один и тот же позывной сегодня пил здесь дважды. Первый — до вылета. Второй — после того, как первого уже списали."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Протокол «Хьюи-Резерв». Ты знал?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Я вёл его ведомость. Когда увидел, что людей заменяют строчкой в журнале, спрятал настоящие списки."
					}
				]
			},
			{
				"title": "IV · Лодка без печати",
				"lines": [
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Знаешь, почему у меня стоит пустая кружка у входа? Для тех, кого вывезли с берега без жетонов."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Местные жители?"
					},
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "Да. Рябь помогала найти семьи. В ночь, когда штаб велел грузить только ящики, я посадил на лодку детей. Документы потом исчезли."
					},
					{
						"speaker": "player",
						"mood": "warm",
						"text": "Не зря исчезли."
					}
				]
			},
			{
				"title": "V · Долг",
				"lines": [
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Я боялся не трибунала. Боялся, что больше никто не узнает их имён."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Где списки?"
					},
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "В журнале под счётами за муку. Картотека сохранила копию. Два экземпляра — это уже не слух."
					}
				]
			},
			{
				"title": "VI · Чистая строка",
				"lines": [
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Штаб считает жетоны, Корневище помнит голоса. А мы обязаны помнить людей."
					},
					{
						"speaker": "player",
						"mood": "tense",
						"text": "И если нам прикажут бросить их ещё раз?"
					},
					{
						"speaker": "npc",
						"mood": "warm",
						"text": "Решай сам, {PLAYER}. Только когда вернёшься, не забудь, зачем здесь оставлен свет. Кружка за мой счёт."
					}
				]
			}
		],
		"repeat_lines": [
			{
				"speaker": "npc",
				"mood": "dry",
				"text": "Сегодня ничего нового. На доске твоя строка ещё дышит."
			},
			{
				"speaker": "player",
				"mood": "quiet",
				"text": "Тогда просто посидим."
			},
			{
				"speaker": "npc",
				"mood": "warm",
				"text": "Ещё по кружке?"
			}
		],
		"refuse_mug_line": "Три уже были, {PLAYER}. Четвёртая не пройдёт даже по моей бухгалтерии."
	},
	{
		"id": "mai_lan",
		"name": "Рябь",
		"role": "Радистка · местная переводчица",
		"color": Color("d88b5a"),
		"accent": Color("7d3f22"),
		"voice_direction": "Женский голос, спокойный и ясный, с живой сухой насмешкой; тревожные реплики звучат тише, не стереотипный акцент.",
		"chapters": [
			{
				"title": "I · Чужая радиостанция",
				"lines": [
					{
						"speaker": "npc",
						"mood": "dry",
						"text": "Ты из тех, кто думает, что тишина в джунглях означает безопасность? Я здесь выросла. Тишина тоже предупреждает."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Как тебя звать?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Здесь — Рябь. До карантина я переводила переговоры на переправе. Теперь перевожу помехи."
					}
				]
			},
			{
				"title": "II · Голос с другого берега",
				"lines": [
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "Вчера на 47.2 я услышала брата. Он пропал в марте, ещё до карантина."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Это запись?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Я не знаю. Он сказал фразу, которую знал только он. Пожалуйста, не обещай мне, что он жив."
					}
				]
			},
			{
				"title": "III · Две одинаковые фразы",
				"lines": [
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "Я сохранила два отрывка. Один — голос пилота, другой — голос брата. Между ними одинаковая пауза."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Королева повторяет услышанное."
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Похоже. Это не значит, что каждая просьба с берега ложная. Живые всё ещё там."
					}
				]
			},
			{
				"title": "IV · Имя на конверте",
				"lines": [
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Меня зовут Май Лан. В штабной папке такого имени нет. Когда семья исчезла, я стала Рябью."
					},
					{
						"speaker": "player",
						"mood": "warm",
						"text": "Май Лан. Я запомню."
					},
					{
						"speaker": "npc",
						"mood": "warm",
						"text": "Только не записывай настоящее имя в эфире. У Счётчика есть список тех, кто дошёл до лодки. Моя мать была среди них."
					}
				]
			},
			{
				"title": "V · Катушка из Сайгона",
				"lines": [
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "Кто-то запросил у меня оригинал записи. Подпись Вэнса. Я передала копию, а оригинал спрятала."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Зачем рисковать?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Чтобы однажды можно было доказать, что голоса были настоящими. Шов помнит, откуда взялась первая запись."
					}
				]
			},
			{
				"title": "VI · Слова живых",
				"lines": [
					{
						"speaker": "npc",
						"mood": "warm",
						"text": "Я больше не отвечаю, когда мёртвые зовут меня по имени. Но для тех, кто вернулся, канал всегда открыт."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "А что с братом?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Не знаю. Надежда и ложь иногда говорят одинаково. Я выбираю слушать живых, {PLAYER}."
					}
				]
			}
		],
		"repeat_lines": [
			{
				"speaker": "npc",
				"mood": "quiet",
				"text": "Эфир сегодня спокойный. Даже мне непривычно."
			},
			{
				"speaker": "player",
				"mood": "quiet",
				"text": "Отключи рацию хоть ненадолго."
			},
			{
				"speaker": "npc",
				"mood": "amused",
				"text": "Хорошая мысль. По кружке?"
			}
		],
		"refuse_mug_line": "Три кружки, {PLAYER}. Четвёртую я запишу как помеху и выключу канал."
	},
	{
		"id": "filing",
		"name": "Картотека",
		"role": "Архивистка · бывшая штабная делопроизводительница",
		"color": Color("7ea89a"),
		"accent": Color("2f5248"),
		"voice_direction": "Точный женский голос; короткие фразы, холодная деловая манера, прорывается злость и тихое раскаяние.",
		"chapters": [
			{
				"title": "I · Бумага помнит",
				"lines": [
					{
						"speaker": "npc",
						"mood": "dry",
						"text": "Порядок такой: приказ, вылет, отчёт. В Дельта-9 между этими словами пропадают люди."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "И кто это записывает?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Я. Картотека. Пока чернила не высохли, документ можно изменить."
					}
				]
			},
			{
				"title": "II · Красная скрепка",
				"lines": [
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "В формуляре после твоего вылета стоял штамп «расход». Я его вычеркнула."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Ты могла лишиться работы."
					},
					{
						"speaker": "npc",
						"mood": "dry",
						"text": "Работы? Здесь лишаются имени. Не путай эти вещи, {PLAYER}."
					}
				]
			},
			{
				"title": "III · Две даты рождения",
				"lines": [
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Хьюи-Резерв прислал две карточки с одним жетоном и разными датами рождения. Я сверяла их сама."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Ты стирала имена?"
					},
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "Да. Сначала по приказу. Потом поняла, что моей подписью оправдывают исчезновения."
					}
				]
			},
			{
				"title": "IV · Ошибка Лаборатории",
				"lines": [
					{
						"speaker": "npc",
						"mood": "angry",
						"text": "Директива «Омега» требовала образцы и телеметрию, а эвакуированных называли помехой учёту."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Ты изменила ведомость?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "В нескольких строках заменила «перевезённый груз» на «эвакуированные». Счётчик вывез людей. Это были не ошибки."
					}
				]
			},
			{
				"title": "V · Второй экземпляр",
				"lines": [
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "У меня копии списка Счётчика и запросов Лаборатории-4. Оригиналы могут сгореть. Копии — разойдутся."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Значит, это доказательство?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Часть. Рябь хранит запись, Шов — номера на старом оборудовании. По отдельности нас назовут лжецами."
					}
				]
			},
			{
				"title": "VI · Подпись",
				"lines": [
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Раньше я всегда ставила фамилию внизу страницы, не читая её до конца."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "А теперь?"
					},
					{
						"speaker": "npc",
						"mood": "warm",
						"text": "Теперь ставлю её только под словами, за которые отвечаю. Если ты не вернёшься, {PLAYER}, я не вычеркну тебя."
					}
				]
			}
		],
		"repeat_lines": [
			{
				"speaker": "npc",
				"mood": "dry",
				"text": "Новых документов нет. Печать — в ящике, чернила — на пальцах."
			},
			{
				"speaker": "player",
				"mood": "quiet",
				"text": "Тебе тоже положен отдых."
			},
			{
				"speaker": "npc",
				"mood": "amused",
				"text": "В таком случае — по одной кружке. Без протокола."
			}
		],
		"refuse_mug_line": "Лимит достигнут. На четвёртой кружке даже я не смогу подделать твой почерк."
	},
	{
		"id": "seam",
		"name": "Шов",
		"role": "Местный техник · механик переправы",
		"color": Color("b56d57"),
		"accent": Color("5c2d21"),
		"voice_direction": "Мужской голос, спокойный, немного хриплый; говорит образно через вещи и инструменты, добрый юмор, злится редко.",
		"chapters": [
			{
				"title": "I · Нитки и проволока",
				"lines": [
					{
						"speaker": "npc",
						"mood": "amused",
						"text": "Не ставь кружку на ящик с инструментом. Я чиню машины, но пятна с дерева не снимаю."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Давно здесь?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "До Лотоса я ремонтировал лодки на Сонг-Бе. А теперь всё вокруг просит заплатку. Даже люди."
					}
				]
			},
			{
				"title": "II · Пустая лавка",
				"lines": [
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Когда ты возвращаешься, я каждый раз смотрю на сапоги. По грязи понимаю, где долго стоял."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Зачем тебе это?"
					},
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "Сын тоже ходил по этим дорогам. В один день его сапоги принесли без него."
					}
				]
			},
			{
				"title": "III · Старая бобина",
				"lines": [
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "На пирсе стоял старый магнитофон. Я записывал сигналы для переправы, чтобы молодые не путали голоса диспетчеров."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Та самая запись, которую нашла Рябь?"
					},
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "Похоже. После крушения часть оборудования забрали люди Вэнса. А спустя время те же голоса начали звучать из болот."
					}
				]
			},
			{
				"title": "IV · Номер на крышке",
				"lines": [
					{
						"speaker": "npc",
						"mood": "tense",
						"text": "На магнитофоне была синяя царапина и номер. Я переписал его в книжку заказов. В штабном отчёте номер позже появился как имущество Лаборатории."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Ты не уничтожил книжку?"
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Нет. Я передал номер Картотеке. Не знаю, зачем запись попала туда, но знаю, что не выдумал её."
					}
				]
			},
			{
				"title": "V · Деревянная лодка",
				"lines": [
					{
						"speaker": "npc",
						"mood": "warm",
						"text": "В ту ночь после приказа я помог Счётчику завести старую лодку. Вывезли людей, пока начальники пересчитывали ящики."
					},
					{
						"speaker": "player",
						"mood": "quiet",
						"text": "Значит, вы все были там."
					},
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Не геройство, {PLAYER}. Никто из нас тогда не думал, кто будет рассказывать историю. Просто не могли оставить их."
					}
				]
			},
			{
				"title": "VI · Последняя заплатка",
				"lines": [
					{
						"speaker": "npc",
						"mood": "quiet",
						"text": "Я больше не жду, что кто-нибудь вернёт прошлое. Но могу сделать так, чтобы ещё одна семья не осталась у пустой двери."
					},
					{
						"speaker": "player",
						"mood": "warm",
						"text": "Поэтому ты всё ещё здесь."
					},
					{
						"speaker": "npc",
						"mood": "amused",
						"text": "Ага. И потому что ты в следующий раз опять принесёшь мне порванный ремень. За живых!"
					}
				]
			}
		],
		"repeat_lines": [
			{
				"speaker": "npc",
				"mood": "amused",
				"text": "Никакой срочной работы. Не верится даже мне."
			},
			{
				"speaker": "player",
				"mood": "quiet",
				"text": "Тогда пусть всё немного отдыхает."
			},
			{
				"speaker": "npc",
				"mood": "warm",
				"text": "Хорошо. По кружке, пока не позвали."
			}
		],
		"refuse_mug_line": "Три есть. Четвёртую не дам: я чиню железо, не воскресаю людей по утрам."
	}
]

const DRINKS := [
	{"id": "lotus_tea", "name": "Чай «Лотос»", "note": "Дымный лист и мёд", "buff_id": "steady_breath", "color": Color("c9a24b"), "fx": "steam"},
	{"id": "pier_rum", "name": "Ром с пирса №4", "note": "Тёмный, пахнет бочкой", "buff_id": "warm_hands", "color": Color("b56d3b"), "fx": "amber"},
	{"id": "ginger_spark", "name": "Имбирная искра", "note": "Жжёт горло, бодрит", "buff_id": "sharp_eye", "color": Color("d99b43"), "fx": "sparks"},
	{"id": "rain_bitter", "name": "Дождевой биттер", "note": "Горечь полыни и коры", "buff_id": "calm_pulse", "color": Color("6b9c7a"), "fx": "mist"},
	{"id": "tin_coffee", "name": "Кофе из банки", "note": "Густой, как смола", "buff_id": "quick_reload", "color": Color("7d5239"), "fx": "steam"},
	{"id": "lime_tonic", "name": "Лайм-тоник", "note": "Холодный, резкий", "buff_id": "light_step", "color": Color("8dc26f"), "fx": "bubbles"},
	{"id": "salt_lager", "name": "Солёный лагер", "note": "Пенный, портовый", "buff_id": "iron_nerves", "color": Color("e0b854"), "fx": "bubbles"},
	{"id": "smoked_plum", "name": "Копчёная слива", "note": "Сладкая с дымком", "buff_id": "quiet_boot", "color": Color("9b5c7a"), "fx": "mist"},
	{"id": "citrus_grogg", "name": "Цитрусовый грог", "note": "Тёплый, с корицей", "buff_id": "firm_grip", "color": Color("d87d4a"), "fx": "amber"},
	{"id": "night_vermouth", "name": "Ночной вермут", "note": "Травы и тень", "buff_id": "clear_head", "color": Color("7ea89a"), "fx": "sparks"}
]

const BUFFS := [
	{"id": "steady_breath", "name": "Ровное дыхание", "desc": "Спокойный отдых перед вылетом · +уют в баре"},
	{"id": "warm_hands", "name": "Тёплые руки", "desc": "Приятное тепло после сырого пирса"},
	{"id": "sharp_eye", "name": "Ясный взгляд", "desc": "Легче читать карты на столе «Дельта-9»"},
	{"id": "calm_pulse", "name": "Тихий пульс", "desc": "Приятный звон в ушах стихает быстрее"},
	{"id": "quick_reload", "name": "Бодрый настрой", "desc": "Плечи расправляются перед следующим вылетом"},
	{"id": "light_step", "name": "Лёгкий шаг", "desc": "Сапоги кажутся не такими тяжёлыми"},
	{"id": "iron_nerves", "name": "Крепкие нервы", "desc": "Голос твёрже, даже когда дует с реки"},
	{"id": "quiet_boot", "name": "Тихая походка", "desc": "Меньше скрипа на деревянном настиле"},
	{"id": "firm_grip", "name": "Твёрдый хват", "desc": "Уверенность на столе армрестлинга"},
	{"id": "clear_head", "name": "Светлая голова", "desc": "Легче слушать длинные истории Счётчика"},
	{"id": "pier_luck", "name": "Удача пирса", "desc": "Кепка сидит чуть удачнее"},
	{"id": "tent_hearth", "name": "Тепло шатра", "desc": "Полный покой перед сном на лавке"}
]

static func get_npc(npc_id: String) -> Dictionary:
	for npc in NPCS:
		if String(npc.get("id", "")) == npc_id:
			return npc
	return NPCS[0]

static func get_drink(drink_id: String) -> Dictionary:
	for d in DRINKS:
		if String(d.get("id", "")) == drink_id:
			return d
	return DRINKS[0]

static func get_buff(buff_id: String) -> Dictionary:
	for b in BUFFS:
		if String(b.get("id", "")) == buff_id:
			return b
	return {}

static func get_drink_visual(id_or_buff: String) -> Dictionary:
	var drink: Dictionary = {}
	for d in DRINKS:
		if String(d.get("id", "")) == id_or_buff or String(d.get("buff_id", "")) == id_or_buff:
			drink = d
			break
	if drink.is_empty():
		return {
			"tint": Color("e0b854"),
			"sway": 0.35,
			"chroma": 0.25,
			"double_vision": 0.25,
			"vignette": 0.35,
			"fx": "bubbles"
		}
	var fx := String(drink.get("fx", "steam"))
	var col: Color = drink.get("color", Color("e0b854"))
	match fx:
		"amber":
			return {"tint": col, "sway": 0.72, "chroma": 0.30, "double_vision": 0.45, "vignette": 0.55, "fx": fx}
		"sparks":
			return {"tint": col, "sway": 0.38, "chroma": 0.72, "double_vision": 0.30, "vignette": 0.40, "fx": fx}
		"mist":
			return {"tint": col, "sway": 0.52, "chroma": 0.35, "double_vision": 0.35, "vignette": 0.75, "fx": fx}
		"bubbles":
			return {"tint": col, "sway": 0.48, "chroma": 0.40, "double_vision": 0.65, "vignette": 0.42, "fx": fx}
		_:
			return {"tint": col, "sway": 0.42, "chroma": 0.22, "double_vision": 0.28, "vignette": 0.48, "fx": fx}

static func resolve_line(text: String, player_name: String) -> String:
	var label := player_name.strip_edges()
	if label == "":
		label = "Боец"
	return text.replace("{PLAYER}", label)
