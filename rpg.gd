extends "res://bigworld.gd"
# 중세 판타지 스팀펑크 RPG: 인벤토리, 지도, 전투, 스킬, 실시간 조명, 터치 조작

const SAVE := "user://save.cfg"
const MAP_E := 1700.0
# id: [이름, 종류, 수치]
const ITEMS = {
	"sword": ["기사의 검", "weapon", 8], "steamblade": ["증기 톱날검", "weapon", 18],
	"leather": ["가죽 갑옷", "armor", 2], "brass": ["황동 판금갑", "armor", 6],
	"potion": ["증기 물약", "potion", 45], "ether": ["에테르 결정", "ether", 35],
	"gear": ["황동 톱니", "mat", 0], "core": ["골렘 동력핵", "mat", 0]}
# [이름, MP, 재사용(초), 설명]
const SKILLS = [
	["증기 베기", 12, 4.0, "주위 적 전체에게 피해"],
	["태엽 질주", 10, 5.0, "앞으로 돌진하며 피해"],
	["에테르 탄", 15, 2.5, "가까운 적 원거리 사격"],
	["증기 수리", 20, 8.0, "체력 회복"]]
const SKILL_KEYS := [KEY_Z, KEY_X, KEY_C, KEY_V]
# [이름, HP, 공격, 속도, 경험치, 색, 전리품]
const FOES = [
	["태엽 병사", 45, 8, 3.2, 20, Color("b08d3e"), "gear"],
	["고철 늑대", 30, 6, 5.5, 16, Color("6e6a66"), "gear"],
	["증기 골렘", 130, 18, 2.0, 70, Color("8a4b32"), "core"]]

var level := 1
var xp := 0
var points := 1
var hp := 100.0
var mp := 60.0
var inv := {"sword": 1, "leather": 1, "potion": 3, "ether": 2}
var weapon := "sword"
var armor := "leather"
var skill_lv := [1, 1, 1, 1]
var cooldown := [0.0, 0.0, 0.0, 0.0]
var foes := []
var swing := 0.0
var spawn_wait := 1.0
var day := 0.35
var audio
var ui: CanvasLayer
var stats: Label
var log_label: Label
var log_time := 0.0
var panel: PanelContainer
var panel_kind := ""
var radar: Control
var map_tex: ImageTexture
var press_pos := Vector2.ZERO
var lamps := []
var airship: Node3D

func _ready() -> void:
	super._ready()
	for n in get_children():
		if n.get_script() != null and n.get_script().resource_path.ends_with("audio.gd"):
			audio = n
	_load()
	_lighting()
	_steampunk()
	_hud()
	if DisplayServer.is_touchscreen_available() or DisplayServer.get_name() == "headless":
		_touch_ui()
	if DisplayServer.get_name() == "headless":
		_self_test()

func _self_test() -> void:
	for i in 3:
		_spawn(i, player.position + Vector3(2 + i, 0, 0))
	_attack()
	for i in 4:
		mp = 100.0
		_skill(i)
	for k in ["inv", "skill", "map"]:
		_toggle(k)
	_toggle("map")
	for f in foes.duplicate():
		_hurt(f, 9999.0)
	print("RPG self test done")
	level = 1
	xp = 0

# ---------- 조명과 세계 ----------
func _lighting() -> void:
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_blur = 1.5

func _steampunk() -> void:
	# 마을 가스등 (실시간 점광원, 그림자 없음)
	for i in 4:
		var a = TAU * i / 4.0 + 0.8
		var p = Vector3(cos(a) * 9.0, 0, sin(a) * 9.0)
		var st = Poly.begin()
		Poly.frustum(st, Vector3.ZERO, 0.18, 0.1, 3.0, 6, Color("3b332c"))
		Poly.box(st, Vector3(0, 3.2, 0), Vector3(0.45, 0.45, 0.45), Color("ffd27a"))
		Poly.frustum(st, Vector3(0, 3.45, 0), 0.45, 0.0, 0.35, 4, Color("b08d3e"))
		Poly.frustum(st, Vector3(0, 1.4, 0), 0.35, 0.35, 0.1, 8, Color("b08d3e"))
		Poly.node(st, self, p)
		var l = OmniLight3D.new()
		l.light_color = Color("ffb45a")
		l.omni_range = 9.0
		l.position = p + Vector3(0, 3.2, 0.5)
		add_child(l)
		lamps.append(l)
	# 비행선
	airship = Node3D.new()
	add_child(airship)
	var s = Poly.begin()
	Poly.ball(s, Vector3.ZERO, 3.0, Color("a8432f"))
	for x in [-2.2, 2.2]:
		Poly.ball(s, Vector3(x, 0, 0), 2.3, Color("c9b58a"))
	Poly.box(s, Vector3(0, -3.6, 0), Vector3(4.5, 1.0, 1.6), Color("5a3b22"))
	Poly.box(s, Vector3(-4.8, 0, 0), Vector3(1.4, 2.6, 0.15), Color("b08d3e"))
	Poly.node(s, airship)

