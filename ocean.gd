extends "res://rpg.gd"
# 깊은 수역, 잠수, 수심별 생태계, 화산지대, 사막지대

const DESERT := Vector2(800, -600)
const VOLCANO := Vector2(-700, -700)
# [중심, 반지름, 깊이]: 깊은 호수 2곳, 중간 깊이 연못 3곳
# (얕은 시냇물은 bigworld.gd의 노이즈 하천)
const BASINS = [
	[Vector2(-350, -350), 130.0, 28.0], [Vector2(500, 150), 100.0, 20.0],
	[Vector2(80, 110), 24.0, 6.0], [Vector2(-140, 70), 20.0, 5.0], [Vector2(160, -110), 22.0, 5.0]]
const CITIES = [
	{"type": "city", "name": "사막 도시 예정지", "pos": Vector2(800, -600), "radius": 80.0, "y": 3.0},
	{"type": "city", "name": "화산 도시 예정지", "pos": Vector2(-430, -620), "radius": 55.0, "y": 4.0}]
const WATERS = [
	{"name": "대하천", "pos": Vector2(-260, 0)}, {"name": "깊은 호수", "pos": Vector2(500, 150)},
	{"name": "심해", "pos": Vector2(1780, 0)}, {"name": "화산 분화구 가장자리", "pos": Vector2(-649, -700)}]
# [이름, 최소수심, 최대수심, 색, 크기, 속도, 공격, 형태]
const SPECIES = [
	["송사리", 0.6, 4.0, Color("b8c46a"), 0.3, 2.0, 0, "fish"],
	["비단잉어", 2.0, 10.0, Color("ff7a30"), 0.8, 1.5, 0, "fish"],
	["거북", 3.0, 18.0, Color("4f7d46"), 1.1, 1.0, 0, "turtle"],
	["참치", 8.0, 45.0, Color("45698f"), 1.6, 5.0, 0, "fish"],
	["상어", 10.0, 45.0, Color("77828c"), 2.8, 4.0, 10, "fish"],
	["해파리", 6.0, 90.0, Color("c78cff"), 0.9, 0.5, 0, "jelly"],
	["심해아귀", 28.0, 90.0, Color("3a2a33"), 1.8, 1.5, 14, "angler"],
	["고래", 28.0, 90.0, Color("35506b"), 9.0, 2.5, 0, "fish"]]

var dune := _noise(71, 0.018)
var creatures := []
var creature_wait := 0.0
var breath := 40.0
var travel_index := 0

func height(x: float, z: float) -> float:
	var h = super.height(x, z)
	var p = Vector2(x, z)
	var r = p.length()
	if r < 55.0:
		return h
	var rx = -260.0 + sin(z * 0.008) * 80.0
	h = lerpf(minf(h, -13.0), h, smoothstep(14.0, 34.0 + maxf(h, 0.0) * 1.5, absf(x - rx)))
	for b in BASINS:
		h = lerpf(minf(h, -b[2]), h, smoothstep(b[1] * 0.45, b[1] + maxf(h, 0.0) * 1.5, p.distance_to(b[0])))
	h = lerpf(h, 3.0 + absf(dune.get_noise_2d(x, z * 2.5)) * 10.0, 1.0 - smoothstep(260.0, 380.0, p.distance_to(DESERT)))
	var d = p.distance_to(VOLCANO)
	h = lerpf(h, 4.0, 1.0 - smoothstep(250.0, 350.0, d))
	if d < 250.0:
		h = 60.0 if d < 45.0 else h + 95.0 * pow(1.0 - d / 250.0, 1.6)
	for c in CITIES:
		h = lerpf(c.y, h, smoothstep(c.radius, c.radius * 1.6, p.distance_to(c.pos)))
	h = lerpf(h, -6.0, smoothstep(1150.0, 1280.0, r))
	h = lerpf(h, -35.0, smoothstep(1280.0, 1450.0, r))
	return lerpf(h, -75.0, smoothstep(1500.0, 1720.0, r))

