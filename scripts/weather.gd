class_name WeatherSystem
extends Node3D
## Seasons (3 days each) and daily weather: sunny, cloudy, rain, storm, fog and snow.
## Drives particles (rain, snow, falling leaves, blossom petals), lightning, fog,
## ambient sounds and the weather's effect on guests.

const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const DAYS_PER_SEASON := 3
const CHANCES := {
	"Spring": {"Sunny": 4, "Cloudy": 3, "Rain": 3},
	"Summer": {"Sunny": 6, "Cloudy": 2, "Storm": 2},
	"Autumn": {"Sunny": 2, "Cloudy": 3, "Rain": 3, "Fog": 2},
	"Winter": {"Snow": 5, "Cloudy": 2, "Sunny": 2, "Fog": 1},
}
## The Seaside Cafe has beach weather: heatwaves in summer, sea breezes all year, rarely snow.
const SEASIDE_CHANCES := {
	"Spring": {"Sunny": 4, "Cloudy": 2, "Rain": 2, "Windy": 2},
	"Summer": {"Heatwave": 4, "Sunny": 3, "Windy": 1, "Storm": 2},
	"Autumn": {"Windy": 3, "Cloudy": 2, "Rain": 3, "Sunny": 2},
	"Winter": {"Windy": 3, "Cloudy": 3, "Rain": 2, "Sunny": 1, "Snow": 1},
}
## guests: arrival rate; patience: how fast patience drains (lower = calmer); tips: tip bonus
const EFFECTS := {
	"Sunny": {"guests": 1.15, "patience": 1.0, "tips": 1.0, "clouds": 0.0, "text": "more guests out and about"},
	"Cloudy": {"guests": 1.0, "patience": 1.0, "tips": 1.0, "clouds": 0.5, "text": "a quiet, ordinary day"},
	"Rain": {"guests": 0.75, "patience": 0.85, "tips": 1.05, "clouds": 0.75, "text": "fewer guests, outdoor tables closed"},
	"Storm": {"guests": 0.6, "patience": 0.8, "tips": 1.1, "clouds": 0.95, "text": "few guests, outdoor tables closed"},
	"Fog": {"guests": 0.9, "patience": 0.95, "tips": 1.0, "clouds": 0.6, "text": "a hushed, misty day"},
	"Snow": {"guests": 0.7, "patience": 0.85, "tips": 1.15, "clouds": 0.7, "text": "fewer guests, outdoor tables closed, cozy tippers"},
	"Heatwave": {"guests": 1.25, "patience": 1.08, "tips": 1.0, "clouds": 0.0, "text": "a scorching beach day: crowds want cold drinks and desserts"},
	"Windy": {"guests": 0.85, "patience": 1.0, "tips": 1.0, "clouds": 0.3, "text": "a blustery sea breeze: umbrellas flapping, great surf"},
}

var game
var weather := "Sunny"
var tomorrow := "Sunny"
var rain: CPUParticles3D
var snow: CPUParticles3D
var leaves: CPUParticles3D
var petals: CPUParticles3D
var _rain_snd: AudioStreamPlayer
var _thunder_snd: AudioStreamPlayer
var _birds_snd: AudioStreamPlayer
var _crickets_snd: AudioStreamPlayer
var _wind_snd: AudioStreamPlayer
var _next_flash := 6.0
var flash := 0.0


