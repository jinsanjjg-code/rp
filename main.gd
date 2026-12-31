extends Node3D
# 마을과 플레이어 기본부. 하늘/지형/자연은 하위 스크립트(world.gd, bigworld.gd)가 만든다

const Poly = preload("res://poly.gd")
const Person = preload("res://person.gd")
const WORLD_LIMIT := 1900.0

var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var player: CharacterBody3D
var hero: Node3D
var pivot: Node3D
var arm: SpringArm3D
var npcs := []
var hint: Label
var talk: Label
var talk_time := 0.0

func height(x: float, z: float) -> float:
	var t = smoothstep(22.0, 36.0, Vector2(x, z).length())
	return t * (noise.get_noise_2d(x, z) * 7.0 + 2.0)

func _ready() -> void:
	rng.seed = 7
	noise.seed = 3
	noise.frequency = 0.045
	_sky()
	_terrain()
	for i in 6:
		var a = TAU * i / 6.0 + 0.3
		_house(Vector3(cos(a) * 15.0, 0, sin(a) * 15.0), i)
	_well()
	_nature()
	_player()
	_villagers()
	_ui()

func _sky() -> void:
	pass

func _terrain() -> void:
	pass

func _nature() -> void:
	pass

func _solid(shape: Shape3D, pos: Vector3, yaw := 0.0) -> void:
	var body = StaticBody3D.new()
	var c = CollisionShape3D.new()
	c.shape = shape
	body.add_child(c)
	body.position = pos
	body.rotation.y = yaw
	add_child(body)

func _house(pos: Vector3, i: int) -> void:
	var walls = [Color("f1e0c0"), Color("e8c9a8"), Color("dcdcd0")][i % 3]
	var roof = [Color("a8432f"), Color("3f6f8f"), Color("6b4a2f")][i % 3]
	var wood = Color("5a3b22")
	var st = Poly.begin()
	Poly.box(st, Vector3(0, 0.15, 0), Vector3(5.4, 0.3, 4.4), Color("8a8a86"))
	Poly.box(st, Vector3(0, 1.6, 0), Vector3(5, 2.8, 4), walls)
	var a = Vector3(-2.9, 3, 2.4)
	var b = Vector3(2.9, 3, 2.4)
	var c = Vector3(2.9, 3, -2.4)
	var d = Vector3(-2.9, 3, -2.4)
	var e = Vector3(-2.9, 4.8, 0)
	var f = Vector3(2.9, 4.8, 0)
	var mid = Vector3(0, 3.5, 0)
	Poly.quad(st, a, b, f, e, roof, mid)
	Poly.quad(st, c, d, e, f, roof, mid)
	Poly.quad(st, a, b, c, d, wood, mid)
	Poly.tri(st, a, e, d, walls, mid)
	Poly.tri(st, b, f, c, walls, mid)
	Poly.box(st, Vector3(0, 1.3, 2.03), Vector3(1.1, 2.0, 0.1), wood)
	Poly.box(st, Vector3(0.3, 1.3, 2.11), Vector3(0.1, 0.1, 0.06), Color("e0b83a"))
	for x in [-1.6, 1.6]:
		Poly.box(st, Vector3(x, 1.8, 2.03), Vector3(1.0, 1.0, 0.08), Color("9ad3f0"))
		Poly.box(st, Vector3(x, 1.8, 2.09), Vector3(0.08, 1.0, 0.04), wood)
		Poly.box(st, Vector3(x, 1.8, 2.09), Vector3(1.0, 0.08, 0.04), wood)
	Poly.box(st, Vector3(1.6, 4.4, -0.8), Vector3(0.6, 1.6, 0.6), Color("7d5a50"))
	var yaw = atan2(-pos.x, -pos.z)
	Poly.node(st, self, pos).rotation.y = yaw
	var s = BoxShape3D.new()
	s.size = Vector3(5.2, 4, 4.2)
	_solid(s, pos + Vector3(0, 2, 0), yaw)

func _well() -> void:
	var st = Poly.begin()
	for i in 10:
		var a = TAU * i / 10.0
		Poly.box(st, Vector3(cos(a) * 1.1, 0.4, sin(a) * 1.1), Vector3(0.6, 0.8, 0.6), Color("9a9a94").darkened((i % 2) * 0.12))
	for x in [-1.2, 1.2]:
		Poly.box(st, Vector3(x, 1.4, 0), Vector3(0.18, 2.2, 0.18), Color("5a3b22"))
	Poly.frustum(st, Vector3(0, 2.4, 0), 1.8, 0.0, 1.0, 4, Color("a8432f"))
	Poly.node(st, self)
	var s = CylinderShape3D.new()
	s.radius = 1.4
	s.height = 2.0
	_solid(s, Vector3(0, 1, 0))

