extends Node3D
# 관절이 있는 로우폴리 사람

const Poly = preload("res://poly.gd")

var limbs: Array[Node3D] = []
var phase := 0.0

func setup(shirt: Color, pants: Color, hair: Color, hero := false) -> void:
	var skin = Color("e8b48c")
	var st = Poly.begin()
	Poly.frustum(st, Vector3(0, 0.75, 0), 0.27, 0.34, 0.65, 6, shirt)
	Poly.ball(st, Vector3(0, 1.66, 0), 0.26, skin)
	Poly.frustum(st, Vector3(0, 1.78, 0.02), 0.29, 0.08, 0.2, 8, hair)
	for x in [-0.09, 0.09]:
		Poly.box(st, Vector3(x, 1.69, -0.245), Vector3(0.05, 0.06, 0.03), Color("222222"))
	if hero:
		Poly.box(st, Vector3(0, 1.08, 0.33), Vector3(0.52, 0.72, 0.06), Color("b02a30"))
		Poly.box(st, Vector3(0, 1.15, 0.41), Vector3(0.1, 0.95, 0.05), Color("cfd6dd"))
		Poly.box(st, Vector3(0, 1.65, 0.41), Vector3(0.3, 0.06, 0.08), Color("c9a227"))
	Poly.node(st, self)
	# 다리 2개, 팔 2개 (위쪽 끝이 회전축)
	for d in [[-0.15, 0.78, 0.22, pants], [0.15, 0.78, 0.22, pants], [-0.4, 1.35, 0.16, shirt], [0.4, 1.35, 0.16, shirt]]:
		var l = Poly.begin()
		Poly.box(l, Vector3(0, -0.34, 0), Vector3(d[2], 0.68, d[2]), d[3])
		Poly.box(l, Vector3(0, -0.72, -0.03), Vector3(d[2], 0.12, d[2] + 0.06), Color("4a3020") if d[1] < 1.0 else skin)
		limbs.append(Poly.node(l, self, Vector3(d[0], d[1], 0)))

func animate(delta: float, moving: bool) -> void:
	phase += delta * 9.0
	var s = sin(phase) * 0.6 if moving else 0.0
	for i in 4:
		var dir = 1.0 if i == 0 or i == 3 else -1.0
		limbs[i].rotation.x = lerpf(limbs[i].rotation.x, s * dir, 0.3)
