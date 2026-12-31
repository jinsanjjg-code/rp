extends "res://shop.gd"
# 참고: 젤다(탐험 지도·핀), 엘든 링(회피·지역 난이도), 위쳐(NPC 의뢰·약점),
# 디아블로(세트 아이템·일괄 정리), 파이널 판타지(직업 레벨)

const EXTRA_SAVE := "user://polish.cfg"
const CELL := 200.0
# 약점: 0 화염, 1 빙결, 2 번개 (기계 적은 모두 번개에 약함)
const WEAK = {"슬라임": 0, "해골병": 0, "미이라": 0, "화염 정령": 1, "용암 골렘": 1, "비룡": 1,
	"모래 전갈": 1, "태엽 거미": 2, "망령": 2, "오크 전사": 2}
# 세트: [이름, 2개 효과, 4개 효과]
const SETS = [
	["태엽 기사", {"def": 8}, {"atk": 25, "hp": 80}],
	["별의 마도사", {"mp": 60}, {"mp": 100, "atk": 18}],
	["바람 사냥꾼", {"spd": 4}, {"atk": 35, "spd": 4}]]
# 마을 사람별 의뢰 (data.gd QUESTS 번호)
const NPC_QUEST = [0, 1, 6, 5, 7, 8]

var cells := {}
var found := {"시작 마을": true}
var pin := Vector2.INF
var job_xp := {}
var stamina := 100.0
var roll_time := 0.0
var safe_time := 0.0
var combo := 0
var combo_time := 0.0
var melee := false
var casting := -1
var travel_at := 0
var discover_wait := 0.0

# ---------- 직업 레벨 / 세트 ----------
func job_level() -> int:
	return mini(10, 1 + int(sqrt(job_xp.get(job, 0) / 40.0)))

func atk() -> float:
	return super.atk() * (1.0 + 0.03 * (job_level() - 1))

func max_hp() -> float:
	return super.max_hp() * (1.0 + 0.02 * (job_level() - 1))

func _set_count(i: int) -> int:
	return worn.values().filter(func(g): return g.get("set", -1) == i).size()

func bonus(stat: String) -> int:
	var n = super.bonus(stat)
	for i in SETS.size():
		var c = _set_count(i)
		if c >= 2:
			n += SETS[i][1].get(stat, 0)
		if c >= 4:
			n += SETS[i][2].get(stat, 0)
	return n

func _give_set() -> void:
	var i = randi() % SETS.size()
	var slot: String = D.SLOTS.keys().pick_random()
	var g = _make_gear(slot, 4)
	g["set"] = i
	g.name = "[세트] %s의 %s" % [SETS[i][0], D.BASES[slot].pick_random()]
	gear.append(g)
	_say("세트 아이템 획득: " + g.name)

func _score(g: Dictionary) -> int:
	return g.atk * 3 + g.def * 3 + int(g.hp / 4) + int(g.mp / 5) + g.spd * 4 + (30 if g.has("set") else 0)

func _auto_equip() -> void:
	gear.sort_custom(func(a, b): return _score(a) > _score(b))
	for g in gear.duplicate():
		if not worn.has(g.slot) or _score(g) > _score(worn[g.slot]):
			_equip(g)

func _salvage_common() -> void:
	for g in gear.duplicate():
		if g.rarity <= 1 and not g.has("set"):
			_salvage(g)

# ---------- 전투 ----------
func _attack() -> void:
	if swing <= 0.0:
		combo = combo % 3 + 1 if combo_time > 0.0 else 1
		combo_time = 1.0
	melee = true
	super._attack()
	melee = false

func _cast() -> void:
	casting = spell
	super._cast()
	casting = -1

func _number(pos: Vector3, text: String, col: Color) -> void:
	var l = Label3D.new()
	l.text = text
	l.font = _font()
	l.font_size = 56
	l.outline_size = 10
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos + Vector3(randf_range(-0.4, 0.4), 2.0, 0)
	add_child(l)
	var tw = l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 1.2, 0.7)
	tw.tween_callback(l.queue_free)