# ---------- 전투 ----------
func atk() -> float:
	return 6.0 + level * 2.0 + ITEMS[weapon][2]

func max_hp() -> float:
	return 85.0 + level * 15.0

func max_mp() -> float:
	return 52.0 + level * 8.0

func _spawn(type: int, pos: Vector3) -> void:
	var d = FOES[type]
	var body = CharacterBody3D.new()
	body.collision_layer = 2
	body.position = pos
	body.floor_max_angle = deg_to_rad(62.0)
	add_child(body)
	var big = 1.7 if type == 2 else 1.0
	var shape = CapsuleShape3D.new()
	shape.radius = 0.45 * big
	shape.height = 1.4 * big
	_shape(body, shape, Vector3(0, 0.7 * big, 0))
	var st = Poly.begin()
	var col: Color = d[5]
	var dark = col.darkened(0.45)
	if type == 1:
		Poly.box(st, Vector3(0, 0.7, 0), Vector3(0.6, 0.5, 1.3), col)
		Poly.box(st, Vector3(0, 0.95, -0.85), Vector3(0.45, 0.4, 0.55), dark)
		for x in [-0.25, 0.25]:
			for z in [-0.45, 0.45]:
				Poly.box(st, Vector3(x, 0.25, z), Vector3(0.16, 0.5, 0.16), dark)
	else:
		Poly.box(st, Vector3(0, 0.95, 0) * big, Vector3(0.75, 0.8, 0.55) * big, col)
		Poly.ball(st, Vector3(0, 1.6, 0) * big, 0.28 * big, dark)
		for x in [-0.55, 0.55]:
			Poly.box(st, Vector3(x, 0.95, 0) * big, Vector3(0.22, 0.8, 0.25) * big, dark)
		for x in [-0.22, 0.22]:
			Poly.box(st, Vector3(x, 0.28, 0) * big, Vector3(0.26, 0.56, 0.3) * big, dark)
		Poly.frustum(st, Vector3(0.2, 1.3, 0.3) * big, 0.12 * big, 0.14 * big, 0.7 * big, 6, Color("333333"))
	for x in [-0.1, 0.1]:
		Poly.box(st, Vector3(x, 1.0 if type == 1 else 1.62 * big, -1.13 if type == 1 else -0.28 * big), Vector3(0.08, 0.08, 0.05), Color("ff3b20"))
	Poly.node(st, body)
	var tag = Label3D.new()
	tag.font = _font()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size = 8
	tag.position.y = 2.3 * big
	body.add_child(tag)
	var f = {"body": body, "type": type, "hp": float(d[1]), "cd": 1.0, "tag": tag}
	tag.text = "%s %d" % [d[0], d[1]]
	foes.append(f)

func _burst(pos: Vector3, col: Color) -> void:
	var p = _emitter(24, 0.5, Vector3.ONE * 0.12, col, Vector3.ONE * 0.3, true)
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)

func _sfx(ch: int, note: float, slide: float) -> void:
	if audio != null:
		audio.play(0, ch, audio.STEP if slide < 0.0 else audio.BLIP, note, 0.15, slide)

func _hurt(f: Dictionary, dmg: float) -> void:
	if not foes.has(f):
		return
	var d = FOES[f.type]
	f.hp -= dmg
	_burst(f.body.position + Vector3(0, 1, 0), Color("ffcc55"))
	_sfx(5, 48, -30.0)
	f.tag.text = "%s %d" % [d[0], maxf(f.hp, 0)]
	if f.hp > 0:
		return
	foes.erase(f)
	f.body.queue_free()
	_add(d[6], 1)
	if randf() < 0.35:
		_add(["potion", "ether"].pick_random(), 1)
	if randf() < 0.06 or f.type == 2:
		_add(["steamblade", "brass"].pick_random(), 1)
	xp += d[4]
	while xp >= level * 60:
		xp -= level * 60
		level += 1
		points += 1
		hp = max_hp()
		mp = max_mp()
		_say("레벨 %d! 스킬 포인트를 얻었다 (K)" % level)
	_save()

