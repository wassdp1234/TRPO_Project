extends Node
## Статическая база контента: персонажи, локации, враги, боссы, предметы.
## Все числа намеренно вынесены сюда, чтобы прототип было легко балансировать.

const RARITY_NAMES := ["Обычный", "Редкий", "Эпический", "Легендарный"]
const RARITY_COLORS := [Color(0.74, 0.74, 0.78), Color(0.35, 0.72, 1.0), Color(0.95, 0.62, 0.25), Color(1.0, 0.36, 0.42)]
const RARITY_MULT := [1.0, 1.8, 3.0, 4.6]
const RARITY_WEIGHTS := [0.62, 0.27, 0.09, 0.02]
const RARITY_PRICE := [30, 55, 90, 150]
const RARITY_SELL := [12, 25, 45, 80]
const REROLL_COST := 10

## Договор сложности (в духе Pact of Punishment из Hades): 0–5 уровней.
const ASCENSION_MAX := 5
const ASCENSION_INFO := [
	{"name": "Спокойный путь", "desc": "Без дополнительных условий."},
	{"name": "Крепкие враги", "desc": "Враги крепче на 12%."},
	{"name": "Ярость врагов", "desc": "Враги бьют больнее на 12%."},
	{"name": "Элитная охота", "desc": "Элитные враги встречаются чаще, враги быстрее на 10%."},
	{"name": "Дорогая лавка", "desc": "Цены в лавке выше на 25%, обновление дороже."},
	{"name": "Ярость Хранителя", "desc": "Хранитель начинает во второй фазе, но пепла и золота больше."},
]

## Формы прилагательного по роду предмета: m — мужской, f — женский,
## n — средний, p — множественное число.
const RARITY_FORMS := {
	"m": ["Обычный", "Редкий", "Эпический", "Легендарный"],
	"f": ["Обычная", "Редкая", "Эпическая", "Легендарная"],
	"n": ["Обычное", "Редкое", "Эпическое", "Легендарное"],
	"p": ["Обычные", "Редкие", "Эпические", "Легендарные"],
}

const STAT_NAMES := {
	"damage": "урона",
	"damage_pct": "урона",
	"max_hp": "макс. HP",
	"speed_pct": "скорости",
	"attack_speed_pct": "скорости атаки",
	"crit": "крита",
	"lifesteal": "вампиризма",
	"magnet": "радиуса подбора",
	"xp_pct": "опыта",
	"gold_pct": "золота",
	"armor": "брони",
	"loot_bonus": "шанса лута",
	"multishot": "снарядов",
	"pierce": "пробития",
	"dash_haste_pct": "скорости рывка",
	"regen": "HP/с",
	"melee_radius_pct": "радиуса удара",
	"melee_damage_pct": "урона в ближнем бою",
}

## ---------------------------------------------------------------------------
## ПЕРСОНАЖИ
## ---------------------------------------------------------------------------
const CHARACTERS := {
	"knight": {
		"id": "knight",
		"name": "АЛЫЙ РЫЦАРЬ",
		"role": "Ближний бой · рассекающий взмах",
		"story": "Рыцарь древнего вампирского двора, чья кровь связана с алым клинком.",
		"desc": "Широкий взмах клинком в сторону прицела. Каждый третий удар — круговая казнь вокруг героя. Урон выше, но нужно подходить вплотную.",
		"passive": "Каждый третий взмах бьёт по кругу. Попадание даёт 1 с на блок 40% следующего удара. +15% урона, +45 HP.",
		"sprite": "res://art/vampire_knight.svg",
		"color": Color(0.9, 0.66, 0.35),
		"mods": {
			"max_hp": 45.0,
			"damage_pct": 15.0,
			"speed_pct": -10.0,
			"attack_speed_pct": -5.0,
		},
		"weapon": {
			"name": "Кровавый клинок",
			"attack_kind": "slash",
			"melee": true,
			"damage": 1.55,
			"cooldown": 0.62,
			"melee_radius": 138.0,
			"arc_deg": 132.0,
			"combo_every": 3,
			"combo_mult": 1.25,
			"color": Color(1.0, 0.82, 0.5),
			"sfx_pitch": 0.75,
		},
		"skill": {
			"name": "Алая волна", "kind": "quake", "cooldown": 9.0,
			"radius": 230.0, "damage": 3.6, "color": Color(1.0, 0.68, 0.35),
		},
	},
	"ranger": {
		"id": "ranger",
		"name": "НОЧНОЙ ОХОТНИК",
		"role": "Дальний бой · веер стрел",
		"story": "Охотник, который слышит биение сердец за сотню шагов и стреляет при свете луны.",
		"desc": "Стреляет веером из трёх стрел в сторону прицела. Каждый четвёртый залп — усиленный: пять стрел с повышенным пробитием. Живёт меньше остальных.",
		"passive": "Зоркий глаз: залп из 3 стрел, каждый 4-й — 5 стрел с пробитием. +30% скорости атаки, +5% крита.",
		"sprite": "res://art/vampire_ranger.svg",
		"color": Color(0.45, 0.85, 0.55),
		"mods": {
			"max_hp": -15.0,
			"speed_pct": 10.0,
			"attack_speed_pct": 30.0,
			"crit": 0.05,
		},
		"weapon": {
			"name": "Лунный лук",
			"attack_kind": "volley",
			"texture": "arrow",
			"damage": 0.55,
			"cooldown": 0.44,
			"shots": 3,
			"spread": 0.2,
			"salvo_every": 4,
			"salvo_shots": 5,
			"salvo_pierce": 2,
			"speed": 860.0,
			"range": 640.0,
			"radius": 7.0,
			"pierce": 1,
			"color": Color(0.72, 1.0, 0.7),
			"sfx_pitch": 1.25,
		},
		"skill": {
			"name": "Лунный град", "kind": "rain", "cooldown": 9.0,
			"arrows": 12, "damage": 1.15, "speed": 760.0, "color": Color(0.72, 1.0, 0.7),
		},
	},
	"scavenger": {
		"id": "scavenger",
		"name": "ТЕНЕВОЙ УБИЙЦА",
		"role": "Грабит караваны",
		"story": "Хищник ночных дорог: бесшумный клинок, добыча и караваны смертных.",
		"desc": "Не подбирает найденные предметы, не покупает в лавке и не выбивает лут из обычных врагов. Зато через пустошь идут караваны с товаром, а его нож рикошетит между врагами.",
		"passive": "Ночной хищник: нож рикошетит до 3 врагов подряд. Уничтожайте караваны и забирайте их груз. Лавка, клады и дроп с врагов недоступны.",
		"sprite": "res://art/vampire_scavenger.svg",
		"color": Color(0.75, 0.55, 1.0),
		"mods": {
			"speed_pct": 12.0,
			"damage_pct": -10.0,
			"gold_pct": 20.0,
		},
		"weapon": {
			"name": "Гравированный кинжал",
			"attack_kind": "ricochet",
			"texture": "knife",
			"damage": 0.9,
			"cooldown": 0.44,
			"speed": 660.0,
			"range": 520.0,
			"radius": 9.0,
			"pierce": 0,
			"bounces": 3,
			"bounce_range": 280.0,
			"bounce_mult": 0.85,
			"color": Color(0.85, 0.7, 1.0),
			"sfx_pitch": 1.45,
		},
		"skill": {
			"name": "Теневой вихрь", "kind": "knives", "cooldown": 9.0,
			"count": 8, "damage": 0.95, "bounces": 2, "color": Color(0.85, 0.7, 1.0),
		},
	},
	"ascetic": {
		"id": "ascetic",
		"name": "КРОВАВЫЙ МАГ",
		"role": "Дальний бой · взрыв искры",
		"story": "Гемомант, превративший собственную кровь в источник запретной магии.",
		"desc": "Не может использовать предметы: ни найденные, ни купленные, ни выбитые. Получает на 50% больше опыта и на 50% более сильные улучшения. Искра взрывается по площади.",
		"passive": "Гемомантия: сгусток крови взрывается по площади, +50% опыта, +50% к силе улучшений. Предметы обращаются в опыт.",
		"sprite": "res://art/vampire_ascetic.svg",
		"color": Color(0.95, 0.9, 0.65),
		"mods": {
			"xp_pct": 50.0,
			"damage_pct": -5.0,
			"upgrade_mult": 1.5,
		},
		"weapon": {
			"name": "Сгусток крови",
			"attack_kind": "orb",
			"texture": "orb",
			"damage": 1.15,
			"cooldown": 0.5,
			"speed": 500.0,
			"range": 560.0,
			"radius": 12.0,
			"pierce": 0,
			"splash_radius": 82.0,
			"splash_mult": 0.6,
			"color": Color(1.0, 0.92, 0.6),
			"sfx_pitch": 1.0,
		},
		"skill": {
			"name": "Кровавая нова", "kind": "nova", "cooldown": 10.0,
			"radius": 280.0, "damage": 3.2, "heal": 8.0, "color": Color(1.0, 0.92, 0.6),
		},
	},
	"bellringer": {
		"id": "bellringer",
		"name": "ХРАНИТЕЛЬ СКЛЕПА",
		"role": "Средний бой · цепной звон",
		"story": "Вампир, пробуждающий эхо усопших звоном древнего колокола.",
		"desc": "Бьёт погребальным звоном: снаряд взрывается и перескакивает на соседа. Каждый третий удар — погребальный набат по кругу. Живёт меньше остальных, но сам восстанавливает здоровье.",
		"passive": "Погребальный звон: разряд взрывается и цепляет +1 врага, каждый 3-й удар — кольцо из 8 разрядов с усиленным ударом по прицелу. +0.4 HP/с.",
		"sprite": "res://art/vampire_bellringer.svg",
		"color": Color(0.62, 0.82, 1.0),
		"mods": {
			"max_hp": -15.0,
			"damage_pct": 5.0,
			"regen": 0.4,
			"magnet": 20.0,
		},
		"weapon": {
			"name": "Погребальный колокол",
			"attack_kind": "bell",
			"texture": "bolt",
			"damage": 0.78,
			"cooldown": 0.54,
			"speed": 560.0,
			"range": 560.0,
			"radius": 11.0,
			"pierce": 0,
			"splash_radius": 72.0,
			"splash_mult": 0.6,
			"chain": 1,
			"ring_every": 3,
			"ring_shots": 8,
			"ring_damage_mult": 0.62,
			"color": Color(0.68, 0.86, 1.0),
			"sfx_pitch": 1.1,
		},
		"skill": {
			"name": "Погребальный набат", "kind": "bell", "cooldown": 11.0,
			"radius": 250.0, "damage": 2.7, "chain": 4, "heal": 8.0, "color": Color(0.68, 0.86, 1.0),
		},
	},
}

