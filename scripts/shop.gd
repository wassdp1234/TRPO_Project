extends Node2D
## Лавка в духе Brotato: 4 товара, обновление ассортимента за золото (reroll)
## и покупка через панель. Недоступна Теневому убийце и Кровавому магу.

const OFFER_COUNT := 4

var game: Node
var offers: Array[Dictionary] = []
var allowed := true
var near := false
var t := 0.0

var hint: Label
var subtitle: Label


func _ready() -> void:
	add_to_group("interactables")


func can_interact() -> bool:
	return near


func setup(game_ref: Node, offer_list: Array, allowed_value: bool) -> void:
	game = game_ref
	allowed = allowed_value
	if offer_list.is_empty():
		_roll_offers()
	else:
		for offer in offer_list:
			offers.append(offer.duplicate(true))

	var pedestal := Sprite2D.new()
	pedestal.texture = load("res://art/shop_pedestal.svg")
	pedestal.position = Vector2(0, -30)
	pedestal.scale = Vector2(1.15, 1.15)
	add_child(pedestal)

	var title := Label.new()
	title.text = "ЛАВКА"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", UIKit.MUTED)
	title.position = Vector2(-60, -164)
	title.size = Vector2(120, 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	subtitle = Label.new()
	subtitle.text = "4 товара"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", UIKit.MUTED)
	subtitle.position = Vector2(-80, -146)
	subtitle.size = Vector2(160, 18)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(subtitle)

	hint = Label.new()
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", UIKit.ACCENT)
	hint.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hint.position = Vector2(-150, -196)
	hint.size = Vector2(300, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.visible = false
	add_child(hint)


func _roll_offers() -> void:
	offers.clear()
	var loc_index := GameState.location_index
	for i in OFFER_COUNT:
		var rarity := DB.roll_shop_rarity(GameState.rng, loc_index)
		var item_id := DB.random_item_id(GameState.rng)
		var price := int(round(float(DB.item_price(rarity)) * (1.0 + 0.1 * float(loc_index)) * GameState.ascension_price_mult()))
		offers.append({"item_id": item_id, "rarity": rarity, "price": price, "bought": false})


func _process(delta: float) -> void:
	t += delta
	var player = null
	if game != null and is_instance_valid(game):
		player = game.player
	near = player != null and is_instance_valid(player) and global_position.distance_to(player.global_position) < 130.0
	if hint != null:
		hint.visible = near
		if not allowed:
			hint.text = "ЛАВКА ЗАКРЫТА ДЛЯ ТЕБЯ"
			hint.add_theme_color_override("font_color", UIKit.MUTED)
		elif _has_available():
			hint.text = "E — открыть лавку"
			hint.add_theme_color_override("font_color", UIKit.ACCENT)
		else:
			hint.text = "ЛАВКА ПУСТА — ОБНОВИ АССОРТИМЕНТ"
			hint.add_theme_color_override("font_color", UIKit.MUTED)


func interact() -> bool:
	if not near:
		return false
	if not allowed:
		if game != null:
			game.toast("Теневой убийца и Кровавый маг не торгуют. Теневому убийце товар дают караваны, Кровавому магу — опыт.")
		Audio.sfx("click", -10.0)
		return true
	if game != null and game.has_method("open_shop"):
		Audio.sfx("click", -10.0, 1.1, 0.03)
		game.open_shop(self)
	return true


## Покупка товара из ассортимента. Коды: 1 — куплено, 0 — неверный индекс,
## 2 — торговля недоступна, 3 — инвентарь полон, 4 — не хватает золота, 5 — уже куплено.
func buy_offer(index: int) -> int:
	if index < 0 or index >= offers.size():
		return 0
	if not allowed:
		toast("Теневой убийца и Кровавый маг не торгуют")
		return 2
	var offer: Dictionary = offers[index]
	if bool(offer.get("bought", false)):
		return 5
	if GameState.items.size() >= GameState.MAX_ITEMS:
		toast("Инвентарь полон: продай или скрафти предмет")
		Audio.sfx("click", -12.0, 0.8)
		return 3
	var price := int(offer.get("price", 30))
	if GameState.gold < price:
		toast("Не хватает золота: нужно %d" % price)
		Audio.sfx("click", -12.0, 0.8)
		return 4
	if not GameState.spend_gold(price):
		return 4
	var item_id := str(offer.get("item_id", "fang"))
	var rarity := int(offer.get("rarity", 0))
	var code := GameState.add_item(item_id, rarity, "shop")
	if code != 1:
		GameState.add_gold(float(price))
		return 3
	offer["bought"] = true
	GameState.note_stat("items_bought", 1.0)
	toast("%s — %s" % [DB.item_name(item_id, rarity), DB.item_description(item_id, rarity)])
	if rarity >= DB.RARITY_NAMES.size() - 1:
		Audio.sfx("legendary", -5.0, 1.0, 0.02)
	else:
		Audio.sfx("item", -6.0)
	return 1


## Обновление ассортимента за золото (как reroll в Brotato).
func reroll_cost() -> int:
	return GameState.ascension_reroll_cost()


func reroll() -> int:
	if not allowed:
		return 2
	var cost := reroll_cost()
	if not GameState.spend_gold(cost):
		toast("Не хватает золота на обновление: нужно %d" % cost)
		Audio.sfx("click", -12.0, 0.8)
		return 4
	_roll_offers()
	GameState.note_stat("rerolls", 1.0)
	Audio.sfx("coin", -9.0, 1.1, 0.03)
	return 1


func _has_available() -> bool:
	for offer in offers:
		if not bool(offer.get("bought", false)):
			return true
	return false


func toast(text: String) -> void:
	if game != null and is_instance_valid(game) and game.has_method("toast"):
		game.toast(text)