func _hurt(f: Dictionary, dmg: float) -> void:
	if not (foes.has(f) or beasts.has(f)):
		return
	var is_beast = f.has("sp")
	var title_: String = D.BEASTS[f.sp][0] if is_beast else FOES[f.type][0]
	var col = Color.WHITE
	if melee:
		dmg *= 1.0 + 0.15 * (combo - 1)
	if casting >= 0 and casting == (WEAK.get(title_, -1) if is_beast else 2):
		dmg *= 1.6
		col = Color.AQUA
	if randf() < 0.12 + 0.01 * job_level():
		dmg *= 1.8
		col = Color.ORANGE
	_number(f.body.position, str(int(dmg)), col)
	var worth: int = D.BEASTS[f.sp][10] if is_beast else FOES[f.type][4]
	super._hurt(f, dmg)
	if foes.has(f) or beasts.has(f):
		return
	var before = job_level()
	job_xp[job] = job_xp.get(job, 0) + worth
	if job_level() > before:
		_say("%s 직업 레벨 %d!" % [D.JOBS[job][0], job_level()])
	if worth >= 55 and randf() < 0.1:
		_give_set()
	_save_extra()

func _dodge() -> void:
	if roll_time > 0.0 or stamina < 25.0 or player.position.y < SEA_Y - 0.3:
		return
	stamina -= 25.0
	roll_time = 0.3
	safe_time = 0.45
	_burst(player.position + Vector3(0, 0.4, 0), Color("d8c8a0"))

# 마을에서 멀수록 강한 개체가 나온다 (레벨에 맞춰 조정하지 않음)
func _beast(type: int, pos: Vector3) -> void:
	super._beast(type, pos)
	beasts[-1].hp *= 1.0 + Vector2(pos.x, pos.z).length() / 800.0

# ---------- 의뢰 ----------
func _talk_quest() -> void:
	var who = _near()
	if who == null:
		return
	for i in npcs.size():
		if npcs[i].name != who.name:
			continue
		var q: int = NPC_QUEST[i]
		if done.has(q) or (q > 0 and q < 5 and not done.has(q - 1)):
			return
		if not taken.has(q):
			_quest_button(q)
			talk.text = D.QUESTS[q][6] + "  (의뢰 수락)"
		elif _count(q) >= D.QUESTS[q][3]:
			_quest_button(q)
			talk.text = who.name + ": 고맙네! 약속한 보상이야."
		else:
			talk.text = "%s: 아직이군. (%d/%d)" % [who.name, _count(q), D.QUESTS[q][3]]
		talk_time = 4.0

# ---------- 지도 ----------
func _places() -> Array:
	return SITES + CITIES + WATERS

func _discover() -> void:
	var p = Vector2(player.position.x, player.position.z)
	var c = Vector2i((p / CELL).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			cells[c + Vector2i(x, y)] = true
	for s in _places():
		if not found.has(s.name) and p.distance_to(s.pos) < 90.0:
			found[s.name] = true
			_say("새로운 장소 발견: " + s.name)
			_save_extra()

func _travel_next() -> void:
	var list = _places().filter(func(s): return found.has(s.name))
	travel_at = (travel_at + 1) % list.size()
	var q: Vector2 = list[travel_at].pos + Vector2(0, 8)
	_travel(Vector3(q.x, maxf(height(q.x, q.y), SEA_Y) + 1.0, q.y))
	_say(list[travel_at].name)

func _refresh() -> void:
	super._refresh()
	if panel_kind == "gear":
		var outer = panel.get_child(0)
		_button(outer, "최강 장비 자동 장착", _auto_equip)
		_button(outer, "일반·고급 장비 일괄 분해", _salvage_common)
		for i in SETS.size():
			_label(outer, "%s 세트 %d/4  (2: %s, 4: %s)" % [SETS[i][0], _set_count(i), str(SETS[i][1]), str(SETS[i][2])])
		panel.reset_size()
		panel.position.y = 0
	if panel_kind != "map":
		return
	for rect in panel.find_children("*", "TextureRect", true, false):
		rect.mouse_filter = Control.MOUSE_FILTER_STOP
		rect.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				pin = (ev.position / 260.0 - Vector2.ONE) * MAP_E
				rect.queue_redraw())
		rect.draw.connect(func():
			var size = CELL / MAP_E * 260.0
			for x in range(-9, 9):
				for y in range(-9, 9):
					if not cells.has(Vector2i(x, y)):
						var at = (Vector2(x, y) * CELL / MAP_E + Vector2.ONE) * 260.0
						rect.draw_rect(Rect2(at, Vector2(size, size)).intersection(Rect2(0, 0, 520, 520)), Color(0.13, 0.1, 0.07, 0.96))
			if pin != Vector2.INF:
				rect.draw_circle((pin / MAP_E + Vector2.ONE) * 260.0, 7, Color.MAGENTA))
	_label(panel.get_child(0), "지도를 눌러 핀 표시 · 발견한 장소만 T로 이동")
	panel.reset_size()
	panel.position.y = 0