const CHARACTER_ORDER := ["knight", "ranger", "scavenger", "ascetic", "bellringer"]

## ---------------------------------------------------------------------------
## БЛАГОСЛОВЕНИЯ ОБЕЛИСКОВ И ДУО-СИНЕРГИИ (в духе Hades)
## ---------------------------------------------------------------------------
const BLESSING_RARITY_NAMES := ["Обычное", "Редкое", "Эпическое"]
const BLESSING_ORDER := ["war", "swift", "vigor", "blood", "focus"]
const BLESSINGS := {
	"war": {"name": "Война", "stat": "damage_pct", "values": [8.0, 13.0, 20.0], "color": Color(1.0, 0.55, 0.35)},
	"swift": {"name": "Ветер", "stat": "speed_pct", "values": [6.0, 10.0, 15.0], "color": Color(0.5, 0.9, 1.0)},
	"vigor": {"name": "Стойкость", "stat": "max_hp", "values": [14.0, 24.0, 36.0], "color": Color(0.55, 0.95, 0.6)},
	"blood": {"name": "Кровь", "stat": "lifesteal", "values": [0.8, 1.3, 2.0], "color": Color(0.95, 0.3, 0.4)},
	"focus": {"name": "Точность", "stat": "crit", "values": [0.035, 0.055, 0.085], "color": Color(1.0, 0.85, 0.4)},
}
const DUOS := {
	"war+swift": {"name": "Натиск", "stats": {"damage_pct": 10.0, "dash_haste_pct": 20.0}, "desc": "+10% урона, +20% скорости рывка"},
	"war+vigor": {"name": "Стена", "stats": {"armor": 2.0, "damage_pct": 8.0}, "desc": "+2 брони, +8% урона"},
	"war+blood": {"name": "Кровавый пир", "stats": {"lifesteal": 1.2, "damage_pct": 6.0}, "desc": "+1.2 вампиризма, +6% урона"},
	"war+focus": {"name": "Казнь", "stats": {"crit": 0.05, "damage_pct": 8.0}, "desc": "+5% крита, +8% урона"},
	"swift+vigor": {"name": "Ветер в спину", "stats": {"speed_pct": 8.0, "regen": 0.5}, "desc": "+8% скорости, +0.5 HP/с"},
	"swift+blood": {"name": "Жажда", "stats": {"lifesteal": 0.8, "speed_pct": 8.0}, "desc": "+0.8 вампиризма, +8% скорости"},
	"swift+focus": {"name": "Тень", "stats": {"crit": 0.05, "speed_pct": 8.0}, "desc": "+5% крита, +8% скорости"},
	"vigor+blood": {"name": "Стойкость крови", "stats": {"lifesteal": 1.2, "max_hp": 20.0}, "desc": "+1.2 вампиризма, +20 макс. HP"},
	"vigor+focus": {"name": "Оплот", "stats": {"armor": 2.0, "max_hp": 15.0}, "desc": "+2 брони, +15 макс. HP"},
	"blood+focus": {"name": "Ассасин", "stats": {"crit": 0.04, "lifesteal": 0.8}, "desc": "+4% крита, +0.8 вампиризма"},
}

## ---------------------------------------------------------------------------
## СЕТ-БОНУСЫ ПРЕДМЕТОВ (3 предмета одной темы включают эффект сета)
## ---------------------------------------------------------------------------
const SET_ORDER := ["blood", "hunt", "wind", "luck", "fortitude"]
const SETS := {
	"blood": {
		"name": "Кровавый пир", "items": ["fang", "amulet", "fang2"],
		"stats": {"lifesteal": 2.0, "damage_pct": 10.0}, "desc": "+2 вампиризма, +10% урона",
		"color": Color(0.95, 0.3, 0.4),
	},
	"hunt": {
		"name": "Тропа охоты", "items": ["eye", "glove", "prism"],
		"stats": {"crit": 0.10, "crit_mult": 0.3}, "desc": "+10% крита, +0.3 к множителю крита",
		"color": Color(1.0, 0.82, 0.36),
	},
	"wind": {
		"name": "Дыхание ветра", "items": ["feather", "boots", "magnet"],
		"stats": {"speed_pct": 10.0, "dash_haste_pct": 25.0, "magnet": 40.0},
		"desc": "+10% скорости, +25% скорости рывка, +40 радиуса подбора",
		"color": Color(0.45, 0.88, 1.0),
	},
	"luck": {
		"name": "Улыбка судьбы", "items": ["idol", "crystal", "charm"],
		"stats": {"gold_pct": 20.0, "xp_pct": 15.0, "loot_bonus": 0.08},
		"desc": "+20% золота, +15% опыта, +8% шанса лута",
		"color": Color(0.72, 0.9, 0.45),
	},
	"fortitude": {
		"name": "Нерушимая стена", "items": ["shell", "heart", "charm"],
		"stats": {"max_hp": 25.0, "armor": 2.0, "regen": 0.6},
		"desc": "+25 макс. HP, +2 брони, +0.6 HP/с",
		"color": Color(0.66, 0.76, 0.92),
	},
}

## ---------------------------------------------------------------------------
## ЭВОЛЮЦИИ ПРИЁМОВ (2 легендарных + побеждённый Стражник врат; Аскету — 3 дара)
## ---------------------------------------------------------------------------
const EVOLUTIONS := {
	"knight": {
		"name": "Клинок-вихрь",
		"desc": "Взмахи шире на 20%, и каждый удар выпускает огненную волну, пробивающую врагов.",
		"color": Color(1.0, 0.56, 0.26),
	},
	"ranger": {
		"name": "Буря стрел",
		"desc": "Каждый залп — на 2 стрелы больше; усиленный залп звучит вдвое чаще и пробивает сильнее.",
		"color": Color(0.62, 1.0, 0.68),
	},
	"scavenger": {
		"name": "Бумеранг",
		"desc": "Нож рикошетит на 2 цели дальше, пробивает 1 врага и почти не теряет урон при отскоке.",
		"color": Color(0.84, 0.68, 1.0),
	},
	"ascetic": {
		"name": "Цепная молния",
		"desc": "Взрыв искры шире и сильнее, а после детонации разряд перескакивает на 2 соседних врагов.",
		"color": Color(1.0, 0.92, 0.58),
	},
	"bellringer": {
		"name": "Погребальный набат",
		"desc": "Кольцо звона звучит каждый 2-й удар, взрыв шире, а разряд цепляет на 2 врага больше.",
		"color": Color(0.66, 0.86, 1.0),
	},
}

