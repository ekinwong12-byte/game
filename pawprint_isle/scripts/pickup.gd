extends Node3D
## Something lying on the ground you can pick up: fruit, shells, branches, wild flowers.
## If save_key is set the item stays picked up for the rest of the day.

var item_id := ""
var save_key := ""
var reach := 1.4
var _model: Node3D
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	_model = Models.build_item_prop(item_id)
	add_child(_model)
	_t = randf() * 10.0


func _process(delta: float) -> void:
	_t += delta
	if Data.item(item_id)["kind"] != "flower":
		_model.rotation.y = sin(_t * 0.7) * 0.3


func get_prompt() -> String:
	var kind := str(Data.item(item_id)["kind"])
	return ("Pick the " if kind == "flower" else "Pick up the ") + Data.item_name(item_id)


func interact(player) -> void:
	if not Game.add_item(item_id):
		return
	Sound.play("pickup", -3.0)
	if save_key != "":
		Game.mark_today(save_key)
	if has_meta("planted_key") and Game.world != null:
		Game.world.unplant(str(get_meta("planted_key")))
	var first: bool = int(Game.journal.get(item_id, 0)) == 1
	Game.toast.emit("Got a %s!%s" % [Data.item_name(item_id), "  (New in your journal!)" if first and Data.item(item_id)["kind"] == "shell" else ""])
	if player.has_method("celebrate") and first:
		player.celebrate()
	queue_free()


## Drops in from [code]from[/code] (e.g. a tree crown) to [code]to[/code] on the ground with a bounce.
func drop(from: Vector3, to: Vector3) -> void:
	global_position = from
	get_tree().create_timer(0.3).timeout.connect(Sound.play.bind("pop", -8.0))
	var tw := create_tween()
	tw.tween_property(self, "global_position", to + Vector3(0, 0.05, 0), 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
