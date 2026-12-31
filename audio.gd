extends Node
# OPL3 칩 3개: 0 = 동작 효과음, 1 = 환경 효과음, 2 = BGM

const RATE := 44100
const SLOT := [0, 1, 2, 8, 9, 10, 16, 17, 18]
const CFG := "user://settings.cfg"
# [mod 20,40,60,80,E0, car 20,40,60,80,E0, C0]
const FLUTE = [0x21, 0x1a, 0xf2, 0x45, 0, 0x21, 0x04, 0x73, 0x26, 0, 0x08]
const BASS = [0x01, 0x12, 0xf4, 0x55, 0, 0x01, 0x04, 0xf3, 0x36, 0, 0x0a]
const HARP = [0x02, 0x22, 0xf5, 0x75, 0, 0x01, 0x0a, 0xf4, 0x77, 0, 0x04]
const PAD = [0x61, 0x22, 0x52, 0x24, 0, 0x61, 0x16, 0x52, 0x25, 0, 0x06]
const STEP = [0x00, 0x00, 0xf9, 0xf9, 0, 0x00, 0x0c, 0xf8, 0xf9, 0, 0x0e]
const BLIP = [0x21, 0x20, 0xf8, 0x77, 0, 0x21, 0x04, 0xf6, 0x77, 0, 0x04]
const SPLASH = [0x0f, 0x00, 0xf6, 0x66, 0, 0x00, 0x08, 0x96, 0x66, 0, 0x0e]
const THUNDER = [0x00, 0x00, 0xf3, 0x13, 0, 0x00, 0x00, 0x82, 0x13, 0, 0x0e]
const RAIN = [0x2f, 0x00, 0x80, 0x04, 0, 0x2e, 0x1c, 0x60, 0x05, 0, 0x0e]
const BIRD = [0x21, 0x28, 0xf8, 0x88, 0, 0x22, 0x08, 0xd6, 0x88, 0, 0x02]

# 8마디 마을 테마 (8분음표, 0 = 쉼표)
const MELODY = [
	76, 0, 79, 76, 74, 0, 72, 0, 69, 0, 72, 76, 74, 72, 69, 0,
	77, 0, 81, 77, 76, 0, 74, 0, 79, 0, 74, 71, 74, 0, 0, 0,
	76, 79, 84, 0, 83, 79, 76, 0, 71, 0, 76, 79, 78, 76, 71, 0,
	77, 76, 74, 72, 69, 0, 72, 0, 74, 0, 79, 0, 72, 0, 0, 0]
const CHORDS = [[48, 52, 55], [45, 48, 52], [41, 45, 48], [43, 47, 50], [48, 52, 55], [40, 43, 47], [41, 45, 48], [43, 47, 50]]

var world
var chips := []
var players := []
var voices := {}
var step := 0
var step_left := 0
var foot := 0.0
var ambient := 1.0
var thunder_wait := -1.0
var last_talk := ""
var last_flash := 0.0
var jumping := false
var wet := false
var raining := false
var cfg := ConfigFile.new()

