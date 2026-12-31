extends "res://main.gd"
# 하천, 다리, 하늘, 날씨, 파티클

const WATER_Y := -0.45
# 이름, 하늘 위, 지평선, 구름, 햇빛, 주변광, 안개, 비, 눈, 별, 물결
const WEATHERS = [
	["맑음", Color("3f7fd0"), Color("bfe0f5"), 0.25, 1.1, 0.6, 0.0, false, false, 0.0, 0.06],
	["흐림", Color("707c8a"), Color("b4bcc4"), 0.85, 0.45, 0.65, 0.008, false, false, 0.0, 0.08],
	["비", Color("46505e"), Color("8791a0"), 0.95, 0.3, 0.55, 0.015, true, false, 0.0, 0.1],
	["폭풍", Color("20252f"), Color("4a5260"), 1.0, 0.15, 0.4, 0.025, true, false, 0.0, 0.2],
	["눈", Color("8c98a8"), Color("dde3ea"), 0.8, 0.55, 0.8, 0.018, false, true, 0.0, 0.03],
	["안개", Color("9aa4ac"), Color("c8ced2"), 0.6, 0.35, 0.7, 0.07, false, false, 0.0, 0.03],
	["밤", Color("050a1e"), Color("1c2748"), 0.2, 0.12, 0.25, 0.004, false, false, 1.0, 0.05]]

var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var water_mat: ShaderMaterial
var rain: CPUParticles3D
var snow: CPUParticles3D
var splash: CPUParticles3D
var fireflies: CPUParticles3D
var title: Label
var current := 0
var flash := 0.0
var next_bolt := 3.0

func river_x(z: float) -> float:
	return 27.0 + sin(z * 0.12) * 2.0

func height(x: float, z: float) -> float:
	var d = absf(x - river_x(z))
	var h = super.height(x, z) * smoothstep(5.0, 9.0, d)
	return lerpf(-1.6, h, smoothstep(2.0, 5.0, d))

func _sky() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://sky.gdshader")
	var sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_sky_affect = 0.4
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)

func _nature() -> void:
	var st = Poly.begin()
	for i in 170:
		var a = rng.randf() * TAU
		var r = rng.randf_range(21.5, 39.0)
		var p = Vector3(cos(a) * r, 0, sin(a) * r)
		if (absf(p.x) < 3.0 and p.z > 0.0) or absf(p.x - river_x(p.z)) < 5.0 or (absf(p.z) < 3.0 and p.x > 0.0):
			continue
		p.y = height(p.x, p.z) - 0.1
		if i % 6 == 0:
			Poly.ball(st, p, rng.randf_range(0.4, 1.0), Color("8b8d88"))
			continue
		var k = rng.randf_range(0.8, 1.4)
		Poly.frustum(st, p, 0.3 * k, 0.22 * k, 1.4 * k, 6, Color("6e4a2b"))
		for j in 3:
			Poly.frustum(st, p + Vector3(0, (1.1 + j * 0.8) * k, 0), (1.6 - j * 0.4) * k, 0.0, 1.4 * k, 7, Color("2f7a3d").lightened(j * 0.07))
		var s = CylinderShape3D.new()
		s.radius = 0.4
		s.height = 3.0
		_solid(s, p + Vector3(0, 1.5, 0))
	for i in 72:
		var a = TAU * i / 72.0
		var p = Vector3(cos(a) * 20.0, 0.5, sin(a) * 20.0)
		if (absf(p.x) < 3.0 and p.z > 0.0) or (absf(p.z) < 3.0 and p.x > 0.0):
			continue
		Poly.box(st, p, Vector3(0.2, 1.0, 0.2), Color("8a6339"))
	for i in 250:
		var p = Vector3(rng.randf_range(-19, 19), 0, rng.randf_range(-19, 19))
		if p.length() > 7.0 and absf(p.x) > 2.0:
			Poly.frustum(st, p, 0.1, 0.0, 0.35, 4, Color("4f9140"))
			if i % 5 == 0:
				Poly.ball(st, p + Vector3(0, 0.38, 0), 0.09, Color.from_hsv(rng.randf(), 0.6, 1.0))
	# 다리
	var bx = river_x(0.0)
	for i in 23:
		Poly.box(st, Vector3(bx - 5.5 + i * 0.5, -0.07, 0), Vector3(0.47, 0.2, 3.0), Color("8a6339").darkened((i % 2) * 0.15))
	for side in [-1.45, 1.45]:
		Poly.box(st, Vector3(bx, 0.95, side), Vector3(11.0, 0.12, 0.12), Color("5a3b22"))
		for i in 7:
			Poly.box(st, Vector3(bx - 5.4 + i * 1.8, 0.45, side), Vector3(0.16, 1.1, 0.16), Color("5a3b22"))
		var rail = BoxShape3D.new()
		rail.size = Vector3(11.0, 1.2, 0.15)
		_solid(rail, Vector3(bx, 0.6, side))
	var deck = BoxShape3D.new()
	deck.size = Vector3(11.4, 0.2, 3.0)
	_solid(deck, Vector3(bx, -0.07, 0))
	Poly.node(st, self)

func _ready() -> void:
	super._ready()
	_river()
	_particles()
	_weather_ui()
	set_weather(0)
	_blend(1.0)

func _river() -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 160:
		for j in 8:
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u = (j + o.x) / 8.0
				var z = -40.0 + (i + o.y) * 0.5
				st.set_uv(Vector2(u, z))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(river_x(z) + (u - 0.5) * 8.0, WATER_Y, z))
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://water.gdshader")
	var m = MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = water_mat
	add_child(m)