## ---------------------------------------------------------------------------
## ПОГОДНЫЕ МОДИФИКАТОРЫ ЛОКАЦИИ
## ---------------------------------------------------------------------------
const WEATHER_ORDER := ["blood_moon", "fog", "rust_rain", "keeper_echo", "hunter_mark"]
const WEATHERS := {
	"blood_moon": {
		"name": "Кровавая луна", "short": "враги лечатся от урона, нанесённого герою",
		"desc": "Багровая луна: враги рядом восстанавливают 35% урона, который герой получает. Свет и туман краснеют.",
		"color": Color(0.96, 0.3, 0.34), "tint": Color(1.0, 0.7, 0.7), "fog": 1.15, "tint_fog": Color(0.95, 0.35, 0.38),
	},
	"fog": {
		"name": "Пепельный туман", "short": "плотный туман и +1 враг в каждом отряде",
		"desc": "Густой туман скрадывает свет и обзор, а каждый отряд на маршруте становится больше на одного врага.",
		"color": Color(0.72, 0.78, 0.88), "tint": Color(0.66, 0.7, 0.8), "fog": 2.2, "tint_fog": Color(0.72, 0.76, 0.84),
	},
	"rust_rain": {
		"name": "Ржавый дождь", "short": "больше бочек и ящиков, взрывы на 30% мощнее",
		"desc": "На маршруте больше ящиков и взрывных бочек, а взрывы бочек на 30% шире и сильнее (опаснее и для героя).",
		"color": Color(0.95, 0.62, 0.3), "tint": Color(0.8, 0.68, 0.64), "fog": 1.25, "tint_fog": Color(0.72, 0.55, 0.42),
	},
	"keeper_echo": {
		"name": "Эхо Хранителя", "short": "Хранитель повторяет каждую атаку подряд",
		"desc": "Хранитель локации каждую атаку повторяет дважды: сначала удар, затем его эхо с короткой паузой.",
		"color": Color(0.78, 0.55, 1.0), "tint": Color(0.78, 0.7, 0.92), "fog": 1.1, "tint_fog": Color(0.55, 0.42, 0.78),
	},
	"hunter_mark": {
		"name": "Метка охотника", "short": "элитный Клятвоносец-охотник идёт по следу",
		"desc": "Через несколько секунд после выхода элитный Клятвоносец-охотник начинает преследование. За его голову — щедрая награда.",
		"color": Color(1.0, 0.46, 0.3), "tint": Color(0.88, 0.72, 0.7), "fog": 1.1, "tint_fog": Color(0.66, 0.4, 0.36),
	},
}

## ---------------------------------------------------------------------------
## КОНТРАКТЫ ЛОКАЦИИ (необязательные цели с наградой золотом и пеплом)
## ---------------------------------------------------------------------------
const CONTRACT_ORDER := ["clean_start", "destroyer", "no_shop", "swift", "altar"]
const CONTRACTS := {
	"clean_start": {
		"name": "Невредимый", "short": "не получить урона в первые 45 секунд",
		"desc": "Первые 45 секунд после выхода нельзя получать урон. Награда выдаётся сразу по истечении срока.",
		"gold": 35, "ash": 4, "seconds": 45.0, "color": Color(0.6, 0.95, 0.65),
	},
	"destroyer": {
		"name": "Разрушитель", "short": "разбить все ящики и бочки на маршруте",
		"desc": "Разбейте все ящики и взрывные бочки до входа на арену Хранителя.",
		"gold": 45, "ash": 6, "color": Color(0.96, 0.68, 0.34),
	},
	"no_shop": {
		"name": "Аскеза", "short": "не покупать предметы в лавке до победы",
		"desc": "Не покупайте предметы в лавке (обновлять ассортимент можно) и победите Хранителя локации.",
		"gold": 50, "ash": 5, "color": Color(0.76, 0.66, 1.0),
	},
	"swift": {
		"name": "Скороход", "short": "победить Хранителя быстрее 4:30",
		"desc": "Победите Хранителя локации, уложившись в 4 минуты 30 секунд с момента выхода.",
		"gold": 40, "ash": 5, "seconds": 270.0, "color": Color(0.55, 0.85, 1.0),
	},
	"altar": {
		"name": "Жажда риска", "short": "зачистить алтарь риска",
		"desc": "Активируйте алтарь риска (20 золота) и зачистите его волну до входа на арену Хранителя.",
		"gold": 40, "ash": 7, "color": Color(1.0, 0.42, 0.48),
	},
}

## ---------------------------------------------------------------------------
## СТАРТОВЫЕ РЕЛИКВИИ ЛОКАЦИИ (выбор 1 из 3 на экране пути, Hades-стиль)
## ---------------------------------------------------------------------------
const RELIC_ORDER := ["oath_blade", "ash_cloak", "tailwind_feather", "hunter_eye", "blood_chalice", "gilded_coin"]
const RELICS := {
	"oath_blade": {"name": "Клинок клятвы", "desc": "+15% урона", "stats": {"damage_pct": 15.0}, "color": Color(1.0, 0.56, 0.36)},
	"ash_cloak": {"name": "Пепельный плащ", "desc": "+20 HP, +1 броня", "stats": {"max_hp": 20.0, "armor": 1.0}, "color": Color(0.72, 0.78, 0.88)},
	"tailwind_feather": {"name": "Попутный ветер", "desc": "+10% скорости, +20% рывка", "stats": {"speed_pct": 10.0, "dash_haste_pct": 20.0}, "color": Color(0.45, 0.88, 1.0)},
	"hunter_eye": {"name": "Глаз охотника", "desc": "+8% крита, +30 подбора", "stats": {"crit": 0.08, "magnet": 30.0}, "color": Color(1.0, 0.84, 0.36)},
	"blood_chalice": {"name": "Кровавая чаша", "desc": "+1.5 вампиризма, +6% урона", "stats": {"lifesteal": 1.5, "damage_pct": 6.0}, "color": Color(0.95, 0.3, 0.4)},
	"gilded_coin": {"name": "Позолоченная монета", "desc": "+25% золота, +15% опыта", "stats": {"gold_pct": 25.0, "xp_pct": 15.0}, "color": Color(0.95, 0.8, 0.3)},
	# Открываются за пепел в «Наследии пепла» (в ежедневном и недельном режимах недоступны).
	"ember": {"name": "Тлеющая искра", "desc": "+25% опыта, +30 подбора", "stats": {"xp_pct": 25.0, "magnet": 30.0}, "color": Color(1.0, 0.62, 0.28)},
	"aegis": {"name": "Каменный панцирь", "desc": "+30 HP, +2 броня", "stats": {"max_hp": 30.0, "armor": 2.0}, "color": Color(0.7, 0.78, 0.9)},
	"fury": {"name": "Ярость берсерка", "desc": "+18% урона, +12% скорости атаки", "stats": {"damage_pct": 18.0, "attack_speed_pct": 12.0}, "color": Color(1.0, 0.42, 0.32)},
	"fate": {"name": "Кости судьбы", "desc": "+30% золота, +8% крита", "stats": {"gold_pct": 30.0, "crit": 0.08}, "color": Color(0.92, 0.85, 0.42)},
}
const RELIC_UNLOCK_ORDER := ["ember", "aegis", "fury", "fate"]

## ---------------------------------------------------------------------------
## СОБЫТИЯ-ВЫБОРЫ НА МАРШРУТЕ (Slay the Spire-стиль)
## ---------------------------------------------------------------------------
const EVENT_ORDER := ["wounded_traveler", "cursed_idol", "forgotten_warehouse", "bonfire_ruins"]
const EVENTS := {
	"wounded_traveler": {
		"name": "РАНЕНЫЙ ПУТНИК",
		"subtitle": "У обочины сидит израненный путник. Он просит помощи, а в обмен обещает рассказать, где спрятан тайник.",
		"color": Color(0.86, 0.72, 0.52),
		"options": [
			{
				"title": "Перевязать раны", "subtitle": "−12 HP", "action": "traveler_help",
				"desc": "Потратить немного здоровья, чтобы помочь путнику. В благодарность он отдаст редкий предмет и укажет тайник с золотом.",
				"color": Color(0.55, 0.95, 0.6),
			},
			{
				"title": "Обыскать повозку", "subtitle": "Риск: 45% — засада", "action": "traveler_search",
				"desc": "Обыскать его повозку. Скорее всего там припасы и золото, но может оказаться, что путник — приманка, и из кустов выйдет элитный отряд.",
				"color": Color(0.95, 0.62, 0.3),
			},
			{
				"title": "Пройти мимо", "subtitle": "Без последствий", "action": "traveler_ignore",
				"desc": "Не вмешиваться. Дорога длинная, и в Пустоши каждый выживает сам.",
				"color": Color(0.62, 0.6, 0.66),
			},
		],
	},
	"cursed_idol": {
		"name": "ПРОКЛЯТЫЙ ИДОЛ",
		"subtitle": "Идол из тёмного камня шепчет: сила — за кровь. Его стражи ещё не проснулись.",
		"color": Color(0.86, 0.38, 0.86),
		"options": [
			{
				"title": "Принять силу", "subtitle": "+20% урона, −15 макс. HP до конца локации", "action": "idol_power",
				"desc": "Коснуться идола и принять его шёпот. Тёмная сила усилит удары, но выпьет часть жизненных сил.",
				"color": Color(0.95, 0.36, 0.48),
			},
			{
				"title": "Разбить идола", "subtitle": "Бой с элитой", "action": "idol_smash",
				"desc": "Разбить идола и перебить его стражей: элитный отряд и Клятвоносец. За победу — золото, предмет и лечение.",
				"color": Color(0.95, 0.62, 0.3),
			},
			{
				"title": "Уйти", "subtitle": "Без последствий", "action": "idol_leave",
				"desc": "Не трогать идола. Пусть шепчет в пустоту.",
				"color": Color(0.62, 0.6, 0.66),
			},
		],
	},
	"forgotten_warehouse": {
		"name": "ЗАБЫТЫЙ СКЛАД",
		"subtitle": "Старый склад у дороги. Половина ящиков цела, но внутри что-то шевелится.",
		"color": Color(0.9, 0.68, 0.36),
		"options": [
			{
				"title": "Открыть осторожно", "subtitle": "Золото, лечение и опыт", "action": "warehouse_careful",
				"desc": "Осмотреть целые ящики и забрать то, что лежит сверху: горсть золота, лечебные припасы и немного опыта.",
				"color": Color(0.55, 0.88, 0.6),
			},
			{
				"title": "Взломать силой", "subtitle": "Засада и богатая добыча", "action": "warehouse_force",
				"desc": "Взломать запертый погреб. Проснутся 4 врага с элитным лидером; за победу — золото, редкий предмет, лечение и опыт.",
				"color": Color(0.95, 0.62, 0.3),
			},
			{
				"title": "Уйти", "subtitle": "Без последствий", "action": "warehouse_leave",
				"desc": "Не рисковать и пройти мимо.",
				"color": Color(0.62, 0.6, 0.66),
			},
		],
	},
	"bonfire_ruins": {
		"name": "КОСТРОВИЩЕ",
		"subtitle": "На пепелище ещё тлеют угли. Здесь можно согреться или попросить знамение.",
		"color": Color(1.0, 0.62, 0.3),
		"options": [
			{
				"title": "Согреться", "subtitle": "+30% HP и +20 макс. HP до конца локации", "action": "bonfire_warm",
				"desc": "Посидеть у углей, перевязать раны и набраться сил перед дорогой.",
				"color": Color(0.55, 0.95, 0.6),
			},
			{
				"title": "Бросить подношение", "subtitle": "−25 золота → редкий дар", "action": "bonfire_offer",
				"desc": "Оставить 25 золота и получить случайный редкий дар обелиска (тема выбирается случайно; складывается в дуо).",
				"color": Color(0.78, 0.62, 1.0),
			},
			{
				"title": "Уйти", "subtitle": "Без последствий", "action": "bonfire_leave",
				"desc": "Не задерживаться у костра.",
				"color": Color(0.62, 0.6, 0.66),
			},
		],
	},
}