func _nearest(range_: float):
	var best = null
	for f in foes:
		var d = f.body.position.distance_to(player.position)
		if d < range_:
			range_ = d
			best = f
	return best

func _face(f) -> void:
	if f != null:
		var to: Vector3 = f.body.position - player.position
		hero.rotation.y = atan2(-to.x, -to.z)

func _forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, hero.rotation.y)

func _attack() -> void:
	if swing > 0.0:
		return
	swing = 0.4
	_face(_nearest(3.5))
	_sfx(6, 62, -60.0)
	for f in foes.duplicate():
		var to: Vector3 = f.body.position - player.position
		if to.length() < 2.8 and to.normalized().dot(_forward()) > 0.2:
			_hurt(f, atk() * randf_range(0.85, 1.15))

func _skill(i: int) -> void:
	var s = SKILLS[i]
	if cooldown[i] > 0.0 or mp < s[1]:
		_say("아직 사용할 수 없다")
		return
	mp -= s[1]
	cooldown[i] = s[2]
	var lv: int = skill_lv[i]
	_sfx(7, 60 + i * 5, 40.0)
	if i == 0:
		_burst(player.position + Vector3(0, 1, 0), Color("dfefff"))
		for f in foes.duplicate():
			if f.body.position.distance_to(player.position) < 4.5:
				_hurt(f, atk() * 1.4 + lv * 8.0)
	elif i == 1:
		_face(_nearest(10.0))
		for step in 8:
			player.move_and_collide(_forward())
			for f in foes.duplicate():
				if f.body.position.distance_to(player.position) < 2.0:
					_hurt(f, atk() + lv * 6.0)
			_burst(player.position + Vector3(0, 0.5, 0), Color("cccccc"))
	elif i == 2:
		var f = _nearest(25.0)
		_face(f)
		var end: Vector3 = f.body.position if f != null else player.position + _forward() * 20.0
		for k in 6:
			_burst(player.position.lerp(end, (k + 1) / 6.0) + Vector3(0, 1, 0), Color("55e0ff"))
		if f != null:
			_hurt(f, atk() * 1.2 + lv * 10.0)
	else:
		hp = minf(max_hp(), hp + 30.0 + lv * 18.0)
		_burst(player.position + Vector3(0, 1.5, 0), Color("77ff88"))

# ---------- 인벤토리 ----------
func _add(id: String, n: int) -> void:
	inv[id] = inv.get(id, 0) + n
	_say("획득: " + ITEMS[id][0])

func _use(id: String) -> void:
	var it = ITEMS[id]
	if it[1] == "weapon":
		weapon = id
	elif it[1] == "armor":
		armor = id
	elif it[1] == "potion" or it[1] == "ether":
		if it[1] == "potion":
			hp = minf(max_hp(), hp + it[2])
		else:
			mp = minf(max_mp(), mp + it[2])
		inv[id] -= 1
		if inv[id] <= 0:
			inv.erase(id)
	_save()
	_refresh()

func _upgrade(i: int) -> void:
	if points > 0 and skill_lv[i] < 5:
		points -= 1
		skill_lv[i] += 1
		_save()
		_refresh()

func _save() -> void:
	var c = ConfigFile.new()
	for k in ["level", "xp", "points", "inv", "weapon", "armor", "skill_lv"]:
		c.set_value("p", k, get(k))
	if DisplayServer.get_name() != "headless":
		c.save(SAVE)

func _load() -> void:
	var c = ConfigFile.new()
	if c.load(SAVE) == OK:
		for k in c.get_section_keys("p"):
			set(k, c.get_value("p", k))
	hp = max_hp()
	mp = max_mp()

# ---------- UI ----------
func _label(parent: Node, text: String, pos := Vector2.ZERO) -> Label:
	var l = Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", _font())
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, action: Callable) -> void:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _font())
	b.pressed.connect(action)
	parent.add_child(b)

func _hud() -> void:
	ui = CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	var size = get_viewport().get_visible_rect().size
	stats = _label(ui, "", Vector2(340, 72))
	log_label = _label(ui, "", Vector2(340, 160))
	_label(ui, "J/클릭 공격 · Z X C V 스킬 · I 가방 · K 스킬창 · M 지도", Vector2(16, size.y - 36))
	radar = Control.new()
	radar.position = size - Vector2(100, 100)
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar.draw.connect(_draw_radar)
	ui.add_child(radar)

