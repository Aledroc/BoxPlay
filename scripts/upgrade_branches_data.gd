class_name UpgradeBranchesData
extends RefCounted

## Mutually exclusive upgrade branches for all 24 weapons and 24 stratagems.
## Each item maps to an Array of 2-3 branch Dictionaries:
## {
##   "id": "a" | "b" | "c",
##   "title": String,
##   "role": String,
##   "visual_style": String,
##   "accent_color": Color,
##   "tiers": [ { "level": 1..3, "title": String, "desc": String, "cost": Dictionary, "effects": Dictionary } ]
## }

const W1: Dictionary = {"dogtag": 4}
const W2: Dictionary = {"dogtag": 8, "intel": 2}
const W3: Dictionary = {"dogtag": 12, "intel": 4}

const S1: Dictionary = {"dogtag": 5}
const S2: Dictionary = {"dogtag": 10, "intel": 3}
const S3: Dictionary = {"intel": 6, "blackbox": 2}

const WEAPON_BRANCHES: Dictionary = {
	"m16a1": [
		{
			"id": "a", "title": "Штурмовой коридор", "role": "Подавление и зачистка",
			"visual_style": "оранжевые трассеры, спаренный магазин с зелёной изолентой",
			"accent_color": Color(1.0, 0.55, 0.15),
			"tiers": [
				{"level": 1, "title": "Спаренный магазин", "desc": "Магазин 30 патронов, быстрая перезарядка", "cost": W1, "effects": {"mag_size_override": 30, "ammo_mult": 1.25, "reload_mult": 0.8}},
				{"level": 2, "title": "Разгон очереди", "desc": "+25% темпа стрельбы и отбрасывание", "cost": W2, "effects": {"fire_rate_mult": 0.8, "knockback_mult": 1.2}},
				{"level": 3, "title": "Зажигательный хвост", "desc": "Последние патроны поджигают со сплешем", "cost": W3, "effects": {"burn_on_hit": 1, "blast_radius_mult": 1.15, "tracer_color": Color(1.0, 0.45, 0.1), "branch_perk_id": "m16a1_a3"}}
			]
		},
		{
			"id": "b", "title": "Марксман джунглей", "role": "Точная отсечка по элите",
			"visual_style": "длинный ствол с прицелом, белые тонкие трассеры",
			"accent_color": Color(0.9, 0.95, 1.0),
			"tiers": [
				{"level": 1, "title": "Отсечка по 3", "desc": "Минимальный разброс и +30% дальности", "cost": W1, "effects": {"spread_mult": 0.65, "range_mult": 1.3}},
				{"level": 2, "title": "Пробивной калибр", "desc": "Пробитие +1, +35% урона по элите", "cost": W2, "effects": {"penetration_bonus": 1, "damage_mult": 1.25}},
				{"level": 3, "title": "Точная тройка", "desc": "Крит ×1.8 и срыв атаки при серии", "cost": W3, "effects": {"damage_mult": 1.3, "tracer_color": Color(0.95, 0.98, 1.0), "branch_perk_id": "m16a1_b3"}}
			]
		},
		{
			"id": "c", "title": "Подствольный гранатомёт XM148", "role": "Гибрид",
			"visual_style": "подствольник под цевьём, дымный выстрел",
			"accent_color": Color(0.55, 0.8, 0.45),
			"tiers": [
				{"level": 1, "title": "Гранатный слот", "desc": "1 подствольная граната после перезарядки", "cost": W1, "effects": {"blast_radius_mult": 1.15, "branch_perk_id": "m16a1_c1"}},
				{"level": 2, "title": "Оглушающий заряд", "desc": "Оглушает и снижает броню Танка", "cost": W2, "effects": {"damage_mult": 1.2, "penetration_bonus": 1}},
				{"level": 3, "title": "Кассетная шрапнель", "desc": "Зачищает узкий проход осколками", "cost": W3, "effects": {"cluster_explode": 1, "smoke_color": Color(0.6, 0.65, 0.55), "branch_perk_id": "m16a1_c3"}}
			]
		}
	],
	"m1_carbine": [
		{
			"id": "a", "title": "Партизан-спринтер", "role": "Бег и стрельба",
			"visual_style": "складной приклад десантника, лёгкий ремень",
			"accent_color": Color(0.45, 0.9, 0.55),
			"tiers": [
				{"level": 1, "title": "Лёгкий шаг", "desc": "+15% скорости бега, точность на бегу", "cost": W1, "effects": {"branch_perk_id": "m1_carbine_a1"}},
				{"level": 2, "title": "Быстрая смена", "desc": "Перезарядка −35% и рывок за убийство", "cost": W2, "effects": {"reload_mult": 0.65, "branch_perk_id": "m1_carbine_a2"}},
				{"level": 3, "title": "Конверсия M2", "desc": "Автоматический огонь вблизи", "cost": W3, "effects": {"auto_fire": true, "fire_rate_mult": 0.72, "branch_perk_id": "m1_carbine_a3"}}
			]
		},
		{
			"id": "b", "title": "Охотник за головами", "role": "Серия точных попаданий",
			"visual_style": "ночной прицел, жёлтый маркер цели",
			"accent_color": Color(1.0, 0.85, 0.25),
			"tiers": [
				{"level": 1, "title": "Нарастающая серия", "desc": "Каждое попадание подряд усиливает следующее", "cost": W1, "effects": {"damage_mult": 1.2, "branch_perk_id": "m1_carbine_b1"}},
				{"level": 2, "title": "Экспансивные пули", "desc": "Замедление Бегунов на 40%", "cost": W2, "effects": {"damage_mult": 1.15, "knockback_mult": 1.2}},
				{"level": 3, "title": "Возврат патронов", "desc": "Убийство с 2 выстрелов возвращает 2 патрона", "cost": W3, "effects": {"ammo_mult": 1.25, "tracer_color": Color(1.0, 0.9, 0.3), "branch_perk_id": "m1_carbine_b3"}}
			]
		}
	],
	"ithaca_37": [
		{
			"id": "a", "title": "Драконье дыхание", "role": "Пиро-дробовик",
			"visual_style": "раскалённый ствол, сноп магниевых искр, освещает ночь",
			"accent_color": Color(1.0, 0.4, 0.1),
			"tiers": [
				{"level": 1, "title": "Магниевый залп", "desc": "Поджигает врагов и освещает сектор", "cost": W1, "effects": {"burn_on_hit": 1, "tracer_color": Color(1.0, 0.5, 0.15)}},
				{"level": 2, "title": "Цепное воспламенение", "desc": "Горящие враги взрываются при смерти", "cost": W2, "effects": {"blast_radius_mult": 1.25, "damage_mult": 1.2, "branch_perk_id": "ithaca_37_a2"}},
				{"level": 3, "title": "Ковёр искр", "desc": "Оставляет горящий след на 4 сек", "cost": W3, "effects": {"damage_mult": 1.25, "branch_perk_id": "ithaca_37_a3"}}
			]
		},
		{
			"id": "b", "title": "Окопная метла", "role": "Слэм-файр по толпе",
			"visual_style": "штык-нож и кожух охлаждения, густой пороховой дым",
			"accent_color": Color(0.85, 0.72, 0.5),
			"tiers": [
				{"level": 1, "title": "Slam-fire", "desc": "+40% темпа стрельбы зажатой кнопкой", "cost": W1, "effects": {"auto_fire": true, "fire_rate_mult": 0.72}},
				{"level": 2, "title": "Удлинённая трубка", "desc": "+2 патрона в трубке, быстрая дозарядка", "cost": W2, "effects": {"mag_size_override": 8, "ammo_mult": 1.3, "reload_mult": 0.85}},
				{"level": 3, "title": "Стена дроби", "desc": "Широкий конус с сильным отбрасыванием", "cost": W3, "effects": {"knockback_mult": 1.5, "spread_mult": 1.2, "smoke_color": Color(0.7, 0.68, 0.62)}}
			]
		},
		{
			"id": "c", "title": "Вольфрамовая пуля-слаг", "role": "Анти-броня",
			"visual_style": "удлинённый чок, один тяжёлый синий трассер",
			"accent_color": Color(0.35, 0.7, 1.0),
			"tiers": [
				{"level": 1, "title": "Бронебойный слаг", "desc": "Дальность ×1.8, пробитие +2", "cost": W1, "effects": {"pellet_override": 1, "slug_mode": true, "pierce_targets_override": 1, "range_mult": 1.8, "penetration_bonus": 2, "spread_mult": 0.3}},
				{"level": 2, "title": "Тяжёлый удар", "desc": "+55% урона по Танкам, гнёздам и боссам", "cost": W2, "effects": {"damage_mult": 1.35}},
				{"level": 3, "title": "Сквозной пробой", "desc": "Пробивает до 3 врагов насквозь", "cost": W3, "effects": {"pierce_targets_override": 3, "penetration_bonus": 1, "knockback_mult": 1.35, "tracer_color": Color(0.3, 0.75, 1.0)}}
			]
		}
	],
	"m14": [
		{
			"id": "a", "title": "Противотанковая винтовка", "role": "Убийца элиты",
			"visual_style": "тяжёлый дульный тормоз, яркие жёлтые бронебойные трассеры",
			"accent_color": Color(1.0, 0.82, 0.2),
			"tiers": [
				{"level": 1, "title": "Бронебойный патрон", "desc": "Пробитие +1, +40% урона по броне", "cost": W1, "effects": {"penetration_bonus": 1, "damage_mult": 1.25}},
				{"level": 2, "title": "Прицельная пауза", "desc": "Первый выстрел после паузы критует ×1.7", "cost": W2, "effects": {"damage_mult": 1.25, "branch_perk_id": "m14_a2"}},
				{"level": 3, "title": "Раскол брони", "desc": "Снимает 1 уровень брони на 6 сек", "cost": W3, "effects": {"penetration_bonus": 1, "tracer_color": Color(1.0, 0.85, 0.2), "branch_perk_id": "m14_a3"}}
			]
		},
		{
			"id": "b", "title": "Автомат подавления M14E2", "role": "Тяжёлый штурм",
			"visual_style": "передняя рукоять и сошки, тяжёлый грохот",
			"accent_color": Color(0.9, 0.5, 0.3),
			"tiers": [
				{"level": 1, "title": "Автоматический режим", "desc": "Полноценная очередь с контролем", "cost": W1, "effects": {"fire_rate_mult": 0.8, "spread_mult": 0.9}},
				{"level": 2, "title": "Магазин 30", "desc": "Большой магазин и отбрасывание", "cost": W2, "effects": {"mag_size_override": 30, "ammo_mult": 1.5, "knockback_mult": 1.3}},
				{"level": 3, "title": "Последний рубеж", "desc": "При HP < 40%: темп +40% и быстрая перезарядка", "cost": W3, "effects": {"branch_perk_id": "m14_b3"}}
			]
		}
	],
	"ak47": [
		{
			"id": "a", "title": "Трофейный РПК", "role": "Пулемёт из автомата",
			"visual_style": "бубен на 60 патронов, тяжёлый ствол",
			"accent_color": Color(0.95, 0.45, 0.2),
			"tiers": [
				{"level": 1, "title": "Барабанный магазин", "desc": "Магазин 60 патронов, устойчивость в движении", "cost": W1, "effects": {"mag_size_override": 60, "ammo_mult": 1.6, "spread_mult": 0.85}},
				{"level": 2, "title": "Плотная очередь", "desc": "Пробитие +1 после 10 выстрелов подряд", "cost": W2, "effects": {"penetration_bonus": 1, "knockback_mult": 1.15}},
				{"level": 3, "title": "Неубиваемый", "desc": "+25% урона в грязи, болоте и под дождём", "cost": W3, "effects": {"damage_mult": 1.25, "branch_perk_id": "ak47_a3"}}
			]
		},
		{
			"id": "b", "title": "Вьетконговский диверсант", "role": "Трофеи и ближний бой",
			"visual_style": "обмотка мешковиной, кустарный глушитель/штык",
			"accent_color": Color(0.65, 0.78, 0.4),
			"tiers": [
				{"level": 1, "title": "Трофейный запас", "desc": "Элита с шансом 30% пополняет магазин", "cost": W1, "effects": {"ammo_mult": 1.2, "branch_perk_id": "ak47_b1"}},
				{"level": 2, "title": "Ближний натиск", "desc": "+45% урона вблизи на первых патронах", "cost": W2, "effects": {"damage_mult": 1.2, "branch_perk_id": "ak47_b2"}},
				{"level": 3, "title": "Удар штыком", "desc": "Взмах штыком при пустой перезарядке", "cost": W3, "effects": {"knockback_mult": 1.4, "reload_mult": 0.8, "branch_perk_id": "ak47_b3"}}
			]
		}
	],
	"m3_grease_gun": [
		{
			"id": "a", "title": "Тоннельный призрак", "role": "Стелс-ППК",
			"visual_style": "интегрированный глушитель, приглушённый хлопок",
			"accent_color": Color(0.45, 0.8, 0.75),
			"tiers": [
				{"level": 1, "title": "Глушитель", "desc": "Тихая стрельба, не агрит дальше 200 px", "cost": W1, "effects": {"silent_mode": true, "noise_radius_override": 200, "spread_mult": 0.85, "branch_perk_id": "m3_a1"}},
				{"level": 2, "title": "Удар из тумана", "desc": "+35% урона по не заметившим игрока", "cost": W2, "effects": {"damage_mult": 1.25}},
				{"level": 3, "title": "Экономия в упор", "desc": "Убийства в упор возвращают 5 патронов", "cost": W3, "effects": {"ammo_mult": 1.25, "branch_perk_id": "m3_a3"}}
			]
		},
		{
			"id": "b", "title": "Станок .45 ACP", "role": "Останавливающая стена",
			"visual_style": "тяжёлый кожух, яркие вспышки",
			"accent_color": Color(0.95, 0.72, 0.35),
			"tiers": [
				{"level": 1, "title": "Твёрдая стойка", "desc": "Нет штрафа к скорости при отступлении", "cost": W1, "effects": {"move_speed_bonus": 0.1}},
				{"level": 2, "title": "Шоковый калибр", "desc": "Каждая 3-я пуля оглушает обычных зомби", "cost": W2, "effects": {"knockback_mult": 1.35, "branch_perk_id": "m3_b2"}},
				{"level": 3, "title": "Магазин 45", "desc": "Магазин 45 патронов, сбивает плевки", "cost": W3, "effects": {"mag_size_override": 45, "ammo_mult": 1.45, "fire_rate_mult": 0.88}}
			]
		}
	],
	"tunnel_rat": [
		{
			"id": "a", "title": "Дуплет-катапульта", "role": "Бурст и мобильность",
			"visual_style": "спиленные стволы с красной обмоткой",
			"accent_color": Color(0.95, 0.3, 0.25),
			"tiers": [
				{"level": 1, "title": "Дуплет", "desc": "Оба ствола сразу (×2.2 урона) и отскок назад", "cost": W1, "effects": {"damage_mult": 1.4, "knockback_mult": 1.5, "branch_perk_id": "tunnel_rat_a1"}},
				{"level": 2, "title": "Перезарядка на бегу", "desc": "+20% скорости во время перезарядки", "cost": W2, "effects": {"reload_mult": 0.75, "move_speed_bonus": 0.1}},
				{"level": 3, "title": "Эффект кеглей", "desc": "Отброшенные враги сбивают толпу позади", "cost": W3, "effects": {"knockback_mult": 1.4, "branch_perk_id": "tunnel_rat_a3"}}
			]
		},
		{
			"id": "b", "title": "Гвозди и ржавчина", "role": "Кровотечение по площади",
			"visual_style": "самокрутные патроны, тёмно-красные искры",
			"accent_color": Color(0.75, 0.2, 0.2),
			"tiers": [
				{"level": 1, "title": "14 осколков", "desc": "Веер осколков с кровотечением на 4 сек", "cost": W1, "effects": {"pellet_override": 14, "spread_mult": 1.2, "damage_mult": 1.2, "branch_perk_id": "tunnel_rat_b1"}},
				{"level": 2, "title": "Замедление раненых", "desc": "Кровоточащие враги медленнее на 30%", "cost": W2, "effects": {"ammo_mult": 1.25}},
				{"level": 3, "title": "Быстрый выхват", "desc": "Первый выстрел после смены +50% урона", "cost": W3, "effects": {"damage_mult": 1.25, "tracer_color": Color(0.85, 0.2, 0.15)}}
			]
		}
	],
	"xm177": [
		{
			"id": "a", "title": "Рейнджер MACV-SOG", "role": "Сверхбыстрый темп",
			"visual_style": "укороченный карабин с ЛЦУ, быстрые синие трассеры",
			"accent_color": Color(0.3, 0.75, 1.0),
			"tiers": [
				{"level": 1, "title": "Бой в движении", "desc": "+12% скорости бега во время стрельбы", "cost": W1, "effects": {"branch_perk_id": "xm177_a1"}},
				{"level": 2, "title": "Ускорение перезарядки", "desc": "Убийства ускоряют перезарядку до −50%", "cost": W2, "effects": {"branch_perk_id": "xm177_a2"}},
				{"level": 3, "title": "Шквал 950 RPM", "desc": "Магазин 40 патронов, высокий темп", "cost": W3, "effects": {"mag_size_override": 40, "ammo_mult": 1.35, "fire_rate_mult": 0.8, "tracer_color": Color(0.35, 0.8, 1.0)}}
			]
		},
		{
			"id": "b", "title": "Вспышка и шок", "role": "Ближний контроль",
			"visual_style": "широкий пламегаситель, белая вспышка",
			"accent_color": Color(0.95, 0.95, 0.85),
			"tiers": [
				{"level": 1, "title": "Дульная вспышка", "desc": "Ослепляет и замедляет врагов вблизи", "cost": W1, "effects": {"knockback_mult": 1.25, "branch_perk_id": "xm177_b1"}},
				{"level": 2, "title": "Разрывная 5-я пуля", "desc": "Каждая 5-я пуля взрывается сплешем 40 px", "cost": W2, "effects": {"blast_radius_mult": 1.15, "damage_mult": 1.18}},
				{"level": 3, "title": "Адреналин", "desc": "Убийство спецзомби вблизи лечит 10 HP", "cost": W3, "effects": {"branch_perk_id": "xm177_b3"}}
			]
		}
	],
	"m21": [
		{
			"id": "a", "title": "Рельсовый пробой", "role": "Сквозная линия",
			"visual_style": "удлинённый ствол, яркий белый луч-след",
			"accent_color": Color(0.85, 0.95, 1.0),
			"tiers": [
				{"level": 1, "title": "Сквозная линия", "desc": "Пробитие увеличено до 6 врагов", "cost": W1, "effects": {"penetration_bonus": 3}},
				{"level": 2, "title": "Разгон пробития", "desc": "Каждая пробитая цель усиливает урон", "cost": W2, "effects": {"damage_mult": 1.25}},
				{"level": 3, "title": "Бронебойный выстрел", "desc": "Выстрел с места: ×1.6 урона сквозь броню", "cost": W3, "effects": {"damage_mult": 1.35, "tracer_color": Color(0.95, 1.0, 1.0)}}
			]
		},
		{
			"id": "b", "title": "Ночной корректировщик", "role": "Командная поддержка",
			"visual_style": "зелёный лазерный луч ночного видения",
			"accent_color": Color(0.35, 1.0, 0.45),
			"tiers": [
				{"level": 1, "title": "Лазерная подсветка", "desc": "Подсвечивает врагов в тумане (+25% урона)", "cost": W1, "effects": {"range_mult": 1.25, "branch_perk_id": "m21_b1"}},
				{"level": 2, "title": "Возврат патрона", "desc": "Убийство спецзомби вдали возвращает патрон", "cost": W2, "effects": {"ammo_mult": 1.3, "branch_perk_id": "m21_b2"}},
				{"level": 3, "title": "Наводка турелей", "desc": "Помечает элиту для ближайших турелей", "cost": W3, "effects": {"spread_mult": 0.7, "tracer_color": Color(0.3, 1.0, 0.45)}}
			]
		}
	],
	"crossbow": [
		{
			"id": "a", "title": "Чумной яд джунглей", "role": "Био-контроль",
			"visual_style": "зелёные дымящиеся болты",
			"accent_color": Color(0.45, 0.95, 0.25),
			"tiers": [
				{"level": 1, "title": "Токсичный болт", "desc": "Яд стакается до 3 раз и снижает броню", "cost": W1, "effects": {"poison_on_hit": 1, "penetration_bonus": 1}},
				{"level": 2, "title": "Ядовитое облако", "desc": "Болт лопается облаком 100 px", "cost": W2, "effects": {"blast_radius_mult": 1.2, "smoke_color": Color(0.4, 0.85, 0.2)}},
				{"level": 3, "title": "Заражение", "desc": "Отравленные враги заражают соседей", "cost": W3, "effects": {"damage_mult": 1.25, "branch_perk_id": "crossbow_a3"}}
			]
		},
		{
			"id": "b", "title": "Чо-ко-ну", "role": "Скорострельный магазин",
			"visual_style": "деревянный верхний короб на 4 болта",
			"accent_color": Color(0.85, 0.65, 0.35),
			"tiers": [
				{"level": 1, "title": "Короб на 4 болта", "desc": "Полуавтоматический магазин на 4 болта", "cost": W1, "effects": {"mag_size_override": 4, "ammo_mult": 1.5, "fire_rate_mult": 0.75}},
				{"level": 2, "title": "Возврат болтов", "desc": "Болты можно подбирать с трупов", "cost": W2, "effects": {"reload_mult": 0.75, "branch_perk_id": "crossbow_b2"}},
				{"level": 3, "title": "Фланговый крит", "desc": "Пробитие +2 и бесшумные криты", "cost": W3, "effects": {"penetration_bonus": 2, "damage_mult": 1.25}}
			]
		}
	],
	"m1911": [
		{
			"id": "a", "title": "Последний рубеж", "role": "Экстренное спасение",
			"visual_style": "потёртый никель, яркие вспышки",
			"accent_color": Color(0.95, 0.78, 0.45),
			"tiers": [
				{"level": 1, "title": "Быстрый выхват", "desc": "+30% урона на первый магазин при пустом основном", "cost": W1, "effects": {"damage_mult": 1.3}},
				{"level": 2, "title": "Рефлекс выживания", "desc": "При HP < 35%: темп +50%, перезарядка −40%", "cost": W2, "effects": {"branch_perk_id": "m1911_a2"}},
				{"level": 3, "title": "Толчок .45", "desc": "Каждое 3-е попадание сильно отталкивает", "cost": W3, "effects": {"knockback_mult": 1.45}}
			]
		},
		{
			"id": "b", "title": "Два ствола (Акимбо)", "role": "Двойная огневая мощь",
			"visual_style": "два M1911 в руках",
			"accent_color": Color(1.0, 0.55, 0.35),
			"tiers": [
				{"level": 1, "title": "Парные пистолеты", "desc": "14 патронов и удвоенный темп", "cost": W1, "effects": {"mag_size_override": 14, "ammo_mult": 2.0, "fire_rate_mult": 0.5}},
				{"level": 2, "title": "Стрельба на ходу", "desc": "Без замедления ходьбы при стрельбе", "cost": W2, "effects": {"move_speed_bonus": 0.1}},
				{"level": 3, "title": "Кураж", "desc": "Убийства дают +15% скорости бега на 2 сек", "cost": W3, "effects": {"damage_mult": 1.2, "branch_perk_id": "m1911_b3"}}
			]
		}
	],
	"sw_model_10": [
		{
			"id": "a", "title": "Прожектор подземелий", "role": "Анти-тьма и контроль",
			"visual_style": "мощный жёлтый луч фонаря",
			"accent_color": Color(1.0, 0.9, 0.45),
			"tiers": [
				{"level": 1, "title": "Широкий луч", "desc": "Фонарь на 60% шире и длиннее", "cost": W1, "effects": {"range_mult": 1.3}},
				{"level": 2, "title": "Ослепление светом", "desc": "Враги в луче медленнее и получают +20% урона", "cost": W2, "effects": {"damage_mult": 1.2}},
				{"level": 3, "title": "Спидлоадер", "desc": "−50% времени перезарядки", "cost": W3, "effects": {"reload_mult": 0.5}}
			]
		},
		{
			"id": "b", "title": "Шесть из шести", "role": "Револьверный магнум",
			"visual_style": "удлинённый ствол, золотые гильзы",
			"accent_color": Color(0.95, 0.72, 0.2),
			"tiers": [
				{"level": 1, "title": "Калибр .38 +P", "desc": "Пробитие +1 (2 цели на линии)", "cost": W1, "effects": {"penetration_bonus": 1, "damage_mult": 1.15}},
				{"level": 2, "title": "Веерный спуск", "desc": "Выстрел веером разряжает барабан за 0.4 сек", "cost": W2, "effects": {"fire_rate_mult": 0.7}},
				{"level": 3, "title": "Идеальный барабан", "desc": "6 попаданий подряд: мгновенная перезарядка и +40% урона", "cost": W3, "effects": {"damage_mult": 1.3, "tracer_color": Color(1.0, 0.85, 0.3)}}
			]
		}
	],
	"blooper_m79": [
		{
			"id": "a", "title": "Картечь M576", "role": "Карманный дробовик",
			"visual_style": "медная гильза, широкий веер без самоподрыва",
			"accent_color": Color(0.95, 0.6, 0.25),
			"tiers": [
				{"level": 1, "title": "Веер из 18 картечин", "desc": "Нет урона по себе", "cost": W1, "effects": {"spread_mult": 1.25, "damage_mult": 1.2, "branch_perk_id": "blooper_a1"}},
				{"level": 2, "title": "Шквал отдачи", "desc": "Огромное отбрасывание орды", "cost": W2, "effects": {"knockback_mult": 1.6}},
				{"level": 3, "title": "Доп. выстрелы", "desc": "Перезарядка −35% и +6 выстрелов", "cost": W3, "effects": {"ammo_total_override": 21, "reload_mult": 0.65, "ammo_mult": 1.45}}
			]
		},
		{
			"id": "b", "title": "Оглушающий фугас", "role": "Безопасный контроль",
			"visual_style": "синяя маркировка гранат, белая ударная волна",
			"accent_color": Color(0.4, 0.75, 1.0),
			"tiers": [
				{"level": 1, "title": "Безопасный заряд", "desc": "Дружественный урон и самоподрыв −80%", "cost": W1, "effects": {"branch_perk_id": "blooper_b1"}},
				{"level": 2, "title": "Шоковая волна", "desc": "Оглушает в радиусе 140 px на 2.5 сек", "cost": W2, "effects": {"blast_radius_mult": 1.25}},
				{"level": 3, "title": "Срыв каста", "desc": "Сбивает броню и прерывает элиту", "cost": W3, "effects": {"penetration_bonus": 1, "smoke_color": Color(0.85, 0.9, 1.0)}}
			]
		}
	],
	"flare_gun": [
		{
			"id": "a", "title": "Звезда над джунглями", "role": "Ночной свет + бафф",
			"visual_style": "яркий белый парашютный шар",
			"accent_color": Color(1.0, 0.98, 0.8),
			"tiers": [
				{"level": 1, "title": "Парашютная ракета", "desc": "Зависает на 14 сек и освещает сектор", "cost": W1, "effects": {"branch_perk_id": "flare_gun_a1"}},
				{"level": 2, "title": "Целеуказание", "desc": "Враги в свете получают +30% урона от ударов", "cost": W2, "effects": {"branch_perk_id": "flare_gun_a2"}},
				{"level": 3, "title": "Двойная кассета", "desc": "2 заряда перед перезарядкой", "cost": W3, "effects": {"mag_size_override": 2, "ammo_mult": 2.0, "reload_mult": 0.8}}
			]
		},
		{
			"id": "b", "title": "Магниевый сжигатель", "role": "Пиро-пистолет",
			"visual_style": "ядовито-красный хвост, стена искр",
			"accent_color": Color(1.0, 0.25, 0.2),
			"tiers": [
				{"level": 1, "title": "Пиро-заряд", "desc": "×3 прямого урона и поджог на 10 сек", "cost": W1, "effects": {"burn_on_hit": 1, "damage_mult": 1.8}},
				{"level": 2, "title": "Сквозной факел", "desc": "Пролетает сквозь обычных зомби", "cost": W2, "effects": {"penetration_bonus": 3}},
				{"level": 3, "title": "Детонатор напалма", "desc": "Усиливает взрыв бочек и луж напалма", "cost": W3, "effects": {"blast_radius_mult": 1.35, "tracer_color": Color(1.0, 0.2, 0.15)}}
			]
		}
	],
	"m26": [
		{
			"id": "a", "title": "Кассетная рубашка", "role": "Зачистка орды",
			"visual_style": "серия из 4 вторичных хлопков",
			"accent_color": Color(1.0, 0.6, 0.2),
			"tiers": [
				{"level": 1, "title": "Мини-осколки", "desc": "4 вторичных хлопка по площади", "cost": W1, "effects": {"cluster_explode": 1, "blast_radius_mult": 1.15}},
				{"level": 2, "title": "Доп. гранаты", "desc": "+2 гранаты к максимуму", "cost": W2, "effects": {"ammo_mult": 1.4}},
				{"level": 3, "title": "Короткий фитиль", "desc": "Взрыв через 1.2 сек", "cost": W3, "effects": {"fire_rate_mult": 0.75}}
			]
		},
		{
			"id": "b", "title": "Фугас-пролом", "role": "Анти-броня и оглушение",
			"visual_style": "тёмный дым, ударное кольцо",
			"accent_color": Color(0.75, 0.75, 0.8),
			"tiers": [
				{"level": 1, "title": "Усиленный заряд", "desc": "+50% урона по броне, Танкам и гнёздам", "cost": W1, "effects": {"damage_mult": 1.4, "penetration_bonus": 1}},
				{"level": 2, "title": "Контузия", "desc": "Оглушает всех в радиусе 160 px на 2.5 сек", "cost": W2, "effects": {"blast_radius_mult": 1.25}},
				{"level": 3, "title": "Пролом брони", "desc": "Снимает броню Танка на 6 сек", "cost": W3, "effects": {"penetration_bonus": 1, "smoke_color": Color(0.3, 0.3, 0.32)}}
			]
		}
	],
	"m18_smoke": [
		{
			"id": "a", "title": "Медицинский эвакуатор", "role": "Поддержка отряда",
			"visual_style": "зелёный дым",
			"accent_color": Color(0.35, 0.9, 0.45),
			"tiers": [
				{"level": 1, "title": "Лечебный дым", "desc": "Союзники в дыму лечатся на 8 HP/сек", "cost": W1, "effects": {"smoke_color": Color(0.3, 0.85, 0.4), "branch_perk_id": "m18_a1"}},
				{"level": 2, "title": "Прикрытие", "desc": "Перезарядка в дыму −30%, зомби теряют агро", "cost": W2, "effects": {"branch_perk_id": "m18_a2"}},
				{"level": 3, "title": "Большая шашка", "desc": "Радиус и длительность +40%, +1 шашка", "cost": W3, "effects": {"blast_radius_mult": 1.4, "ammo_mult": 1.35, "effect_time_mult": 1.4, "branch_perk_id": "m18_a3"}}
			]
		},
		{
			"id": "b", "title": "Слезоточивый газ CS", "role": "Химическая ловушка",
			"visual_style": "жёлто-серый едкий туман",
			"accent_color": Color(0.9, 0.85, 0.25),
			"tiers": [
				{"level": 1, "title": "Едкий туман", "desc": "Хим-урон и замедление на 45%", "cost": W1, "effects": {"poison_on_hit": 1, "smoke_color": Color(0.85, 0.8, 0.25)}},
				{"level": 2, "title": "Подавление способностей", "desc": "Плеватели и Крикуны не могут кастовать", "cost": W2, "effects": {"blast_radius_mult": 1.2}},
				{"level": 3, "title": "Взрывной газ", "desc": "Поджог облака вызывает объёмный взрыв", "cost": W3, "effects": {"damage_mult": 1.5, "branch_perk_id": "m18_b3"}}
			]
		}
	],
	"m34_wp": [
		{
			"id": "a", "title": "Живой огонь", "role": "Цепное заражение",
			"visual_style": "ярко-белые хлопья, прилипающие к врагам",
			"accent_color": Color(1.0, 0.92, 0.75),
			"tiers": [
				{"level": 1, "title": "Прилипающий фосфор", "desc": "Горящие враги поджигают соседей", "cost": W1, "effects": {"burn_on_hit": 1, "branch_perk_id": "m34_a1"}},
				{"level": 2, "title": "Плавление брони", "desc": "Горение 14 сек и −1 к броне", "cost": W2, "effects": {"penetration_bonus": 1}},
				{"level": 3, "title": "Добивание огнём", "desc": "+50% урона по уже горящим врагам", "cost": W3, "effects": {"damage_mult": 1.35}}
			]
		},
		{
			"id": "b", "title": "Ослепляющая вспышка", "role": "Светошумовая пиро",
			"visual_style": "ослепительная белая сфера",
			"accent_color": Color(0.95, 0.98, 1.0),
			"tiers": [
				{"level": 1, "title": "Слепящий взрыв", "desc": "Останавливает врагов в 240 px на 3 сек", "cost": W1, "effects": {"blast_radius_mult": 1.3}},
				{"level": 2, "title": "Ночной свет", "desc": "Освещает ночной сектор на 8 сек", "cost": W2, "effects": {"branch_perk_id": "m34_b2"}},
				{"level": 3, "title": "Запас гранат", "desc": "+2 гранаты к запасу", "cost": W3, "effects": {"ammo_mult": 1.5}}
			]
		}
	],
	"claymore": [
		{
			"id": "a", "title": "Умный периметр", "role": "Оборона точек",
			"visual_style": "зелёный лазерный датчик «Свой-Чужой»",
			"accent_color": Color(0.3, 0.95, 0.45),
			"tiers": [
				{"level": 1, "title": "Свой-Чужой", "desc": "Не срабатывает на союзников, FF −85%", "cost": W1, "effects": {"branch_perk_id": "claymore_a1"}},
				{"level": 2, "title": "Подбор мин", "desc": "+2 мины, можно подбирать обратно", "cost": W2, "effects": {"ammo_total_override": 4, "ammo_mult": 1.5}},
				{"level": 3, "title": "Широкий конус", "desc": "Угол 150° и дальность +35%", "cost": W3, "effects": {"range_mult": 1.35, "blast_radius_mult": 1.25}}
			]
		},
		{
			"id": "b", "title": "Цепная засада", "role": "Взрывной коридор",
			"visual_style": "красный детонатор",
			"accent_color": Color(1.0, 0.25, 0.2),
			"tiers": [
				{"level": 1, "title": "Каскадный подрыв", "desc": "Подрывает соседние мины и бочки (+25%)", "cost": W1, "effects": {"cluster_explode": 1, "damage_mult": 1.25}},
				{"level": 2, "title": "Пробой Танка", "desc": "Направленный заряд пробивает броню", "cost": W2, "effects": {"penetration_bonus": 2}},
				{"level": 3, "title": "Огненная полоса", "desc": "Оставляет горящую полосу на 5 сек", "cost": W3, "effects": {"burn_on_hit": 1}}
			]
		}
	],
	"dynamite": [
		{
			"id": "a", "title": "Липкий сапёр", "role": "Убийца боссов и гнёзд",
			"visual_style": "смоляной пакет с таймером",
			"accent_color": Color(0.95, 0.65, 0.2),
			"tiers": [
				{"level": 1, "title": "Липкий заряд", "desc": "Прилипает к Танкам, Королеве и гнёздам", "cost": W1, "effects": {"branch_perk_id": "dynamite_a1"}},
				{"level": 2, "title": "Двойной урон", "desc": "×2 урона по гнёздам, баррикадам и целям", "cost": W2, "effects": {"damage_mult": 1.5}},
				{"level": 3, "title": "Срыв атаки", "desc": "Игнорирует броню и сбивает атаку босса", "cost": W3, "effects": {"penetration_bonus": 2}}
			]
		},
		{
			"id": "b", "title": "Дистанционный C4", "role": "Тактический подрыв",
			"visual_style": "радиодетонатор с мигающим диодом",
			"accent_color": Color(0.35, 0.85, 1.0),
			"tiers": [
				{"level": 1, "title": "Ручной подрыв", "desc": "Взрывается вручную повторным нажатием", "cost": W1, "effects": {"branch_perk_id": "dynamite_b1"}},
				{"level": 2, "title": "Тройная закладка", "desc": "До 3 зарядов с одновременным подрывом", "cost": W2, "effects": {"ammo_mult": 1.5}},
				{"level": 3, "title": "Сейсмическая волна", "desc": "Оглушает всех в радиусе 240 px", "cost": W3, "effects": {"blast_radius_mult": 1.4}}
			]
		}
	],
	"m60": [
		{
			"id": "a", "title": "Огневая точка (Сошки)", "role": "Оборона позиции",
			"visual_style": "разложенные сошки, плотный поток трассеров",
			"accent_color": Color(1.0, 0.72, 0.25),
			"tiers": [
				{"level": 1, "title": "Упор на сошки", "desc": "С места: −65% разброса, +25% урона", "cost": W1, "effects": {"spread_mult": 0.45, "damage_mult": 1.25}},
				{"level": 2, "title": "Лента на 150", "desc": "Увеличенная лента боепитания", "cost": W2, "effects": {"mag_size_override": 150, "ammo_mult": 1.5}},
				{"level": 3, "title": "Подавление орды", "desc": "Замедляет врагов в конусе на 30%", "cost": W3, "effects": {"knockback_mult": 1.35}}
			]
		},
		{
			"id": "b", "title": "Штурмовой пулемётчик (Рэмбо)", "role": "Мобильный прорыв",
			"visual_style": "короткий ствол, ремень от бедра",
			"accent_color": Color(0.95, 0.35, 0.2),
			"tiers": [
				{"level": 1, "title": "От бедра", "desc": "Убирает штраф скорости передвижения", "cost": W1, "effects": {"move_speed_bonus": 0.15}},
				{"level": 2, "title": "Быстрая лента", "desc": "Перезарядка −35% (вдвое рядом с союзником)", "cost": W2, "effects": {"reload_mult": 0.65}},
				{"level": 3, "title": "Ближний пробой", "desc": "Вблизи пробитие +1 и отбрасывание", "cost": W3, "effects": {"penetration_bonus": 1, "knockback_mult": 1.3}}
			]
		}
	],
	"flamethrower_m2a1": [
		{
			"id": "a", "title": "Стена напалма", "role": "Контроль территории",
			"visual_style": "густые оранжевые струи и горящие лужи",
			"accent_color": Color(1.0, 0.45, 0.1),
			"tiers": [
				{"level": 1, "title": "Горящие лужи", "desc": "Струя оставляет напалм на 7 сек", "cost": W1, "effects": {"burn_on_hit": 1, "branch_perk_id": "flamer_a1"}},
				{"level": 2, "title": "Давление и бак", "desc": "+40% топлива и +30% дальности", "cost": W2, "effects": {"ammo_mult": 1.4, "range_mult": 1.3}},
				{"level": 3, "title": "Вязкий огонь", "desc": "Горящие враги замедляются на 30%", "cost": W3, "effects": {"damage_mult": 1.25}}
			]
		},
		{
			"id": "b", "title": "Синее пламя (Термит)", "role": "Анти-броня",
			"visual_style": "ярко-синее пламя с белыми искрами",
			"accent_color": Color(0.25, 0.75, 1.0),
			"tiers": [
				{"level": 1, "title": "Термитная струя", "desc": "+60% урона по броне, гнёздам и боссам", "cost": W1, "effects": {"damage_mult": 1.45, "penetration_bonus": 2}},
				{"level": 2, "title": "Защита баллона", "desc": "Не взрывается при смерти игрока", "cost": W2, "effects": {"branch_perk_id": "flamer_b2"}},
				{"level": 3, "title": "Выжигание кислоты", "desc": "Сжигает кислотные лужи и плевки", "cost": W3, "effects": {"tracer_color": Color(0.25, 0.8, 1.0), "branch_perk_id": "flamer_b3"}}
			]
		}
	],
	"m79_thumper": [
		{
			"id": "a", "title": "Воздушный подрыв (Airburst)", "role": "Массовая зачистка",
			"visual_style": "взрыв над головами, широкий дождь осколков",
			"accent_color": Color(1.0, 0.65, 0.2),
			"tiers": [
				{"level": 1, "title": "Широкий радиус", "desc": "Взрыв в воздухе, радиус +40%", "cost": W1, "effects": {"blast_radius_mult": 1.4}},
				{"level": 2, "title": "Кассетный залп", "desc": "Каждая 3-я граната кассетная", "cost": W2, "effects": {"cluster_explode": 1}},
				{"level": 3, "title": "Бандольера", "desc": "Перезарядка −30%, +6 выстрелов", "cost": W3, "effects": {"ammo_total_override": 24, "reload_mult": 0.7, "ammo_mult": 1.4}}
			]
		},
		{
			"id": "b", "title": "Тактический дым-фугас", "role": "Безопасная поддержка",
			"visual_style": "плотное дымное облако после каждого разрыва",
			"accent_color": Color(0.65, 0.75, 0.8),
			"tiers": [
				{"level": 1, "title": "Дымовой шлейф", "desc": "Каждый взрыв ставит дым на 3.5 сек", "cost": W1, "effects": {"smoke_color": Color(0.7, 0.72, 0.75)}},
				{"level": 2, "title": "Низкий FF", "desc": "Дружественный урон снижен на 75%", "cost": W2, "effects": {"branch_perk_id": "m79_b2"}},
				{"level": 3, "title": "Тяжёлый удар", "desc": "×1.8 прямого урона и отбрасывание Танка", "cost": W3, "effects": {"damage_mult": 1.4, "knockback_mult": 1.4}}
			]
		}
	],
	"m67_recoilless": [
		{
			"id": "a", "title": "Тандемный охотник на боссов", "role": "Анти-танк",
			"visual_style": "кумулятивная струя, золотая вспышка",
			"accent_color": Color(1.0, 0.82, 0.2),
			"tiers": [
				{"level": 1, "title": "Кумулятивный пробой", "desc": "Игнорирует броню, +55% по боссам и Танкам", "cost": W1, "effects": {"penetration_bonus": 3, "damage_mult": 1.35}},
				{"level": 2, "title": "Двойная БЧ", "desc": "Пробивает первую цель и взрывается за ней", "cost": W2, "effects": {"cluster_explode": 1}},
				{"level": 3, "title": "Быстрый расчёт", "desc": "Перезарядка −35% (−55% с союзником)", "cost": W3, "effects": {"reload_mult": 0.65}}
			]
		},
		{
			"id": "b", "title": "Реактивный щит", "role": "Боец ближнего прорыва",
			"visual_style": "огненный факел позади ствола",
			"accent_color": Color(1.0, 0.45, 0.15),
			"tiers": [
				{"level": 1, "title": "Задний факел", "desc": "Выхлоп поджигает и отбрасывает зомби сзади", "cost": W1, "effects": {"burn_on_hit": 1, "knockback_mult": 1.3}},
				{"level": 2, "title": "Широкий фугас", "desc": "Радиус основного взрыва +40%", "cost": W2, "effects": {"blast_radius_mult": 1.4}},
				{"level": 3, "title": "Лёгкий ход", "desc": "+4 выстрела, убран штраф к скорости", "cost": W3, "effects": {"ammo_mult": 1.45, "move_speed_bonus": 0.12}}
			]
		}
	],
	"m72_law": [
		{
			"id": "a", "title": "Спаренная батарея", "role": "Быстрый бурст",
			"visual_style": "два скреплённых тубуса",
			"accent_color": Color(0.55, 0.85, 0.45),
			"tiers": [
				{"level": 1, "title": "Двойной пуск", "desc": "2 ракеты подряд без перезарядки", "cost": W1, "effects": {"mag_size_override": 2, "ammo_mult": 1.5, "fire_rate_mult": 0.7}},
				{"level": 2, "title": "Высокая скорость", "desc": "Скорость полёта ракеты ×1.5", "cost": W2, "effects": {"range_mult": 1.3}},
				{"level": 3, "title": "Быстрая смена", "desc": "Перезарядка −30%", "cost": W3, "effects": {"reload_mult": 0.7}}
			]
		},
		{
			"id": "b", "title": "Термобарический пролом", "role": "Огненный взрыв",
			"visual_style": "огромный огненный шар и волна жара",
			"accent_color": Color(1.0, 0.35, 0.1),
			"tiers": [
				{"level": 1, "title": "Огненная волна", "desc": "Радиус взрыва +45% и поджог", "cost": W1, "effects": {"blast_radius_mult": 1.45, "burn_on_hit": 1}},
				{"level": 2, "title": "Шоковый кратер", "desc": "Оглушает Танков и снимает броню", "cost": W2, "effects": {"penetration_bonus": 2}},
				{"level": 3, "title": "Выжженная земля", "desc": "Кратер горит 6 сек", "cost": W3, "effects": {"damage_mult": 1.35}}
			]
		}
	],
	"signal_decoy":[
		{"id":"a","title":"Долгий сигнал","role":"Отвлечение заражённых","visual_style":"Полевой сигнальный предмет","accent_color":Color("d6a461"),"tiers":[
			{"level":1,"title":"Дополнительный запас","desc":"Четыре вместо трёх на высадку","cost":W1,"effects":{"ammo_mult":1.34}},
			{"level":2,"title":"Долгий сигнал","desc":"+25% времени игрового отвлечения","cost":W2,"effects":{"effect_time_mult":1.25}},
			{"level":3,"title":"Сигнал отряда","desc":"Ещё +20% к длительности игрового эффекта","cost":W3,"effects":{"effect_time_mult":1.20}}]},
		{"id":"b","title":"Полевой резерв","role":"Больше применений","visual_style":"Сигнальный резерв в сумке","accent_color":Color("a7b98a"),"tiers":[
			{"level":1,"title":"Полевой запас","desc":"Четыре вместо трёх на высадку","cost":W1,"effects":{"ammo_mult":1.34}},
			{"level":2,"title":"Пятый сигнал","desc":"Пять применений за высадку","cost":W2,"effects":{"ammo_mult":1.25}},
			{"level":3,"title":"Дольше на позиции","desc":"+25% времени игрового эффекта","cost":W3,"effects":{"effect_time_mult":1.25}}]}
	]
}