## ---------------------------------------------------------------------------
## ЭЛИТНЫЕ МОДИФИКАТОРЫ ВРАГОВ И СТРАЖНИК ВРАТ
## ---------------------------------------------------------------------------
const ELITE_MOD_ORDER := ["shield", "venom", "necro", "volatile"]
const ELITE_MODS := {
	"shield": {"name": "Щитоносец", "hp_mult": 2.0, "damage_mult": 1.0, "tint": Color(0.72, 0.86, 1.0)},
	"venom": {"name": "Ядовитый", "hp_mult": 1.35, "damage_mult": 1.45, "tint": Color(0.65, 1.0, 0.55)},
	"necro": {"name": "Некромант", "hp_mult": 1.4, "damage_mult": 1.1, "tint": Color(0.85, 0.65, 1.0)},
	"volatile": {"name": "Нестабильный", "hp_mult": 1.3, "damage_mult": 1.15, "tint": Color(1.0, 0.7, 0.45)},
}
const GATEKEEPER := {
	"type": "gatekeeper", "name": "Стражник врат",
	"sprite": "res://art/enemy_elite.svg",
	"hp": 520.0, "speed": 66.0, "damage": 18.0, "xp": 70.0, "gold": 30,
	"radius": 30.0, "scale": 1.85, "ranged": false, "elite": true, "gatekeeper": true,
	"dash_every": 4.2, "dash_range": 460.0, "dash_speed_mult": 3.4,
	"slam_every": 2.9, "slam_radius": 148.0, "slam_damage": 22.0,
	"tint": Color(1.0, 0.82, 0.7), "color": Color(1.0, 0.7, 0.42),
	"desc": "Мини-босс кладбища: рывок-таран с телеграфом-дорожкой и площадной слэм. Пока он жив, врата закрыты.",
}

## Уникальные мини-боссы врат для остальных локаций (первая — GATEKEEPER).
const MINIBOSSES := {
	"rust_mines": {
		"type": "gatekeeper", "name": "Мастер шестерён",
		"sprite": "res://art/miniboss_gear.svg",
		"hp": 560.0, "speed": 56.0, "damage": 17.0, "xp": 76.0, "gold": 32,
		"radius": 30.0, "scale": 1.85, "ranged": true, "elite": true, "gatekeeper": true,
		"keep_distance": 250.0, "mortar": true, "mortar_every": 2.3, "mortar_radius": 86.0,
		"mortar_damage": 17.0, "mortar_range": 580.0,
		"dash_every": 4.8, "dash_range": 430.0, "dash_speed_mult": 3.2,
		"tint": Color(0.74, 0.95, 1.0), "color": Color(0.42, 0.9, 0.95),
		"desc": "Мини-босс Ржавых шахт: держит дистанцию, забрасывает героя минами с вращающимся прицелом-крестом, а при сближении идёт на таран.",
	},
	"vow_waste": {
		"type": "gatekeeper", "name": "Палач обетов",
		"sprite": "res://art/miniboss_executioner.svg",
		"hp": 620.0, "speed": 62.0, "damage": 20.0, "xp": 82.0, "gold": 34,
		"radius": 27.0, "scale": 1.75, "ranged": false, "elite": true, "gatekeeper": true,
		"slam_every": 3.6, "slam_radius": 132.0, "slam_damage": 22.0,
		"hybrid_every": 2.9, "hybrid_count": 3, "fan_spread": 0.24,
		"shot_damage": 12.0, "shot_speed": 265.0, "shot_color": Color(0.86, 0.66, 1.0),
		"tint": Color(0.9, 0.76, 1.0), "color": Color(0.82, 0.56, 1.0),
		"desc": "Мини-босс Пустоши Обетов: площадной удар вблизи и веер из трёх энергетических клинков на дистанции.",
	},
	"oath_tower": {
		"type": "gatekeeper", "name": "Хранитель порога",
		"sprite": "res://art/miniboss_warden.svg",
		"hp": 620.0, "speed": 58.0, "damage": 18.0, "xp": 90.0, "gold": 38,
		"radius": 31.0, "scale": 1.9, "ranged": false, "elite": true, "gatekeeper": true,
		"burst_every": 3.4, "burst_count": 8, "burst_damage": 10.0, "burst_speed": 205.0,
		"burst_color": Color(1.0, 0.76, 0.4),
		"dash_every": 4.8, "dash_range": 440.0, "dash_speed_mult": 3.3,
		"slam_every": 5.0, "slam_radius": 120.0, "slam_damage": 18.0,
		"tint": Color(1.0, 0.88, 0.66), "color": Color(1.0, 0.74, 0.36),
		"desc": "Мини-босс Башни Обета: кольцевые залпы из восьми снарядов с рунной печатью, таран и тяжёлый слэм у самого порога.",
	},
}

