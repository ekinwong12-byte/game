extends CharacterBody3D
## An animal neighbour. Wanders around near home, chats, accepts one gift a day,
## and gives you presents as you become friends.

var data: Dictionary = {}
var reach := 2.0
var model: Node3D
var _t := 0.0
var _goal := Vector3.ZERO
var _wait := 0.0
var _talking := false
var _bubble: Label3D
var _is_shopkeeper := false


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("villager")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_is_shopkeeper = str(data.get("id", "")) == "hazel"
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.1
	shape.shape = cap
	shape.position.y = 0.55
	add_child(shape)
	model = Models.build_critter(data)
	add_child(model)
	var tag := Label3D.new()
	tag.text = str(data.get("name", ""))
	tag.font_size = 40
	tag.outline_size = 10
	tag.pixel_size = 0.006
	tag.modulate = Color(0.4, 0.27, 0.2)
	tag.outline_modulate = Color(1, 0.97, 0.9)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 1.6, 0)
	add_child(tag)
	_bubble = Label3D.new()
	_bubble.font_size = 44
	_bubble.outline_size = 12
	_bubble.pixel_size = 0.006
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.position = Vector3(0, 1.9, 0)
	_bubble.modulate = Color(0.95, 0.45, 0.55)
	_bubble.outline_modulate = Color.WHITE
	add_child(_bubble)
	_t = randf() * 10.0
	_wait = randf_range(1.0, 4.0)
	_goal = global_position


func _home() -> Vector3:
	var h: Vector2 = data.get("home", Vector2.ZERO)
	return Vector3(h.x, 0, h.y)


func _physics_process(delta: float) -> void:
	_t += delta
	var move := 0.0
	if _talking or _is_shopkeeper:
		velocity = Vector3.ZERO
		if _talking and Game.player != null:
			var d: Vector3 = Game.player.global_position - global_position
			model.rotation.y = lerp_angle(model.rotation.y, atan2(d.x, d.z), clampf(delta * 8.0, 0.0, 1.0))
	else:
		_wait -= delta
		var to := _goal - global_position
		to.y = 0
		if to.length() > 0.2 and _wait <= 0.0:
			var dir := to.normalized()
			velocity = dir * 1.4
			move = 0.45
			model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), clampf(delta * 6.0, 0.0, 1.0))
			if Game.island != null and not Game.island.is_walkable(global_position.x + dir.x, global_position.z + dir.z):
				_goal = global_position
		else:
			velocity = Vector3.ZERO
			if _wait <= 0.0:
				_wait = randf_range(2.0, 7.0)
				_pick_goal()
		move_and_slide()
		if get_slide_collision_count() > 0 and randf() < 0.05:
			_pick_goal()
	if Game.island != null:
		global_position.y = Game.island.height_at(global_position.x, global_position.z)
	Models.animate(model, _t, move)
	_bubble.text = "♥" if _talking and Game.hearts(str(data.get("id", ""))) >= 3 else ""


func _pick_goal() -> void:
	var base := _home() + Vector3(0, 0, 3.5)
	# Sometimes they wander to the plaza to hang out.
	if randf() < 0.25:
		base = Vector3(randf_range(-4, 4), 0, randf_range(1, 5))
	for i in range(8):
		var p := base + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		if Game.island != null and Game.island.is_grass(p.x, p.z):
			_goal = p
			return


func get_prompt() -> String:
	if _is_shopkeeper:
		return "Shop with " + str(data["name"])
	return "Talk to " + str(data["name"])


func interact(_player) -> void:
	if _is_shopkeeper:
		Game.hud.open_shop()
		return
	_talking = true
	_talk_menu(_greeting())


func _fill(line: String) -> String:
	return line.replace("{name}", Game.player_name).replace("{cp}", str(data.get("catchphrase", "")))


func _greeting() -> String:
	var vid := str(data["id"])
	if not Game.did_today("talk_" + vid):
		Game.mark_today("talk_" + vid)
		Game.add_friendship(vid, 2)
		return _fill(Data.GREETINGS[Game.part_of_day()])
	var lines: Array = Data.LINES[str(data["personality"])]
	return _fill(lines[randi() % lines.size()])


func _talk_menu(first_line: String) -> void:
	Game.hud.show_dialogue(str(data["name"]), data["shirt"], [first_line], ["Let's chat!", "Here's a gift", "See you!"], _on_choice)


func _on_choice(i: int) -> void:
	match i:
		0:
			var lines: Array = Data.LINES[str(data["personality"])]
			var vid := str(data["id"])
			var extra := ""
			var h: int = Game.hearts(vid)
			if h >= 4:
				extra = _fill("You're my best friend on this island, {name}! {cp}!")
			elif h >= 2:
				extra = _fill("I'm really glad you moved here, {name}.")
			var say := [_fill(lines[randi() % lines.size()])]
			if extra != "":
				say.append(extra)
			if not Game.did_today("chat_" + vid):
				Game.mark_today("chat_" + vid)
				Game.add_friendship(vid, 3)
			Game.hud.show_dialogue(str(data["name"]), data["shirt"], say, [], _done)
		1:
			if Game.did_today("gift_" + str(data["id"])):
				Game.hud.show_dialogue(str(data["name"]), data["shirt"], [_fill(Data.GIFT_AGAIN)], [], _done)
				return
			Game.hud.open_bag("gift", _on_gift)
		_:
			_done(-1)


func _on_gift(item_id: String) -> void:
	if item_id == "":
		_done(-1)
		return
	var vid := str(data["id"])
	Game.remove_item(item_id, 1)
	Game.mark_today("gift_" + vid)
	var loved := str(Data.item(item_id)["kind"]) == str(data.get("likes", "")) or int(Data.item(item_id)["price"]) >= 1000
	Game.add_friendship(vid, 8 if loved else 4)
	var pool: Array = Data.GIFT_LOVE if loved else Data.GIFT_LIKE
	var line := _fill(str(pool[randi() % pool.size()])).replace("{item}", Data.item_name(item_id))
	Models.cheer(model)
	var lines := [line]
	var reward := _check_reward()
	if reward != "":
		lines.append(_fill("Oh! And {name}... I made this for you. Please take it, {cp}!"))
	Game.hud.show_dialogue(str(data["name"]), data["shirt"], lines, [], _after_gift.bind(reward))


func _after_gift(_i: int, reward: String) -> void:
	if reward != "" and Game.add_item(reward):
		Game.hud.show_catch(reward, "%s gave you a %s!" % [data["name"], Data.item_name(reward)])
	_done(-1)


## A present when friendship passes a milestone (once each).
func _check_reward() -> String:
	var vid := str(data["id"])
	for r in Data.FRIEND_REWARDS:
		var k := "%s:%d" % [vid, int(r["at"])]
		if Game.friend_points(vid) >= int(r["at"]) and not Game.rewards_given.has(k):
			Game.rewards_given[k] = true
			var items: Array = r["items"]
			return str(items[randi() % items.size()])
	return ""


func _done(_i: int) -> void:
	_talking = false
	_wait = randf_range(1.0, 3.0)
