extends "res://game.gd"
# 초대형 월드: 청크 스트리밍, 바다/산맥/강/연못/숲/꽃밭/초원, 동굴, 물리

const CHUNK := 64
const VIEW := 4
const SEA_Y := -0.6
# 도시/마을/던전 기반: 여기에 항목을 추가하면 땅이 평탄해지고 표지석이 생긴다
const SITES = [
	{"type": "village", "name": "시작 마을", "pos": Vector2(0, 0), "radius": 0.0},
	{"type": "city", "name": "왕도 예정지", "pos": Vector2(420, 260), "radius": 90.0},
	{"type": "village", "name": "항구 마을 예정지", "pos": Vector2(-900, 700), "radius": 50.0},
	{"type": "cave", "name": "속삭임 동굴", "pos": Vector2(-90, -110), "radius": 14.0},
	{"type": "dungeon", "name": "잊힌 던전", "pos": Vector2(230, -380), "radius": 20.0}]

var hills := _noise(11, 0.008)
var ridge := _noise(23, 0.004)
var mask := _noise(37, 0.0016)
var flow := _noise(41, 0.0025)
var pond := _noise(53, 0.012)
var biome := _noise(67, 0.006)
var chunks := {}
var under: Node3D
var back := Vector3.ZERO
var sea: MeshInstance3D
var place: Label
var site_index := 0

func _noise(s: int, f: float) -> FastNoiseLite:
	var n = FastNoiseLite.new()
	n.seed = s
	n.frequency = f
	return n

func height(x: float, z: float) -> float:
	var base = super.height(x, z)
	var r = Vector2(x, z).length()
	if r < 42.0:
		return base
	var h = 2.0 + hills.get_noise_2d(x, z) * 8.0
	var m = smoothstep(0.05, 0.4, mask.get_noise_2d(x, z))
	h += pow(1.0 - absf(ridge.get_noise_2d(x, z)), 3.0) * 75.0 * m
	h = lerpf(h, -2.5, smoothstep(0.5, 0.68, pond.get_noise_2d(x, z)) * (1.0 - m))
	h = lerpf(-2.0, h, smoothstep(0.015, 0.07, absf(flow.get_noise_2d(x, z))))
	h = lerpf(h, -14.0, smoothstep(1300.0, 1650.0, r))
	for s in SITES:
		if s.radius > 0.0:
			h = lerpf(2.0, h, smoothstep(s.radius, s.radius * 1.8, Vector2(x, z).distance_to(s.pos)))
	h = lerpf(base, h, smoothstep(42.0, 110.0, r))
	return lerpf(-1.6, h, smoothstep(2.0, 5.0 + maxf(h, 0.0), absf(x - river_x(z))))

func _terrain() -> void:
	pass

func _river() -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 1650:
		for j in 4:
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u = (j + o.x) / 4.0
				var z = -1650.0 + (i + o.y) * 2.0
				st.set_uv(Vector2(u, z))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(river_x(z) + (u - 0.5) * 8.0, WATER_Y, z))
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://water.gdshader")
	var m = MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = water_mat
	add_child(m)

func _ready() -> void:
	super._ready()
	var plane = PlaneMesh.new()
	plane.size = Vector2(1200, 1200)
	plane.subdivide_width = 150
	plane.subdivide_depth = 150
	sea = MeshInstance3D.new()
	sea.mesh = plane
	sea.material_override = water_mat
	sea.position.y = SEA_Y
	add_child(sea)
	for s in SITES:
		_marker(s)
	for x in range(-1, 2):
		for z in range(-1, 2):
			_chunk(Vector2i(x, z))
	var layer = CanvasLayer.new()
	add_child(layer)
	place = Label.new()
	place.add_theme_font_override("font", _font())
	place.add_theme_constant_override("outline_size", 6)
	place.add_theme_color_override("font_outline_color", Color.BLACK)
	place.position = Vector2(340, 44)
	layer.add_child(place)
	if DisplayServer.get_name() == "headless":
		_cave(1)
		under.queue_free()
		under = null