## ---------------------------------------------------------------------------
## ПРЕДМЕТЫ
## ---------------------------------------------------------------------------
const ITEMS := {
	"fang": {
		"id": "fang", "name": "Клык", "gender": "m", "stats": {"damage": 3.0},
		"color": Color(1.0, 0.35, 0.3),
		"legendary": {"name": "Кровопийца", "desc": "Атаки заставляют кровоточить: +6 урона/с в течение 3 с."},
	},
	"heart": {
		"id": "heart", "name": "Сердце голема", "gender": "n", "stats": {"max_hp": 16.0},
		"color": Color(0.95, 0.3, 0.42),
		"legendary": {"name": "Второе сердце", "desc": "Раз в локацию смертельный удар оставляет 50% HP и даёт 1.5 с неуязвимости."},
	},
	"feather": {
		"id": "feather", "name": "Перо ветра", "gender": "n", "stats": {"speed_pct": 6.0},
		"color": Color(0.55, 0.9, 1.0),
		"legendary": {"name": "Порыв", "desc": "Рывок оставляет взрывную волну: 26 урона врагам в радиусе 130."},
	},
	"glove": {
		"id": "glove", "name": "Перчатка ярости", "gender": "f", "stats": {"attack_speed_pct": 10.0},
		"color": Color(1.0, 0.62, 0.25),
		"legendary": {"name": "Серия", "desc": "Каждая 4-я атака — гарантированный крит с +35% урона."},
	},
	"magnet": {
		"id": "magnet", "name": "Магнитный камень", "gender": "m", "stats": {"magnet": 45.0},
		"color": Color(0.55, 0.7, 1.0),
		"legendary": {"name": "Чёрная дыра", "desc": "Каждые 6 с притягивает к герою все пикапы в радиусе 650."},
	},
	"amulet": {
		"id": "amulet", "name": "Амулет крови", "gender": "m", "stats": {"lifesteal": 1.1},
		"color": Color(0.8, 0.1, 0.2),
		"legendary": {"name": "Щит крови", "desc": "Избыток лечения превращается в щит до 40% макс. HP."},
	},
	"eye": {
		"id": "eye", "name": "Глаз ястреба", "gender": "m", "stats": {"crit": 0.045},
		"color": Color(0.95, 0.8, 0.35),
		"legendary": {"name": "Метка смерти", "desc": "Криты метят цель: +25% урона по ней на 4 с."},
	},
	"crystal": {
		"id": "crystal", "name": "Кристалл опыта", "gender": "m", "stats": {"xp_pct": 12.0},
		"color": Color(0.55, 0.8, 1.0),
		"legendary": {"name": "Озарение", "desc": "Каждый новый уровень приносит +30 золота."},
	},
	"idol": {
		"id": "idol", "name": "Золотой идол", "gender": "m", "stats": {"gold_pct": 14.0},
		"color": Color(0.95, 0.8, 0.3),
		"legendary": {"name": "Золотой телец", "desc": "Подобранное золото дополнительно даёт столько же опыта."},
	},
	"shell": {
		"id": "shell", "name": "Панцирь", "gender": "m", "stats": {"armor": 1.5},
		"color": Color(0.6, 0.65, 0.7),
		"legendary": {"name": "Отражение", "desc": "При получении урона испускает волну: 40 урона врагам в радиусе 150."},
	},
	"charm": {
		"id": "charm", "name": "Оберег", "gender": "m", "stats": {"max_hp": 9.0, "armor": 1.0},
		"color": Color(0.85, 0.7, 0.55),
		"legendary": {"name": "Оберег", "desc": "Перезарядка умения −25%, всё лечение +25%."},
	},
	"prism": {
		"id": "prism", "name": "Призма", "gender": "f", "stats": {"damage": 2.0, "crit": 0.025},
		"color": Color(0.7, 0.55, 1.0),
		"legendary": {"name": "Раскол", "desc": "Криты задевают врагов рядом с целью: 35% урона в радиусе 90."},
	},
	"boots": {
		"id": "boots", "name": "Сапоги охотника", "gender": "p", "stats": {"speed_pct": 5.0, "attack_speed_pct": 4.0},
		"color": Color(0.6, 0.9, 0.55),
		"legendary": {"name": "Неуловимость", "desc": "Рывок быстрее и дальше, неуязвимость 0.5 с, перезарядка −25%."},
	},
	"fang2": {
		"id": "fang2", "name": "Клык хищника", "gender": "m", "stats": {"damage": 1.0, "damage_pct": 7.0},
		"color": Color(1.0, 0.45, 0.2),
		"legendary": {"name": "Жажда охоты", "desc": "Убийство врага лечит на 1,5% HP и ускоряет перезарядку умения на 1 с."},
	},
}

## ---------------------------------------------------------------------------
## УЛУЧШЕНИЯ ЗА УРОВЕНЬ
## ---------------------------------------------------------------------------
const UPGRADES := [
	{"id": "harden", "name": "Закалка", "stats": {"max_hp": 20.0}, "color": Color(0.95, 0.4, 0.4)},
	{"id": "sharpen", "name": "Острота", "stats": {"damage_pct": 12.0}, "color": Color(1.0, 0.6, 0.3)},
	{"id": "fury", "name": "Ярость", "stats": {"attack_speed_pct": 10.0}, "color": Color(1.0, 0.45, 0.25)},
	{"id": "swift", "name": "Проворство", "stats": {"speed_pct": 8.0}, "color": Color(0.5, 0.9, 1.0)},
	{"id": "precision", "name": "Точность", "stats": {"crit": 0.04}, "color": Color(1.0, 0.85, 0.4)},
	{"id": "vamp", "name": "Вампиризм", "stats": {"lifesteal": 1.0}, "color": Color(0.8, 0.15, 0.25)},
	{"id": "magnet", "name": "Магнетизм", "stats": {"magnet": 30.0}, "color": Color(0.5, 0.65, 1.0)},
	{"id": "greed", "name": "Жадность", "stats": {"gold_pct": 15.0}, "color": Color(0.95, 0.8, 0.3)},
	{"id": "wisdom", "name": "Опыт", "stats": {"xp_pct": 12.0}, "color": Color(0.5, 0.8, 1.0)},
	{"id": "plating", "name": "Пластины", "stats": {"armor": 1.5}, "color": Color(0.7, 0.75, 0.8)},
	{"id": "power", "name": "Мощь", "stats": {"damage": 3.0}, "color": Color(1.0, 0.5, 0.35)},
	{"id": "volley", "name": "Веер", "stats": {"multishot": 1.0}, "color": Color(0.95, 0.6, 1.0), "ranged_only": true},
	{"id": "pierce", "name": "Пробитие", "stats": {"pierce": 1.0}, "color": Color(0.65, 0.9, 1.0), "ranged_only": true},
	{"id": "wide", "name": "Размах", "stats": {"melee_radius_pct": 12.0}, "color": Color(1.0, 0.75, 0.4), "melee_only": true},
	{"id": "crush", "name": "Сокрушение", "stats": {"melee_damage_pct": 10.0}, "color": Color(1.0, 0.45, 0.3), "melee_only": true},
	{"id": "dash", "name": "Быстрый рывок", "stats": {"dash_haste_pct": 12.0}, "color": Color(0.55, 1.0, 0.75)},
	{"id": "renew", "name": "Обновление", "stats": {"regen": 0.4}, "color": Color(0.45, 0.95, 0.55)},
]

## ---------------------------------------------------------------------------
## ВРАГИ
## ---------------------------------------------------------------------------
const ENEMIES := {
	"slime": {
		"type": "slime", "name": "Пепельный слизень",
		"sprite": "res://art/enemy_slime.svg",
		"hp": 24.0, "speed": 55.0, "damage": 7.0, "xp": 4.0, "gold": 1,
		"radius": 15.0, "scale": 1.0, "ranged": false,
		"split": 2, "split_type": "slimelet",
		"desc": "Медлит, но при гибели распадается на двух малых слизней.",
	},
	"slimelet": {
		"type": "slimelet", "name": "Осколок слизня",
		"sprite": "res://art/enemy_slime.svg",
		"hp": 10.0, "speed": 80.0, "damage": 4.0, "xp": 2.0, "gold": 0,
		"radius": 9.0, "scale": 0.56, "ranged": false, "no_split": true,
		"desc": "Осколок слизня: быстрый и хрупкий.",
	},
	"runner": {
		"type": "runner", "name": "Бегун",
		"sprite": "res://art/enemy_runner.svg",
		"hp": 16.0, "speed": 118.0, "damage": 6.0, "xp": 5.0, "gold": 1,
		"radius": 13.0, "scale": 1.0, "ranged": false,
		"dash_every": 2.6, "dash_range": 360.0, "dash_speed_mult": 3.3,
		"desc": "Сближается и периодически делает рывок с замахом-вспышкой.",
	},
	"skeleton": {
		"type": "skeleton", "name": "Скелет-лучник",
		"sprite": "res://art/enemy_skeleton.svg",
		"hp": 30.0, "speed": 55.0, "damage": 8.0, "xp": 8.0, "gold": 2,
		"radius": 15.0, "scale": 1.0, "ranged": true,
		"keep_distance": 230.0, "shot_cooldown": 2.4, "shot_speed": 250.0,
		"shot_damage": 8.0, "shot_color": Color(0.75, 1.0, 0.8),
		"fan_every": 3, "fan_count": 3, "fan_spread": 0.26,
		"desc": "Держит дистанцию; каждый третий выстрел — веер из трёх стрел.",
	},
	"bomber": {
		"type": "bomber", "name": "Пепельный бомбист",
		"sprite": "res://art/enemy_bomber.svg",
		"hp": 26.0, "speed": 86.0, "damage": 8.0, "xp": 7.0, "gold": 2,
		"radius": 15.0, "scale": 1.0, "ranged": false,
		"explode_radius": 118.0, "explode_damage": 16.0,
		"desc": "Быстрый преследователь; при гибели взрывается и задевает героя рядом.",
	},
	"brute": {
		"type": "brute", "name": "Ржавый громила",
		"sprite": "res://art/enemy_brute.svg",
		"hp": 72.0, "speed": 48.0, "damage": 13.0, "xp": 14.0, "gold": 3,
		"radius": 22.0, "scale": 1.15, "ranged": false,
		"slam_every": 4.4, "slam_radius": 96.0, "slam_damage": 14.0,
		"desc": "Крепкий и медленный; вблизи бьёт площадной волной с телеграфом.",
	},
	"shaman": {
		"type": "shaman", "name": "Пепельный шаман",
		"sprite": "res://art/enemy_shaman.svg",
		"hp": 42.0, "speed": 52.0, "damage": 7.0, "xp": 12.0, "gold": 3,
		"radius": 16.0, "scale": 1.05, "ranged": true,
		"keep_distance": 250.0, "shot_cooldown": 2.8, "shot_speed": 220.0,
		"shot_damage": 7.0, "shot_color": Color(0.6, 1.0, 0.65),
		"heal_every": 4.6, "heal_radius": 250.0, "heal_amount": 22.0,
		"desc": "Держит дистанцию, стреляет и лечит раненых союзников в радиусе 250 px.",
	},
	"bulwark": {
		"type": "bulwark", "name": "Фалангит",
		"sprite": "res://art/enemy_bulwark.svg",
		"hp": 82.0, "speed": 46.0, "damage": 12.0, "xp": 13.0, "gold": 3,
		"radius": 20.0, "scale": 1.15, "ranged": false,
		"shield_arc_deg": 140.0, "shield_chip": 0.2,
		"desc": "Медленно поворачивает щит к герою: удар спереди почти гасится, с фланга проходит полностью.",
	},
	"mortar": {
		"type": "mortar", "name": "Пепельный мортирщик",
		"sprite": "res://art/enemy_mortar.svg",
		"hp": 34.0, "speed": 44.0, "damage": 7.0, "xp": 10.0, "gold": 2,
		"radius": 16.0, "scale": 1.05, "ranged": true,
		"keep_distance": 340.0, "shot_cooldown": 3.4, "shot_speed": 230.0,
		"shot_damage": 8.0, "shot_color": Color(1.0, 0.6, 0.3),
		"mortar": true, "mortar_every": 3.4, "mortar_radius": 78.0,
		"mortar_damage": 16.0, "mortar_range": 540.0,
		"desc": "Стреляет минами по площади с упреждением по движению героя.",
	},
	"elite": {
		"type": "elite", "name": "Клятвоносец",
		"sprite": "res://art/enemy_elite.svg",
		"hp": 150.0, "speed": 68.0, "damage": 15.0, "xp": 30.0, "gold": 10,
		"radius": 24.0, "scale": 1.25, "ranged": false, "elite": true,
		"slam_every": 3.8, "slam_radius": 124.0, "slam_damage": 18.0,
		"desc": "Элита: площадной удар 124 px. В Пустоши Обетов роняет Печать обета.",
	},
}

