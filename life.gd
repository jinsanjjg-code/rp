extends "res://ocean.gd"
# 통합 생태계, 장비, 직업, 마법, 기술(제작), 퀘스트

const D = preload("res://data.gd")
const LIFE_SAVE := "user://life.cfg"

var beasts := []
var beast_wait := 0.0
var gear := []
var worn := {}
var bag := {}
var job := 0
var spell := 0
var spell_cd := 0.0
var taken := {}
var done := {}
var tracker: Label

# ---------- 능력치 ----------
func bonus(stat: String) -> int:
	var n = 0
	for g in worn.values():
		n += g.get(stat, 0)
	return n

func atk() -> float:
	return (super.atk() + bonus("atk")) * D.JOBS[job][3]

func max_hp() -> float:
	return (super.max_hp() + bonus("hp")) * D.JOBS[job][1]

func max_mp() -> float:
	return (super.max_mp() + bonus("mp")) * D.JOBS[job][2]

# ---------- 장비 ----------
func _make_gear(slot: String, rarity: int) -> Dictionary:
	var mat = clampi(rarity + randi_range(-1, 1), 0, D.MATERIALS.size() - 1)
	var g = {"slot": slot, "rarity": rarity, "atk": 0, "def": 0, "hp": 0, "mp": 0, "spd": 0}
	var power = 1 + mat + rarity
	if slot == "weapon":
		g.atk = 3 * power
	elif slot in ["helm", "armor", "boots"]:
		g.def = power
		g.hp = 4 * power
	else:
		g.mp = 5 * power
		g.atk = power
	var label = ""
	for i in mini(rarity, 3):
		var a = D.AFFIX.pick_random()
		g[a[1]] += a[2] * (1 + rarity / 2)
		if i == 0:
			label = a[0] + " "
	g.name = "[%s] %s%s %s" % [D.RARITY[rarity], label, D.MATERIALS[mat], D.BASES[slot].pick_random()]
	return g

func _stat_text(g: Dictionary) -> String:
	return "공%d 방%d 체%d 마%d 속%d" % [g.atk, g.def, g.hp, g.mp, g.spd]

func _give_gear(rarity: int, slot := "") -> void:
	if gear.size() >= 60:
		gear.pop_front()
	var g = _make_gear(slot if slot != "" else D.SLOTS.keys().pick_random(), rarity)
	gear.append(g)
	_say("장비 획득: " + g.name)

func _equip(g: Dictionary) -> void:
	var old = worn.get(g.slot)
	gear.erase(g)
	worn[g.slot] = g
	if old != null:
		gear.append(old)
	_commit()

func _salvage(g: Dictionary) -> void:
	gear.erase(g)
	bag["고철"] = bag.get("고철", 0) + 1 + g.rarity
	_commit()

# ---------- 생태계 ----------
func _habitat(x: float, z: float) -> String:
	if Vector2(x, z).distance_to(DESERT) < 360.0:
		return "desert"
	if Vector2(x, z).distance_to(VOLCANO) < 320.0:
		return "ash"
	return "green"

func _quad(st: SurfaceTool, col: Color, k: float) -> void:
	Poly.box(st, Vector3(0, 0.75, 0) * k, Vector3(0.55, 0.55, 1.1) * k, col)
	Poly.box(st, Vector3(0, 1.1, -0.7) * k, Vector3(0.38, 0.38, 0.45) * k, col.darkened(0.2))
	for x in [-0.2, 0.2]:
		Poly.box(st, Vector3(x, 1.38, -0.62) * k, Vector3(0.09, 0.25, 0.09) * k, col)
		for z in [-0.4, 0.4]:
			Poly.box(st, Vector3(x, 0.25, z) * k, Vector3(0.14, 0.5, 0.14) * k, col.darkened(0.35))