func _marker(s: Dictionary) -> void:
	if s.pos == Vector2.ZERO:
		return
	var p = Vector3(s.pos.x, height(s.pos.x, s.pos.y), s.pos.y)
	var st = Poly.begin()
	var rock = Color("77736c")
	for x in [-2.2, 2.2]:
		Poly.box(st, Vector3(x, 1.8, 0), Vector3(1.2, 3.6, 1.6), rock)
	Poly.box(st, Vector3(0, 4.1, 0), Vector3(6.0, 1.2, 1.8), rock.darkened(0.15))
	if s.type == "cave" or s.type == "dungeon":
		Poly.box(st, Vector3(0, 1.75, -0.3), Vector3(3.2, 3.5, 0.2), Color("101018"))
	Poly.node(st, self, p)
	var tag = Label3D.new()
	tag.text = s.name
	tag.font = _font()
	tag.font_size = 96
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = p + Vector3(0, 6, 0)
	add_child(tag)

func _ground_color(c: Vector3, steep: float) -> Color:
	if Vector2(c.x, c.z).length() < 6.0 or (absf(c.x) < 1.6 and c.z > 0.0 and c.z < 40.0):
		return Color("b7a27c")
	if c.y < 0.0 and absf(c.x) > 6.0:
		return Color("cdbb86")
	if c.y > 40.0:
		return Color("eef2f5")
	if steep < 0.75 or c.y > 24.0:
		return Color("85817a")
	var b = biome.get_noise_2d(c.x, c.z)
	if b > 0.15:
		return Color("3f7d3a")
	if b < -0.25:
		return Color("86b552")
	return Color("6aa84f")

func _chunk(key: Vector2i) -> void:
	if chunks.has(key):
		return
	var root = Node3D.new()
	add_child(root)
	chunks[key] = root
	var o = Vector2(key) * CHUNK - Vector2(32, 32)
	var step = 2 if maxi(absi(key.x), absi(key.y)) <= 1 else 4
	var n = CHUNK / step
	var v = []
	for ix in n + 1:
		for iz in n + 1:
			var x = o.x + ix * step
			var z = o.y + iz * step
			v.append(Vector3(x, height(x, z), z))
	var st = Poly.begin()
	for ix in n:
		for iz in n:
			var a = v[ix * (n + 1) + iz]
			var b = v[(ix + 1) * (n + 1) + iz]
			var c = v[(ix + 1) * (n + 1) + iz + 1]
			var d = v[ix * (n + 1) + iz + 1]
			for t in [[a, b, c], [a, c, d]]:
				var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
				var nor: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
				var col = _ground_color(mid, absf(nor.y)).darkened(fposmod(mid.x * 0.37 + mid.z * 0.73, 1.0) * 0.1)
				Poly.tri(st, t[0], t[1], t[2], col, mid + Vector3.DOWN)
	var ground = Poly.node(st, root)
	var body = StaticBody3D.new()
	root.add_child(body)
	_shape(body, ground.mesh.create_trimesh_shape(), Vector3.ZERO)
	_decorate(root, body, key, o)

func _shape(body: Node, shape: Shape3D, pos: Vector3) -> void:
	var c = CollisionShape3D.new()
	c.shape = shape
	c.position = pos
	body.add_child(c)