## ---------------------------------------------------------------------------
## КАРАВАНЫ (добыча Мародёра)
## ---------------------------------------------------------------------------
const CARAVAN := {
	"hp": 200.0,
	"hp_per_location": 80.0,
	"speed": 76.0,
	"damage": 8.0,
	"shot_cooldown": 2.7,
	"range": 660.0,
	"radius": 30.0,
	"reward_items": 2,
	"gold_min": 8,
	"gold_max": 15,
}


## ---------------------------------------------------------------------------
## БОССЫ
## ---------------------------------------------------------------------------
const BOSSES := {
	"colossus": {
		"name": "ПЕПЕЛЬНЫЙ КОЛОСС",
		"subtitle": "Хранитель первой печати",
		"lore": "Он был стеной, пока стена не сгорела. Теперь он — то, что осталось.",
		"hp": 1350.0,
		"speed": 52.0,
		"radius": 46.0,
		"scale": 1.9,
		"sprite": "res://art/boss_colossus.svg",
		"tint": Color(1.0, 0.88, 0.75),
		"color": Color(1.0, 0.55, 0.2),
		"cycle": 2.9,
		"attacks": ["radial", "slam", "charge", "summon", "spiral"],
		"radial_count": 12,
		"radial_speed": 205.0,
		"radial_damage": 10.0,
		"slam_damage": 22.0,
		"slam_radius": 92.0,
		"slam_count": 2,
		"summon_count": 3,
		"summon_types": ["runner", "bomber"],
		"charge_damage": 24.0,
		"charge_speed": 600.0,
		"spiral_rings": 3,
		"spiral_count": 9,
		"spiral_speed": 190.0,
		"spiral_damage": 9.0,
		"cross_speed": 290.0,
	},
	"engine": {
		"name": "РЖАВЫЙ МЕХАНИЗМ",
		"subtitle": "Сердце затопленных шахт",
		"lore": "Он пережил своих создателей. Ему всё равно, кому служить.",
		"hp": 1950.0,
		"speed": 48.0,
		"radius": 50.0,
		"scale": 1.95,
		"sprite": "res://art/boss_engine.svg",
		"tint": Color(0.8, 1.0, 0.95),
		"color": Color(0.35, 0.95, 0.82),
		"cycle": 2.8,
		"attacks": ["radial", "slam", "summon", "cross", "charge"],
		"radial_count": 16,
		"radial_speed": 225.0,
		"radial_damage": 11.0,
		"slam_damage": 26.0,
		"slam_radius": 105.0,
		"slam_count": 3,
		"summon_count": 3,
		"summon_types": ["skeleton", "bomber"],
		"charge_damage": 26.0,
		"charge_speed": 640.0,
		"spiral_rings": 3,
		"spiral_count": 10,
		"spiral_speed": 210.0,
		"spiral_damage": 10.0,
		"cross_speed": 310.0,
	},
	"keeper": {
		"name": "ХРАНИТЕЛЬ ОБЕТА",
		"subtitle": "Последняя клятва",
		"lore": "Три печати. Три обещания. Он помнит каждое — и ни одно не было сдержано.",
		"hp": 2900.0,
		"speed": 60.0,
		"radius": 48.0,
		"scale": 2.05,
		"sprite": "res://art/boss_keeper.svg",
		"tint": Color(0.92, 0.85, 1.0),
		"color": Color(0.72, 0.45, 1.0),
		"cycle": 2.5,
		"attacks": ["radial", "spiral", "slam", "cross", "summon", "charge"],
		"radial_count": 18,
		"radial_speed": 235.0,
		"radial_damage": 12.0,
		"slam_damage": 30.0,
		"slam_radius": 112.0,
		"slam_count": 3,
		"summon_count": 2,
		"summon_types": ["brute", "bomber"],
		"charge_damage": 30.0,
		"charge_speed": 660.0,
		"spiral_rings": 4,
		"spiral_count": 8,
		"spiral_speed": 225.0,
		"spiral_damage": 11.0,
		"cross_speed": 330.0,
	},
	"architect": {
		"name": "АРХИТЕКТОР ОБЕТА",
		"subtitle": "Последняя печать Башни",
		"lore": "Он не строил Башню — он вписал в неё имена. Каждая клятва стала кирпичом, каждый обет — засовом. Теперь он ждёт, когда ты добавишь своё.",
		"hp": 3900.0,
		"speed": 54.0,
		"radius": 50.0,
		"scale": 2.15,
		"sprite": "res://art/boss_architect.svg",
		"tint": Color(1.0, 0.9, 0.78),
		"color": Color(1.0, 0.7, 0.35),
		"cycle": 2.35,
		"attacks": ["radial", "pillars", "spiral", "slam", "cross", "charge", "summon"],
		"radial_count": 18,
		"radial_speed": 235.0,
		"radial_damage": 12.0,
		"slam_damage": 30.0,
		"slam_radius": 112.0,
		"slam_count": 3,
		"pillar_count": 6,
		"pillar_radius": 96.0,
		"pillar_damage": 26.0,
		"summon_count": 3,
		"summon_types": ["bulwark", "shaman", "bomber"],
		"charge_damage": 32.0,
		"charge_speed": 680.0,
		"spiral_rings": 4,
		"spiral_count": 10,
		"spiral_speed": 230.0,
		"spiral_damage": 11.0,
		"cross_speed": 340.0,
	},
}