func _ground_color(c: Vector3, steep: float) -> Color:
	var p = Vector2(c.x, c.z)
	if c.y < -1.0 and p.length() > 55.0:
		return Color("b9a878").lerp(Color("1c2a3a"), clampf(-c.y / 45.0, 0.0, 1.0))
	var d = p.distance_to(VOLCANO)
	if d < 320.0:
		if d < 250.0 and d > 40.0 and absf(dune.get_noise_2d(c.x * 0.6, c.z * 0.6)) < 0.035:
			return Color("ff5a14")
		return Color("3a3230") if steep > 0.6 else Color("2a2321")
	if p.distance_to(DESERT) < 350.0:
		return Color("e2c27a") if steep > 0.8 else Color("c99c5a")
	return super._ground_color(c, steep)

func _decorate(root: Node3D, body: StaticBody3D, key: Vector2i, o: Vector2) -> void:
	var mid = o + Vector2(32, 32)
	var desert = mid.distance_to(DESERT) < 360.0
	var ash = mid.distance_to(VOLCANO) < 320.0
	if not desert and not ash:
		super._decorate(root, body, key, o)
	var r = RandomNumberGenerator.new()
	r.seed = hash(key) + 9
	var st = Poly.begin()
	Poly.box(st, Vector3(0, -500, 0), Vector3.ONE * 0.1, Color.BLACK)
	for i in 70:
		var p = Vector3(o.x + r.randf() * CHUNK, 0, o.y + r.randf() * CHUNK)
		if Vector2(p.x, p.z).length() < 55.0:
			continue
		p.y = height(p.x, p.z)
		var depth = SEA_Y - p.y
		if depth > 28.0:
			if i % 4 == 0:
				Poly.frustum(st, p, 0.8, 0.1, r.randf_range(1.0, 4.0), 5, Color("232b38"))
				Poly.ball(st, p + Vector3(0.9, 0.5, 0), 0.18, Color("66ffe0"))
		elif depth > 9.0:
			var col = Color.from_hsv(r.randf_range(0.9, 1.1), 0.6, 0.8)
			for j in 3:
				Poly.frustum(st, p + Vector3(j * 0.4 - 0.4, 0, r.randf() * 0.5), 0.18, 0.07, r.randf_range(0.6, 1.8), 4, col)
		elif depth > 2.5:
			for j in 3:
				Poly.frustum(st, p + Vector3(j * 0.5, 0, r.randf()), 0.14, 0.0, minf(depth - 0.5, r.randf_range(1.5, 4.0)), 3, Color("2e6b3f"))
		elif depth > 0.2:
			for j in 4:
				Poly.frustum(st, p + Vector3(r.randf(), 0, r.randf()), 0.05, 0.0, depth + 0.9, 3, Color("7d9a3a"))
			if i % 3 == 0:
				Poly.frustum(st, Vector3(p.x, SEA_Y + 0.06, p.z), 0.6, 0.6, 0.05, 7, Color("3f8f45"))
		elif desert and i % 5 == 0:
			var k = r.randf_range(0.8, 1.6)
			Poly.frustum(st, p, 0.3 * k, 0.26 * k, 3.0 * k, 7, Color("3f7a46"))
			Poly.box(st, p + Vector3(0.6, 1.4, 0) * k, Vector3(0.9, 0.25, 0.25) * k, Color("3f7a46"))
			Poly.box(st, p + Vector3(0.95, 1.9, 0) * k, Vector3(0.25, 1.1, 0.25) * k, Color("3f7a46"))
		elif ash and i % 4 == 0:
			Poly.frustum(st, p, 0.7, 0.0, r.randf_range(0.8, 3.0), 5, Color("17120f"))
	Poly.node(st, root)

