extends Node2D
## Лавка: два предмета за золото. Недоступна Мародёру и Аскету.

var game: Node
var offers: Array[Dictionary] = []
var allowed := true
var near := false
var t := 0.0

var hint: Label
var icon_nodes: Array[Sprite2D] = []
var price_labels: Array[Label] = []


func setup(game_ref: Node, offer_list: Array, allowed_value: bool) -> void:
	game = game_ref
	allowed = allowed_value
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

	for i in offers.size():
		var x := -32.0 if i == 0 else 32.0
		var icon := Sprite2D.new()
		icon.texture = load("res://art/pickup_item.svg")
		icon.position = Vector2(x, -118)
		icon.scale = Vector2(1.1, 1.1)
		add_child(icon)
		icon_nodes.append(icon)

		var price := Label.new()
		price.add_theme_font_size_override("font_size", 13)
		price.position = Vector2(x - 46, -96)
		price.size = Vector2(92, 20)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(price)
		price_labels.append(price)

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

	_update_visuals()


func _process(delta: float) -> void:
	t += delta
	for i in icon_nodes.size():
		icon_nodes[i].position.y = -118.0 + sin(t * 2.2 + i) * 3.0
	var player = null
	if game != null and is_instance_valid(game):
		player = game.player
	near = player != null and is_instance_valid(player) and global_position.distance_to(player.global_position) < 120.0
	if hint != null:
		hint.visible = near
		if not allowed:
			hint.text = "ЛАВКА ЗАКРЫТА ДЛЯ ТЕБЯ"
			hint.add_theme_color_override("font_color", UIKit.MUTED)
		elif _has_available():
			hint.text = "E — купить"
			hint.add_theme_color_override("font_color", UIKit.ACCENT)
		else:
			hint.text = "ЛАВКА ПУСТА"
			hint.add_theme_color_override("font_color", UIKit.MUTED)


func interact() -> bool:
	if not near:
		return false
	if not allowed:
		if game != null:
			game.toast("Мародёр и Аскет не торгуют. Мародёру товар дают караваны, Аскету — опыт.")
		Audio.sfx("click", -10.0)
		return true
	var idx := -1
	for i in offers.size():
		if not bool(offers[i].get("bought", false)):
			idx = i
			break
	if idx < 0:
		if game != null:
			game.toast("Лавка пуста")
		return true
	if GameState.items.size() >= GameState.MAX_ITEMS:
		if game != null:
			game.toast("Инвентарь полон: освободи место или скрафти предмет")
		Audio.sfx("click", -12.0, 0.8)
		return true
	var price := int(offers[idx].get("price", 30))
	if GameState.gold < price:
		if game != null:
			game.toast("Не хватает золота: нужно %d" % price)
		Audio.sfx("click", -12.0, 0.8)
		return true
	if not GameState.spend_gold(price):
		return true
	var item_id := str(offers[idx].get("item_id", "fang"))
	var rarity := int(offers[idx].get("rarity", 0))
	var code := GameState.add_item(item_id, rarity, "shop")
	if code != 1:
		GameState.add_gold(price)
		return true
	offers[idx]["bought"] = true
	if game != null:
		game.toast("%s — %s" % [DB.item_name(item_id, rarity), DB.item_description(item_id, rarity)])
	Audio.sfx("item", -6.0)
	_update_visuals()
	return true


func _has_available() -> bool:
	for offer in offers:
		if not bool(offer.get("bought", false)):
			return true
	return false


func _update_visuals() -> void:
	for i in offers.size():
		var offer: Dictionary = offers[i]
		var item_id := str(offer.get("item_id", "fang"))
		var rarity := int(offer.get("rarity", 0))
		var bought := bool(offer.get("bought", false))
		if i < icon_nodes.size():
			var icon := icon_nodes[i]
			icon.modulate = DB.item_color(item_id, rarity)
			if bought:
				icon.modulate = Color(0.35, 0.35, 0.38, 0.35)
		if i < price_labels.size():
			var price := price_labels[i]
			if bought:
				price.text = "КУПЛЕНО"
				price.add_theme_color_override("font_color", UIKit.MUTED)
			else:
				price.text = "%d ◈" % int(offer.get("price", 30))
				price.add_theme_color_override("font_color", UIKit.GOLD)
