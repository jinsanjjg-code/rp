extends "res://polish.gd"
# 화면 구성: 위쳐(좌상단 체력, 우상단 미니맵·의뢰), 스카이림(상단 나침반),
# 디아블로(하단 단축슬롯), 젤다(필요할 때만 표시, 나머지는 메뉴로)

const BRASS := Color("c9a44c")
const DARK := Color(0.09, 0.07, 0.05, 0.88)

var canvas: Control
var quest_text: Label
var help_text: Label
var menu: PanelContainer
var extra_layers := []
var skin: Theme

func _box(bg: Color) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = BRASS
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(8)
	return s

func _ready() -> void:
	super._ready()
	skin = Theme.new()
	skin.default_font = _font()
	skin.set_stylebox("panel", "PanelContainer", _box(DARK))
	skin.set_stylebox("normal", "Button", _box(Color(0.17, 0.13, 0.09, 0.95)))
	skin.set_stylebox("hover", "Button", _box(Color(0.35, 0.26, 0.13, 0.95)))
	skin.set_stylebox("pressed", "Button", _box(Color(0.5, 0.37, 0.15, 0.95)))
	# 기존에 흩어져 있던 표시를 숨김
	hint.get_parent().get_child(0).hide()
	stats.hide()
	tracker.hide()
	for n in ui.get_children():
		if n is Label and n.text.begins_with("J/"):
			n.hide()
	# 음량·날씨 창은 메뉴(Esc)에서만 보인다
	extra_layers = [title.get_parent().get_parent()]
	if audio != null:
		for n in audio.get_children():
			if n is CanvasLayer:
				extra_layers.append(n)
	for l in extra_layers:
		l.visible = false
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_draw_hud)
	ui.add_child(canvas)
	ui.move_child(canvas, 0)
	quest_text = _label(ui, "")
	quest_text.add_theme_font_size_override("font_size", 15)
	help_text = _label(ui, "WASD 이동 · Shift 달리기 · Space 점프 · Q 회피/잠수 · J/클릭 공격\nZ X C V 스킬 · G 마법 · R 마법 전환 · Y 물약 · E 대화 · F 입장 · T 이동\nI 가방 · P 장비 · K 스킬 · O 직업 · H 기술 · L 퀘스트 · M 지도 · B 상점", Vector2(16, 170))
	help_text.hide()
	for l in [place, log_label]:
		l.add_theme_font_size_override("font_size", 15)
	if DisplayServer.get_name() == "headless":
		_menu()
		_refresh_hud()
		_menu()
		_toggle("inv")
		_toggle("inv")
		print("hud self test done")

func _bar(at: Vector2, width: float, ratio: float, col: Color, text: String) -> void:
	canvas.draw_rect(Rect2(at, Vector2(width, 18)), DARK)
	canvas.draw_rect(Rect2(at, Vector2(width * clampf(ratio, 0.0, 1.0), 18)), col)
	canvas.draw_rect(Rect2(at, Vector2(width, 18)), BRASS, false, 2.0)
	canvas.draw_string(_font(), at + Vector2(6, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)

func _slot(at: Vector2, key: String, name_: String, wait: float, total: float) -> void:
	var r = Rect2(at, Vector2(66, 56))
	canvas.draw_rect(r, DARK)
	if wait > 0.0:
		canvas.draw_rect(Rect2(at, Vector2(66, 56.0 * clampf(wait / total, 0.0, 1.0))), Color(0.6, 0.6, 0.6, 0.4))
	canvas.draw_rect(r, BRASS, false, 2.0)
	canvas.draw_string(_font(), at + Vector2(5, 15), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, BRASS)
	canvas.draw_string(_font(), at + Vector2(2, 46), name_, HORIZONTAL_ALIGNMENT_CENTER, 62, 11)

func _draw_hud() -> void:
	var size = canvas.size
	var font = _font()
	# 체력이 낮으면 화면 테두리가 붉어진다
	if hp < max_hp() * 0.3:
		canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.05, 0.02, 0.35), false, 40.0)
	_bar(Vector2(16, 16), 260, hp / max_hp(), Color("a3271f"), "HP %d / %d" % [hp, max_hp()])
	_bar(Vector2(16, 40), 220, mp / max_mp(), Color("2456a8"), "MP %d / %d" % [mp, max_mp()])
	var y = 64.0
	if stamina < 99.0:
		_bar(Vector2(16, y), 180, stamina / 100.0, Color("3f8f3a"), "기력")
		y += 24
	if breath < 39.5:
		_bar(Vector2(16, y), 180, breath / 40.0, Color("2a9bb5"), "산소")
		y += 24
	canvas.draw_string(font, Vector2(16, y + 16), "Lv.%d  %s %d  ·  금화 %d" % [level, D.JOBS[job][0], job_level(), gold], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, BRASS)
	canvas.draw_rect(Rect2(0, size.y - 6, size.x * xp / (level * 60.0), 6), BRASS)
	# 나침반: 발견한 장소와 핀의 방향
	var mid = size.x / 2.0
	canvas.draw_rect(Rect2(mid - 210, 10, 420, 24), DARK)
	var me = Vector2(player.position.x, player.position.z)
	var marks = [["북", Vector2(0, -1), Color.WHITE], ["동", Vector2(1, 0), Color.WHITE], ["남", Vector2(0, 1), Color.WHITE], ["서", Vector2(-1, 0), Color.WHITE]]
	for s in _places():
		if found.has(s.name):
			marks.append(["◆", s.pos - me, Color.GOLD])
	if pin != Vector2.INF:
		marks.append(["▼", pin - me, Color.MAGENTA])
	for m in marks:
		var a = wrapf(atan2(m[1].x, -m[1].y) + pivot.rotation.y, -PI, PI)
		if absf(a) < 1.5:
			canvas.draw_string(font, Vector2(mid + a * 135.0 - 8, 28), m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, m[2])
	if DisplayServer.is_touchscreen_available():
		return
	# 단축슬롯
	var x = mid - 252.0
	var bottom = size.y - 68.0
	for i in 4:
		_slot(Vector2(x + i * 72, bottom), ["Z", "X", "C", "V"][i], SKILLS[i][0], cooldown[i], SKILLS[i][2])
	_slot(Vector2(x + 288, bottom), "G", D.SPELLS[spell][0], spell_cd, 1.5)
	_slot(Vector2(x + 360, bottom), "Q", "회피", 25.0 - stamina, 25.0)
	_slot(Vector2(x + 432, bottom), "Y", "물약 %d" % inv.get("potion", 0), 0.0, 1.0)