func _ready() -> void:
	super._ready()
	for c in CITIES:
		_marker(c)
		var st = Poly.begin()
		var stone = Color("b59a6a") if c.pos == DESERT else Color("55504c")
		for x in range(-2, 3):
			for z in range(-2, 3):
				if x != 0 and z != 0:
					Poly.box(st, Vector3(x * 16.0, 0.1, z * 16.0), Vector3(11, 0.3, 11), stone)
		for x in [-40.0, 40.0]:
			for z in [-40.0, 40.0]:
				Poly.frustum(st, Vector3(x, 0, z), 3.0, 2.4, 7.0, 8, stone.darkened(0.2))
		Poly.node(st, self, Vector3(c.pos.x, c.y, c.pos.y))
	# 분화구 용암과 연기
	var lava = Poly.begin()
	Poly.frustum(lava, Vector3.ZERO, 44.0, 44.0, 1.0, 24, Color("ff5a10"))
	var m = Poly.node(lava, self, Vector3(VOLCANO.x, 60.2, VOLCANO.y))
	var glow = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ff6a18")
	m.material_override = glow
	var smoke = _emitter(60, 12.0, Vector3.ONE * 6.0, Color(0.2, 0.18, 0.17, 0.6), Vector3(20, 1, 20))
	smoke.position = Vector3(VOLCANO.x, 66, VOLCANO.y)
	smoke.direction = Vector3.UP
	smoke.gravity = Vector3(1.0, 0.3, 0)
	smoke.initial_velocity_min = 3.0
	smoke.initial_velocity_max = 6.0
	smoke.emitting = true
	radar.draw.connect(func():
		var me = Vector2(player.position.x, player.position.z)
		for c in CITIES:
			radar.draw_circle((c.pos - me).rotated(pivot.rotation.y).limit_length(75), 5, Color.ORANGE))
	if DisplayServer.get_name() == "headless":
		for i in SPECIES.size():
			_creature(i, Vector3(5 * i, -5, 100))
		_creatures(0.1)
		for k in [Vector2i(13, -9), Vector2i(-11, -11), Vector2i(25, 0)]:
			_chunk(k)
		print("ocean self test done")

