extends "res://life.gd"
# 기술 트리와 종류별 상점

const SHOP_SAVE := "user://shop.cfg"
const BRANCH := ["전쟁", "비전", "기관", "탐험"]
const COST := [1, 1, 2, 3]
# 갈래당 4단계: [이름, 설명, 효과]. 앞 단계가 선행조건, 4단계 핵심 기술은 하나만
const TECH = [
	[["무기 연마", "공격 +10%", {"atk": 0.1}], ["갑주 숙련", "방어 +4", {"def": 4}], ["전투 호흡", "스킬 재사용 -20%", {"haste": 0.2}], ["전쟁군주", "공격 +25%, 체력 +15%", {"atk": 0.25, "hp": 0.15}]],
	[["마력 증폭", "마력 +15%", {"mp": 0.15}], ["주문 가속", "마법 대기 -30%", {"cast": 0.3}], ["마력 절약", "마력 소모 -25%", {"thrift": 0.25}], ["대마도", "마력 +30%, 초당 회복 2", {"mp": 0.3, "regen": 2.0}]],
	[["흥정술", "상점가 -10%", {"trade": 0.1}], ["정밀 제작", "장비 등급 상승 확률 15%", {"forge": 0.15}], ["황금손", "금화 +30%", {"gold": 0.3}], ["명장", "등급 상승 확률 +30%", {"forge": 0.3}]],
	[["강행군", "이동 속도 증가", {"spd": 5}], ["깊은 숨", "산소 소모 -50%", {"breath": 0.5}], ["채집가", "전리품 추가 확률 40%", {"forage": 0.4}], ["개척자", "희귀 전리품 증가, 체력 +20%", {"luck": 120, "hp": 0.2}]]]
# 종류: [이름, 판매 부위/품목, 가격배율, 지붕색]
const SHOPS = [
	["대장간", ["weapon"], 1.0, "7a2a20"], ["방어구점", ["helm", "armor", "boots"], 1.0, "2a4a6a"],
	["잡화점", ["potion", "ether", "가죽", "고기", "깃털"], 1.0, "3a6a3a"], ["마법 공방", ["ring", "amulet", "ether"], 1.2, "5a3a7a"],
	["기관 공방", ["boots", "ring", "고철", "톱니"], 1.1, "b08d3e"], ["암시장", ["weapon", "armor", "amulet"], 2.5, "202028"]]
const GOODS := {"potion": 30, "ether": 35, "가죽": 14, "고기": 8, "깃털": 6, "고철": 12, "톱니": 25}

var gold := 150
var tech := {}
var stalls := []
var stock := {}
var shop_id := 0

func t(stat: String) -> float:
	var n := 0.0
	for id in tech:
		n += TECH[id / 4][id % 4][2].get(stat, 0.0)
	return n

func tech_points() -> int:
	var n = level + done.size()
	for id in tech:
		n -= COST[id % 4]
	return n

func atk() -> float:
	return super.atk() * (1.0 + t("atk"))

func max_hp() -> float:
	return super.max_hp() * (1.0 + t("hp"))

func max_mp() -> float:
	return super.max_mp() * (1.0 + t("mp"))

func bonus(stat: String) -> int:
	var extra = int(t(stat)) if stat in ["def", "spd"] else 0
	return super.bonus(stat) + extra

func _roll(worth: int) -> int:
	return super._roll(worth + int(t("luck")))

func _make_gear(slot: String, rarity: int) -> Dictionary:
	if randf() < t("forge"):
		rarity = mini(rarity + 1, 4)
	return super._make_gear(slot, rarity)

func _cast() -> void:
	var ready_ = spell_cd <= 0.0 and mp >= D.SPELLS[spell][1]
	super._cast()
	if ready_:
		spell_cd *= 1.0 - t("cast")
		mp = minf(max_mp(), mp + D.SPELLS[spell][1] * t("thrift"))

func _skill(i: int) -> void:
	var ready_ = cooldown[i] <= 0.0 and mp >= SKILLS[i][1]
	super._skill(i)
	if ready_:
		cooldown[i] *= 1.0 - t("haste")

func _hurt(f: Dictionary, dmg: float) -> void:
	var had = foes.has(f) or beasts.has(f)
	var is_beast = f.has("sp")
	super._hurt(f, dmg)
	if not had or foes.has(f) or beasts.has(f):
		return
	var worth: int = D.BEASTS[f.sp][10] if is_beast else FOES[f.type][4]
	gold += int(worth * randf_range(0.5, 1.2) * (1.0 + t("gold")))
	if is_beast and randf() < t("forage"):
		var loot: String = D.BEASTS[f.sp][9]
		bag[loot] = bag.get(loot, 0) + 1
	_commit()