## ---------------------------------------------------------------------------
## ЛОКАЦИИ
## ---------------------------------------------------------------------------
const LOCATIONS := [
	{
		"id": "ashen_wastes",
		"name": "КЛАДБИЩЕ ТИХОЙ НОЧИ",
		"tag": "ЛОКАЦИЯ I",
		"story": "Ты пробуждаешься в раскрытой могиле. За старой оградой кладбища дремлет Хранитель первой печати.",
		"modifier_text": "+25% золота · враги быстрее на 10%",
		"goal_type": "route",
		"goal_value": 0.0,
		"goal_text": "Пройди кладбище по каменной дороге к вратам и одолей Хранителя",
		"boss": "colossus",
		"music": "wastes",
		"world": Vector2(10000, 3800),
		"corridor": 560.0,
		"arena_radius": 540.0,
		"route": [
			Vector2(640, 2500), Vector2(1480, 2300), Vector2(2330, 1900),
			Vector2(3180, 1550), Vector2(4030, 1750), Vector2(4830, 2300),
			Vector2(5630, 2750), Vector2(6530, 2650), Vector2(7280, 2200),
			Vector2(7980, 1600), Vector2(8680, 1350), Vector2(9300, 1500),
		],
		"pois": [
			{"kind": "obelisk", "at": 0.12, "side": 1},
			{"kind": "fork", "at": 0.22, "side": -1},
			{"kind": "chest", "at": 0.30, "side": 1},
			{"kind": "camp", "at": 0.39, "side": -1},
			{"kind": "altar", "at": 0.55, "side": 1},
			{"kind": "spring", "at": 0.62, "side": -1},
			{"kind": "obelisk", "at": 0.71, "side": 1},
			{"kind": "event", "at": 0.79, "side": -1},
			{"kind": "camp", "at": 0.86, "side": -1},
		],
		"enemy_pool": [
			{"type": "slime", "after": 0.0, "weight": 6.0},
			{"type": "runner", "after": 10.0, "weight": 4.0},
			{"type": "skeleton", "after": 22.0, "weight": 3.0},
			{"type": "shaman", "after": 26.0, "weight": 1.8},
			{"type": "bomber", "after": 32.0, "weight": 2.0},
			{"type": "bulwark", "after": 40.0, "weight": 2.2},
			{"type": "mortar", "after": 44.0, "weight": 2.0},
			{"type": "brute", "after": 48.0, "weight": 2.0},
		],
		"mods": {
			"gold_mult": 1.25,
			"enemy_speed_mult": 1.1,
		},
		"palette": {
			"graveyard": true,
			"sky_top": Color(0.10, 0.12, 0.20),
			"sky_bottom": Color(0.22, 0.29, 0.34),
			"floor": Color(0.25, 0.29, 0.31),
			"floor_alt": Color(0.31, 0.36, 0.35),
			"accent": Color(0.76, 0.66, 0.48),
			"grid": Color(0.0, 0.0, 0.0, 0.0),
			"ambient": Color(0.87, 0.90, 0.96),
		},
		"props": ["tree", "rock", "bones", "rock", "tree", "ruin"],
	},
	{
		"id": "rust_mines",
		"name": "РЖАВЫЕ ШАХТЫ",
		"tag": "ЛОКАЦИЯ II",
		"story": "Под пеплом спят машины. Их сердца всё ещё бьются — и им это не нравится.",
		"modifier_text": "+35% шанс лута · −15% макс. HP",
		"goal_type": "kills",
		"goal_value": 28.0,
		"goal_text": "Пробейся по маршруту шахт: убитые враги заряжают врата",
		"boss": "engine",
		"music": "mines",
		"world": Vector2(10400, 4000),
		"corridor": 600.0,
		"arena_radius": 540.0,
		"route": [
			Vector2(660, 2900), Vector2(1500, 3200), Vector2(2400, 3000),
			Vector2(3250, 2400), Vector2(3950, 1700), Vector2(4800, 1300),
			Vector2(5650, 1500), Vector2(6300, 2100), Vector2(7100, 2850),
			Vector2(8000, 3150), Vector2(8850, 2750), Vector2(9550, 1950),
		],
		"pois": [
			{"kind": "obelisk", "at": 0.12, "side": 1},
			{"kind": "fork", "at": 0.20, "side": -1},
			{"kind": "event", "at": 0.21, "side": 1},
			{"kind": "chest", "at": 0.29, "side": 1},
			{"kind": "camp", "at": 0.37, "side": -1},
			{"kind": "altar", "at": 0.53, "side": 1},
			{"kind": "spring", "at": 0.62, "side": -1},
			{"kind": "obelisk", "at": 0.72, "side": 1},
			{"kind": "camp", "at": 0.84, "side": -1},
			{"kind": "chest", "at": 0.91, "side": 1},
		],
		"enemy_pool": [
			{"type": "runner", "after": 0.0, "weight": 5.0},
			{"type": "slime", "after": 0.0, "weight": 3.0},
			{"type": "skeleton", "after": 12.0, "weight": 4.0},
			{"type": "mortar", "after": 14.0, "weight": 2.0},
			{"type": "bomber", "after": 18.0, "weight": 3.0},
			{"type": "bulwark", "after": 24.0, "weight": 2.2},
			{"type": "brute", "after": 25.0, "weight": 3.0},
			{"type": "shaman", "after": 30.0, "weight": 1.8},
			{"type": "elite", "after": 45.0, "weight": 0.6},
		],
		"mods": {
			"loot_bonus": 0.35,
			"player_hp_mult": 0.85,
		},
		"palette": {
			"sky_top": Color(0.04, 0.10, 0.11),
			"sky_bottom": Color(0.14, 0.27, 0.25),
			"floor": Color(0.10, 0.16, 0.16),
			"floor_alt": Color(0.16, 0.22, 0.20),
			"accent": Color(0.35, 0.9, 0.8),
			"grid": Color(0.3, 0.6, 0.55, 0.10),
			"ambient": Color(0.66, 0.76, 0.78),
		},
		"props": ["crystal", "rock", "ruin", "crystal", "rock", "ruin", "bones"],
	},
	{
		"id": "vow_waste",
		"name": "ПУСТОШЬ ОБЕТОВ",
		"tag": "ЛОКАЦИЯ III",
		"story": "Три клятвы откроют врата Хранителю. Ни одна не была дана без крови.",
		"modifier_text": "+30% опыта · враги крепче на 25%",
		"goal_type": "sigils",
		"goal_value": 3.0,
		"goal_text": "Собери три Печати с Клятвоносцев на маршруте и открой врата",
		"boss": "keeper",
		"music": "vow",
		"world": Vector2(10600, 3900),
		"corridor": 580.0,
		"arena_radius": 540.0,
		"route": [
			Vector2(640, 1700), Vector2(1450, 1150), Vector2(2350, 1050),
			Vector2(3150, 1450), Vector2(3750, 2150), Vector2(4550, 2750),
			Vector2(5450, 3000), Vector2(6350, 2750), Vector2(7100, 2150),
			Vector2(7900, 1450), Vector2(8700, 1100), Vector2(9550, 1350),
		],
		"pois": [
			{"kind": "obelisk", "at": 0.12, "side": -1},
			{"kind": "fork", "at": 0.20, "side": 1},
			{"kind": "event", "at": 0.27, "side": -1},
			{"kind": "chest", "at": 0.36, "side": -1},
			{"kind": "spring", "at": 0.44, "side": 1},
			{"kind": "altar", "at": 0.66, "side": -1},
			{"kind": "camp", "at": 0.74, "side": 1},
			{"kind": "obelisk", "at": 0.88, "side": 1},
			{"kind": "chest", "at": 0.94, "side": -1},
		],
		"enemy_pool": [
			{"type": "runner", "after": 0.0, "weight": 4.0},
			{"type": "skeleton", "after": 0.0, "weight": 4.0},
			{"type": "shaman", "after": 8.0, "weight": 1.8},
			{"type": "bomber", "after": 10.0, "weight": 3.0},
			{"type": "bulwark", "after": 16.0, "weight": 2.2},
			{"type": "brute", "after": 15.0, "weight": 4.0},
			{"type": "mortar", "after": 22.0, "weight": 2.0},
			{"type": "slime", "after": 0.0, "weight": 2.0},
		],
		"mods": {
			"xp_mult": 1.3,
			"enemy_hp_mult": 1.25,
		},
		"palette": {
			"sky_top": Color(0.08, 0.05, 0.14),
			"sky_bottom": Color(0.25, 0.14, 0.36),
			"floor": Color(0.13, 0.10, 0.19),
			"floor_alt": Color(0.18, 0.13, 0.25),
			"accent": Color(0.78, 0.58, 1.0),
			"grid": Color(0.55, 0.4, 0.75, 0.10),
			"ambient": Color(0.72, 0.66, 0.84),
		},
		"props": ["ruin", "crystal", "bones", "ruin", "crystal", "rock", "bones"],
	},
	{
		"id": "oath_tower",
		"name": "БАШНЯ ОБЕТА",
		"tag": "ЛОКАЦИЯ IV",
		"story": "Последняя печать — сама Башня. Её Архитектор помнит каждую клятву, что ты дал по дороге.",
		"modifier_text": "+45% опыта · враги крепче на 30%",
		"goal_type": "kills",
		"goal_value": 36.0,
		"goal_text": "Пробейся к подножию Башни: убитые служители питают врата",
		"boss": "architect",
		"music": "tower",
		"world": Vector2(10800, 4000),
		"corridor": 600.0,
		"arena_radius": 560.0,
		"route": [
			Vector2(640, 2800), Vector2(1420, 3150), Vector2(2320, 2900),
			Vector2(3180, 2350), Vector2(3920, 1700), Vector2(4750, 1300),
			Vector2(5600, 1550), Vector2(6380, 2150), Vector2(7150, 2750),
			Vector2(8020, 2900), Vector2(8850, 2400), Vector2(9700, 1600),
		],
		"pois": [
			{"kind": "obelisk", "at": 0.11, "side": 1},
			{"kind": "fork", "at": 0.18, "side": -1},
			{"kind": "event", "at": 0.26, "side": 1},
			{"kind": "chest", "at": 0.33, "side": -1},
			{"kind": "camp", "at": 0.40, "side": 1},
			{"kind": "altar", "at": 0.52, "side": -1},
			{"kind": "spring", "at": 0.60, "side": 1},
			{"kind": "obelisk", "at": 0.69, "side": -1},
			{"kind": "camp", "at": 0.80, "side": 1},
			{"kind": "chest", "at": 0.90, "side": -1},
		],
		"enemy_pool": [
			{"type": "runner", "after": 0.0, "weight": 4.0},
			{"type": "skeleton", "after": 0.0, "weight": 4.0},
			{"type": "shaman", "after": 4.0, "weight": 2.2},
			{"type": "bomber", "after": 8.0, "weight": 3.0},
			{"type": "bulwark", "after": 12.0, "weight": 2.8},
			{"type": "brute", "after": 12.0, "weight": 3.2},
			{"type": "mortar", "after": 16.0, "weight": 2.4},
			{"type": "slime", "after": 0.0, "weight": 1.6},
			{"type": "elite", "after": 30.0, "weight": 0.8},
		],
		"mods": {
			"xp_mult": 1.45,
			"enemy_hp_mult": 1.3,
		},
		"palette": {
			"sky_top": Color(0.045, 0.045, 0.11),
			"sky_bottom": Color(0.20, 0.16, 0.31),
			"floor": Color(0.12, 0.11, 0.19),
			"floor_alt": Color(0.18, 0.145, 0.25),
			"accent": Color(1.0, 0.76, 0.42),
			"grid": Color(0.6, 0.5, 0.35, 0.10),
			"ambient": Color(0.76, 0.73, 0.86),
		},
		"props": ["ruin", "crystal", "bones", "ruin", "crystal", "rock", "bones"],
	},
]

