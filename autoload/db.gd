extends Node
## Статическая база контента: персонажи, локации, враги, боссы, предметы.
## Все числа намеренно вынесены сюда, чтобы прототип было легко балансировать.

const RARITY_NAMES := ["Обычный", "Редкий", "Эпический"]
const RARITY_COLORS := [Color(0.74, 0.74, 0.78), Color(0.35, 0.72, 1.0), Color(0.95, 0.62, 0.25)]
const RARITY_MULT := [1.0, 1.8, 3.0]
const RARITY_WEIGHTS := [0.68, 0.26, 0.06]

## Формы прилагательного по роду предмета: m — мужской, f — женский,
## n — средний, p — множественное число.
const RARITY_FORMS := {
	"m": ["Обычный", "Редкий", "Эпический"],
	"f": ["Обычная", "Редкая", "Эпическая"],
	"n": ["Обычное", "Редкое", "Эпическое"],
	"p": ["Обычные", "Редкие", "Эпические"],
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
		"name": "СТРАЖ",
		"role": "Ближний бой · вихрь",
		"story": "Последний из гарнизона, что стоял у врат. Его броня помнит больше ударов, чем он сам.",
		"desc": "Бьёт клинком по всем врагам вокруг себя. Урон выше, но нужно подходить вплотную.",
		"passive": "Вихрь стали: удар по радиусу вокруг героя, +15% урона, +45 HP.",
		"sprite": "res://art/char_knight.svg",
		"color": Color(0.9, 0.66, 0.35),
		"mods": {
			"max_hp": 45.0,
			"damage_pct": 15.0,
			"speed_pct": -10.0,
			"attack_speed_pct": -5.0,
		},
		"weapon": {
			"name": "Тяжёлый клинок",
			"melee": true,
			"damage": 1.6,
			"cooldown": 0.7,
			"melee_radius": 125.0,
			"color": Color(1.0, 0.82, 0.5),
			"sfx_pitch": 0.75,
		},
	},
	"ranger": {
		"id": "ranger",
		"name": "СЛЕДОПЫТ",
		"role": "Быстрые стрелы",
		"story": "Она читала пепел как карту. Там, где другие видели смерть, она видела тропу.",
		"desc": "Стреляет чаще и быстрее всех, но живёт меньше. Снаряды пронзают одну цель.",
		"passive": "Зоркий глаз: +5% шанса крита.",
		"sprite": "res://art/char_ranger.svg",
		"color": Color(0.45, 0.85, 0.55),
		"mods": {
			"max_hp": -15.0,
			"speed_pct": 10.0,
			"attack_speed_pct": 30.0,
			"crit": 0.05,
		},
		"weapon": {
			"name": "Пепельный лук",
			"texture": "arrow",
			"damage": 0.9,
			"cooldown": 0.36,
			"speed": 780.0,
			"range": 620.0,
			"radius": 7.0,
			"pierce": 1,
			"color": Color(0.72, 1.0, 0.7),
			"sfx_pitch": 1.25,
		},
	},
	"scavenger": {
		"id": "scavenger",
		"name": "МАРОДЁР",
		"role": "Грабит караваны",
		"story": "Он не ищет сокровища. Он ждёт, пока сокровища проедут мимо — и отбирает их.",
		"desc": "Не подбирает найденные предметы, не покупает в лавке и не выбивает лут из обычных врагов. Зато через пустошь идут караваны с товаром.",
		"passive": "Стервятник: уничтожайте караваны и забирайте их груз. Лавка, клады и дроп с врагов недоступны.",
		"sprite": "res://art/char_scavenger.svg",
		"color": Color(0.75, 0.55, 1.0),
		"mods": {
			"speed_pct": 12.0,
			"damage_pct": -10.0,
			"gold_pct": 20.0,
		},
		"weapon": {
			"name": "Метательный нож",
			"texture": "knife",
			"damage": 0.85,
			"cooldown": 0.42,
			"speed": 640.0,
			"range": 500.0,
			"radius": 9.0,
			"pierce": 0,
			"color": Color(0.85, 0.7, 1.0),
			"sfx_pitch": 1.45,
		},
	},
	"ascetic": {
		"id": "ascetic",
		"name": "АСКЕТ",
		"role": "Только уровень",
		"story": "Он отказался от вещей, имён и страха. Осталась только дорога и пустота, что отвечает на зов.",
		"desc": "Не может использовать предметы: ни найденные, ни купленные, ни выбитые. Зато растёт вдвое быстрее и усиливает улучшения вдвое.",
		"passive": "Путь пустоты: ×2 опыта, ×2 эффект улучшений. Предметы обращаются в опыт.",
		"sprite": "res://art/char_ascetic.svg",
		"color": Color(0.95, 0.9, 0.65),
		"mods": {
			"xp_pct": 100.0,
			"damage_pct": -5.0,
			"upgrade_mult": 2.0,
		},
		"weapon": {
			"name": "Искра обета",
			"texture": "orb",
			"damage": 1.0,
			"cooldown": 0.55,
			"speed": 520.0,
			"range": 560.0,
			"radius": 11.0,
			"pierce": 1,
			"color": Color(1.0, 0.92, 0.6),
			"sfx_pitch": 1.0,
		},
	},
}