# ---------- 저장/입력/갱신 ----------
func _save_extra() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var c = ConfigFile.new()
	for k in ["cells", "found", "pin", "job_xp"]:
		c.set_value("p", k, get(k))
	c.save(EXTRA_SAVE)

func _ready() -> void:
	super._ready()
	var c = ConfigFile.new()
	if c.load(EXTRA_SAVE) == OK:
		for k in c.get_section_keys("p"):
			set(k, c.get_value("p", k))
	_discover()
	radar.draw.connect(func():
		if pin != Vector2.INF:
			var q = pin - Vector2(player.position.x, player.position.z)
			radar.draw_circle(q.rotated(pivot.rotation.y).limit_length(75), 6, Color.MAGENTA))
	if DisplayServer.get_name() == "headless":
		_polish_test()

func _polish_test() -> void:
	for i in 8:
		_give_set()
	_auto_equip()
	_toggle("gear")
	_salvage_common()
	_toggle("gear")
	pin = Vector2(100, 100)
	_toggle("map")
	_toggle("map")
	_dodge()
	_beast(8, player.position + Vector3(0, 0, -2))
	_attack()
	_hurt(beasts[-1], 9999.0)
	player.position = Vector3(npcs[0].node.position) + Vector3(1, 0, 0)
	_talk_quest()
	_travel_next()
	print("polish self test done")
	worn = {}
	gear = []
	taken = {}
	job_xp = {}
	bag = {}

func _touch_ui() -> void:
	super._touch_ui()
	var b = TouchScreenButton.new()
	var shape = RectangleShape2D.new()
	shape.size = Vector2(72, 72)
	b.shape = shape
	b.position = Vector2(60, get_viewport().get_visible_rect().size.y - 350)
	b.pressed.connect(_dodge)
	ui.add_child(b)
	_label(b, "회피")

func _unhandled_input(ev: InputEvent) -> void:
	var key = ev is InputEventKey and ev.pressed and not ev.echo
	if key and ev.physical_keycode == KEY_T and under == null:
		_travel_next()
		return
	super._unhandled_input(ev)
	if key and ev.physical_keycode == KEY_Q:
		_dodge()
	elif key and ev.physical_keycode == KEY_E:
		_talk_quest()

func _physics_process(delta: float) -> void:
	var before = hp
	super._physics_process(delta)
	if safe_time > 0.0:
		safe_time -= delta
		hp = maxf(hp, before)
	if roll_time > 0.0:
		roll_time -= delta
		player.move_and_collide(_forward() * 16.0 * delta)
		hero.rotation.x = -roll_time * 3.0
	else:
		hero.rotation.x = 0.0
		stamina = minf(100.0, stamina + delta * 22.0)
	combo_time -= delta
	discover_wait -= delta
	if discover_wait <= 0.0:
		discover_wait = 1.0
		_discover()
	tracker.text += "\n기력 %d  ·  Q 회피  ·  직업 Lv.%d" % [stamina, job_level()]
	if pin != Vector2.INF:
		tracker.text += "  ·  핀까지 %dm" % pin.distance_to(Vector2(player.position.x, player.position.z))
