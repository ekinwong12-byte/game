class_name Actor
extends Node3D
## Shared base for customers and staff: gets its character from BistroCharacterFactory,
## walks along waypoint paths, animates and can carry an item.
## Walking and idling are driven by BistroCharacterFactory.animate_character() every frame;
## special poses (sitting, cooking, picking up) override it via set_pose().

signal arrived

const CARRY_OFFSET := Vector3(0, 1.35, 0.55)
const PERSONAL_SPACE := 0.8

var game  # main.gd
var data: Dictionary = {}      # catalog entry (id, name, palette, gameplay_stats, ...)
var stats: Dictionary = {}     # gameplay_stats with defaults filled in
var base_speed := 3.0
var speed := 3.0
var model: Node3D
var anim: AnimationPlayer
var path: Array[Vector3] = []
var carried: Node3D
var pose := ""                 # "" = let the factory animate walking/idle
var _anim_time := 0.0


func setup_character(entry: Dictionary) -> void:
	data = entry
	stats = BistroCharacterFactory.stats_of(entry)
	model = game.factory.instantiate_entry(entry)
	add_child(model)
	if game.visuals:
		game.visuals.contact_shadow(self, Vector2(0.95, 0.95) * model.scale.x * 1.1)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	speed = base_speed * float(stats.walk_speed_mult)


func display_name() -> String:
	return tr(data.get("name", ""))


func set_pose(anim_name: String, loop := true) -> void:
	pose = anim_name
	if anim == null or anim_name == "" or not anim.has_animation(anim_name):
		return
	anim.speed_scale = 1.0
	anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	if anim.current_animation != anim_name:
		anim.play(anim_name, 0.2)


func walk(points: Array) -> void:
	position.y = 0.0   # standing up from a seat
	path.clear()
	for p in points:
		path.append(Vector3(p.x, 0.0, p.z))
	pose = ""
	if path.is_empty():
		arrived.emit()


func is_walking() -> bool:
	return not path.is_empty()


func face_toward(target: Vector3) -> void:
	var d := target - global_position
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = atan2(d.x, d.z)


func tick_move(delta: float) -> void:
	_anim_time += delta
	if not path.is_empty():
		var target := path[0]
		var to := target - position
		to.y = 0.0
		var dist := to.length()
		if dist > 40.0:
			# stairs / gate to another floor (they are built far off to the side): step straight there
			position = Vector3(target.x, 0.0, target.z)
			path.pop_front()
			if path.is_empty():
				arrived.emit()
			_place_bubble()
			return
		var step := speed * delta
		if dist > 0.001:
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(12.0 * delta, 0.0, 1.0))
		if dist <= step:
			position = Vector3(target.x, 0.0, target.z)
			path.pop_front()
			if path.is_empty():
				arrived.emit()
		else:
			var dir := to / dist
			position += dir * step
			if dist > 0.6:
				var side_step: Vector3 = _sidestep(dir) * delta
				if side_step != Vector3.ZERO and not game.is_blocked(position + side_step.normalized() * 0.3):
					position += side_step
	if pose == "":
		BistroCharacterFactory.animate_character(model, _anim_time, is_walking())
	_step_animation(delta)
	_place_bubble()


var _anim_acc := randf() * 0.07   # staggered, so characters don't all update on the same frame


## On low-end devices animations are advanced a few times a second instead of every frame,
## which saves a lot of CPU with dozens of characters on screen.
func _step_animation(delta: float) -> void:
	if anim == null:
		return
	var hz: int = game.anim_hz
	if hz <= 0:
		if anim.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		return
	if anim.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_anim_acc += delta
	if _anim_acc >= 1.0 / hz:
		anim.advance(_anim_acc)
		_anim_acc = 0.0


## Steer sideways around anyone in our way so characters don't walk through each other.
## Only the sideways part is applied, so nobody gets pushed backwards or stuck.
func _sidestep(dir: Vector3) -> Vector3:
	var push := Vector3.ZERO
	for other in game.all_actors():
		if other == self or not is_instance_valid(other):
			continue
		var d: Vector3 = position - other.position
		d.y = 0.0
		var len := d.length()
		if len < PERSONAL_SPACE and len > 0.001:
			push += d / len * (PERSONAL_SPACE - len)
		elif len <= 0.001:
			push += Vector3(dir.z, 0, -dir.x) * 0.2
	if push == Vector3.ZERO:
		return push
	var side := Vector3(-dir.z, 0, dir.x)
	return side * side.dot(push) * 6.0