# ---------- 상점 ----------
func _price(g: Dictionary) -> int:
	return (g.rarity + 1) * (g.rarity + 1) * 45 + g.atk * 6 + g.def * 8 + g.hp + g.mp

func _cost(base: int) -> int:
	return maxi(1, int(base * SHOPS[shop_id][2] * (1.0 - t("trade"))))

func _restock(id: int) -> void:
	var list = []
	var slots = SHOPS[id][1].filter(func(s): return D.SLOTS.has(s))
	if not slots.is_empty():
		for i in 6:
			var rarity = clampi(int(level / 4.0) + randi_range(-1, 1), 0, 3)
			if id == 5:
				rarity = randi_range(2, 4)
			list.append(super._make_gear(slots.pick_random(), rarity))
	stock[id] = list

func _buy_gear(g: Dictionary) -> void:
	var c = _cost(_price(g))
	if gold < c or gear.size() >= 60:
		_say("금화나 보관함 공간이 부족하다")
		return
	gold -= c
	stock[shop_id].erase(g)
	gear.append(g)
	_commit()

func _buy_goods(id: String) -> void:
	var c = _cost(GOODS[id])
	if gold < c:
		_say("금화가 부족하다")
		return
	gold -= c
	if id in ["potion", "ether"]:
		_add(id, 1)
	else:
		bag[id] = bag.get(id, 0) + 1
	_commit()

func _sell_gear(g: Dictionary) -> void:
	gear.erase(g)
	gold += int(_price(g) * 0.35)
	_commit()

func _sell_mat(id: String) -> void:
	if bag.get(id, 0) > 0:
		bag[id] -= 1
		gold += int(GOODS.get(id, 20) * 0.5)
		_commit()

func _new_stock() -> void:
	if gold >= 50:
		gold -= 50
		_restock(shop_id)
		_commit()

func _research(id: int) -> void:
	if tech.has(id) or tech_points() < COST[id % 4] or (id % 4 > 0 and not tech.has(id - 1)):
		_say("선행 기술이나 포인트가 부족하다")
		return
	if id % 4 == 3 and tech.keys().any(func(k): return k % 4 == 3):
		_say("핵심 기술은 하나만 고를 수 있다")
		return
	tech[id] = true
	_commit()

func _reset_tech() -> void:
	if gold >= 200:
		gold -= 200
		tech = {}
		_commit()

func _stall(id: int, pos: Vector3) -> void:
	var st = Poly.begin()
	for x in [-1.2, 1.2]:
		for z in [-0.8, 0.8]:
			Poly.box(st, Vector3(x, 1.2, z), Vector3(0.14, 2.4, 0.14), Color("5a3b22"))
	Poly.box(st, Vector3(0, 0.6, 0.5), Vector3(2.4, 0.9, 0.6), Color("8a6339"))
	Poly.frustum(st, Vector3(0, 2.4, 0), 2.0, 0.2, 0.9, 4, Color(SHOPS[id][3]))
	for i in 4:
		Poly.ball(st, Vector3(-0.8 + i * 0.5, 1.2, 0.5), 0.16, Color.from_hsv(id / 6.0 + i * 0.04, 0.6, 0.9))
	Poly.node(st, self, pos)
	var tag = Label3D.new()
	tag.text = SHOPS[id][0]
	tag.font = _font()
	tag.font_size = 48
	tag.outline_size = 10
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = pos + Vector3(0, 3.8, 0)
	add_child(tag)
	stalls.append({"id": id, "pos": pos})

func _open_shop() -> void:
	if panel_kind == "shop":
		_toggle("shop")
		return
	for s in stalls:
		if player.position.distance_to(s.pos) < 4.5:
			shop_id = s.id
			if not stock.has(shop_id):
				_restock(shop_id)
			_toggle("shop")
			return
	_say("가까운 상점이 없다")