func _refresh_hud() -> void:
	var size = get_viewport().get_visible_rect().size
	radar.position = Vector2(size.x - 100, 100)
	radar.visible = menu == null and panel == null
	quest_text.visible = radar.visible
	quest_text.position = Vector2(size.x - 300, 190)
	var text = ""
	for i in taken.keys().slice(0, 3):
		text += "◆ %s  %d/%d\n" % [D.QUESTS[i][0], _count(i), D.QUESTS[i][3]]
	quest_text.text = text
	place.position = Vector2(size.x / 2.0 - 190, 40)
	log_label.position = Vector2(size.x / 2.0 - 190, 66)
	hint.offset_top = -140
	talk.offset_top = -108
	canvas.visible = menu == null
	canvas.queue_redraw()

func _menu() -> void:
	if panel != null:
		_toggle(panel_kind)
		return
	if menu != null:
		menu.queue_free()
		menu = null
	else:
		menu = PanelContainer.new()
		menu.theme = skin
		ui.add_child(menu)
		var grid = GridContainer.new()
		grid.columns = 2
		menu.add_child(grid)
		for item in [["가방 (I)", "inv"], ["장비 (P)", "gear"], ["스킬 (K)", "skill"], ["직업·제작 (O)", "job"], ["기술 트리 (H)", "tech"], ["퀘스트 (L)", "quest"], ["세계 지도 (M)", "map"]]:
			_button(grid, item[0], _from_menu.bind(item[1]))
		_button(grid, "계속하기 (Esc)", _menu)
		menu.position = (get_viewport().get_visible_rect().size - menu.get_combined_minimum_size()) / 2.0
	for l in extra_layers:
		l.visible = menu != null

func _from_menu(kind: String) -> void:
	_menu()
	_toggle(kind)

func _refresh() -> void:
	super._refresh()
	if panel != null and skin != null:
		panel.theme = skin
		panel.reset_size()
		panel.position = ((get_viewport().get_visible_rect().size - panel.get_combined_minimum_size()) / 2.0).max(Vector2.ZERO)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.physical_keycode == KEY_ESCAPE:
			_menu()
			return
		if ev.physical_keycode == KEY_F1:
			help_text.visible = not help_text.visible
		elif ev.physical_keycode == KEY_Y and inv.get("potion", 0) > 0:
			_use("potion")
		if menu != null:
			return
	super._unhandled_input(ev)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_refresh_hud()
	if Engine.get_physics_frames() % 600 < 300 and Time.get_ticks_msec() < 20000:
		place.text = "F1 조작법  ·  Esc 메뉴"
	elif under == null and player.position.y >= SEA_Y:
		place.text = ""