func _beast(type: int, pos: Vector3) -> void:
	var s = D.BEASTS[type]
	var node = Node3D.new()
	node.position = pos
	add_child(node)
	var col = Color(s[6])
	var k: float = s[7]
	var wings := []
	if s[2] == "biped":
		var body = Person.new()
		node.add_child(body)
		body.setup(col.darkened(0.3), col.darkened(0.5), col)
		body.scale = Vector3.ONE * k
	else:
		var st = Poly.begin()
		if s[2] == "slime":
			Poly.ball(st, Vector3(0, 0.5, 0) * k, 0.55 * k, col)
			for x in [-0.18, 0.18]:
				Poly.box(st, Vector3(x, 0.65, -0.52) * k, Vector3.ONE * 0.1 * k, Color.BLACK)
		elif s[2] == "bird":
			Poly.box(st, Vector3.ZERO, Vector3(0.25, 0.2, 0.6) * k, col)
			Poly.box(st, Vector3(0, 0.08, -0.38) * k, Vector3(0.18, 0.18, 0.18) * k, col)
			Poly.box(st, Vector3(0, 0.06, -0.52) * k, Vector3(0.06, 0.05, 0.14) * k, Color("e8a020"))
		else:
			_quad(st, col, k)
		Poly.node(st, node)
		if s[2] == "bird" or s[2] == "dragon":
			for side in [-1.0, 1.0]:
				var w = Poly.begin()
				_fin(w, Vector3(0, 0, -0.2) * k, Vector3(side * 1.1, 0, 0.1) * k, Vector3(0, 0, 0.25) * k, col.darkened(0.15))
				wings.append(Poly.node(w, node, Vector3(0, 0.95 * k if s[2] == "dragon" else 0.05, 0)))
	beasts.append({"body": node, "sp": type, "hp": float(s[3]), "cd": 0.0, "hunger": randf(), "dir": randf() * TAU, "turn": 0.0, "slow": 0.0, "wings": wings})

func _spawn_beast() -> void:
	var q = player.position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(22.0, 55.0)
	var ground = height(q.x, q.z)
	if Vector2(q.x, q.z).length() < 45.0 or ground < 0.2 or under != null:
		return
	var here = _habitat(q.x, q.z)
	var fit = []
	for i in D.BEASTS.size():
		var s = D.BEASTS[i]
		if s[8] != "any" and s[8] != here:
			continue
		# 먹이 피라미드: 초식·새는 많게, 포식자와 몬스터는 적게
		var weight = {"herb": 6, "bird": 5, "pred": 2, "raptor": 1, "monster": 2}[s[1]]
		if s[2] == "dragon":
			if beasts.any(func(b): return b.sp == i) or randf() > 0.1:
				continue
		for n in weight:
			fit.append(i)
	if fit.is_empty():
		return
	var type: int = fit.pick_random()
	q.y = ground + (8.0 if D.BEASTS[type][2] == "bird" else 0.0)
	# 초식동물과 새는 무리를 짓는다
	for n in (randi_range(2, 4) if D.BEASTS[type][1] in ["herb", "bird"] else 1):
		_beast(type, q + Vector3(n * 1.5, 0, randf_range(-2, 2)))

func _kill_beast(b: Dictionary) -> void:
	beasts.erase(b)
	foes.erase(b)
	b.body.queue_free()

func _ecology(delta: float) -> void:
	var p = player.position
	for b in beasts.duplicate():
		if not beasts.has(b):
			continue
		var s = D.BEASTS[b.sp]
		var role: String = s[1]
		var node: Node3D = b.body
		var pos = node.position
		if pos.distance_to(p) > 90.0 or under != null:
			_kill_beast(b)
			continue
		b.hunger = minf(1.0, b.hunger + delta * 0.02)
		b.cd -= delta
		b.slow -= delta
		var hunts = role in ["monster", "raptor"] or (role == "pred" and b.hunger > 0.5)
		var target = null
		var threat = null
		var best = 24.0 if hunts else 11.0
		for o in beasts:
			var r: String = D.BEASTS[o.sp][1]
			var d = pos.distance_to(o.body.position)
			if d >= best or o == b:
				continue
			if hunts and (r in ["herb", "bird"] or (role == "monster" and r == "pred")):
				best = d
				target = o
			elif role in ["herb", "bird"] and r in ["pred", "monster", "raptor"]:
				best = d
				threat = o.body.position
		var to_player = pos.distance_to(p)
		var goal = null
		if (role == "monster" and to_player < 18.0) or (role == "pred" and b.hunger > 0.6 and to_player < 12.0):
			goal = p
			target = null
		elif role in ["herb", "bird"] and to_player < 7.0:
			threat = p
		if target != null:
			goal = target.body.position
		var speed: float = s[5] * 0.35
		b.turn -= delta
		if threat != null:
			b.dir = atan2(pos.x - threat.x, pos.z - threat.z)
			speed = s[5]
		elif goal != null:
			b.dir = atan2(goal.x - pos.x, goal.z - pos.z)
			speed = s[5] if pos.distance_to(goal) > 1.2 else 0.0
		elif b.turn <= 0.0:
			b.turn = randf_range(2.0, 6.0)
			b.dir = randf() * TAU
		if b.slow > 0.0:
			speed *= 0.3
		var next = pos + Vector3(sin(b.dir), 0, cos(b.dir)) * speed * delta
		var ground = height(next.x, next.z)
		if s[2] == "bird" or s[2] == "dragon":
			var alt = 7.0 if s[2] == "bird" else 3.0
			if goal != null:
				alt = maxf(goal.y - ground + 0.5, 0.3)
			next.y = maxf(lerpf(pos.y, maxf(ground, SEA_Y) + alt, delta * 1.5), maxf(ground, SEA_Y) + 0.3)
			for i in b.wings.size():
				b.wings[i].rotation.z = sin(Time.get_ticks_msec() * 0.012 + b.sp) * 0.7 * (1.0 if i == 0 else -1.0)
		else:
			if ground < SEA_Y + 0.1 or Vector2(next.x, next.z).length() < 35.0:
				b.dir += PI
				continue
			next.y = ground
		node.position = next
		node.rotation.y = b.dir + PI
		if b.cd > 0.0:
			continue
		if target != null and next.distance_to(target.body.position) < 1.6:
			b.cd = 1.5
			target.hp -= s[4]
			if target.hp <= 0:
				b.hunger = 0.0
				_kill_beast(target)
		elif goal != null and target == null and next.distance_to(p) < 1.6 + s[7] * 0.5:
			b.cd = 1.6
			hp -= maxf(1.0, s[4] - bonus("def"))
			_burst(p + Vector3(0, 1, 0), Color("ff4433"))