func _decorate(root: Node3D, body: StaticBody3D, key: Vector2i, o: Vector2) -> void:
	var r = RandomNumberGenerator.new()
	r.seed = hash(key)
	var st = Poly.begin()
	Poly.box(st, Vector3(0, -500, 0), Vector3.ONE * 0.1, Color.BLACK)
	var trunk = CylinderShape3D.new()
	trunk.radius = 0.4
	trunk.height = 3.0
	for i in 90:
		var p = Vector3(o.x + r.randf() * CHUNK, 0, o.y + r.randf() * CHUNK)
		if Vector2(p.x, p.z).length() < 45.0 or absf(p.x - river_x(p.z)) < 6.0:
			continue
		if SITES.any(func(s): return Vector2(p.x, p.z).distance_to(s.pos) < s.radius):
			continue
		p.y = height(p.x, p.z)
		if p.y < 0.2 or p.y > 38.0:
			continue
		var b = biome.get_noise_2d(p.x, p.z)
		if p.y > 20.0:
			if i % 6 == 0:
				Poly.ball(st, p, r.randf_range(0.6, 2.0), Color("77746e"))
		elif b > 0.15 or i % 18 == 0:
			var k = r.randf_range(0.8, 1.6)
			Poly.frustum(st, p, 0.3 * k, 0.2 * k, 1.5 * k, 5, Color("6e4a2b"))
			for j in 2:
				Poly.frustum(st, p + Vector3(0, (1.2 + j) * k, 0), (1.6 - j * 0.5) * k, 0.0, 1.8 * k, 6, Color("2f7a3d").lightened(j * 0.08))
			_shape(body, trunk, p + Vector3(0, 1.5, 0))
		else:
			for j in (6 if b < -0.25 else 1):
				var q = p + Vector3(r.randf_range(-2, 2), 0, r.randf_range(-2, 2))
				q.y = height(q.x, q.z)
				Poly.frustum(st, q, 0.08, 0.0, 0.45, 3, Color("4f9140"))
				if b < -0.25:
					Poly.box(st, q + Vector3(0, 0.45, 0), Vector3.ONE * 0.16, Color.from_hsv(r.randf(), 0.65, 1.0))
	Poly.node(st, root)
	# 밀고 굴릴 수 있는 물리 물체: 상자와 바위
	for i in 3:
		var p = Vector3(o.x + r.randf() * CHUNK, 0, o.y + r.randf() * CHUNK)
		if i == 0 and key == Vector2i.ZERO:
			p = Vector3(4, 0, 9)
		elif Vector2(p.x, p.z).length() < 24.0:
			continue
		p.y = maxf(height(p.x, p.z), SEA_Y) + 1.0
		var rb = RigidBody3D.new()
		rb.mass = 8.0
		rb.position = p
		rb.sleeping = true
		rb.add_to_group("float")
		root.add_child(rb)
		var m = Poly.begin()
		if i == 2:
			Poly.ball(m, Vector3.ZERO, 0.8, Color("6f6c66"))
			var s = SphereShape3D.new()
			s.radius = 0.75
			_shape(rb, s, Vector3.ZERO)
		else:
			Poly.box(m, Vector3.ZERO, Vector3.ONE, Color("a57b45"))
			_shape(rb, BoxShape3D.new(), Vector3.ZERO)
		Poly.node(m, rb)

# 지하: 시드마다 다른 미로형 동굴 (던전 기반)
func _cave(cave_seed: int) -> void:
	under = Node3D.new()
	under.position.y = -200.0
	add_child(under)
	var r = RandomNumberGenerator.new()
	r.seed = cave_seed * 977
	var open := {}
	var c = Vector2i.ZERO
	while open.size() < 180:
		open[c] = true
		c += [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][r.randi() % 4]
		c = c.clamp(Vector2i(-12, -12), Vector2i(12, 12))
	var st = Poly.begin()
	var body = StaticBody3D.new()
	under.add_child(body)
	var slab = BoxShape3D.new()
	slab.size = Vector3(4, 1, 4)
	var wall = BoxShape3D.new()
	wall.size = Vector3(4, 6, 4)
	var walls := {}
	for k in open:
		var p = Vector3(k.x * 4, 0, k.y * 4)
		Poly.box(st, p + Vector3(0, -0.5, 0), Vector3(4, 1, 4), Color("4a4038").darkened(r.randf() * 0.2))
		Poly.box(st, p + Vector3(0, 6.5, 0), Vector3(4, 1, 4), Color("2e2925"))
		_shape(body, slab, p + Vector3(0, -0.5, 0))
		Poly.frustum(st, p + Vector3(r.randf_range(-1, 1), 6, r.randf_range(-1, 1)), 0.4, 0.0, -r.randf_range(0.5, 1.8), 5, Color("5a514a"))
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not open.has(k + d):
				walls[k + d] = true
		if r.randf() < 0.08:
			var col = Color.from_hsv(r.randf_range(0.45, 0.8), 0.6, 1.0)
			Poly.frustum(st, p + Vector3(1.4, 0, 1.4), 0.3, 0.0, 1.2, 5, col)
			var lamp = OmniLight3D.new()
			lamp.light_color = col
			lamp.omni_range = 11.0
			lamp.position = p + Vector3(1, 2, 1)
			under.add_child(lamp)
	for k in walls:
		var p = Vector3(k.x * 4, 3, k.y * 4)
		Poly.box(st, p, Vector3(4, 6, 4), Color("5b5048").darkened(r.randf() * 0.25))
		_shape(body, wall, p)
	Poly.frustum(st, Vector3(0, 0.02, 0), 1.2, 1.2, 0.05, 10, Color("70d0ff"))
	Poly.node(st, under)
	var torch = OmniLight3D.new()
	torch.position = Vector3(0, 3, 0)
	torch.omni_range = 14.0
	under.add_child(torch)