func _draw_radar() -> void:
	radar.draw_circle(Vector2.ZERO, 80, Color(0.1, 0.08, 0.05, 0.6))
	radar.draw_arc(Vector2.ZERO, 80, 0, TAU, 40, Color("b08d3e"), 4.0)
	var me = Vector2(player.position.x, player.position.z)
	for f in foes:
		var q = Vector2(f.body.position.x, f.body.position.z) - me
		radar.draw_circle(q.rotated(pivot.rotation.y).limit_length(75), 4, Color.RED)
	for s in SITES:
		var q: Vector2 = s.pos - me
		radar.draw_circle(q.rotated(pivot.rotation.y).limit_length(75), 5, Color.GOLD)
	radar.draw_circle(Vector2.ZERO, 5, Color.WHITE)

func _toggle(kind: String) -> void:
	var same = panel_kind == kind
	if panel != null:
		panel.queue_free()
		panel = null
	panel_kind = "" if same else kind
	if not same:
		_refresh()

func _refresh() -> void:
	if panel != null:
		panel.queue_free()
		panel = null
	if panel_kind == "":
		return
	panel = PanelContainer.new()
	ui.add_child(panel)
	var box = VBoxContainer.new()
	panel.add_child(box)
	if panel_kind == "inv":
		_label(box, "가방 — 공격력 %d / 방어력 %d" % [atk(), ITEMS[armor][2]])
		var grid = GridContainer.new()
		grid.columns = 3
		box.add_child(grid)
		for id in inv:
			var mark = "[장착] " if id == weapon or id == armor else ""
			_button(grid, "%s%s x%d" % [mark, ITEMS[id][0], inv[id]], _use.bind(id))
	elif panel_kind == "skill":
		_label(box, "스킬 — 남은 포인트 %d" % points)
		for i in 4:
			var s = SKILLS[i]
			_button(box, "%s  Lv.%d/5  (MP %d) - %s  [강화]" % [s[0], skill_lv[i], s[1], s[3]], _upgrade.bind(i))
	else:
		_label(box, "세계 지도 — 흰점: 현재 위치")
		var rect = TextureRect.new()
		rect.texture = _map()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.custom_minimum_size = Vector2(520, 520)
		box.add_child(rect)
		rect.draw.connect(func():
			for s in SITES:
				var q: Vector2 = (s.pos / MAP_E + Vector2.ONE) * 260.0
				rect.draw_circle(q, 5, Color.GOLD)
				rect.draw_string(_font(), q + Vector2(7, 5), s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
			rect.draw_circle((Vector2(player.position.x, player.position.z) / MAP_E + Vector2.ONE) * 260.0, 6, Color.WHITE))
	_button(box, "닫기", _toggle.bind(panel_kind))
	panel.reset_size()
	panel.position = (get_viewport().get_visible_rect().size - panel.get_combined_minimum_size()) / 2.0

func _map() -> ImageTexture:
	if map_tex == null:
		var img = Image.create(160, 160, false, Image.FORMAT_RGB8)
		for x in 160:
			for y in 160:
				var wx = (x / 80.0 - 1.0) * MAP_E
				var wz = (y / 80.0 - 1.0) * MAP_E
				var h = height(wx, wz)
				var col = Color("2f6690") if h < SEA_Y else _ground_color(Vector3(wx, h, wz), 1.0)
				img.set_pixel(x, y, col)
		map_tex = ImageTexture.create_from_image(img)
	return map_tex

func _say(text: String) -> void:
	if log_label != null:
		log_label.text = text
		log_time = 2.5

func _touch_ui() -> void:
	var size = get_viewport().get_visible_rect().size
	var img = Image.create(72, 72, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.3, 0.22, 0.1, 0.55))
	var tex = ImageTexture.create_from_image(img)
	var keys = [["▲", KEY_W, 110, -270], ["◀", KEY_A, 30, -190], ["▶", KEY_D, 190, -190], ["▼", KEY_S, 110, -110]]
	var acts = [["공격", KEY_J], ["점프", KEY_SPACE], ["대화", KEY_E], ["입장", KEY_F], ["Z", KEY_Z], ["X", KEY_X], ["C", KEY_C], ["V", KEY_V], ["가방", KEY_I], ["스킬", KEY_K], ["지도", KEY_M]]
	for i in acts.size():
		keys.append([acts[i][0], acts[i][1], size.x - 260 - (i % 4) * 82, -100 - (i / 4) * 82])
	for k in keys:
		var b = TouchScreenButton.new()
		b.texture_normal = tex
		b.position = Vector2(k[2], size.y + k[3])
		b.pressed.connect(_send.bind(k[1], true))
		b.released.connect(_send.bind(k[1], false))
		ui.add_child(b)
		_label(b, k[0], Vector2(20, 22))