# ---------- 전투 연동: 공격/스킬/마법이 동물에도 적용 ----------
func _attack() -> void:
	foes.append_array(beasts)
	super._attack()
	foes = foes.filter(func(f): return not f.has("sp"))

func _skill(i: int) -> void:
	foes.append_array(beasts)
	super._skill(i)
	foes = foes.filter(func(f): return not f.has("sp"))

func _hurt(f: Dictionary, dmg: float) -> void:
	if not f.has("sp"):
		var had = foes.has(f)
		super._hurt(f, dmg)
		if had and not foes.has(f):
			_progress("foe", "")
			if randf() < 0.4:
				_give_gear(_roll(FOES[f.type][4]))
		return
	if not beasts.has(f):
		return
	var s = D.BEASTS[f.sp]
	f.hp -= dmg
	_burst(f.body.position + Vector3(0, 0.8, 0), Color("ffcc55"))
	if f.hp > 0:
		_say("%s HP %d" % [s[0], f.hp])
		return
	_kill_beast(f)
	bag[s[9]] = bag.get(s[9], 0) + 1
	xp += s[10]
	while xp >= level * 60:
		xp -= level * 60
		level += 1
		points += 1
		hp = max_hp()
	_say("%s 처치: %s 획득" % [s[0], s[9]])
	_progress("kill", s[0])
	if s[1] == "monster" and randf() < 0.45:
		_give_gear(_roll(s[10]))
	_commit()

func _roll(worth: int) -> int:
	var r = randf() - minf(worth, 200) * 0.0008
	return 4 if r < 0.01 else 3 if r < 0.06 else 2 if r < 0.2 else 1 if r < 0.5 else 0

# ---------- 마법 ----------
func _cast() -> void:
	var s = D.SPELLS[spell]
	if spell_cd > 0.0 or mp < s[1]:
		_say("마력이 모자라거나 준비 중이다")
		return
	mp -= s[1]
	spell_cd = 1.5
	var col = Color(s[3])
	var power = (s[2] + level * 3) * D.JOBS[job][4]
	if spell == 3:
		hp = minf(max_hp(), hp + power)
		_burst(player.position + Vector3(0, 1.5, 0), col)
		return
	if spell == 4:
		_burst(player.position + Vector3(0, 1, 0), col)
		player.move_and_collide(_forward() * s[2])
		_burst(player.position + Vector3(0, 1, 0), col)
		return
	var list = (foes + beasts).filter(func(f): return f.body.position.distance_to(player.position) < 22.0)
	list.sort_custom(func(a, b): return a.body.position.distance_to(player.position) < b.body.position.distance_to(player.position))
	foes.append_array(beasts)
	for f in list.slice(0, [1, 6, 4][spell]):
		_face(f)
		_burst(f.body.position + Vector3(0, 1, 0), col)
		if spell == 1:
			f.slow = 4.0
		_hurt(f, power)
	foes = foes.filter(func(f): return not f.has("sp"))

