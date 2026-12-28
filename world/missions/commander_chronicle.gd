extends RefCounted
## Canonical excerpts from BLACK_LOTUS_LORE.md, section 1.
## IDs are date-ordered; each mission recovers three distinct records.
const ENTRIES:=[
	["ДИРЕКТИВА-68","14 марта","Учреждена группа «Чёрный Лотос»."],
	["ИНЦИДЕНТ ДЕЛЬТА-9","29 марта","В болотах разбился C-123K с составом «Пурпурный-IX»."],
	["ХЬЮИ-РЕЗЕРВ","11 апреля","Введена ротация групп под повторяющимися позывными."],
	["ДИРЕКТИВА «ОМЕГА»","3 мая","Лаборатория-4 требует вернуть записи и образцы."],
	["ПРОЕКТ «РЫСЬ»","19 мая","Экзокостюм передан на полевые испытания."],
	["РАДИОАРХИВ","2 июня","Впервые зафиксирована речь из глубины болот."]
]

static func records(seed_value:int,station_index:int)->Array:
	# Separate RNG: never perturb world generation or task timing.
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("%d:%d:chronicle"%[seed_value,station_index])
	var pool:Array=[0,1,2,3,4,5]
	var result:Array=[]
	for i in 3:result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return result

static func chronological(raw:Array)->Array:
	if raw.size()!=3:return []
	var ordered:Array=[]
	for value in raw:
		if not value is int or value<0 or value>=ENTRIES.size() or value in ordered:return []
		ordered.append(value)
	ordered.sort()
	return ordered