func setup(g) -> void:
	game = g
	rain = _particles(1400, 0.9, _streak(), Color(0.75, 0.85, 1.0, 0.55), Vector3(0, -32, 0), 4.0, 0.0)
	snow = _particles(900, 9.0, _flake(0.09, Color.WHITE), Color(1, 1, 1, 0.95), Vector3(0.3, -1.3, 0), 0.6, 0.0)
	leaves = _particles(70, 7.0, _flake(0.18, Color.WHITE, true), Color.WHITE, Vector3(0.6, -1.1, 0.2), 1.0, 200.0)
	var leaf_ramp := Gradient.new()
	leaf_ramp.set_color(0, Color("e8792b"))
	leaf_ramp.set_color(1, Color("c9452f"))
	leaf_ramp.add_point(0.5, Color("f2c230"))
	leaves.color_initial_ramp = leaf_ramp
	petals = _particles(60, 7.0, _flake(0.12, Color.WHITE, true), Color("ffc4d8"), Vector3(0.5, -0.8, 0.2), 0.8, 180.0)
	_rain_snd = _loop("rain")
	_thunder_snd = _loop("thunder", false)
	_birds_snd = _loop("birds")
	_crickets_snd = _loop("crickets")
	_wind_snd = _loop("wind")


func season_for_day(d: int) -> String:
	return SEASONS[int((d - 1) / DAYS_PER_SEASON) % SEASONS.size()]


func season() -> String:
	return season_for_day(game.day)


func roll(for_day: int) -> String:
	var table: Dictionary = (SEASIDE_CHANCES if game.seaside() else CHANCES)[season_for_day(for_day)]
	var total := 0
	for k in table:
		total += table[k]
	var r := randi() % total
	for k in table:
		r -= table[k]
		if r < 0:
			return k
	return "Sunny"


## Called at the start of each day (and after loading).
func begin_day(saved_weather := "", saved_tomorrow := "") -> void:
	weather = saved_weather if EFFECTS.has(saved_weather) else (tomorrow if game.day > 1 and EFFECTS.has(tomorrow) else roll(game.day))
	if not game.seaside() and weather in ["Heatwave", "Windy"]:
		weather = "Sunny"     # (beach weather only at the Seaside Cafe)
	tomorrow = saved_tomorrow if EFFECTS.has(saved_tomorrow) else roll(game.day + 1)
	game.neighborhood.set_season(season())
	if game.neighborhood.beach:
		game.neighborhood.beach.wind = 1.0 if weather == "Windy" else (0.5 if weather == "Storm" else 0.15)
	if weather == "Heatwave":
		game.show_toast.call_deferred(tr("Heatwave! Beachgoers crowd in and cold dishes sell fast."), 3.5)
	elif weather == "Windy" and game.seaside():
		game.show_toast.call_deferred(tr("A windy day at the beach: great waves for the surfers."), 3.5)
	if game.tables != null:
		game.update_outdoor_closed()
		if game.outdoor_closed() and game.tables.any(game.outdoor_table):
			game.show_toast.call_deferred(tr("%s today: the outdoor tables are closed") % tr(weather), 3.5)


func effect(key: String) -> float:
	return float(EFFECTS[weather][key])


func icon_text() -> String:
	return tr("%s, %s") % [tr(season()), tr(weather).to_lower() if weather != "Storm" else tr("thunderstorm")]


func _process(delta: float) -> void:
	if game == null:
		return
	var focus: Vector3 = game.camera.focus
	for p in [rain, snow, leaves, petals]:
		p.global_position = focus + Vector3(0, 16, 2)
	var s := season()
	rain.emitting = weather in ["Rain", "Storm"]
	snow.emitting = weather == "Snow"
	leaves.emitting = (s == "Autumn" and weather != "Rain") or weather == "Windy"
	petals.emitting = s == "Spring" and weather != "Rain"
	var night: float = game.night_amount()
	_fade(_rain_snd, -8.0 if weather == "Storm" else (-12.0 if weather == "Rain" else -80.0), delta)
	_fade(_wind_snd, -10.0 if weather == "Windy" else (-16.0 if weather in ["Snow", "Storm", "Fog"] or s == "Autumn" else -80.0), delta)
	var birdy := weather in ["Sunny", "Cloudy", "Heatwave", "Windy"] and s != "Winter"
	_fade(_birds_snd, lerpf(-15.0, -80.0, night) if birdy else -80.0, delta)
	_fade(_crickets_snd, lerpf(-80.0, -19.0, night) if s in ["Summer", "Spring"] and weather != "Rain" else -80.0, delta)
	# lightning
	flash = maxf(flash - delta * 3.0, 0.0)
	if weather == "Storm":
		_next_flash -= delta
		if _next_flash <= 0.0:
			_next_flash = randf_range(7.0, 16.0)
			flash = 1.0
			var tw := create_tween()
			tw.tween_interval(randf_range(0.6, 1.8))
			tw.tween_callback(AudioManager.play_loop_once.bind("thunder"))


