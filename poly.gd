extends RefCounted
# 모든 모델은 여기서 폴리곤(삼각형)으로 직접 만든다

static func material() -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	return m

static func begin() -> SurfaceTool:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

# inside 점의 반대쪽이 앞면이 되도록 감는 방향을 자동으로 맞춤
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, inside: Vector3) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() < 0.0000001:
		return
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		var t = b
		b = c
		c = t
		n = -n
	for v in [a, b, c]:
		st.set_color(col)
		st.set_normal(n.normalized())
		st.add_vertex(v)

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, inside: Vector3) -> void:
	tri(st, a, b, c, col, inside)
	tri(st, a, c, d, col, inside)

static func box(st: SurfaceTool, p: Vector3, s: Vector3, col: Color) -> void:
	var h = s / 2.0
	var v = []
	for y in [-1, 1]:
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(p + Vector3(q.x * h.x, y * h.y, q.y * h.z))
	quad(st, v[0], v[1], v[2], v[3], col, p)
	quad(st, v[4], v[5], v[6], v[7], col, p)
	for i in 4:
		var j = (i + 1) % 4
		quad(st, v[i], v[j], v[j + 4], v[i + 4], col, p)

# 각기둥/원뿔: r1 = 0 이면 뿔
static func frustum(st: SurfaceTool, p: Vector3, r0: float, r1: float, h: float, n: int, col: Color) -> void:
	var top = p + Vector3(0, h, 0)
	var mid = p + Vector3(0, h / 2.0, 0)
	for i in n:
		var a = Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var b = Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		quad(st, p + a * r0, p + b * r0, top + b * r1, top + a * r1, col, mid)
		tri(st, p, p + a * r0, p + b * r0, col, mid)
		tri(st, top, top + a * r1, top + b * r1, col, mid)

static func ball(st: SurfaceTool, p: Vector3, r: float, col: Color) -> void:
	for k in 4:
		var a0 = -PI / 2 + PI * k / 4.0
		var a1 = -PI / 2 + PI * (k + 1) / 4.0
		frustum(st, p + Vector3(0, sin(a0) * r, 0), cos(a0) * r, cos(a1) * r, (sin(a1) - sin(a0)) * r, 8, col)

static func node(st: SurfaceTool, parent: Node, pos := Vector3.ZERO) -> MeshInstance3D:
	var m = MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = material()
	m.position = pos
	parent.add_child(m)
	return m
