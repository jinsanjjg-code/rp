extends "res://hud.gd"
# 성능 수정

var cached_font: Font
var streaming := false
var next_chunk := 0

# main.gd의 _font()는 부를 때마다 SystemFont를 새로 만든다. HUD가 매 프레임 수십 번 호출하므로 한 번만 만든다
func _font() -> Font:
	if cached_font == null:
		cached_font = super._font()
	return cached_font

# 먼 청크는 0.12초에 하나씩만 만들어 프레임이 연속으로 밀리지 않게 한다 (주변 3x3은 즉시 생성)
func _chunk(key: Vector2i) -> void:
	if chunks.has(key):
		return
	if streaming:
		var d = key - _key_of(player.position)
		if maxi(absi(d.x), absi(d.y)) > 1:
			if Time.get_ticks_msec() < next_chunk:
				return
			super._chunk(key)
			next_chunk = Time.get_ticks_msec() + 120
			return
	super._chunk(key)

func _ready() -> void:
	super._ready()
	if DisplayServer.get_name() == "headless":
		if _font() != _font():
			push_error("font cache broken")
		var start = Time.get_ticks_usec()
		_chunk(Vector2i(6, 6))
		print("perf: far chunk %d ms" % ((Time.get_ticks_usec() - start) / 1000))
		start = Time.get_ticks_usec()
		_chunk(Vector2i(1, 2))
		print("perf: chunk %d ms" % ((Time.get_ticks_usec() - start) / 1000))
	streaming = true