# ---------- UI/저장 ----------
func _refresh() -> void:
	if not panel_kind in ["shop", "tech"]:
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
	scroll.custom_minimum_size = Vector2(700, 440)
	outer.add_child(scroll)
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	if panel_kind == "tech":
		_label(box, "기술 트리 — 포인트 %d (레벨과 퀘스트 완료로 획득)" % tech_points())
		for b in 4:
			_label(box, "— %s —" % BRANCH[b])
			for i in 4:
				var n = TECH[b][i]
				var mark = "■" if tech.has(b * 4 + i) else "□ (%d)" % COST[i]
				_button(box, "%s %d. %s — %s" % [mark, i + 1, n[0], n[1]], _research.bind(b * 4 + i))
		_button(box, "초기화 (금화 200)", _reset_tech)
	else:
		var s = SHOPS[shop_id]
		_label(box, "%s — 보유 금화 %d" % [s[0], gold])
		for g in stock.get(shop_id, []):
			_button(box, "구매 %d금  %s  %s" % [_cost(_price(g)), g.name, _stat_text(g)], _buy_gear.bind(g))
		for id in s[1]:
			if GOODS.has(id):
				_button(box, "구매 %d금  %s" % [_cost(GOODS[id]), ITEMS[id][0] if ITEMS.has(id) else id], _buy_goods.bind(id))
		_button(box, "새 재고 (금화 50)", _new_stock)
		_label(box, "판매")
		for g in gear:
			_button(box, "판매 %d금  %s" % [int(_price(g) * 0.35), g.name], _sell_gear.bind(g))
		for id in bag:
			if bag[id] > 0:
				_button(box, "판매 %d금  %s (보유 %d)" % [int(GOODS.get(id, 20) * 0.5), id, bag[id]], _sell_mat.bind(id))
	panel.reset_size()
	panel.position = (get_viewport().get_visible_rect().size - panel.get_combined_minimum_size()) / 2.0

func _commit() -> void:
	super._commit()
	if DisplayServer.get_name() != "headless":
		var c = ConfigFile.new()
		c.set_value("p", "gold", gold)
		c.set_value("p", "tech", tech)
		c.save(SHOP_SAVE)
	if panel_kind in ["shop", "tech"]:
		_refresh.call_deferred()

func _ready() -> void:
	super._ready()
	var c = ConfigFile.new()
	if c.load(SHOP_SAVE) == OK:
		gold = c.get_value("p", "gold", gold)
		tech = c.get_value("p", "tech", {})
		hp = max_hp()
		mp = max_mp()
	for i in SHOPS.size():
		var a = TAU * i / 6.0 + PI / 6.0
		_stall(i, Vector3(cos(a) * 11.0, 0, sin(a) * 11.0))
	for city in CITIES:
		for i in [2, 5]:
			_stall(i, Vector3(city.pos.x + i * 2.0 - 7.0, city.y, city.pos.y + 7.0))
	if DisplayServer.get_name() == "headless":
		_shop_test()

func _shop_test() -> void:
	gold = 99999
	for i in SHOPS.size():
		shop_id = i
		_restock(i)
		_toggle("shop")
		if not stock[i].is_empty():
			_buy_gear(stock[i][0])
		_toggle("shop")
	level = 30
	for id in 16:
		_research(id)
	_toggle("tech")
	_toggle("tech")
	_cast()
	_beast(6, player.position + Vector3(60, 0, 60))
	_hurt(beasts[-1], 9999.0)
	print("shop self test done")
	level = 1
	gold = 150
	tech = {}
	gear = []
	bag = {}

func _touch_ui() -> void:
	super._touch_ui()
	var keys = [["상점", KEY_B], ["기술", KEY_H]]
	for i in keys.size():
		var b = TouchScreenButton.new()
		var shape = RectangleShape2D.new()
		shape.size = Vector2(72, 56)
		b.shape = shape
		b.position = Vector2(get_viewport().get_visible_rect().size.x - 620 + i * 82, 104)
		b.pressed.connect(_send.bind(keys[i][1], true))
		b.released.connect(_send.bind(keys[i][1], false))
		ui.add_child(b)
		_label(b, keys[i][0])

func _unhandled_input(ev: InputEvent) -> void:
	super._unhandled_input(ev)
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if ev.physical_keycode == KEY_B:
		_open_shop()
	elif ev.physical_keycode == KEY_H:
		_toggle("tech")

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	mp = minf(max_mp(), mp + delta * t("regen"))
	if under == null and player.position.y + 1.6 < SEA_Y:
		breath = minf(40.0, breath + delta * t("breath"))
	tracker.text += "\n금화 %d  ·  B 상점  ·  H 기술 트리(%d)" % [gold, tech_points()]