func _travel(p: Vector3) -> void:
	player.position = p
	player.velocity = Vector3.ZERO
	for x in range(-1, 2):
		for z in range(-1, 2):
			_chunk(_key_of(p) + Vector2i(x, z))

func _key_of(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + 32.0) / CHUNK), floori((p.z + 32.0) / CHUNK))

func _unhandled_input(ev: InputEvent) -> void:
	super._unhandled_input(ev)
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if ev.physical_keycode == KEY_T and under == null:
		site_index = (site_index + 1) % SITES.size()
		var q: Vector2 = SITES[site_index].pos + Vector2(0, 8)
		_travel(Vector3(q.x, height(q.x, q.y) + 2.0, q.y))
	elif ev.physical_keycode == KEY_F:
		if under != null:
			if Vector2(player.position.x, player.position.z).length() < 4.0:
				under.queue_free()
				under = null
				_travel(back)
			return
		for i in SITES.size():
			var s = SITES[i]
			if (s.type == "cave" or s.type == "dungeon") and Vector2(player.position.x, player.position.z).distance_to(s.pos) < 6.0:
				back = player.position
				_cave(i)
				player.position = Vector3(0, -199, 0)
				player.velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	var before = player.position
	super._physics_process(delta)
	# 기존 마을 경계 제한을 해제
	player.position = before + player.get_position_delta()
	var p = player.position
	for i in player.get_slide_collision_count():
		var hit = player.get_slide_collision(i)
		if hit.get_collider() is RigidBody3D:
			hit.get_collider().apply_central_impulse(-hit.get_normal() * 2.5)
	for rb in get_tree().get_nodes_in_group("float"):
		if rb.position.y < SEA_Y and not rb.sleeping:
			rb.apply_central_force(Vector3.UP * rb.mass * 16.0)
			rb.linear_damp = 2.0
	if under != null:
		sea.visible = false
		sun.visible = false
		rain.visible = false
		snow.visible = false
		env.ambient_light_energy = 0.12
		env.fog_density = 0.02
		env.fog_light_color = Color("0a0a10")
		place.text = "지하 · 푸른 원에서 F: 나가기"
		return
	sea.visible = true
	sun.visible = true
	rain.visible = true
	snow.visible = true
	env.fog_density = maxf(env.fog_density, 0.006)
	sea.position = Vector3(snappedf(p.x, 8.0), SEA_Y, snappedf(p.z, 8.0))
	# 수영
	if p.y < -1.1:
		player.velocity.y = clampf(player.velocity.y + 40.0 * delta, -3.0, 2.5)
	if p.y < WATER_Y:
		splash.position = Vector3(p.x, WATER_Y, p.z)
		splash.emitting = Vector2(player.velocity.x, player.velocity.z).length() > 0.5
	var here = _key_of(p)
	var best = null
	for x in range(-VIEW, VIEW + 1):
		for z in range(-VIEW, VIEW + 1):
			var k = here + Vector2i(x, z)
			if not chunks.has(k) and (best == null or Vector2(k - here).length() < Vector2(best - here).length()):
				best = k
	if best != null:
		_chunk(best)
	for k in chunks.keys():
		if maxi(absi(k.x - here.x), absi(k.y - here.y)) > VIEW + 1:
			chunks[k].queue_free()
			chunks.erase(k)
	place.text = "좌표 %d, %d · T: 지역 이동 · F: 동굴/던전 입장" % [p.x, p.z]
