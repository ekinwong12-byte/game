class_name PerfTuner
extends Node
## Picks graphics settings that suit the device, and keeps the game smooth and cool.
##
## Modes (Settings > Graphics): Auto (recommended), Low, Medium, High.
## Auto classifies the device from its graphics chip, CPU cores and memory as low-end, mid-range
## or high-end, starts from the matching preset, then watches the real frame rate: if the
## device can't keep up it lowers the 3D resolution step by step (and then the preset), and when
## there is headroom it raises it again. Phones never run above 30 fps in Auto, which keeps
## them from heating up; desktop browsers and computers get 60.

const MODE_NAMES := ["Auto (recommended)", "Low (older phones)", "Medium", "High"]
const TIER_NAMES := ["low-end", "mid-range", "high-end"]
const SCALE_MIN := 0.5

var game
var mode := 0
var tier := 1                 # detected device class
var quality := 1              # preset in use: 0 low, 1 medium, 2 high
var scale_cap := 1.0          # highest 3D resolution scale Auto may use
var scale := 1.0
var adapter := ""

var _samples: Array = []      # recent fps readings
var _sample_t := 0.0
var _slow_t := 0.0
var _fast_t := 0.0
var _raised_at := -1000.0     # when Auto last raised the resolution (seconds of play)
var _clock := 0.0


func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	tier = detect_tier()
	game.get_window().size_changed.connect(func(): _set_scale(scale))


func is_phone() -> bool:
	return game.is_mobile() or DisplayServer.is_touchscreen_available()


## Classifies the device: 0 low-end, 1 mid-range, 2 high-end.
func detect_tier() -> int:
	adapter = (RenderingServer.get_video_adapter_vendor() + " " + RenderingServer.get_video_adapter_name()).strip_edges()
	var a := adapter.to_lower()
	var cores := OS.get_processor_count()
	var mem_gb := float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	var t := 1
	var low_gpu := ["mali-4", "mali-t", "mali-g31", "mali-g51", "mali-g52", "mali-g57", "mali-g68",
		"powervr", "adreno (tm) 3", "adreno (tm) 4", "adreno (tm) 50", "adreno (tm) 51", "adreno (tm) 52",
		"adreno (tm) 53", "adreno (tm) 60", "adreno (tm) 61", "swiftshader", "llvmpipe", "software", "vivante"]
	var high_gpu := ["adreno (tm) 7", "adreno (tm) 8", "adreno (tm) 66", "adreno (tm) 65", "adreno (tm) 64",
		"mali-g71", "mali-g72", "mali-g76", "mali-g77", "mali-g78", "mali-g710", "mali-g715", "mali-g720",
		"immortalis", "xclipse", "apple", "nvidia", "geforce", "radeon", "amd", "intel(r) arc", "iris"]
	if low_gpu.any(func(k): return k in a):
		t = 0
	elif high_gpu.any(func(k): return k in a):
		t = 2
	# few cores or little memory always means a cautious start
	if cores > 0 and cores <= 4:
		t = mini(t, 0)
	elif mem_gb > 0.0 and mem_gb < 3.5:
		t = mini(t, 0 if mem_gb < 2.5 else 1)
	if t == 2 and is_phone():
		t = 2   # high-end phone: Medium look at full resolution (see apply_mode)
	return t


func set_mode(m: int) -> void:
	mode = clampi(m, 0, 3)
	_samples.clear()
	_slow_t = 0.0
	_fast_t = 0.0
	if mode == 0:
		# Auto: low-end -> Low, mid-range -> Medium at 80%, high-end phone -> Medium at full
		# resolution, high-end computer -> High
		if tier == 0:
			_apply(0, 0.6)
		elif tier == 1:
			_apply(1, 0.8)
		elif is_phone():
			_apply(1, 1.0)
		else:
			_apply(2, 1.0)
	else:
		_apply(mode - 1, [0.6, 0.8, 1.0][mode - 1])


func _apply(q: int, s: float) -> void:
	quality = q
	scale_cap = s
	scale = s
	game.set_quality(q)
	_set_scale(s)


func _set_scale(s: float) -> void:
	scale = clampf(s, SCALE_MIN, scale_cap)
	game.get_viewport().scaling_3d_scale = final_scale(scale)


## Settings > Resolution: 0 Auto (the Graphics setting decides), or the 3D picture's height
## (720p / 900p / 1080p, never more than the screen itself). Menus always stay sharp.
const RES_HEIGHTS := [0, 720, 900, 1080]
var res_choice := 0


func set_resolution(i: int) -> void:
	res_choice = clampi(i, 0, RES_HEIGHTS.size() - 1)
	_samples.clear()
	_set_scale(scale)


func final_scale(s: float) -> float:
	if res_choice == 0 or game == null:
		return s
	var px: Vector2 = Vector2(game.get_window().size)
	var lines := minf(px.x, px.y)        # the short side: 1080p = 1080 lines in landscape
	if lines <= 0.0:
		return s
	return clampf(float(RES_HEIGHTS[res_choice]) / lines, 0.25, 1.0)


func resolution_text() -> String:
	var px: Vector2 = Vector2(game.get_window().size) * float(game.get_viewport().scaling_3d_scale)
	return "%d x %d" % [int(px.x), int(px.y)]


func describe() -> String:
	return tr("This device: %s (%s)") % [tr(TIER_NAMES[tier]), adapter if adapter != "" else tr("unknown graphics")]


## Auto mode: adapt the 3D resolution (and if needed the preset) to the measured frame rate.
func _process(delta: float) -> void:
	if mode != 0 or game == null or res_choice != 0:
		return
	# only judge while the game is actually running (not paused / idle-throttled / in menus)
	if Engine.time_scale == 0.0 or game.get_tree().paused or Engine.max_fps != game.target_fps():
		_samples.clear()
		return
	var real := delta / maxf(Engine.time_scale, 0.001)
	_clock += real
	_sample_t += real
	if _sample_t < 0.5:
		return
	_sample_t = 0.0
	_samples.append(Engine.get_frames_per_second())
	if _samples.size() > 8:
		_samples.pop_front()
	if _samples.size() < 6:
		return
	var avg := 0.0
	for v in _samples:
		avg += v
	avg /= _samples.size()
	var target := float(game.target_fps())
	if target <= 0.0:
		target = 60.0
	if avg < target * 0.85:
		_fast_t = 0.0
		_slow_t += 0.5
		if scale > SCALE_MIN + 0.01 and _slow_t >= 2.0:
			# too slow soon after going up: that level is too much, so never go back up to it
			# (bouncing between two resolutions looked like the picture flickering)
			if _clock - _raised_at < 40.0:
				scale_cap = maxf(scale - 0.1, SCALE_MIN)
			_set_scale(scale - 0.1)
			_samples.clear()
			_slow_t = 0.0
		elif scale <= SCALE_MIN + 0.01 and _slow_t >= 6.0 and quality > 0:
			# still too slow at the lowest resolution: step the preset down
			_apply(quality - 1, [0.6, 0.8, 1.0][quality - 1])
			_set_scale(SCALE_MIN + 0.1)
			_samples.clear()
			_slow_t = 0.0
	elif avg >= target * 0.97:
		_slow_t = 0.0
		_fast_t += 0.5
		if scale < scale_cap - 0.01 and _fast_t >= 20.0:
			_set_scale(scale + 0.1)
			_raised_at = _clock
			_fast_t = 0.0
	else:
		_slow_t = 0.0
		_fast_t = 0.0