static var _active_reactions := 0
const MAX_REACTIONS := 6
## Which drawn bubbles each reaction can show (assets/ui/reactions, cut from the reaction sheet by
## tools/cut_reactions.py); one is picked at random so it doesn't get repetitive.
const REACTION_ICONS := {
	"heart": ["heart_bubble", "hearts_bubble", "heart_sparkle", "face_happy", "face_yummy", "love_eyes"],   # enjoying the meal
	"meh": ["neutral", "face_sleep"],                                           # served, but slowly
	"star": ["star_bubble", "stars3", "star_spin", "face_starry", "thumbs_up"], # the table was served fast
	"storm": ["cloud_angry", "cloud_storm", "angry"],                           # leaving angry
	"levelup": ["sparkles2", "star_spin", "music"],                             # staff level-up
	"question": ["think_question", "think_dots", "cutlery2", "question2"],      # reading the menu
	"alert": ["hourglass", "alert2"],                                           # waiting too long for food
	"dizzy": ["cloud_dizzy", "cloud_cry", "cloud_rain"],                        # waiting too long in the queue
	"served": ["cloche", "soup"],                                               # food arrives
	"music": ["music"],                                                         # live music on the stage
}
static var _reaction_tex := {}


## Pops a speech bubble above the head: heart, star, storm, levelup, question, alert or dizzy.
## At most a few are on screen at once (and one per character); they run in real time so they
## never freeze in the air while the game is paused.
func react(kind: String) -> void:
	if _active_reactions >= MAX_REACTIONS or has_meta("reacting") or not REACTION_ICONS.has(kind):
		return
	var file: String = REACTION_ICONS[kind].pick_random()
	if not _reaction_tex.has(file):
		var path := "res://assets/ui/reactions/%s.png" % file
		_reaction_tex[file] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _reaction_tex[file]
	if tex == null:
		return
	_active_reactions += 1
	set_meta("reacting", true)
	var icon := Sprite3D.new()
	icon.texture = tex
	icon.pixel_size = 1.0 / float(tex.get_height())   # 1 m bubble: readable when zoomed out
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.shaded = false
	icon.no_depth_test = true          # always readable, even behind a wall or counter
	icon.render_priority = 10
	icon.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	icon.tree_exiting.connect(func(): _active_reactions -= 1)   # also when the guest leaves early
	# placed in world space every frame, right above the head (see _place_bubble), so it never
	# swings to the side when the character turns, and follows them when they sit or walk
	icon.top_level = true
	add_child(icon)
	_bubble = icon
	_bubble_rise = 0.0
	_place_bubble()
	icon.scale = Vector3.ONE * 0.05
	icon.modulate.a = 0.0
	# pop in (overshoot), bob up a little, hold, then shrink and fade
	var tw := Visuals.ui_tween(icon)
	tw.tween_property(icon, "scale", Vector3.ONE * 1.15, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(icon, "modulate:a", 1.0, 0.12)
	tw.tween_property(icon, "scale", Vector3.ONE, 0.1)
	tw.parallel().tween_property(self, "_bubble_rise", 0.18, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.35)
	tw.tween_property(icon, "scale", Vector3.ONE * 0.6, 0.25).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(icon, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func():
		remove_meta("reacting")
		if _bubble == icon:
			_bubble = null
		icon.queue_free())


var _bubble: Sprite3D
var _bubble_rise := 0.0
var _head_bone := -2
var _skeleton: Skeleton3D
## How far the top of the head (with hat) is above the head bone, at character scale 1.
const HEAD_TOP := 0.8
const HAT_EXTRA := {"toque_tall": 0.55, "tophat_tall": 0.6, "toque_med": 0.4, "tophat": 0.4,
	"baker_puff": 0.25, "crown": 0.25, "cowboy": 0.2, "sunhat": 0.15, "beret": 0.08, "cap": 0.08}


## Keeps the reaction bubble centred right above the head (and hat).
func _place_bubble() -> void:
	if _bubble == null or not is_instance_valid(_bubble):
		return
	if _head_bone == -2:
		_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D if model else null
		_head_bone = _skeleton.find_bone("head") if _skeleton else -1
	var k: float = model.global_transform.basis.get_scale().y if model else 1.0
	var head: Vector3
	if _skeleton and _head_bone >= 0:
		head = (_skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone)).origin
	else:
		head = global_position + Vector3(0, 1.25 * k, 0)
	var top := (HEAD_TOP + float(HAT_EXTRA.get(str(data.get("hat", "none")), 0.0))) * k
	# the bubble is 1 m tall: its centre sits half a bubble above the head, plus a gap that keeps
	# its tail clear of the patience bar
	_bubble.global_position = head + Vector3(0, top + 0.75 + _bubble_rise, 0)


func carry(item: Node3D) -> void:
	carried = item
	if item.get_parent():
		item.get_parent().remove_child(item)
	add_child(item)
	item.position = CARRY_OFFSET
	item.rotation = Vector3.ZERO


func drop() -> Node3D:
	var item := carried
	carried = null
	if item and item.get_parent() == self:
		remove_child(item)
	return item
