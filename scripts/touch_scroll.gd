class_name TouchScroll
extends Node
## One-finger drag scrolling for ScrollContainers on touch screens (cards and list rows are
## buttons, which would otherwise swallow the drag). While a finger drags a scroll area or
## starts on a panel, the camera doesn't pan, and a drag never presses the button it began on.

static var instance: TouchScroll

const DRAG_START := 10.0

var _scrolls: Array = []      # registered ScrollContainers
var _blockers: Array = []     # panels where a touch should never pan the camera
var _active: ScrollContainer
var _start := Vector2.ZERO
var _dist := 0.0
var _dragging := false
var _on_panel := false
var _held_button: BaseButton


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS


func register(s: ScrollContainer) -> void:
	_scrolls = _scrolls.filter(func(x): return is_instance_valid(x))
	_scrolls.append(s)


func register_blocker(c: Control) -> void:
	_blockers = _blockers.filter(func(x): return is_instance_valid(x))   # panels from a rebuilt UI are gone
	_blockers.append(c)


## True while the current touch belongs to the UI (the camera should ignore it).
## Set by other systems (build mode dragging furniture) to keep the camera still.
static var capture := false


static func owns_touch() -> bool:
	return capture or (instance != null and (instance._active != null or instance._on_panel))


static func _shown(c) -> bool:   # untyped: a panel from a rebuilt UI may already be freed
	return is_instance_valid(c) and c.is_visible_in_tree()


func _input(event: InputEvent) -> void:
	# the interface can be rebuilt mid-touch (changing language): forget panels that are gone
	if _active != null and not is_instance_valid(_active):
		_active = null
	if _held_button != null and not is_instance_valid(_held_button):
		_held_button = null
	if event is InputEventScreenTouch:
		if event.index != 0:
			return
		if event.pressed:
			_active = null
			_dist = 0.0
			_dragging = false
			_start = event.position
			_on_panel = _blockers.any(func(b): return _shown(b) and b.get_global_rect().has_point(event.position))
			for s in _scrolls:
				if _shown(s) and s.get_global_rect().has_point(event.position):
					_active = s   # later registrations (inner / topmost) win
		else:
			if _held_button:
				var b := _held_button
				_held_button = null
				# re-enable after the emulated mouse release has been ignored
				b.set_deferred("disabled", false)
			_active = null
			_on_panel = false
			_dragging = false
	elif event is InputEventScreenDrag and event.index == 0 and _active != null:
		_dist += event.relative.length()
		if not _dragging and _dist > DRAG_START:
			_dragging = true
			_cancel_press()
		if _dragging:
			var k: float = _active.get_global_transform().get_scale().x
			var rel: Vector2 = event.relative / maxf(k, 0.01)
			if _active.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				_active.scroll_horizontal -= int(round(rel.x))
			if _active.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				_active.scroll_vertical -= int(round(rel.y))
			get_viewport().set_input_as_handled()


## The finger is scrolling, not tapping: stop the button under it from firing on release.
func _cancel_press() -> void:
	for b in _active.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(_start):
			_held_button = b
			b.disabled = true
			return