# ---------- 퀘스트 / 기술 ----------
func _progress(kind: String, target: String) -> void:
	for i in taken.keys():
		var q = D.QUESTS[i]
		if q[1] == kind and q[2] == target:
			taken[i] += 1

func _count(i: int) -> int:
	var q = D.QUESTS[i]
	return mini(q[3], bag.get(q[2], 0) if q[1] == "item" else taken.get(i, 0))

func _quest_button(i: int) -> void:
	var q = D.QUESTS[i]
	if not taken.has(i):
		taken[i] = 0
	elif _count(i) >= q[3]:
		if q[1] == "item":
			bag[q[2]] -= q[3]
		taken.erase(i)
		done[i] = true
		xp += q[4]
		_give_gear(q[5])
	_commit()

func _craft(i: int) -> void:
	var r = D.RECIPES[i]
	var need := {}
	for m in r[1]:
		need[m] = maxi(1, r[1][m] - (1 if job == 3 else 0))
		if bag.get(m, 0) < need[m]:
			_say("재료가 부족하다")
			return
	for m in need:
		bag[m] -= need[m]
	if r[2] in ["potion", "ether"]:
		_add(r[2], 1)
	else:
		_give_gear(r[3], r[2])
	_commit()

func _set_job(i: int) -> void:
	job = i
	hp = minf(hp, max_hp())
	mp = minf(mp, max_mp())
	_commit()

# ---------- UI/저장 ----------
func _commit() -> void:
	if DisplayServer.get_name() != "headless":
		var c = ConfigFile.new()
		for k in ["gear", "worn", "bag", "job", "taken", "done"]:
			c.set_value("p", k, get(k))
		c.save(LIFE_SAVE)
		_save()
	if panel_kind in ["gear", "quest", "job"]:
		_refresh.call_deferred()

func _refresh() -> void:
	if not panel_kind in ["gear", "quest", "job"]:
		super._refresh()
		return
	if panel != null:
		panel.queue_free()
	panel = PanelContainer.new()
	ui.add_child(panel)
	var outer = VBoxContainer.new()
	panel.add_child(outer)
	_button(outer, "닫기", _toggle.bind(panel_kind))
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(680, 440)
	outer.add_child(scroll)
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	if panel_kind == "gear":
		_label(box, "장착 — 공격 %d / 방어 %d" % [atk(), bonus("def")])
		for slot in D.SLOTS:
			_label(box, "%s: %s" % [D.SLOTS[slot], worn[slot].name + "  " + _stat_text(worn[slot]) if worn.has(slot) else "-"])
		_label(box, "보관함 (누르면 장착)")
		for g in gear:
			var row = HBoxContainer.new()
			box.add_child(row)
			_button(row, "%s  %s" % [g.name, _stat_text(g)], _equip.bind(g))
			_button(row, "분해", _salvage.bind(g))
		_label(box, "재료: " + str(bag))
	elif panel_kind == "quest":
		for i in D.QUESTS.size():
			var q = D.QUESTS[i]
			# 주 퀘스트는 순서대로 열린다
			if done.has(i) or (i > 0 and i < 5 and not done.has(i - 1)):
				continue
			var state = "수락" if not taken.has(i) else ("완료 보고" if _count(i) >= q[3] else "진행 %d/%d" % [_count(i), q[3]])
			_button(box, "%s — %s  [%s]" % [q[0], q[6], state], _quest_button.bind(i))
		_label(box, "완료 %d / %d" % [done.size(), D.QUESTS.size()])
	else:
		_label(box, "직업 (현재: %s)" % D.JOBS[job][0])
		for i in D.JOBS.size():
			_button(box, "%s — %s" % [D.JOBS[i][0], D.JOBS[i][5]], _set_job.bind(i))
		_label(box, "기술: 제작  ·  보유 재료 " + str(bag))
		for i in D.RECIPES.size():
			_button(box, "%s ← %s" % [D.RECIPES[i][0], str(D.RECIPES[i][1])], _craft.bind(i))
	panel.reset_size()
	panel.position = (get_viewport().get_visible_rect().size - panel.get_combined_minimum_size()) / 2.0