const CHARACTER_ORDER := ["knight", "ranger", "scavenger", "ascetic"]

## ---------------------------------------------------------------------------
## ПРЕДМЕТЫ
## ---------------------------------------------------------------------------
const ITEMS := {
	"fang": {
		"id": "fang", "name": "Клык", "gender": "m", "stats": {"damage": 3.0},
		"color": Color(1.0, 0.35, 0.3),
	},
	"heart": {
		"id": "heart", "name": "Сердце голема", "gender": "n", "stats": {"max_hp": 16.0},
		"color": Color(0.95, 0.3, 0.42),
	},
	"feather": {
		"id": "feather", "name": "Перо ветра", "gender": "n", "stats": {"speed_pct": 6.0},
		"color": Color(0.55, 0.9, 1.0),
	},
	"glove": {
		"id": "glove", "name": "Перчатка ярости", "gender": "f", "stats": {"attack_speed_pct": 10.0},
		"color": Color(1.0, 0.62, 0.25),
	},
	"magnet": {
		"id": "magnet", "name": "Магнитный камень", "gender": "m", "stats": {"magnet": 45.0},
		"color": Color(0.55, 0.7, 1.0),
	},
	"amulet": {
		"id": "amulet", "name": "Амулет крови", "gender": "m", "stats": {"lifesteal": 1.1},
		"color": Color(0.8, 0.1, 0.2),
	},
	"eye": {
		"id": "eye", "name": "Глаз ястреба", "gender": "m", "stats": {"crit": 0.045},
		"color": Color(0.95, 0.8, 0.35),
	},
	"crystal": {
		"id": "crystal", "name": "Кристалл опыта", "gender": "m", "stats": {"xp_pct": 12.0},
		"color": Color(0.55, 0.8, 1.0),
	},
	"idol": {
		"id": "idol", "name": "Золотой идол", "gender": "m", "stats": {"gold_pct": 14.0},
		"color": Color(0.95, 0.8, 0.3),
	},
	"shell": {
		"id": "shell", "name": "Панцирь", "gender": "m", "stats": {"armor": 1.5},
		"color": Color(0.6, 0.65, 0.7),
	},
	"charm": {
		"id": "charm", "name": "Оберег", "gender": "m", "stats": {"max_hp": 9.0, "armor": 1.0},
		"color": Color(0.85, 0.7, 0.55),
	},
	"prism": {
		"id": "prism", "name": "Призма", "gender": "f", "stats": {"damage": 2.0, "crit": 0.025},
		"color": Color(0.7, 0.55, 1.0),
	},
	"boots": {
		"id": "boots", "name": "Сапоги охотника", "gender": "p", "stats": {"speed_pct": 5.0, "attack_speed_pct": 4.0},
		"color": Color(0.6, 0.9, 0.55),
	},
	"fang2": {
		"id": "fang2", "name": "Клык хищника", "gender": "m", "stats": {"damage": 1.0, "damage_pct": 7.0},
		"color": Color(1.0, 0.45, 0.2),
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
	},
	"runner": {
		"type": "runner", "name": "Бегун",
		"sprite": "res://art/enemy_runner.svg",
		"hp": 16.0, "speed": 118.0, "damage": 6.0, "xp": 5.0, "gold": 1,
		"radius": 13.0, "scale": 1.0, "ranged": false,
	},
	"skeleton": {
		"type": "skeleton", "name": "Скелет-лучник",
		"sprite": "res://art/enemy_skeleton.svg",
		"hp": 30.0, "speed": 55.0, "damage": 8.0, "xp": 8.0, "gold": 2,
		"radius": 15.0, "scale": 1.0, "ranged": true,
		"keep_distance": 230.0, "shot_cooldown": 2.4, "shot_speed": 250.0,
		"shot_damage": 8.0, "shot_color": Color(0.75, 1.0, 0.8),
	},
	"brute": {
		"type": "brute", "name": "Ржавый громила",
		"sprite": "res://art/enemy_brute.svg",
		"hp": 72.0, "speed": 48.0, "damage": 13.0, "xp": 14.0, "gold": 3,
		"radius": 22.0, "scale": 1.15, "ranged": false,
	},
	"elite": {
		"type": "elite", "name": "Клятвоносец",
		"sprite": "res://art/enemy_elite.svg",
		"hp": 150.0, "speed": 68.0, "damage": 15.0, "xp": 30.0, "gold": 10,
		"radius": 24.0, "scale": 1.25, "ranged": false, "elite": true,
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
		"hp": 1150.0,
		"speed": 52.0,
		"radius": 46.0,
		"scale": 1.9,
		"sprite": "res://art/boss_colossus.svg",
		"tint": Color(1.0, 0.88, 0.75),
		"color": Color(1.0, 0.55, 0.2),
		"cycle": 3.2,
		"radial_count": 12,
		"radial_speed": 205.0,
		"radial_damage": 10.0,
		"slam_damage": 22.0,
		"slam_radius": 92.0,
		"slam_count": 2,
		"summon_count": 3,
		"summon_types": ["runner"],
	},
	"engine": {
		"name": "РЖАВЫЙ МЕХАНИЗМ",
		"subtitle": "Сердце затопленных шахт",
		"lore": "Он пережил своих создателей. Ему всё равно, кому служить.",
		"hp": 1750.0,
		"speed": 48.0,
		"radius": 50.0,
		"scale": 1.95,
		"sprite": "res://art/boss_engine.svg",
		"tint": Color(0.8, 1.0, 0.95),
		"color": Color(0.35, 0.95, 0.82),
		"cycle": 3.0,
		"radial_count": 16,
		"radial_speed": 225.0,
		"radial_damage": 11.0,
		"slam_damage": 26.0,
		"slam_radius": 105.0,
		"slam_count": 3,
		"summon_count": 3,
		"summon_types": ["skeleton"],
	},
	"keeper": {
		"name": "ХРАНИТЕЛЬ ОБЕТА",
		"subtitle": "Последняя клятва",
		"lore": "Три печати. Три обещания. Он помнит каждое — и ни одно не было сдержано.",
		"hp": 2600.0,
		"speed": 60.0,
		"radius": 48.0,
		"scale": 2.05,
		"sprite": "res://art/boss_keeper.svg",
		"tint": Color(0.92, 0.85, 1.0),
		"color": Color(0.72, 0.45, 1.0),
		"cycle": 2.7,
		"radial_count": 18,
		"radial_speed": 235.0,
		"radial_damage": 12.0,
		"slam_damage": 30.0,
		"slam_radius": 112.0,
		"slam_count": 3,
		"summon_count": 2,
		"summon_types": ["brute"],
	},
}