func _ready() -> void:
	world = get_parent()
	cfg.load(CFG)
	for bus in ["BGM", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_ui()
	if not ClassDB.class_exists("OPL3Chip"):
		print("OPL3 extension not built: sound disabled")
		set_process(false)
		return
	for i in 3:
		var chip = ClassDB.instantiate("OPL3Chip")
		chip.reset(RATE)
		chip.write(0x105, 1)
		chips.append(chip)
		var p = AudioStreamPlayer.new()
		var gen = AudioStreamGenerator.new()
		gen.mix_rate = RATE
		gen.buffer_length = 0.1
		p.stream = gen
		p.bus = "BGM" if i == 2 else "SFX"
		add_child(p)
		p.play()
		players.append(p)
	_self_test()

func _self_test() -> void:
	var chip = ClassDB.instantiate("OPL3Chip")
	chip.reset(RATE)
	chip.write(0x105, 1)
	_patch(chip, 0, FLUTE)
	_key(chip, 0, 69.0, true)
	var peak := 0.0
	for v in chip.generate(4096):
		peak = maxf(peak, absf(v.x))
	if peak > 0.001:
		print("OPL3 ok peak=%f" % peak)
	else:
		push_error("OPL3 silent")

func _patch(chip, ch: int, d: Array) -> void:
	var regs = [0x20, 0x40, 0x60, 0x80, 0xe0]
	for i in 5:
		chip.write(regs[i] + SLOT[ch], d[i])
		chip.write(regs[i] + SLOT[ch] + 3, d[i + 5])
	chip.write(0xc0 + ch, d[10] | 0x30)

func _key(chip, ch: int, note: float, on: bool) -> void:
	var freq = 440.0 * pow(2.0, (note - 69.0) / 12.0)
	var block = 0
	var fnum = freq * 1048576.0 / 49716.0
	while fnum > 1023.0 and block < 7:
		fnum /= 2.0
		block += 1
	var n = mini(int(fnum), 1023)
	chip.write(0xa0 + ch, n & 0xff)
	chip.write(0xb0 + ch, (0x20 if on else 0) | (block << 2) | (n >> 8))

# c: 칩, ch: 채널, slide: 초당 반음 변화
func play(c: int, ch: int, patch: Array, note: float, dur: float, slide := 0.0) -> void:
	if chips.is_empty():
		return
	_key(chips[c], ch, note, false)
	_patch(chips[c], ch, patch)
	_key(chips[c], ch, note, true)
	voices[c * 9 + ch] = [note, dur, slide]

func _voices(delta: float) -> void:
	for id in voices.keys():
		var v = voices[id]
		v[0] += v[2] * delta
		v[1] -= delta
		if v[1] <= 0.0 or v[2] != 0.0:
			_key(chips[id / 9], id % 9, v[0], v[1] > 0.0)
		if v[1] <= 0.0:
			voices.erase(id)

func _bgm_step() -> void:
	var chip = chips[2]
	var bar = step / 8
	var beat = step % 8
	var chord = CHORDS[bar]
	var m = MELODY[step]
	if m > 0:
		_key(chip, 0, m, false)
		_patch(chip, 0, FLUTE)
		_key(chip, 0, m, true)
	if beat % 4 == 0:
		_key(chip, 1, chord[0] - 12, false)
		_patch(chip, 1, BASS)
		_key(chip, 1, chord[0] - 12, true)
	var h = chord[[0, 1, 2, 1][beat % 4]] + 12
	_key(chip, 2, h, false)
	_patch(chip, 2, HARP)
	_key(chip, 2, h, true)
	if beat == 0:
		for i in 3:
			_key(chip, 3 + i, chord[i] + 12, false)
			_patch(chip, 3 + i, PAD)
			_key(chip, 3 + i, chord[i] + 12, true)
	step = (step + 1) % MELODY.size()

func _fill() -> void:
	for i in 3:
		var pb = players[i].get_stream_playback()
		var n: int = pb.get_frames_available()
		while n > 0:
			var k = n
			if i == 2:
				if step_left <= 0:
					_bgm_step()
					step_left = int(RATE * 0.3)
				k = mini(n, step_left)
				step_left -= k
			pb.push_buffer(chips[i].generate(k))
			n -= k

func _process(delta: float) -> void:
	var pl = world.player
	var speed = Vector2(pl.velocity.x, pl.velocity.z).length()
	foot -= delta
	if speed > 0.5 and pl.is_on_floor() and foot <= 0.0:
		foot = 0.24 if speed > 6.0 else 0.34
		play(0, 0, STEP, randf_range(34, 39), 0.06)
	if pl.velocity.y > 5.0 and not jumping:
		play(0, 1, BLIP, 55, 0.18, 70.0)
	jumping = pl.velocity.y > 5.0
	if world.talk.text != "" and world.talk.text != last_talk:
		play(0, 2, BLIP, 72, 0.09)
		play(0, 3, BLIP, 79, 0.2)
	last_talk = world.talk.text
	if world.splash.emitting and (not wet or foot <= 0.0):
		foot = 0.34
		play(0, 4, SPLASH, randf_range(60, 72), 0.15, -40.0)
	wet = world.splash.emitting
	# 비, 천둥
	var rain_now: bool = world.rain.emitting
	if rain_now != raining:
		raining = rain_now
		if raining:
			play(1, 0, RAIN, 96, 100000.0)
		else:
			voices.erase(9)
			_key(chips[1], 0, 96, false)
	if world.flash > last_flash:
		thunder_wait = randf_range(0.2, 1.2)
	last_flash = world.flash
	if thunder_wait > 0.0:
		thunder_wait -= delta
		if thunder_wait <= 0.0:
			play(1, 1, THUNDER, 26, 1.6, -5.0)
			play(1, 2, THUNDER, 33, 0.9, -8.0)
	# 새(맑음), 풀벌레(밤)
	ambient -= delta
	if ambient <= 0.0:
		ambient = randf_range(1.5, 5.0)
		if world.current == 0:
			play(1, 3, BIRD, randf_range(88, 94), 0.12, 45.0)
		elif world.current == 6:
			ambient = 0.7
			play(1, 4, BIRD, 103, 0.07)
	_voices(delta)
	_fill()

func _volume(value: float, bus: String) -> void:
	var i = AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(value, 0.0001)))
	AudioServer.set_bus_mute(i, value <= 0.0)
	cfg.set_value("volume", bus, value)
	cfg.save(CFG)

func _ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	var box = VBoxContainer.new()
	box.position = Vector2(16, 56)
	box.custom_minimum_size.x = 200
	layer.add_child(box)
	var font = world._font()
	for item in [["전체 음량", "Master", 0.8], ["배경음", "BGM", 0.6], ["효과음", "SFX", 0.8]]:
		var l = Label.new()
		l.text = item[0]
		l.add_theme_font_override("font", font)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		box.add_child(l)
		var s = HSlider.new()
		s.max_value = 1.0
		s.step = 0.05
		s.value = cfg.get_value("volume", item[1], item[2])
		s.focus_mode = Control.FOCUS_NONE
		s.value_changed.connect(_volume.bind(item[1]))
		box.add_child(s)
		_volume(s.value, item[1])
	var quit = Button.new()
	quit.text = "게임 종료"
	quit.focus_mode = Control.FOCUS_NONE
	quit.add_theme_font_override("font", font)
	quit.pressed.connect(get_tree().quit)
	box.add_child(quit)