func _emitter(amount: int, life: float, size: Vector3, col: Color, extents: Vector3, glow := false) -> CPUParticles3D:
	var p = CPUParticles3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	var mat = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	p.mesh = mesh
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.emitting = false
	add_child(p)
	return p

func _particles() -> void:
	rain = _emitter(1500, 1.0, Vector3(0.015, 0.55, 0.015), Color(0.7, 0.8, 1.0, 0.55), Vector3(18, 1, 18), true)
	rain.direction = Vector3.DOWN
	rain.spread = 2.0
	rain.initial_velocity_min = 14.0
	rain.initial_velocity_max = 18.0
	snow = _emitter(1200, 7.0, Vector3(0.07, 0.07, 0.07), Color.WHITE, Vector3(20, 1, 20), true)
	snow.direction = Vector3.DOWN
	snow.spread = 30.0
	snow.initial_velocity_min = 1.0
	snow.initial_velocity_max = 2.0
	snow.gravity = Vector3(0.3, -0.1, 0.1)
	splash = _emitter(60, 0.6, Vector3(0.08, 0.08, 0.08), Color(0.85, 0.95, 1.0, 0.8), Vector3(0.3, 0.05, 0.3))
	splash.direction = Vector3.UP
	splash.spread = 50.0
	splash.initial_velocity_min = 1.5
	splash.initial_velocity_max = 3.0
	fireflies = _emitter(80, 5.0, Vector3(0.06, 0.06, 0.06), Color(1.0, 0.95, 0.4), Vector3(17, 1, 17), true)
	fireflies.position.y = 1.5
	fireflies.spread = 180.0
	fireflies.gravity = Vector3.ZERO
	fireflies.initial_velocity_min = 0.2
	fireflies.initial_velocity_max = 0.6
	var fade = Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	for i in 6:
		var a = TAU * i / 6.0 + 0.3
		var pos = Vector3(cos(a) * 15.0, 0, sin(a) * 15.0)
		var smoke = _emitter(24, 4.0, Vector3(0.3, 0.3, 0.3), Color(0.75, 0.75, 0.75), Vector3(0.1, 0.05, 0.1))
		smoke.position = pos + Vector3(1.6, 5.3, -0.8).rotated(Vector3.UP, atan2(-pos.x, -pos.z))
		smoke.direction = Vector3.UP
		smoke.spread = 12.0
		smoke.initial_velocity_min = 0.5
		smoke.initial_velocity_max = 0.9
		smoke.gravity = Vector3(0.25, 0.1, 0)
		smoke.scale_amount_max = 2.0
		smoke.color_ramp = fade
		smoke.emitting = true

func _weather_ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	var box = VBoxContainer.new()
	layer.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.offset_left = -150
	box.offset_right = -16
	box.offset_top = 56
	var font = _font()
	title = Label.new()
	title.add_theme_font_override("font", font)
	box.add_child(title)
	for i in WEATHERS.size():
		var b = Button.new()
		b.text = "%d  %s" % [i + 1, WEATHERS[i][0]]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.pressed.connect(set_weather.bind(i))
		box.add_child(b)

func set_weather(i: int) -> void:
	current = i
	var w = WEATHERS[i]
	title.text = "날씨: " + w[0]
	rain.emitting = w[7]
	snow.emitting = w[8]
	fireflies.emitting = w[9] > 0.5
	var wind = 9.0 if i == 3 else 0.5
	rain.gravity = Vector3(wind, -9.8, 0)

func _blend(t: float) -> void:
	var w = WEATHERS[current]
	var top: Color = sky_mat.get_shader_parameter("top_color") if sky_mat.get_shader_parameter("top_color") != null else w[1]
	var hor: Color = env.fog_light_color if t < 1.0 else w[2]
	hor = hor.lerp(w[2], t)
	sky_mat.set_shader_parameter("top_color", top.lerp(w[1], t))
	sky_mat.set_shader_parameter("horizon_color", hor)
	for pair in [["cloud", w[3]], ["stars", w[9]]]:
		var old = sky_mat.get_shader_parameter(pair[0])
		sky_mat.set_shader_parameter(pair[0], lerpf(old if old != null else pair[1], pair[1], t))
	env.fog_light_color = hor
	env.fog_density = lerpf(env.fog_density, w[6], t)
	env.ambient_light_color = hor
	env.ambient_light_energy = lerpf(env.ambient_light_energy, w[5], t)
	sun.light_energy = lerpf(sun.light_energy, w[4], t)
	water_mat.set_shader_parameter("wave", w[10])

func _unhandled_input(ev: InputEvent) -> void:
	super._unhandled_input(ev)
	if ev is InputEventKey and ev.pressed and ev.physical_keycode >= KEY_1 and ev.physical_keycode <= KEY_7:
		set_weather(ev.physical_keycode - KEY_1)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_blend(minf(delta * 1.5, 0.99))
	var p = player.position
	rain.position = p + Vector3(0, 12, 0)
	snow.position = p + Vector3(0, 9, 0)
	var wet = p.y < WATER_Y and absf(p.x - river_x(p.z)) < 5.0
	splash.position = Vector3(p.x, WATER_Y, p.z)
	splash.emitting = wet and Vector2(player.velocity.x, player.velocity.z).length() > 0.5
	if current == 3:
		next_bolt -= delta
		if next_bolt <= 0.0:
			next_bolt = rng.randf_range(2.0, 7.0)
			flash = 1.0
	flash = maxf(0.0, flash - delta * 4.0)
	sky_mat.set_shader_parameter("flash", flash)
	sun.light_energy += flash * 0.5