const STRATAGEM_BRANCHES: Dictionary = {
 "transport_evacuator":[{"id":"a","title":"Медицина","role":"Эвакуация существующего игрового пассажира","visual_style":"Оливковый кузов и медицинская нашивка","accent_color":Color("c4bd83"),"tiers":[{"level":1,"title":"Запас","desc":"4 вместо 3 конечных порций","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Доступ","desc":"Помощь рядом до 94 вместо 65 ед.","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Остаток","desc":"Рядом виден запас порций","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Транспорт","role":"Эвакуация существующего игрового пассажира","visual_style":"Оливковый кузов и медицинская нашивка","accent_color":Color("c4bd83"),"tiers":[{"level":1,"title":"Ход","desc":"Меньше условный штраф движения повреждённого транспорта","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Пассажир","desc":"Читаемое состояние места и число мест экипажа","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Совместная посадка","desc":"0,65 вместо 1,15 с при согласии водителя","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "support_smoke":[{"id":"a","title":"Плотность","role":"Временная дружественная ориентировка","visual_style":"Шалфейный прозрачный туман","accent_color":Color("b9c9a0"),"tiers":[{"level":1,"title":"Долгая зона","desc":"38 вместо 26 секунд","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Мягкая кромка","desc":"Более плавное рассеивание по краям","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Предупреждение","desc":"Сигнал за 5 секунд до конца","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Связь","role":"Временная дружественная ориентировка","visual_style":"Шалфейный прозрачный туман","accent_color":Color("b9c9a0"),"tiers":[{"level":1,"title":"Карта отряда","desc":"Видимый на планшете контур условной области","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Быстрый сигнал","desc":"Задержка доставки −25%","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1,"delay_mult":0.75}},{"level":3,"title":"Долгая метка","desc":"24 с соло или 34 с при подтверждении союзником","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "field_crossing":[{"id":"a","title":"Ресурс","role":"Конечный игровой маршрут через реку","visual_style":"Дощатый настил и оливковые метки","accent_color":Color("c4bd83"),"tiers":[{"level":1,"title":"Долгий путь","desc":"60 вместо 42 секунд","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Запас","desc":"9 вместо 6 входов в игровой участок","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Перенос","desc":"После исчерпания один перенос на другой участок рядом","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Команда","role":"Конечный игровой маршрут через реку","visual_style":"Дощатый настил и оливковые метки","accent_color":Color("c4bd83"),"tiers":[{"level":1,"title":"Сверка","desc":"Подтверждение на 25% быстрее","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Готовность","desc":"Сводка о каждом готовом берегу для отряда","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Одиночный путь","desc":"1,5 вместо 2,2 с до бонуса ветки","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "field_relay":[{"id":"a","title":"Обзор","role":"Общее подтверждение маршрута","visual_style":"Радиостанция с журналом","accent_color":Color("a7c398"),"tiers":[{"level":1,"title":"Третий сеанс","desc":"3 вместо 2 подтверждённых маршрутов","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Долгая отметка","desc":"40 вместо 24 секунд общей метки","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Полевой журнал","desc":"Shift+E один раз повторяет обе записанные метки без нового сеанса","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Координация","role":"Общее подтверждение маршрута","visual_style":"Радиостанция с журналом","accent_color":Color("a7c398"),"tiers":[{"level":1,"title":"Быстрая сверка","desc":"Время сверки −25%","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Повторный курс","desc":"Shift+E один раз напоминает ближайшую записанную точку","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Общая сводка","desc":"Подтверждение каждого из двух пунктов сообщается всему отряду","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "field_stretcher":[{"id":"a","title":"Перенос","role":"Общее сопровождение спасаемого","visual_style":"Холщовая полевая каталка","accent_color":Color("c4c89e"),"tiers":[{"level":1,"title":"Лёгкая рама","desc":"Темп носилок +12%, меньше штраф движения участника","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Управляемость","desc":"Плавный набор темпа ускорен с 360 до 520 в игровом движении","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Передача ведения","desc":"E передаёт роль находящемуся рядом помощнику без повторного сбора NPC","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Медпомощь","role":"Общее сопровождение спасаемого","visual_style":"Холщовая полевая каталка","accent_color":Color("c4c89e"),"tiers":[{"level":1,"title":"Быстрая подготовка","desc":"0,6 вместо 1,4 с","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Состояние пассажира","desc":"Текущая доля HP спасаемого видна на носилках","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Следующая передача","desc":"Пауза 0,25 вместо 1 с","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "field_stasis":[{"id":"a","title":"Стойкость","role":"Ограниченное игровое заграждение","visual_style":"Стилизованный металлический контур","accent_color":Color("94bfaf"),"tiers":[{"level":1,"title":"Ресурс","desc":"16 вместо 12 контактов","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Задержка","desc":"5 вместо 3,5 секунд замедления при контакте","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Длительность","desc":"+35% времени после запуска","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Командное развёртывание","role":"Ограниченное игровое заграждение","visual_style":"Стилизованный металлический контур","accent_color":Color("94bfaf"),"tiers":[{"level":1,"title":"Широкий спрайт","desc":"Большая игровая зона контакта, совпадает с рисунком","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Развёртывание","desc":"0,45 вместо 1,2 с","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Помощь товарища","desc":"+4 контакта один раз при совместном первом развёртывании","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "field_lotus":[{"id":"a","title":"Долговечность","role":"Фантастическое игровое поле","visual_style":"Резная полевая эмблема","accent_color":Color("c5ab76"),"tiers":[{"level":1,"title":"Дополнительный жетон","desc":"4 вместо 3 игровых срабатываний","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Срок доступности","desc":"+35% времени после запуска","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Сигнал остатка","desc":"Предупреждение при последнем жетоне","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Контроль","role":"Фантастическое игровое поле","visual_style":"Резная полевая эмблема","accent_color":Color("c5ab76"),"tiers":[{"level":1,"title":"Быстрый запуск","desc":"0,45 вместо 1,2 с","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Метка режима","desc":"Контрастная отметка и состояние до 180 ед.","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Повторная активация","desc":"При выключении оставшийся срок приостанавливается","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "field_lure":[{"id":"a","title":"Приманка","role":"Полевое устройство","visual_style":"Оливковая полевая оправа","accent_color":Color("c7b984"),"tiers":[{"level":1,"title":"Долгий цикл","desc":"33,6 вместо 24 секунд","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Радиус","desc":"Игровой радиус +25%","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Резерв","desc":"Один дополнительный цикл","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Команда","role":"Полевое устройство","visual_style":"Оливковая полевая оправа","accent_color":Color("c7b984"),"tiers":[{"level":1,"title":"Маяк","desc":"Отметка устройства в пределах 180 ед.","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Быстрый запуск","desc":"0,45 вместо 1,2 с","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Предупреждение","desc":"Видимый сигнал за 10 секунд","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "field_lantern":[{"id":"a","title":"Свет","role":"Полевое устройство","visual_style":"Оливковая полевая оправа","accent_color":Color("c7b984"),"tiers":[{"level":1,"title":"Запас","desc":"105 вместо 75 секунд","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Мягкий свет","desc":"Радиус игрового света +25%","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Сигнал остатка","desc":"Предупреждение за 10 секунд","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Опора","role":"Полевое устройство","visual_style":"Оливковая полевая оправа","accent_color":Color("c7b984"),"tiers":[{"level":1,"title":"Быстрый запуск","desc":"0,45 вместо 1,2 с","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Перенос","desc":"Shift+E перенос выключенного устройства; E поставить","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Общий учёт","desc":"Отметка остатка в пределах 180 ед.","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "pack_screen":[{"id":"a","title":"Защита","role":"Конечная фантастическая защита игровых HP","visual_style":"Оливковый холст, янтарная нашивка","accent_color":Color("c4bd83"),"tiers":[{"level":1,"title":"Запас","desc":"80 вместо 60 ед. виртуальной прочности","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Экономия","desc":"Расход запаса −20%","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Сигнал","desc":"Напарники рядом видят остаток","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Поддержка","role":"Конечная фантастическая защита игровых HP","visual_style":"Оливковый холст, янтарная нашивка","accent_color":Color("c4bd83"),"tiers":[{"level":1,"title":"Лёгкий ход","desc":"Штраф движения 7% вместо 16%","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Связь","desc":"Подтверждение до 64 вместо 46 ед.","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Повтор","desc":"Пауза 0,4 вместо 1,2 с","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "pack_courier":[{"id":"a","title":"Груз","role":"Перенос реального игрового документа","visual_style":"Песочный холст с ведомостью","accent_color":Color("cbbb9d"),"tiers":[{"level":1,"title":"Распределение веса","desc":"Штраф заполненного ранца 6% вместо 15%","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Подтверждённое снятие","desc":"Два Shift+E в течение 2,5 с защищают загруженный ранец от случайного снятия","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Приёмка","desc":"Дополнительный игровой радиус приёмки документа +12 ед.","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},{"id":"b","title":"Передача","role":"Перенос реального игрового документа","visual_style":"Песочный холст с ведомостью","accent_color":Color("cbbb9d"),"tiers":[{"level":1,"title":"Быстрая передача","desc":"0,9 вместо 1,2 с","cost":{"dogtag":2},"effects":{"pack_level":1}},{"level":2,"title":"Свободные руки","desc":"Подсказка ближайшего свободного напарника до 140 ед.","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},{"level":3,"title":"Следующая передача","desc":"Пауза 0,35 вместо 0,75 с","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "pack_survey":[
  {"id":"a","title":"Поиск","role":"Разведка игровых находок","visual_style":"Холодный холст с полевым компасом","accent_color":Color("a5c3a7"),"tiers":[
   {"level":1,"title":"Четвёртый сеанс","desc":"4 вместо 3 обследований","cost":{"dogtag":2},"effects":{"pack_level":1}},
   {"level":2,"title":"Дальняя ведомость","desc":"Радиус собственного обследования 1050 вместо 800 игровых единиц","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},
   {"level":3,"title":"Записанный маршрут","desc":"После обследования курс планшета ставится на ближайшую новую находку; можно сменить вручную","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},
  {"id":"b","title":"Связь","role":"Второй сектор обследования","visual_style":"Общий зелёный маркер ориентира","accent_color":Color("c7d7ac"),"tiers":[
   {"level":1,"title":"Быстрый обзор","desc":"3,6 вместо 4,8 с обследования","cost":{"dogtag":2},"effects":{"pack_level":1}},
   {"level":2,"title":"Второй сектор","desc":"Радиус сектора напарника 900 вместо 650 игровых единиц","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},
   {"level":3,"title":"Общая карта","desc":"Сектор напарника открывает до 3 вместо 2 новых объектов","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "pack_repair":[
  {"id":"a","title":"Резерв","role":"Конечный запас восстановления транспорта","visual_style":"Охристый комплект с отметкой запаса","accent_color":Color("c6a575"),"tiers":[
   {"level":1,"title":"Четвёртая порция","desc":"4 вместо 3 игровых порций","cost":{"dogtag":2},"effects":{"pack_level":1}},
   {"level":2,"title":"Расширенное восстановление","desc":"32% вместо 25% максимальных HP транспорта","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},
   {"level":3,"title":"Полевой резерв","desc":"Пустой ранец принимает одну порцию из конечного полевого подсумка, если остальные запасы полны","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},
  {"id":"b","title":"Механик","role":"Помощь занятому экипажу без подтверждения","visual_style":"Знак повреждённой машины рядом с механиком","accent_color":Color("d4c28e"),"tiers":[
   {"level":1,"title":"Быстрая помощь","desc":"−25% времени игрового обслуживания","cost":{"dogtag":2},"effects":{"pack_level":1}},
   {"level":2,"title":"Диаграмма состояния","desc":"Отметка повреждённого транспорта в пределах 140 ед.","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},
   {"level":3,"title":"Экипажная экономия","desc":"Один раз за доставленный ранец помощь транспорту с экипажем возвращает порцию","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "pack_supply":[
  {"id":"a","title":"Запасы","role":"Конечный запас отряда","visual_style":"Полевой ранец с полосатой карточкой остатка","accent_color":Color("c3bd79"),"tiers":[
   {"level":1,"title":"Дополнительная порция","desc":"4 вместо 3 порций","cost":{"dogtag":2},"effects":{"pack_level":1}},
   {"level":2,"title":"Доступные подсумки","desc":"−20% времени передачи","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},
   {"level":3,"title":"Общий учёт","desc":"Остаток носимого ранца виден товарищам","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},
  {"id":"b","title":"Взаимопомощь","role":"Передача напарнику","visual_style":"Отметка доставщика и общий остаток","accent_color":Color("a5c38b"),"tiers":[
   {"level":1,"title":"Быстрая передача","desc":"−25% времени помощи напарнику","cost":{"dogtag":2},"effects":{"pack_level":1}},
   {"level":2,"title":"Следующий запрос","desc":"Пауза 0,35 вместо 0,75 с","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},
   {"level":3,"title":"Резерв пары","desc":"Первая помощь напарнику возвращает одну порцию один раз","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
 "pack_medical":[
  {"id":"a","title":"Мобильная помощь","role":"Медицинский запас","visual_style":"Светлая повязка и узнаваемый знак на ранце","accent_color":Color("d4c29b"),"tiers":[
   {"level":1,"title":"Четвёртая порция","desc":"4 вместо 3 медицинских порций","cost":{"dogtag":2},"effects":{"pack_level":1}},
   {"level":2,"title":"Быстрая помощь","desc":"−20% времени применения","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},
   {"level":3,"title":"Снять состояние","desc":"Убирает один игровой эффект горения или отравления","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]},
  {"id":"b","title":"Групповая помощь","role":"Поддержка напарников","visual_style":"Общий знак медицинской помощи","accent_color":Color("e4b7a0"),"tiers":[
   {"level":1,"title":"Помощь товарищу","desc":"−25% времени помощи союзнику","cost":{"dogtag":2},"effects":{"pack_level":1}},
   {"level":2,"title":"Следующая перевязка","desc":"Ещё −15% времени помощи союзнику и пауза 0,35 с","cost":{"dogtag":4,"intel":1},"effects":{"pack_level":1}},
   {"level":3,"title":"Санитарная отметка","desc":"Над нуждающимися рядом появляется медицинская отметка","cost":{"dogtag":6,"intel":2,"blackbox":1},"effects":{"pack_level":1}}]}],
	"reinforce": [
		{
			"id": "a", "title": "Штурмовой десант Huey", "role": "Огневая высадка",
			"visual_style": "вертолёт с работающими бортовыми M60",
			"accent_color": Color(1.0, 0.7, 0.25),
			"tiers": [
				{"level": 1, "title": "Бортовой огонь", "desc": "Huey расчищает зону вокруг маяка", "cost": S1, "effects": {"branch_perk_id": "reinforce_a1"}},
				{"level": 2, "title": "Щит высадки", "desc": "4 сек неуязвимости и полный БК", "cost": S2, "effects": {"revive_medkit_bonus": 1}},
				{"level": 3, "title": "Ударная волна", "desc": "Приземление отбрасывает зомби", "cost": S3, "effects": {"blast_radius_mult": 1.25}}
			]
		},
		{
			"id": "b", "title": "Резерв командования", "role": "Запас отряда",
			"visual_style": "зелёный медицинский дым",
			"accent_color": Color(0.35, 0.9, 0.5),
			"tiers": [
				{"level": 1, "title": "Доп. подкрепления", "desc": "+2 подкрепления на отряд", "cost": S1, "effects": {"extra_uses": 2}},
				{"level": 2, "title": "Быстрый отклик", "desc": "Задержка −30%, перезарядка −25%", "cost": S2, "effects": {"delay_mult": 0.7, "cooldown_mult": 0.75}},
				{"level": 3, "title": "Боекомплект десанта", "desc": "+1 аптечка и полные гранаты", "cost": S3, "effects": {"revive_medkit_bonus": 1, "smoke_color": Color(0.3, 0.85, 0.45)}}
			]
		}
	],
	"resupply": [
		{
			"id": "a", "title": "Полевой госпиталь", "role": "Лечение и снабжение",
			"visual_style": "ящик с красным крестом, зелёная аура",
			"accent_color": Color(0.3, 0.95, 0.5),
			"tiers": [
				{"level": 1, "title": "Полная санация", "desc": "Ящик лечит и снимает яд/горение", "cost": S1, "effects": {"branch_perk_id": "resupply_a1"}},
				{"level": 2, "title": "Расширенный сброс", "desc": "6 порций в общем ящике вместо 4", "cost": S2, "effects": {"resupply_bonus": 2}},
				{"level": 3, "title": "Быстрый эшелон", "desc": "Перезарядка вызова −15%", "cost": S3, "effects": {"cooldown_mult": 0.85}}
			]
		},
		{
			"id": "b", "title": "Распределение", "role": "Выдача резерва товарищам",
			"visual_style": "Общий ящик с порядком выдачи",
			"accent_color": Color(0.65, 0.76, 0.51),
			"tiers": [
				{"level": 1, "title": "Передача", "desc": "Дальность выдачи напарнику 140 вместо 96 игровых единиц", "cost": S1, "effects": {"branch_perk_id": "resupply_b1"}},
				{"level": 2, "title": "Дополнительная порция", "desc": "5 порций вместо 4", "cost": S2, "effects": {"resupply_bonus": 1}},
				{"level": 3, "title": "Частая доставка", "desc": "Перезарядка −30%", "cost": S3, "effects": {"cooldown_mult": 0.7}}
			]
		}
	],
	"extraction": [
		{
			"id": "a", "title": "Огневой коридор Huey", "role": "Прикрытие посадки",
			"visual_style": "трассеры с неба вокруг посадочной зоны",
			"accent_color": Color(1.0, 0.65, 0.2),
			"tiers": [
				{"level": 1, "title": "Предпосадочный огонь", "desc": "Обстрел подступов за 15 сек до посадки", "cost": S1, "effects": {"branch_perk_id": "extraction_a1"}},
				{"level": 2, "title": "Поток винта", "desc": "Сдувает и замедляет зомби при снижении", "cost": S2, "effects": {"knockback_mult": 1.4}},
				{"level": 3, "title": "Радиоускорение", "desc": "Все стратагемы перезаряжаются на 30% быстрее", "cost": S3, "effects": {"cooldown_mult": 0.7}}
			]
		},
		{
			"id": "b", "title": "Срочный борт", "role": "Быстрая эвакуация",
			"visual_style": "жёлтая дымовая стена по периметру",
			"accent_color": Color(1.0, 0.9, 0.25),
			"tiers": [
				{"level": 1, "title": "Форсаж", "desc": "Время удержания сокращено на 20%", "cost": S1, "effects": {"extract_hold_mult": 0.8}},
				{"level": 2, "title": "Дымовое кольцо", "desc": "Защитный дым по периметру площадки", "cost": S2, "effects": {"smoke_color": Color(0.95, 0.85, 0.25)}},
				{"level": 3, "title": "Широкая зона", "desc": "Радиус посадки +35%", "cost": S3, "effects": {"blast_radius_mult": 1.35}}
			]
		}
	],
	"turret_m60": [
		{
			"id": "a", "title": "Умный охранник", "role": "Безопасная оборона",
			"visual_style": "зелёный лазер-датчик",
			"accent_color": Color(0.35, 0.95, 0.45),
			"tiers": [
				{"level": 1, "title": "Свой-Чужой", "desc": "Не стреляет сквозь игроков", "cost": S1, "effects": {"branch_perk_id": "turret_m60_a1"}},
				{"level": 2, "title": "Приоритет угроз", "desc": "Фокус на Бегунах и Плевателях", "cost": S2, "effects": {"object_ammo_mult": 1.2}},
				{"level": 3, "title": "Усиленный расчёт", "desc": "+50% БК и +40% прочности", "cost": S3, "effects": {"object_ammo_mult": 1.3, "object_hp_mult": 1.4}}
			]
		},
		{
			"id": "b", "title": "Камикадзе-приманка", "role": "Взрывная приманка",
			"visual_style": "красный маячок, обмотана шашками",
			"accent_color": Color(1.0, 0.25, 0.2),
			"tiers": [
				{"level": 1, "title": "Агро-маяк", "desc": "Притягивает зомби на себя", "cost": S1, "effects": {"branch_perk_id": "turret_m60_b1"}},
				{"level": 2, "title": "Высокий темп", "desc": "Темп стрельбы +35%", "cost": S2, "effects": {"fire_rate_mult": 0.74}},
				{"level": 3, "title": "Самоподрыв", "desc": "Взрывается в 150 px при уничтожении", "cost": S3, "effects": {"blast_radius_mult": 1.3, "cluster_explode": 1}}
			]
		}
	],
	"turret_m2": [
		{
			"id": "a", "title": "Охотник на гигантов", "role": "Анти-танк",
			"visual_style": "длинный ствол .50 BMG, яркие жёлтые трассеры",
			"accent_color": Color(1.0, 0.85, 0.25),
			"tiers": [
				{"level": 1, "title": "Приоритет элиты", "desc": "Фокус на Танках, Бомберах и боссах", "cost": S1, "effects": {"branch_perk_id": "turret_m2_a1"}},
				{"level": 2, "title": "Бронебойная лента", "desc": "Пробитие +2", "cost": S2, "effects": {"penetration_bonus": 2}},
				{"level": 3, "title": "Стоп-эффект", "desc": "Замедляет даже Танков на 30%", "cost": S3, "effects": {"knockback_mult": 1.35}}
			]
		},
		{
			"id": "b", "title": "Бронированный дот", "role": "Опорный пункт",
			"visual_style": "стальной щиток спереди",
			"accent_color": Color(0.65, 0.75, 0.85),
			"tiers": [
				{"level": 1, "title": "Бронещит", "desc": "+80% HP и снижение урона спереди", "cost": S1, "effects": {"object_hp_mult": 1.8}},
				{"level": 2, "title": "Полевая поддержка", "desc": "Бонус точности игрокам рядом", "cost": S2, "effects": {"object_ammo_mult": 1.25}},
				{"level": 3, "title": "Частый сброс", "desc": "Перезарядка −25%", "cost": S3, "effects": {"cooldown_mult": 0.75}}
			]
		}
	],
	"turret_flamer": [
		{
			"id": "a", "title": "Кольцо ада", "role": "Огненная сфера",
			"visual_style": "быстрое вращение на 360°, оранжевый круг огня",
			"accent_color": Color(1.0, 0.45, 0.1),
			"tiers": [
				{"level": 1, "title": "Круговой огонь", "desc": "Вращается вдвое быстрее", "cost": S1, "effects": {"burn_on_hit": 1}},
				{"level": 2, "title": "Замедление огнём", "desc": "Подожжённые враги медленнее на 35%", "cost": S2, "effects": {"object_ammo_mult": 1.25}},
				{"level": 3, "title": "Последний разлив", "desc": "При разрушении разливает напалм на 8 сек", "cost": S3, "effects": {"duration_mult": 1.35}}
			]
		},
		{
			"id": "b", "title": "Дальнобойный термо-факел", "role": "Анти-броня",
			"visual_style": "узкая синяя струя",
			"accent_color": Color(0.25, 0.8, 1.0),
			"tiers": [
				{"level": 1, "title": "Дальнее сопло", "desc": "Дальность +45%, +40% топлива", "cost": S1, "effects": {"range_mult": 1.45, "object_ammo_mult": 1.4}},
				{"level": 2, "title": "Плавление брони", "desc": "Плавит броню Танков и боссов", "cost": S2, "effects": {"penetration_bonus": 2}},
				{"level": 3, "title": "Безопасное пламя", "desc": "Нет дружественного урона", "cost": S3, "effects": {"branch_perk_id": "turret_flamer_b3"}}
			]
		}
	],
	"turret_mortar": [
		{
			"id": "a", "title": "Умная батарея", "role": "Безопасный обстрел",
			"visual_style": "чёткие зелёные/красные круги прилёта",
			"accent_color": Color(0.4, 0.9, 0.55),
			"tiers": [
				{"level": 1, "title": "Индикатор прилёта", "desc": "Подсветка точки и FF −70%", "cost": S1, "effects": {"branch_perk_id": "mortar_a1"}},
				{"level": 2, "title": "Безопасная зона", "desc": "Не бьёт вплотную к игрокам", "cost": S2, "effects": {"delay_mult": 0.85}},
				{"level": 3, "title": "Плотный запас", "desc": "Скорострельность +30%, +40% мин", "cost": S3, "effects": {"object_ammo_mult": 1.4, "fire_rate_mult": 0.77}}
			]
		},
		{
			"id": "b", "title": "Зажигательно-дымовой вал", "role": "Контроль и дым",
			"visual_style": "чередование огненных и дымовых разрывов",
			"accent_color": Color(1.0, 0.55, 0.2),
			"tiers": [
				{"level": 1, "title": "Огненные мины", "desc": "Поджигают землю на 5 сек", "cost": S1, "effects": {"burn_on_hit": 1}},
				{"level": 2, "title": "Ударная волна", "desc": "Радиус +35% и оглушение", "cost": S2, "effects": {"blast_radius_mult": 1.35}},
				{"level": 3, "title": "Дымовой экран", "desc": "Каждая 3-я мина ставит дым", "cost": S3, "effects": {"smoke_color": Color(0.75, 0.75, 0.72)}}
			]
		}
	],
	"turret_rocket": [
		{
			"id": "a", "title": "Залповая установка", "role": "Площадь и орда",
			"visual_style": "счетверённый блок труб",
			"accent_color": Color(1.0, 0.5, 0.2),
			"tiers": [
				{"level": 1, "title": "Двойной залп", "desc": "По 2 ракеты подряд", "cost": S1, "effects": {"fire_rate_mult": 0.75}},
				{"level": 2, "title": "Большая кассета", "desc": "+50% ракет в кассете", "cost": S2, "effects": {"object_ammo_mult": 1.5}},
				{"level": 3, "title": "Огненный разрыв", "desc": "Огненная вспышка по площади", "cost": S3, "effects": {"burn_on_hit": 1, "blast_radius_mult": 1.25}}
			]
		},
		{
			"id": "b", "title": "Снайпер-ПТРК", "role": "Анти-элита",
			"visual_style": "лазерное наведение на цель",
			"accent_color": Color(0.95, 0.25, 0.25),
			"tiers": [
				{"level": 1, "title": "Селектор целей", "desc": "Бьёт только по элите, боссам и гнёздам", "cost": S1, "effects": {"branch_perk_id": "turret_rocket_b1"}},
				{"level": 2, "title": "Самонаведение", "desc": "+45% урона по броне", "cost": S2, "effects": {"damage_mult": 1.35, "penetration_bonus": 2}},
				{"level": 3, "title": "Быстрая перезарядка", "desc": "Перезарядка стратагемы −25%", "cost": S3, "effects": {"cooldown_mult": 0.75}}
			]
		}
	],
	"barricade_sandbags": [
		{
			"id": "a", "title": "Огневой бруствер", "role": "Огневая позиция",
			"visual_style": "мешки с подставкой под оружие и ящиком патронов",
			"accent_color": Color(0.8, 0.72, 0.45),
			"tiers": [
				{"level": 1, "title": "Упор для стрельбы", "desc": "−40% разброса и +30% перезарядки за мешками", "cost": S1, "effects": {"spread_mult": 0.6, "reload_mult": 0.7}},
				{"level": 2, "title": "Укреплённая кладка", "desc": "Прочность ×2, до 3 штук", "cost": S2, "effects": {"object_hp_mult": 2.0, "extra_uses": 1}},
				{"level": 3, "title": "Анти-кислота", "desc": "Блокирует плевки Плевателей", "cost": S3, "effects": {"branch_perk_id": "barricade_a3"}}
			]
		},
		{
			"id": "b", "title": "Колючая ловушка", "role": "Урон и контроль",
			"visual_style": "спираль Бруно и мина на фасаде",
			"accent_color": Color(0.9, 0.35, 0.25),
			"tiers": [
				{"level": 1, "title": "Колючая проволока", "desc": "Урон и замедление 50% атакующим", "cost": S1, "effects": {"branch_perk_id": "barricade_b1"}},
				{"level": 2, "title": "Быстрая доставка", "desc": "Перезарядка снижена до 35 сек", "cost": S2, "effects": {"cooldown_mult": 0.58}},
				{"level": 3, "title": "Сюрприз-Клеймор", "desc": "Подрыв при разрушении мешков", "cost": S3, "effects": {"cluster_explode": 1}}
			]
		}
	],
	"napalm_f4": [
		{
			"id": "a", "title": "Огненная стена", "role": "Контроль зоны",
			"visual_style": "две параллельные полосы густого огня",
			"accent_color": Color(1.0, 0.4, 0.1),
			"tiers": [
				{"level": 1, "title": "Двойной заход", "desc": "Двойная по ширине полоса огня", "cost": S1, "effects": {"blast_radius_mult": 1.45}},
				{"level": 2, "title": "Долгий напалм", "desc": "Горит 16 сек даже под дождём", "cost": S2, "effects": {"duration_mult": 1.5}},
				{"level": 3, "title": "Уязвимость к огню", "desc": "Враги в полосе получают +25% урона", "cost": S3, "effects": {"damage_mult": 1.25}}
			]
		},
		{
			"id": "b", "title": "Штурмовой перехват", "role": "Быстрый удар",
			"visual_style": "стремительный пролёт, яркая вспышка",
			"accent_color": Color(1.0, 0.72, 0.2),
			"tiers": [
				{"level": 1, "title": "Сверхзвук", "desc": "Задержка снижена до 1.5 сек", "cost": S1, "effects": {"delay_mult": 0.5}},
				{"level": 2, "title": "Дежурное звено", "desc": "Перезарядка −30%", "cost": S2, "effects": {"cooldown_mult": 0.7}},
				{"level": 3, "title": "Ударная волна", "desc": "Огромный прямой урон при касании", "cost": S3, "effects": {"damage_mult": 1.5}}
			]
		}
	],
	"b52": [
		{
			"id": "a", "title": "Операция Rolling Thunder", "role": "Масштаб",
			"visual_style": "бесконечный ковёр взрывов",
			"accent_color": Color(1.0, 0.5, 0.15),
			"tiers": [
				{"level": 1, "title": "Второй вылет", "desc": "+1 вылет за операцию", "cost": S1, "effects": {"extra_uses": 1}},
				{"level": 2, "title": "Плотный ковёр", "desc": "Коридор на 40% длиннее и плотнее", "cost": S2, "effects": {"blast_radius_mult": 1.4}},
				{"level": 3, "title": "Огненные воронки", "desc": "Оставляет выжженные воронки", "cost": S3, "effects": {"burn_on_hit": 1, "duration_mult": 1.3}}
			]
		},
		{
			"id": "b", "title": "Бункерный пролом", "role": "Точечный апокалипсис",
			"visual_style": "тяжёлые бетонобойные бомбы",
			"accent_color": Color(0.85, 0.85, 0.9),
			"tiers": [
				{"level": 1, "title": "Ускоренный курс", "desc": "Задержка снижена до 4.5 сек", "cost": S1, "effects": {"delay_mult": 0.56}},
				{"level": 2, "title": "Снос укреплений", "desc": "Мгновенно уничтожает гнёзда и баррикады", "cost": S2, "effects": {"penetration_bonus": 3}},
				{"level": 3, "title": "Охотник на боссов", "desc": "Двойной урон по боссу и Танкам", "cost": S3, "effects": {"damage_mult": 1.6}}
			]
		}
	],
	"ac47_spooky": [
		{
			"id": "a", "title": "Волшебный дракон", "role": "Длительное прикрытие",
			"visual_style": "огненный дождь трассеров с неба + осветительная ракета",
			"accent_color": Color(1.0, 0.6, 0.2),
			"tiers": [
				{"level": 1, "title": "Долгий круг", "desc": "Время барражирования +50%", "cost": S1, "effects": {"duration_mult": 1.5}},
				{"level": 2, "title": "Подсветка цели", "desc": "Сбрасывает осветительную ракету", "cost": S2, "effects": {"light_radius_mult": 1.3}},
				{"level": 3, "title": "Резервный борт", "desc": "Перезарядка −25%", "cost": S3, "effects": {"cooldown_mult": 0.75}}
			]
		},
		{
			"id": "b", "title": "Тяжёлый ганшип AC-130", "role": "Анти-элита",
			"visual_style": "редкие мощные разрывы 40 мм среди очередей",
			"accent_color": Color(0.95, 0.85, 0.3),
			"tiers": [
				{"level": 1, "title": "Снаряды 40 мм", "desc": "Каждый 5-й выстрел разрывной", "cost": S1, "effects": {"penetration_bonus": 2, "damage_mult": 1.3}},
				{"level": 2, "title": "Фокус угроз", "desc": "Бьёт по самым опасным врагам рядом", "cost": S2, "effects": {"branch_perk_id": "ac47_b2"}},
				{"level": 3, "title": "Шоковые залпы", "desc": "Сбивает атаки Танков и Крикунов", "cost": S3, "effects": {"knockback_mult": 1.5}}
			]
		}
	],
	"artillery_105": [
		{
			"id": "a", "title": "Огневой вал", "role": "Прорыв вперёд",
			"visual_style": "взрывы ползут линией от игрока вперёд",
			"accent_color": Color(1.0, 0.55, 0.2),
			"tiers": [
				{"level": 1, "title": "Ползущий залп", "desc": "Смещается вперёд от точки броска", "cost": S1, "effects": {"branch_perk_id": "arty_a1"}},
				{"level": 2, "title": "Усиленный залп", "desc": "+50% снарядов", "cost": S2, "effects": {"event_bonus": 3}},
				{"level": 3, "title": "Кассетные снаряды", "desc": "Вторичные осколки", "cost": S3, "effects": {"cluster_explode": 1}}
			]
		},
		{
			"id": "b", "title": "Пристрелянная батарея", "role": "Скорость и точность",
			"visual_style": "точный плотный круг",
			"accent_color": Color(0.9, 0.75, 0.4),
			"tiers": [
				{"level": 1, "title": "Быстрая наводка", "desc": "Первый снаряд через 1.5 сек", "cost": S1, "effects": {"delay_mult": 0.5}},
				{"level": 2, "title": "Оперативный КД", "desc": "Перезарядка снижена до 120 сек", "cost": S2, "effects": {"cooldown_mult": 0.67}},
				{"level": 3, "title": "Эпицентр", "desc": "+40% урона в центре круга", "cost": S3, "effects": {"damage_mult": 1.4}}
			]
		}
	],
	"flare": [
		{
			"id": "a", "title": "Солнечный купол", "role": "Ночной бой",
			"visual_style": "огромный яркий белый купол света",
			"accent_color": Color(1.0, 0.98, 0.75),
			"tiers": [
				{"level": 1, "title": "Широкий свет", "desc": "Радиус и длительность +60%", "cost": S1, "effects": {"light_radius_mult": 1.6, "duration_mult": 1.6}},
				{"level": 2, "title": "Постоянное сияние", "desc": "Перезарядка 25 сек", "cost": S2, "effects": {"cooldown_mult": 0.55}},
				{"level": 3, "title": "Подсветка целей", "desc": "Враги в свете получают +20% урона", "cost": S3, "effects": {"damage_mult": 1.2}}
			]
		},
		{
			"id": "b", "title": "Ослепляющая звезда", "role": "Тактический стан",
			"visual_style": "резкая строб-вспышка в небе",
			"accent_color": Color(0.85, 0.95, 1.0),
			"tiers": [
				{"level": 1, "title": "Строб-вспышка", "desc": "Оглушает в 260 px на 2.5 сек", "cost": S1, "effects": {"blast_radius_mult": 1.4}},
				{"level": 2, "title": "Срыв способностей", "desc": "Сбивает каст Крикунов и Плевателей", "cost": S2, "effects": {"branch_perk_id": "flare_b2"}},
				{"level": 3, "title": "Горящая гильза", "desc": "Падающая гильза поджигает землю", "cost": S3, "effects": {"burn_on_hit": 1}}
			]
		}
	],
	"bird_dog": [
		{
			"id": "a", "title": "Картограф джунглей", "role": "Поиск лута",
			"visual_style": "синий радарный скан",
			"accent_color": Color(0.35, 0.78, 1.0),
			"tiers": [
				{"level": 1, "title": "Полный скан", "desc": "Открывает трофеи, тайники, мины и цели", "cost": S1, "effects": {"reveal_mult": 1.5}},
				{"level": 2, "title": "Долгий патруль", "desc": "Длительность +50%, КД −25%", "cost": S2, "effects": {"duration_mult": 1.5, "cooldown_mult": 0.75}},
				{"level": 3, "title": "Срыв засад", "desc": "Враги не могут прятаться в кустах/тумане", "cost": S3, "effects": {"branch_perk_id": "bird_dog_a3"}}
			]
		},
		{
			"id": "b", "title": "Авианаводчик", "role": "Синергия со стратагемами",
			"visual_style": "красные целевые ромбы на элите",
			"accent_color": Color(1.0, 0.35, 0.3),
			"tiers": [
				{"level": 1, "title": "Целеуказание", "desc": "Задержка всех ударов −45% пока в небе", "cost": S1, "effects": {"delay_mult": 0.55}},
				{"level": 2, "title": "Метка на элиту", "desc": "+30% крит-урона по помеченным целям", "cost": S2, "effects": {"damage_mult": 1.3}},
				{"level": 3, "title": "Дымовой маркер", "desc": "Сам сбрасывает дым/свет на элиту", "cost": S3, "effects": {"smoke_color": Color(0.95, 0.35, 0.25)}}
			]
		}
	],
	"agent_orange": [
		{
			"id": "a", "title": "Кислотный дефолиант", "role": "Анти-броня",
			"visual_style": "густое оранжево-жёлтое облако",
			"accent_color": Color(1.0, 0.62, 0.15),
			"tiers": [
				{"level": 1, "title": "Разъедание брони", "desc": "Снижает броню врагов на 2 уровня", "cost": S1, "effects": {"penetration_bonus": 2}},
				{"level": 2, "title": "Вырубка зарослей", "desc": "Открывает чистый прострел", "cost": S2, "effects": {"reveal_mult": 1.3}},
				{"level": 3, "title": "Стойкое облако", "desc": "Держится на 50% дольше", "cost": S3, "effects": {"duration_mult": 1.5, "smoke_color": Color(1.0, 0.58, 0.12)}}
			]
		},
		{
			"id": "b", "title": "Болотная отрава", "role": "Замедление и DoT",
			"visual_style": "стелющийся ядовито-зелёный шлейф",
			"accent_color": Color(0.4, 0.9, 0.25),
			"tiers": [
				{"level": 1, "title": "Нервно-паралитический", "desc": "Замедление 50% и нарастающий DoT", "cost": S1, "effects": {"poison_on_hit": 1}},
				{"level": 2, "title": "Защита отряда", "desc": "Союзники получают −80% урона от облака", "cost": S2, "effects": {"smoke_color": Color(0.35, 0.85, 0.2)}},
				{"level": 3, "title": "Ядовитые лужи", "desc": "Убитые враги оставляют лужу на 4 сек", "cost": S3, "effects": {"duration_mult": 1.3}}
			]
		}
	],
	"m60": [
		{
			"id": "a", "title": "Арсенал отделения", "role": "Снабжение отряда",
			"visual_style": "двойная капсула с ящиками лент",
			"accent_color": Color(0.95, 0.72, 0.25),
			"tiers": [
				{"level": 1, "title": "Двойной сброс", "desc": "Сбрасываются 2 пулемёта сразу", "cost": S1, "effects": {"resupply_bonus": 1}},
				{"level": 2, "title": "Двойной БК", "desc": "+100% начального боезапаса", "cost": S2, "effects": {"object_ammo_mult": 2.0}},
				{"level": 3, "title": "Частая логистика", "desc": "Перезарядка −25%", "cost": S3, "effects": {"cooldown_mult": 0.75}}
			]
		},
		{
			"id": "b", "title": "Ударный десант", "role": "Боевой сброс",
			"visual_style": "тяжёлый контейнер с ударной волной",
			"accent_color": Color(1.0, 0.45, 0.2),
			"tiers": [
				{"level": 1, "title": "Ударная посадка", "desc": "Задержка −35%, AoE-урон при падении", "cost": S1, "effects": {"delay_mult": 0.65}},
				{"level": 2, "title": "Временное укрытие", "desc": "Контейнер 4 сек служит укрытием", "cost": S2, "effects": {"drop_lifetime_mult": 1.3}},
				{"level": 3, "title": "Адреналин подбора", "desc": "5 сек быстрой перезарядки и стойкости", "cost": S3, "effects": {"branch_perk_id": "drop_m60_b3"}}
			]
		}
	],
	"flamethrower_m2a1": [
		{
			"id": "a", "title": "Огненный десант", "role": "Безопасный подбор",
			"visual_style": "огненное кольцо вокруг капсулы",
			"accent_color": Color(1.0, 0.42, 0.12),
			"tiers": [
				{"level": 1, "title": "Защитное кольцо", "desc": "Огонь вокруг капсулы на 6 сек", "cost": S1, "effects": {"burn_on_hit": 1}},
				{"level": 2, "title": "Огнеупорность", "desc": "Владелец получает −65% урона от огня", "cost": S2, "effects": {"armor_mult": 0.85}},
				{"level": 3, "title": "Быстрый сброс", "desc": "Задержка −30%", "cost": S3, "effects": {"delay_mult": 0.7}}
			]
		},
		{
			"id": "b", "title": "Топливный резерв", "role": "Автономность",
			"visual_style": "спаренные баллоны",
			"accent_color": Color(0.95, 0.65, 0.25),
			"tiers": [
				{"level": 1, "title": "Доп. баллоны", "desc": "+60% начального топлива", "cost": S1, "effects": {"object_ammo_mult": 1.6}},
				{"level": 2, "title": "Быстрый КД", "desc": "Перезарядка −30%", "cost": S2, "effects": {"cooldown_mult": 0.7}},
				{"level": 3, "title": "Полная заправка", "desc": "Ящики снабжения дают 100% топлива", "cost": S3, "effects": {"drop_lifetime_mult": 1.35}}
			]
		}
	],
	"m79": [
		{
			"id": "a", "title": "Штурмовой гренадёр", "role": "Мобильность",
			"visual_style": "дымная капсула",
			"accent_color": Color(0.65, 0.82, 0.45),
			"tiers": [
				{"level": 1, "title": "Шоковое прикрытие", "desc": "Разбрасывает 3 дымовые/оглушающие шашки", "cost": S1, "effects": {"smoke_color": Color(0.75, 0.78, 0.72)}},
				{"level": 2, "title": "Быстрая доставка", "desc": "Задержка −35%, КД −25%", "cost": S2, "effects": {"delay_mult": 0.65, "cooldown_mult": 0.75}},
				{"level": 3, "title": "Пополнение гранат", "desc": "Подбор пополняет обычные гранаты", "cost": S3, "effects": {"resupply_bonus": 1}}
			]
		},
		{
			"id": "b", "title": "Тяжёлый боекомплект", "role": "Огневая мощь",
			"visual_style": "усиленный ящик с лентой 40 мм",
			"accent_color": Color(1.0, 0.6, 0.2),
			"tiers": [
				{"level": 1, "title": "+8 гранат", "desc": "Дополнительные гранаты при подборе", "cost": S1, "effects": {"object_ammo_mult": 1.6}},
				{"level": 2, "title": "Усиленная БЧ", "desc": "+20% радиуса взрыва", "cost": S2, "effects": {"blast_radius_mult": 1.2}},
				{"level": 3, "title": "Парный сброс", "desc": "Сбрасывается 2 гранатомёта", "cost": S3, "effects": {"resupply_bonus": 1}}
			]
		}
	],
	"m67": [
		{
			"id": "a", "title": "Ящик отряда", "role": "Командный запас",
			"visual_style": "зелёный открытый ящик с 4 слотами",
			"accent_color": Color(0.45, 0.9, 0.4),
			"tiers": [
				{"level": 1, "title": "Общий запас", "desc": "Пополняет гранаты всему отряду", "cost": S1, "effects": {"resupply_bonus": 2}},
				{"level": 2, "title": "Частая доставка", "desc": "Перезарядка снижена до 75 сек", "cost": S2, "effects": {"cooldown_mult": 0.625}},
				{"level": 3, "title": "Большой радиус", "desc": "+25% радиуса гранат", "cost": S3, "effects": {"blast_radius_mult": 1.25}}
			]
		},
		{
			"id": "b", "title": "Ловушка-сюрприз", "role": "Засада",
			"visual_style": "контейнер с таймером",
			"accent_color": Color(1.0, 0.3, 0.2),
			"tiers": [
				{"level": 1, "title": "Мина-ловушка", "desc": "Пустой контейнер взрывается при подходе зомби", "cost": S1, "effects": {"cluster_explode": 1}},
				{"level": 2, "title": "Быстрый сброс", "desc": "Задержка −40%", "cost": S2, "effects": {"delay_mult": 0.6}},
				{"level": 3, "title": "Осколочный дождь", "desc": "Разбрасывает 3 гранаты при падении", "cost": S3, "effects": {"blast_radius_mult": 1.3}}
			]
		}
	],
	"prc25": [
		{
			"id": "a", "title": "Штабной связист", "role": "Кооп-бафф",
			"visual_style": "зелёная радиоволна вокруг бойца",
			"accent_color": Color(0.3, 0.95, 0.55),
			"tiers": [
				{"level": 1, "title": "Аура связи", "desc": "Союзники рядом получают −25% КД стратагем", "cost": S1, "effects": {"radio_mult": 0.85}},
				{"level": 2, "title": "Приоритет канала", "desc": "Личный бонус КД увеличен до −45%", "cost": S2, "effects": {"radio_mult": 0.82}},
				{"level": 3, "title": "Мгновенный запрос", "desc": "Задержка всех стратагем −25%", "cost": S3, "effects": {"delay_mult": 0.75}}
			]
		},
		{
			"id": "b", "title": "Радиоэлектронная борьба", "role": "Анти-глушилка",
			"visual_style": "усиленная антенна с искрами",
			"accent_color": Color(0.4, 0.8, 1.0),
			"tiers": [
				{"level": 1, "title": "Пробой помех", "desc": "Работает при модификаторе jammer", "cost": S1, "effects": {"branch_perk_id": "prc25_b1"}},
				{"level": 2, "title": "Пеленгатор", "desc": "Подсвечивает спецзомби в 400 px", "cost": S2, "effects": {"reveal_mult": 1.4}},
				{"level": 3, "title": "Фокус под огнём", "desc": "+25% защиты при вводе комбинации", "cost": S3, "effects": {"armor_mult": 0.75}}
			]
		}
	],
	"flak_m69": [
		{
			"id": "a", "title": "Тяжёлый сапёр", "role": "Анти-взрыв и танк",
			"visual_style": "усиленные пластины с воротником",
			"accent_color": Color(0.65, 0.75, 0.6),
			"tiers": [
				{"level": 1, "title": "Усиленные пластины", "desc": "+60% прочности, защита от FF-взрывов", "cost": S1, "effects": {"armor_mult": 0.8, "object_hp_mult": 1.6}},
				{"level": 2, "title": "Полевой ремонт", "desc": "Ящики снабжения чинят 50% брони", "cost": S2, "effects": {"branch_perk_id": "flak_a2"}},
				{"level": 3, "title": "Стойкость", "desc": "Защита от отбрасывания и оглушения", "cost": S3, "effects": {"knockback_mult": 0.2}}
			]
		},
		{
			"id": "b", "title": "Химзащита и адреналин", "role": "Мобильность",
			"visual_style": "противогаз и авто-инъектор на груди",
			"accent_color": Color(0.45, 0.9, 0.45),
			"tiers": [
				{"level": 1, "title": "Фильтр ОЗК", "desc": "−70% урона от кислоты, яда и огня", "cost": S1, "effects": {"branch_perk_id": "flak_b1"}},
				{"level": 2, "title": "Авто-инъектор", "desc": "+30% скорости и +30 HP при потере брони", "cost": S2, "effects": {"move_speed_bonus": 0.1}},
				{"level": 3, "title": "Частая замена", "desc": "Перезарядка стратагемы −30%", "cost": S3, "effects": {"cooldown_mult": 0.7}}
			]
		}
	],
	"jeep_m151": [
		{
			"id": "a", "title": "Таран джунглей", "role": "Прорыв",
			"visual_style": "стальной клин-бампер с шипами",
			"accent_color": Color(0.95, 0.5, 0.2),
			"tiers": [
				{"level": 1, "title": "Шипованный клин", "desc": "Наезд наносит ×2.5 урона без торможения", "cost": S1, "effects": {"damage_mult": 1.5}},
				{"level": 2, "title": "Внедорожные шины", "desc": "Не вязнет в грязи, болотах и реках", "cost": S2, "effects": {"move_speed_bonus": 0.15}},
				{"level": 3, "title": "Усиленный корпус", "desc": "+60% прочности", "cost": S3, "effects": {"object_hp_mult": 1.6}}
			]
		},
		{
			"id": "b", "title": "Мобильный ДОТ", "role": "Огневая поддержка",
			"visual_style": "спаренный M60 с щитком на турели",
			"accent_color": Color(0.65, 0.8, 0.9),
			"tiers": [
				{"level": 1, "title": "Спаренный M60", "desc": "+50% патронов, +25% урона, пробитие +1", "cost": S1, "effects": {"object_ammo_mult": 1.5, "damage_mult": 1.25, "penetration_bonus": 1}},
				{"level": 2, "title": "Щиток стрелка", "desc": "−50% урона по стрелку", "cost": S2, "effects": {"armor_mult": 0.8}},
				{"level": 3, "title": "Второй экипаж", "desc": "+1 вызов джипа за операцию", "cost": S3, "effects": {"extra_uses": 1}}
			]
		}
	],
	"furry_mech": [
		{
			"id": "a", "title": "Штурмовой хищник", "role": "Ближний бой и таран",
			"visual_style": "усиленные титановые когти, оранжевая боевая раскраска",
			"accent_color": Color(1.0, 0.55, 0.1),
			"tiers": [
				{"level": 1, "title": "Тяжёлый шаг", "desc": "Давит обычных зомби без потери скорости", "cost": S1, "effects": {"branch_perk_id": "mech_a1"}},
				{"level": 2, "title": "Реактивная броня", "desc": "Круговой взрыв при сильном ударе", "cost": S2, "effects": {"cluster_explode": 1}},
				{"level": 3, "title": "Форсаж", "desc": "+20% скорости и +40% прочности", "cost": S3, "effects": {"move_speed_bonus": 0.2, "object_hp_mult": 1.4}}
			]
		},
		{
			"id": "b", "title": "Осадный арсенал", "role": "Дальний бой + Катапульта",
			"visual_style": "расширенные боеукладки, аварийный маяк",
			"accent_color": Color(0.45, 0.85, 1.0),
			"tiers": [
				{"level": 1, "title": "Боеукладка", "desc": "+50% боезапаса всех систем меха", "cost": S1, "effects": {"object_ammo_mult": 1.5}},
				{"level": 2, "title": "Усиленные стволы", "desc": "Пробитие +1 и повышенная точность", "cost": S2, "effects": {"penetration_bonus": 1, "spread_mult": 0.8}},
				{"level": 3, "title": "Катапульта + Автоподрыв", "desc": "Спасает пилота и взрывает корпус", "cost": S3, "effects": {"cluster_explode": 1, "branch_perk_id": "mech_b3"}}
			]
		}
	]
}

static func get_weapon_branches(weapon_id: String) -> Array:
	return WEAPON_BRANCHES.get(weapon_id, [])

static func get_stratagem_branches(stratagem_id: String) -> Array:
	return STRATAGEM_BRANCHES.get(stratagem_id, [])