## ---------------------------------------------------------------------------
## ХЕЛПЕРЫ
## ---------------------------------------------------------------------------

func character(id: String) -> Dictionary:
	return CHARACTERS.get(id, CHARACTERS["knight"])

func location(index: int) -> Dictionary:
	return LOCATIONS[clampi(index, 0, LOCATIONS.size() - 1)]

func boss(id: String) -> Dictionary:
	return BOSSES.get(id, BOSSES["colossus"])

## Мини-босс врат для локации (у каждой локации свой).
func miniboss(location_id: String) -> Dictionary:
	if location_id == "ashen_wastes":
		return GATEKEEPER
	return MINIBOSSES.get(location_id, GATEKEEPER)

func enemy(type_id: String) -> Dictionary:
	return ENEMIES.get(type_id, ENEMIES["slime"])

func item(id: String) -> Dictionary:
	return ITEMS.get(id, ITEMS["fang"])

func item_stats(item_id: String, rarity: int) -> Dictionary:
	var base: Dictionary = item(item_id).get("stats", {})
	var mult: float = RARITY_MULT[clampi(rarity, 0, RARITY_MULT.size() - 1)]
	var out := {}
	for key in base.keys():
		out[key] = float(base[key]) * mult
	return out

func stat_line(key: String, value: float) -> String:
	var suffix: String = STAT_NAMES.get(key, key)
	if key in ["damage","armor"] and not is_equal_approx(value,roundf(value*10.0)/10.0):
		return "+%.2f %s" % [value,suffix]
	if key == "damage" and not is_equal_approx(value,roundf(value)):
		return "+%.1f %s" % [value,suffix]
	if key.ends_with("_pct") and not is_equal_approx(value,roundf(value)):
		return "+%.1f%% %s" % [value,suffix]
	match key:
		"crit":
			return "+%.1f%% %s" % [value * 100.0, suffix]
		"lifesteal", "armor":
			return "+%.1f %s" % [value, suffix]
		"max_hp", "magnet", "damage":
			return "+%.0f %s" % [value, suffix]
		"multishot", "pierce":
			return "+%d %s" % [int(round(value)), suffix]
		"regen":
			return "+%.1f %s" % [value, suffix]
		"loot_bonus":
			return "+%.0f%% %s" % [value * 100.0, suffix]
		_:
			return "+%.0f%% %s" % [value, suffix]

func stats_description(stats: Dictionary) -> String:
	var parts: Array[String] = []
	for key in stats.keys():
		parts.append(stat_line(key, float(stats[key])))
	return ", ".join(parts)

## Русская форма множественного числа: plural(3, "предмет", "предмета", "предметов").
func plural(count: int, one: String, few: String, many: String) -> String:
	var n := absi(count) % 100
	if n >= 11 and n <= 14:
		return many
	match n % 10:
		1:
			return one
		2, 3, 4:
			return few
		_:
			return many


func item_name(item_id: String, rarity: int) -> String:
	var cfg := item(item_id)
	var forms: Array = RARITY_FORMS.get(str(cfg.get("gender", "m")), RARITY_FORMS["m"])
	var word: String = forms[clampi(rarity, 0, forms.size() - 1)]
	return "%s %s" % [word, cfg.get("name", "?")]

func item_icon_path(item_id: String) -> String:
	var path := "res://art/item_%s.svg" % item_id
	if ResourceLoader.exists(path):
		return path
	return "res://art/pickup_item.svg"


func legendary_effect(item_id: String) -> Dictionary:
	return item(item_id).get("legendary", {})


func item_description(item_id: String, rarity: int) -> String:
	var text := stats_description(item_stats(item_id, rarity))
	if rarity >= RARITY_NAMES.size() - 1:
		var leg := legendary_effect(item_id)
		if not leg.is_empty():
			text += "\n«%s»: %s" % [str(leg.get("name", "")), str(leg.get("desc", ""))]
	return text

func item_color(item_id: String, rarity: int) -> Color:
	var base: Color = item(item_id).get("color", Color.WHITE)
	var rarity_color: Color = RARITY_COLORS[clampi(rarity, 0, RARITY_COLORS.size() - 1)]
	return base.lerp(rarity_color, 0.35)


func item_price(rarity: int) -> int:
	var r := clampi(rarity, 0, RARITY_PRICE.size() - 1)
	return int(RARITY_PRICE[r])


func item_sell_price(rarity: int) -> int:
	var r := clampi(rarity, 0, RARITY_SELL.size() - 1)
	return int(RARITY_SELL[r])


## Редкость для лавки: чем дальше локация, тем выше шанс редких предложений.
func roll_shop_rarity(rng: RandomNumberGenerator, location_index: int = 0) -> int:
	var weights := [0.58 + 0.0, 0.28, 0.11 + 0.03 * float(location_index), 0.03 + 0.02 * float(location_index)]
	var total := 0.0
	for w in weights:
		total += w
	var roll := rng.randf() * total
	var acc := 0.0
	for i in weights.size():
		acc += float(weights[i])
		if roll <= acc:
			return i
	return 0

func roll_rarity(rng: RandomNumberGenerator) -> int:
	var roll := rng.randf()
	var acc := 0.0
	for i in RARITY_WEIGHTS.size():
		acc += float(RARITY_WEIGHTS[i])
		if roll <= acc:
			return i
	return 0

func random_item_id(rng: RandomNumberGenerator) -> String:
	var ids: Array = ITEMS.keys()
	return ids[rng.randi_range(0, ids.size() - 1)]


func blessing_stat(theme: String, rarity: int) -> Dictionary:
	var cfg: Dictionary = BLESSINGS.get(theme, {})
	if cfg.is_empty():
		return {}
	var values: Array = cfg.get("values", [0.0])
	return {str(cfg.get("stat", "damage_pct")): float(values[clampi(rarity, 0, values.size() - 1)])}


func blessing_stat_text(theme: String, rarity: int) -> String:
	var stats := blessing_stat(theme, rarity)
	var key := str(stats.keys()[0]) if not stats.is_empty() else "damage_pct"
	var value := float(stats.get(key, 0.0))
	match key:
		"crit":
			return "+%.1f%% крита" % (value * 100.0)
		"lifesteal":
			return "+%.1f вампиризма" % value
		"max_hp":
			return "+%d макс. HP" % int(round(value))
		_:
			return "+%d%% %s" % [int(round(value)), str(STAT_NAMES.get(key, key))]


## Идентификатор дуо-пары в порядке BLESSING_ORDER (например, "war+swift").
func duo_id(a: String, b: String) -> String:
	var ia := BLESSING_ORDER.find(a)
	var ib := BLESSING_ORDER.find(b)
	if ia < 0:
		ia = 99
	if ib < 0:
		ib = 99
	if ia <= ib:
		return "%s+%s" % [a, b]
	return "%s+%s" % [b, a]

func weather(id: String) -> Dictionary:
	return WEATHERS.get(id, {})


func contract(id: String) -> Dictionary:
	return CONTRACTS.get(id, {})


func relic(id: String) -> Dictionary:
	return RELICS.get(id, {})


func story_event(id: String) -> Dictionary:
	return EVENTS.get(id, {})


func evolution(character_id: String) -> Dictionary:
	return EVOLUTIONS.get(character_id, {})


func set_cfg(set_id: String) -> Dictionary:
	return SETS.get(set_id, {})


## Темы (сеты), в которые входит предмет.
func item_set_ids(item_id: String) -> Array[String]:
	var out: Array[String] = []
	for set_id in SET_ORDER:
		var items: Array = SETS[set_id].get("items", [])
		if items.has(item_id):
			out.append(set_id)
	return out


## Русская форма времени: "4:05" / "0:45".
func format_clock(seconds: float) -> String:
	var total := maxi(0, int(floor(maxf(0.0, seconds))))
	return "%d:%02d" % [total / 60, total % 60]


func random_upgrades(rng: RandomNumberGenerator, count: int, melee: bool = false) -> Array[Dictionary]:
	var pool: Array = []
	for entry in UPGRADES:
		if melee and bool(entry.get("ranged_only", false)):
			continue
		if not melee and bool(entry.get("melee_only", false)):
			continue
		pool.append(entry)
	var result: Array[Dictionary] = []
	while result.size() < count and not pool.is_empty():
		var idx := rng.randi_range(0, pool.size() - 1)
		result.append(pool[idx])
		pool.remove_at(idx)
	return result