func _fade(p: AudioStreamPlayer, target_db: float, delta: float) -> void:
	p.volume_db = move_toward(p.volume_db, target_db, delta * 30.0)


## Applies the weather's tint to the day/night lighting computed by main.gd.
func apply_atmosphere(env: Environment, sun: DirectionalLight3D) -> void:
	var clouds := effect("clouds")
	var grey := Color(0.62, 0.66, 0.72)
	env.background_color = env.background_color.lerp(grey * env.background_color.get_luminance() * 1.6, clouds * 0.7)
	sun.light_energy *= 1.0 - clouds * 0.6
	sun.light_color = sun.light_color.lerp(Color(0.85, 0.88, 0.95), clouds * 0.5)
	var weather_fog := weather in ["Fog", "Snow", "Rain", "Storm"]
	# Medium and High: a light aerial haze on clear days too, so the street and longhouse fade
	# gently into the distance (depth, like a tropical afternoon)
	env.fog_enabled = weather_fog
	env.fog_light_color = Color(0.78, 0.8, 0.84).lerp(Color(0.2, 0.22, 0.3), game.night_amount())
	if not weather_fog:
		env.fog_light_color = Color("d8e4ea").lerp(Color("2a3050"), game.night_amount())
	env.fog_density = {"Fog": 0.011, "Snow": 0.005, "Rain": 0.0028, "Storm": 0.0045}.get(weather, 0.0)
	if weather == "Heatwave":
		# a bright, warm glare
		sun.light_energy *= 1.12
		sun.light_color = sun.light_color.lerp(Color(1.0, 0.86, 0.66), 0.35)
		env.background_color = env.background_color.lerp(Color(1.0, 0.86, 0.62) * env.background_color.get_luminance() * 1.5, 0.2)
	if flash > 0.0:
		# a soft glow rather than a full-screen strobe
		env.ambient_light_energy += flash * 0.4
		env.background_color = env.background_color.lerp(Color(0.9, 0.92, 1.0), flash * 0.3)


# ----------------------------------------------------------------- helpers
func _particles(amount: int, life: float, mesh: Mesh, color: Color, gravity: Vector3, vel: float, spin: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.mesh = mesh
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(34, 1, 26)
	p.direction = Vector3(0, -1, 0)
	p.spread = 12.0
	p.gravity = gravity
	p.initial_velocity_min = vel * 0.6
	p.initial_velocity_max = vel
	p.color = color
	if spin > 0.0:
		p.angular_velocity_min = -spin
		p.angular_velocity_max = spin
		p.particle_flag_rotate_y = true
	add_child(p)
	return p


func _streak() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(0.025, 0.7, 0.025)
	m.material = _particle_mat()
	return m


func _flake(size: float, _c: Color, flat := false) -> Mesh:
	var m: PrimitiveMesh
	if flat:
		m = BoxMesh.new()
		m.size = Vector3(size, 0.02, size * 0.7)
	else:
		m = SphereMesh.new()
		m.radius = size * 0.5
		m.height = size
		m.radial_segments = 6
		m.rings = 3
	m.material = _particle_mat()
	return m


func _particle_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	return mat


## Ambient loops (rain, wind, birds, crickets) and thunder live in the AudioManager autoload,
## so a scene reload reuses them instead of stacking new copies.
func _loop(snd: String, looping := true) -> AudioStreamPlayer:
	return AudioManager.loop(snd, "res://audio/%s.ogg" % snd, "Ambience", looping, -80.0 if looping else -6.0)