func _ready() -> void:
	super._ready()
	var c = ConfigFile.new()
	if c.load(LIFE_SAVE) == OK:
		for k in c.get_section_keys("p"):
			set(k, c.get_value("p", k))
		hp = max_hp()
		mp = max_mp()
	tracker = _label(ui, "", Vector2(340, 190))
	if DisplayServer.get_name() == "headless":
		_life_test()

func _life_test() -> void:
	for i in D.BEASTS.size():
		_beast(i, player.position + Vector3(60 + i, 0, 60))
	for slot in D.SLOTS:
		_give_gear(4, slot)
	while not gear.is_empty() and worn.size() < 6:
		_equip(gear[0])
	for i in 30:
		_ecology(0.1)
	for i in D.SPELLS.size():
		spell = i
		spell_cd = 0.0
		mp = 999.0
		_cast()
	for k in ["gear", "quest", "job"]:
		_toggle(k)
	_toggle("job")
	_quest_button(0)
	_craft(0)
	for b in beasts.duplicate():
		_hurt(b, 9999.0)
	print("life self test done")
	worn = {}
	gear = []
	bag = {}
	taken = {}
	level = 1

func _touch_ui() -> void:
	super._touch_ui()
	var keys = [["장비", KEY_P], ["퀘스트", KEY_L], ["직업", KEY_O], ["마법", KEY_G], ["전환", KEY_R]]
	for i in keys.size():
		var b = TouchScreenButton.new()
		var shape = RectangleShape2D.new()
		shape.size = Vector2(72, 56)
		b.shape = shape
		b.position = Vector2(get_viewport().get_visible_rect().size.x - 620 + i * 82, 40)
		b.pressed.connect(_send.bind(keys[i][1], true))
		b.released.connect(_send.bind(keys[i][1], false))
		ui.add_child(b)
		_label(b, keys[i][0])

func _unhandled_input(ev: InputEvent) -> void:
	super._unhandled_input(ev)
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	var k = ev.physical_keycode
	if k == KEY_P:
		_toggle("gear")
	elif k == KEY_L:
		_toggle("quest")
	elif k == KEY_O:
		_toggle("job")
	elif k == KEY_R:
		spell = (spell + 1) % D.SPELLS.size()
	elif k == KEY_G:
		_cast()

# 수중 생물이 지형을 뚫지 않게: 머리·몸·꼬리 아래 바닥을 검사한다
func _creatures(delta: float) -> void:
	super._creatures(delta)
	for c in creatures.duplicate():
		var size: float = SPECIES[c.type][4]
		var n: Node3D = c.node
		var ahead = Vector3.FORWARD.rotated(Vector3.UP, n.rotation.y) * size * 0.8
		var floor_y = -999.0
		for q in [n.position, n.position + ahead, n.position - ahead]:
			floor_y = maxf(floor_y, height(q.x, q.z))
		var low = floor_y + size * 0.3 + 0.7
		var high = SEA_Y - size * 0.25
		if low > high:
			# 얕은 곳에 닿으면 깊은 쪽으로 서식 중심을 옮기고, 그 동안은 숨긴다
			var best: Vector3 = c.home
			for d in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				var q: Vector3 = c.home + d * 6.0
				if height(q.x, q.z) < height(best.x, best.z):
					best = q
			if best == c.home:
				creatures.erase(c)
				n.queue_free()
				continue
			c.home = best
			n.visible = false
		else:
			n.visible = true
			n.position.y = clampf(n.position.y, low, high)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_ecology(delta)
	spell_cd -= delta
	beast_wait -= delta
	if beast_wait <= 0.0:
		beast_wait = 1.0
		if beasts.size() < 26:
			_spawn_beast()
	# 장비 속도 보너스
	var spd = minf(bonus("spd") * 0.02, 0.4)
	if spd > 0.0 and under == null:
		player.move_and_collide(Vector3(player.velocity.x, 0, player.velocity.z) * delta * spd)
	# 답사 퀘스트
	for i in taken.keys():
		var q = D.QUESTS[i]
		if q[1] == "visit" and _habitat(player.position.x, player.position.z) == q[2]:
			taken[i] = 1
	var text = "직업 %s  ·  마법[G] %s (R 전환)  ·  P 장비  L 퀘스트  O 직업/제작" % [D.JOBS[job][0], D.SPELLS[spell][0]]
	for i in taken.keys().slice(0, 3):
		text += "\n◆ %s %d/%d" % [D.QUESTS[i][0], _count(i), D.QUESTS[i][3]]
	tracker.text = text