## ---------------------------------------------------------------------------
## ЛОКАЦИИ
## ---------------------------------------------------------------------------
const LOCATIONS := [
	{
		"id": "ashen_wastes",
		"name": "ПЕПЕЛЬНАЯ ПУСТОШЬ",
		"tag": "ЛОКАЦИЯ I",
		"story": "Первый обет. Пепел хранит следы всех, кто шёл до тебя.",
		"modifier_text": "+25% золота · враги быстрее на 10%",
		"goal_type": "route",
		"goal_value": 0.0,
		"goal_text": "Пройди пустошь по маршруту к вратам и одолей Хранителя",
		"boss": "colossus",
		"music": "wastes",
		"world": Vector2(8400, 2400),
		"corridor": 270.0,
		"arena_radius": 460.0,
		"route": [
			Vector2(420, 1500), Vector2(1200, 1150), Vector2(2050, 1400),
			Vector2(2900, 1750), Vector2(3750, 1450), Vector2(4500, 950),
			Vector2(5350, 1050), Vector2(6100, 1500), Vector2(6850, 1700),
			Vector2(7450, 1250),
		],
		"enemy_pool": [
			{"type": "slime", "after": 0.0, "weight": 6.0},
			{"type": "runner", "after": 10.0, "weight": 4.0},
			{"type": "skeleton", "after": 25.0, "weight": 3.0},
			{"type": "brute", "after": 50.0, "weight": 2.0},
		],
		"mods": {
			"gold_mult": 1.25,
			"enemy_speed_mult": 1.1,
		},
		"palette": {
			"sky_top": Color(0.12, 0.08, 0.12),
			"sky_bottom": Color(0.42, 0.22, 0.12),
			"floor": Color(0.19, 0.135, 0.12),
			"floor_alt": Color(0.24, 0.16, 0.11),
			"accent": Color(0.98, 0.56, 0.22),
			"grid": Color(0.5, 0.32, 0.2, 0.10),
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
		"goal_value": 20.0,
		"goal_text": "Пробейся по маршруту шахт: убитые враги заряжают врата",
		"boss": "engine",
		"music": "mines",
		"world": Vector2(8600, 2600),
		"corridor": 270.0,
		"arena_radius": 460.0,
		"route": [
			Vector2(420, 2050), Vector2(1300, 2200), Vector2(2200, 1900),
			Vector2(3000, 1300), Vector2(3750, 900), Vector2(4550, 1250),
			Vector2(5350, 1950), Vector2(6200, 2150), Vector2(7000, 1700),
			Vector2(7700, 1150),
		],
		"enemy_pool": [
			{"type": "runner", "after": 0.0, "weight": 5.0},
			{"type": "slime", "after": 0.0, "weight": 3.0},
			{"type": "skeleton", "after": 12.0, "weight": 4.0},
			{"type": "brute", "after": 25.0, "weight": 3.0},
			{"type": "elite", "after": 45.0, "weight": 0.7},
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
		"world": Vector2(8800, 2600),
		"corridor": 270.0,
		"arena_radius": 460.0,
		"route": [
			Vector2(420, 1000), Vector2(1300, 650), Vector2(2200, 750),
			Vector2(3050, 1200), Vector2(3800, 1800), Vector2(4650, 2150),
			Vector2(5500, 1900), Vector2(6300, 1400), Vector2(7100, 950),
			Vector2(7850, 1350),
		],
		"enemy_pool": [
			{"type": "runner", "after": 0.0, "weight": 4.0},
			{"type": "skeleton", "after": 0.0, "weight": 4.0},
			{"type": "brute", "after": 15.0, "weight": 4.0},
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
	var word: String = forms[clampi(rarity, 0, 2)]
	return "%s %s" % [word, cfg.get("name", "?")]

func item_description(item_id: String, rarity: int) -> String:
	return stats_description(item_stats(item_id, rarity))

func item_color(item_id: String, rarity: int) -> Color:
	var base: Color = item(item_id).get("color", Color.WHITE)
	var rarity_color: Color = RARITY_COLORS[clampi(rarity, 0, 2)]
	return base.lerp(rarity_color, 0.35)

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