func _player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 0.2, 9)
	# 산과 강둑을 오를 수 있게 경사 한계를 높임
	player.floor_max_angle = deg_to_rad(62.0)
	player.floor_snap_length = 0.5
	add_child(player)
	var c = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	c.shape = cap
	c.position.y = 0.9
	player.add_child(c)
	hero = Person.new()
	player.add_child(hero)
	hero.setup(Color("2f5fa8"), Color("3a3a48"), Color("6b3a1e"), true)
	pivot = Node3D.new()
	pivot.position.y = 1.6
	player.add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = 7.0
	arm.rotation.x = -0.35
	arm.add_excluded_object(player.get_rid())
	pivot.add_child(arm)
	var cam = Camera3D.new()
	arm.add_child(cam)
	cam.make_current()

func _villagers() -> void:
	var data = [
		["촌장 바우", "어서 오게, 젊은이. 우리 마을에 온 걸 환영하네."],
		["대장장이 무쇠", "그 검, 날이 좀 무뎌 보이는군. 나중에 들르게."],
		["농부 보리", "올해는 밀 농사가 잘됐어요!"],
		["상인 은비", "곧 가게를 열 테니 기대하세요."],
		["아이 콩이", "우물가에서 술래잡기할래?"],
		["경비병 철수", "울타리 밖 숲은 조심하게."]]
	for i in data.size():
		var p = Person.new()
		add_child(p)
		p.setup(Color.from_hsv(i / 6.0, 0.55, 0.75), Color.from_hsv(0.08, 0.4, 0.35), Color.from_hsv(0.07, 0.6, 0.15 + i * 0.1))
		var a = TAU * i / 6.0
		p.position = Vector3(cos(a) * 7.0, 0, sin(a) * 7.0)
		if i == 4:
			p.scale = Vector3.ONE * 0.7
		var tag = Label3D.new()
		tag.text = data[i][0]
		tag.font = _font()
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 2.35
		tag.outline_size = 10
		p.add_child(tag)
		npcs.append({"node": p, "name": data[i][0], "line": data[i][1], "home": p.position, "target": p.position, "wait": rng.randf() * 3.0})

func _font() -> Font:
	var f = SystemFont.new()
	f.font_names = PackedStringArray(["Malgun Gothic", "sans-serif"])
	return f

func _ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	var font = _font()
	var help = Label.new()
	help.text = "WASD 이동 · Shift 달리기 · Space 점프 · 마우스 드래그 시점 · 휠 확대 · E 대화"
	help.position = Vector2(16, 12)
	hint = Label.new()
	talk = Label.new()
	for l in [help, hint, talk]:
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		layer.add_child(l)
	for l in [hint, talk]:
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.offset_top = -130
	talk.offset_top = -80

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		pivot.rotation.y -= ev.relative.x * 0.006
		arm.rotation.x = clampf(arm.rotation.x - ev.relative.y * 0.004, -1.2, 0.1)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			arm.spring_length = maxf(3.0, arm.spring_length - 0.7)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			arm.spring_length = minf(14.0, arm.spring_length + 0.7)
	elif ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_E:
		var n = _near()
		if n != null:
			talk.text = n.name + ": " + n.line
			talk_time = 4.0

func _near():
	for n in npcs:
		if n.node.position.distance_to(player.position) < 2.6:
			return n
	return null

func _key(k: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(k) else 0.0

func _physics_process(delta: float) -> void:
	var dir = Vector3(_key(KEY_D) - _key(KEY_A), 0, _key(KEY_S) - _key(KEY_W)).normalized().rotated(Vector3.UP, pivot.rotation.y)
	var speed = 14.0 if _key(KEY_SHIFT) > 0.0 else 5.0
	player.velocity.x = dir.x * speed
	player.velocity.z = dir.z * speed
	# 물속(지상)에서는 바닥이 아니어도 점프해서 물가로 올라올 수 있다
	var in_water = player.position.y < -0.4 and player.position.y > -20.0
	if _key(KEY_SPACE) > 0.0 and (player.is_on_floor() or in_water):
		player.velocity.y = 6.5
	elif not player.is_on_floor():
		player.velocity.y -= 18.0 * delta
	player.move_and_slide()
	player.position.x = clampf(player.position.x, -WORLD_LIMIT, WORLD_LIMIT)
	player.position.z = clampf(player.position.z, -WORLD_LIMIT, WORLD_LIMIT)
	if dir.length() > 0.1:
		hero.rotation.y = lerp_angle(hero.rotation.y, atan2(-dir.x, -dir.z), 0.2)
	hero.animate(delta, dir.length() > 0.1)
	var near = _near()
	hint.text = "[E] 대화: " + near.name if near != null else ""
	talk_time -= delta
	if talk_time <= 0.0:
		talk.text = ""
	for n in npcs:
		var p = n.node
		var to: Vector3 = n.target - p.position
		var stop = near != null and near.name == n.name
		var moving = to.length() > 0.2 and not stop
		if moving:
			p.position += to.normalized() * delta * 1.3
			p.rotation.y = lerp_angle(p.rotation.y, atan2(-to.x, -to.z), 0.15)
		elif stop:
			var f: Vector3 = player.position - p.position
			p.rotation.y = lerp_angle(p.rotation.y, atan2(-f.x, -f.z), 0.15)
		else:
			n.wait -= delta
			if n.wait <= 0.0:
				n.wait = rng.randf_range(2.0, 6.0)
				n.target = n.home + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2))
		p.animate(delta, moving)
