class_name SkyClock
extends Node3D
## Sun, ambient light and sky colour that follow the real local clock.
## Lamps and fireflies ask night_amount() to know when to glow.

## hour -> [sky colour, sun colour, sun energy, ambient colour]
const KEYS := [
	[0.0, Color(0.06, 0.08, 0.2), Color(0.5, 0.6, 1.0), 0.25, Color(0.3, 0.35, 0.6)],
	[4.5, Color(0.08, 0.1, 0.24), Color(0.5, 0.6, 1.0), 0.25, Color(0.32, 0.36, 0.6)],
	[6.0, Color(0.98, 0.7, 0.6), Color(1.0, 0.75, 0.6), 0.7, Color(0.7, 0.6, 0.65)],
	[8.0, Color(0.55, 0.8, 0.98), Color(1.0, 0.96, 0.88), 1.15, Color(0.75, 0.78, 0.85)],
	[16.0, Color(0.55, 0.8, 0.98), Color(1.0, 0.95, 0.85), 1.15, Color(0.75, 0.78, 0.85)],
	[18.0, Color(1.0, 0.65, 0.45), Color(1.0, 0.65, 0.4), 0.85, Color(0.75, 0.6, 0.6)],
	[19.5, Color(0.35, 0.25, 0.45), Color(0.8, 0.55, 0.7), 0.45, Color(0.45, 0.4, 0.62)],
	[21.0, Color(0.06, 0.08, 0.2), Color(0.5, 0.6, 1.0), 0.25, Color(0.3, 0.35, 0.6)],
	[24.0, Color(0.06, 0.08, 0.2), Color(0.5, 0.6, 1.0), 0.25, Color(0.3, 0.35, 0.6)],
]

var sun := DirectionalLight3D.new()
var env := Environment.new()
var world_env := WorldEnvironment.new()
var _night := 0.0


func _ready() -> void:
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	world_env.environment = env
	add_child(world_env)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	_apply(Game.hour())


func _process(_delta: float) -> void:
	_apply(Game.hour())


func night_amount() -> float:
	return _night


func _apply(h: float) -> void:
	var a: Array = KEYS[0]
	var b: Array = KEYS[1]
	for i in range(KEYS.size() - 1):
		if h >= float(KEYS[i][0]) and h <= float(KEYS[i + 1][0]):
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var t := clampf((h - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	var sky: Color = (a[1] as Color).lerp(b[1], t)
	var sun_col: Color = (a[2] as Color).lerp(b[2], t)
	var energy := lerpf(float(a[3]), float(b[3]), t)
	var amb: Color = (a[4] as Color).lerp(b[4], t)
	env.background_color = sky
	env.fog_light_color = sky.lerp(Color.WHITE, 0.2)
	env.ambient_light_color = amb
	sun.light_color = sun_col
	sun.light_energy = energy
	# The sun swings across the sky; at night the "sun" is a soft moon from the other side.
	var day_t := clampf((h - 6.0) / 12.0, 0.0, 1.0)
	var elev := deg_to_rad(lerpf(30.0, 60.0, sin(day_t * PI)))
	var azim := deg_to_rad(lerpf(-60.0, 60.0, day_t))
	if h < 6.0 or h > 18.5:
		elev = deg_to_rad(55.0)
		azim = deg_to_rad(20.0)
	sun.rotation = Vector3(-elev, azim, 0)
	_night = 1.0 - smoothstep(0.25, 0.9, energy)
	if Game.island != null:
		Game.island.set_night(_night)