func _send(key: Key, down: bool) -> void:
	var e = InputEventKey.new()
	e.physical_keycode = key
	e.pressed = down
	Input.parse_input_event(e)

func _unhandled_input(ev: InputEvent) -> void:
	if DisplayServer.is_touchscreen_available():
		if ev is InputEventScreenDrag and ev.position.x > get_viewport().get_visible_rect().size.x * 0.4:
			pivot.rotation.y -= ev.relative.x * 0.006
			arm.rotation.x = clampf(arm.rotation.x - ev.relative.y * 0.004, -1.2, 0.1)
		if ev is InputEventMouse:
			return
	super._unhandled_input(ev)
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			press_pos = ev.position
		elif ev.position.distance_to(press_pos) < 6.0:
			_attack()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var k = ev.physical_keycode
		if k == KEY_J:
			_attack()
		elif k in SKILL_KEYS:
			_skill(SKILL_KEYS.find(k))
		elif k == KEY_I:
			_toggle("inv")
		elif k == KEY_K:
			_toggle("skill")
		elif k == KEY_M:
			_toggle("map")

# ---------- 매 프레임 ----------
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if swing > 0.0:
		swing -= delta
		hero.limbs[3].rotation.x = maxf(swing, 0.0) * 7.0
	for i in 4:
		cooldown[i] = maxf(0.0, cooldown[i] - delta)
	mp = minf(max_mp(), mp + delta * 2.0)
	# 낮의 흐름: 해의 각도와 색이 실시간으로 변한다 (6분 주기)
	day = fmod(day + delta / 360.0, 1.0)
	var high = sin(day * PI)
	sun.rotation_degrees = Vector3(-12.0 - high * 55.0, day * 160.0 - 80.0, 0)
	sun.light_color = Color("ffa060").lerp(Color("fff4e0"), high)
	for l in lamps:
		l.light_energy = (1.4 if current == 6 else 0.5) + sin(Time.get_ticks_msec() * 0.012 + l.position.x) * 0.1
	var t = Time.get_ticks_msec() * 0.00005
	airship.position = Vector3(cos(t) * 45.0, 30.0, sin(t) * 45.0)
	airship.rotation.y = -t - PI / 2.0
	# 적 출현과 AI (마을 주변은 안전 지대)
	var p = player.position
	spawn_wait -= delta
	if spawn_wait <= 0.0:
		spawn_wait = 3.0
		if under == null and foes.size() < 6:
			var q = p + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(18.0, 30.0)
			q.y = height(q.x, q.z) + 1.0
			if Vector2(q.x, q.z).length() > 45.0 and q.y > 1.0:
				_spawn(2 if randf() < 0.12 else randi() % 2, q)
	for f in foes.duplicate():
		var b: CharacterBody3D = f.body
		var to = p - b.position
		if to.length() > 70.0 or under != null:
			foes.erase(f)
			b.queue_free()
			continue
		var d = FOES[f.type]
		var flat = Vector3(to.x, 0, to.z)
		var chase = flat.length() < 18.0 and flat.length() > 1.5 and Vector2(p.x, p.z).length() > 30.0
		var v = flat.normalized() * d[3] if chase else Vector3.ZERO
		b.velocity = Vector3(v.x, b.velocity.y - 18.0 * delta, v.z)
		b.move_and_slide()
		if chase:
			b.rotation.y = atan2(-to.x, -to.z)
		f.cd -= delta
		if f.cd <= 0.0 and to.length() < 2.2:
			f.cd = 1.4
			hp -= maxf(1.0, d[2] - ITEMS[armor][2])
			_burst(p + Vector3(0, 1, 0), Color("ff4433"))
			_sfx(8, 36, -20.0)
	if hp <= 0.0:
		hp = max_hp()
		if under != null:
			under.queue_free()
			under = null
		_travel(Vector3(0, 0.5, 9))
		_say("쓰러졌다... 마을에서 정신을 차렸다")
	var cds = ""
	for i in 4:
		cds += "  %s:%s%s" % [["Z", "X", "C", "V"][i], SKILLS[i][0], "(%d)" % ceili(cooldown[i]) if cooldown[i] > 0.0 else ""]
	stats.text = "Lv.%d  HP %d/%d  MP %d/%d  XP %d/%d\n%s" % [level, hp, max_hp(), mp, max_mp(), xp, level * 60, cds]
	log_time -= delta
	if log_time <= 0.0:
		log_label.text = ""
	radar.queue_redraw()