func _fin(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n = (b - a).cross(c - a).normalized()
	Poly.tri(st, a, b, c, col, a + n)
	Poly.tri(st, a, b, c, col, a - n)

func _creature(type: int, pos: Vector3) -> void:
	var s = SPECIES[type]
	var col: Color = s[3]
	var st = Poly.begin()
	if s[7] == "jelly":
		Poly.frustum(st, Vector3.ZERO, 0.5, 0.15, 0.4, 8, col)
		for i in 5:
			Poly.box(st, Vector3(cos(i * 1.26) * 0.3, -0.45, sin(i * 1.26) * 0.3), Vector3(0.04, 0.9, 0.04), col.lightened(0.3))
	else:
		var w = 0.45 if s[7] == "turtle" else 0.18
		var tall = 0.14 if s[7] == "turtle" else 0.25
		var ring = [Vector3(w, 0, 0), Vector3(0, tall, 0), Vector3(-w, 0, 0), Vector3(0, -tall, 0)]
		for i in 4:
			for end in [Vector3(0, 0, -0.55), Vector3(0, 0, 0.5)]:
				Poly.tri(st, ring[i], ring[(i + 1) % 4], end, col if i < 2 else col.lightened(0.35), Vector3.ZERO)
		_fin(st, Vector3(0, 0, 0.45), Vector3(0, 0.3, 0.8), Vector3(0, -0.25, 0.75), col.darkened(0.2))
		_fin(st, Vector3(0, tall * 0.8, -0.1), Vector3(0, tall + 0.22, 0.15), Vector3(0, tall * 0.6, 0.2), col.darkened(0.2))
		for x in [-1.0, 1.0]:
			_fin(st, Vector3(x * w * 0.8, 0, -0.15), Vector3(x * (w + 0.3), -0.08, 0.1), Vector3(x * w * 0.7, 0, 0.15), col)
			Poly.box(st, Vector3(x * w * 0.5, 0.06, -0.38), Vector3.ONE * 0.05, Color.BLACK)
		if s[7] == "angler":
			Poly.box(st, Vector3(0, 0.38, -0.55), Vector3(0.03, 0.4, 0.03), col)
			Poly.ball(st, Vector3(0, 0.6, -0.62), 0.08, Color("aaffee"))
	var node = Node3D.new()
	add_child(node)
	node.position = pos
	Poly.node(st, node)
	node.scale = Vector3.ONE * s[4]
	if s[7] == "angler":
		var l = OmniLight3D.new()
		l.light_color = Color("66ffe0")
		l.omni_range = 6.0
		node.add_child(l)
	creatures.append({"node": node, "type": type, "home": pos, "a": randf() * TAU, "bite": 0.0})

func _creatures(delta: float) -> void:
	var p = player.position
	for c in creatures.duplicate():
		var s = SPECIES[c.type]
		if c.home.distance_to(p) > 110.0:
			creatures.erase(c)
			c.node.queue_free()
			continue
		if s[6] > 0 and p.y < -2.0 and c.node.position.distance_to(p) < 16.0:
			c.home = c.home.move_toward(p, delta * s[5])
		var radius = 3.0 + s[4]
		c.a += delta * s[5] / radius
		c.node.position = c.home + Vector3(cos(c.a) * radius, sin(c.a * 2.0) * 0.4, sin(c.a) * radius)
		c.node.rotation.y = -c.a + PI
		c.bite -= delta
		if s[6] > 0 and c.bite <= 0.0 and c.node.position.distance_to(p + Vector3(0, 1, 0)) < 0.6 + s[4] * 0.5:
			c.bite = 1.5
			hp -= s[6]
			_say(s[0] + "의 공격!")

func _spawn_creature() -> void:
	var q = player.position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(8.0, 45.0)
	var depth = SEA_Y - height(q.x, q.z)
	if depth < 1.0:
		return
	var fit = []
	for i in SPECIES.size():
		if depth >= SPECIES[i][1] and depth <= SPECIES[i][2]:
			fit.append(i)
	if fit.is_empty():
		return
	var type = fit.pick_random()
	if type == 7 and creatures.any(func(c): return c.type == 7):
		return
	q.y = SEA_Y - randf_range(minf(0.6 + SPECIES[type][4] * 0.3, depth * 0.5), depth * 0.85)
	_creature(type, q)

func _touch_ui() -> void:
	super._touch_ui()
	var b = TouchScreenButton.new()
	var shape = RectangleShape2D.new()
	shape.size = Vector2(72, 72)
	b.shape = shape
	b.position = Vector2(150, get_viewport().get_visible_rect().size.y - 350)
	b.pressed.connect(_send.bind(KEY_Q, true))
	b.released.connect(_send.bind(KEY_Q, false))
	ui.add_child(b)
	_label(b, "잠수")

func _refresh() -> void:
	super._refresh()
	if panel_kind != "map":
		return
	for rect in panel.find_children("*", "TextureRect", true, false):
		rect.draw.connect(func():
			for c in CITIES:
				var q: Vector2 = (c.pos / MAP_E + Vector2.ONE) * 260.0
				rect.draw_circle(q, 5, Color.ORANGE)
				rect.draw_string(_font(), q + Vector2(7, 5), c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14))

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_T and under == null:
		var list = SITES + CITIES + WATERS
		travel_index = (travel_index + 1) % list.size()
		var q: Vector2 = list[travel_index].pos + Vector2(0, 8)
		_travel(Vector3(q.x, maxf(height(q.x, q.y), SEA_Y) + 1.0, q.y))
		_say(list[travel_index].name)
		return
	super._unhandled_input(ev)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_creatures(delta)
	if under != null:
		return
	var p = player.position
	creature_wait -= delta
	if creature_wait <= 0.0:
		creature_wait = 0.3
		if creatures.size() < 22:
			_spawn_creature()
	# 수영과 잠수: Space 상승, Q/Ctrl 하강, 입력이 없으면 수심 유지
	if p.y < SEA_Y - 0.6:
		var dive = _key(KEY_Q) + _key(KEY_CTRL) > 0.0
		if _key(KEY_SPACE) > 0.0:
			player.velocity.y = 6.0
		elif dive:
			player.velocity.y = -6.0
		else:
			player.velocity.y = clampf((-1.7 - p.y) * 2.0, 0.0, 1.5) if p.y > -2.5 else 0.0
		place.text += "  ·  수심 %dm (Q 잠수 / Space 상승)" % int(SEA_Y - p.y)
	# 산소: 머리가 잠기면 줄어든다
	if p.y + 1.6 < SEA_Y:
		breath = maxf(0.0, breath - delta)
		place.text += "  ·  산소 %d" % ceili(breath)
		if breath <= 0.0:
			hp -= 12.0 * delta
	else:
		breath = minf(40.0, breath + delta * 15.0)
	if Vector2(p.x, p.z).distance_to(VOLCANO) < 45.0 and p.y < 62.0:
		hp -= 40.0 * delta
	# 물속 시야: 깊을수록 어두워진다
	var cam = get_viewport().get_camera_3d()
	if cam != null and cam.global_position.y < SEA_Y:
		var k = clampf((SEA_Y - cam.global_position.y) / 35.0, 0.0, 1.0)
		env.fog_density = 0.035 + k * 0.02
		env.fog_light_color = Color("1f6f8a").lerp(Color("02060f"), k)
		env.ambient_light_color = env.fog_light_color
		sun.light_energy *= 1.0 - k * 0.5
