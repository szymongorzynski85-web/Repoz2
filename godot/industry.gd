# Fabryka i oczyszczalnia ścieków z teksturami i animacjami
extends RefCounted

const PP := preload("res://powerplant.gd")

static func part(w, holder: Node3D, mesh: PrimitiveMesh, shader: String, params: Dictionary, pos: Vector3, key: String) -> MeshInstance3D:
	var n := PP.shader_part(mesh, shader, params, pos, w.mats, key)
	holder.add_child(n)
	return n

static func boxm(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

static func factory(w, holder: Node3D, level: int, working: bool) -> float:
	w.put("pad", Vector3(0.98, 0.014, 0.98), "#8b8a85", 0, 0.008, 0)
	# hala z cegły z dachem pilastym (świetliki od przodu)
	var h := 0.24 + level*0.025
	w.put("brick", Vector3(0.66, h, 0.46), "#ffffff", -0.13, h/2+0.012, -0.17)
	w.put("blob", Vector3(0.9, 1, 0.68), "#ffffff", -0.13, 0.017, -0.17)
	for i in 4:
		var x := -0.3775 + i*0.165
		w.put("saw", Vector3(0.165, 0.11, 0.47), "#aab4bc", x, h+0.067, -0.17)
		w.put("box", Vector3(0.006, 0.09, 0.42), "#7fc4e8", x+0.0815, h+0.062, -0.17)
	# okna i brama
	for i in 5:
		var win := part(w, holder, boxm(0.06, 0.085, 0.006), "res://shaders/blink.gdshader", {"color": Color("#ffe29a"), "rate": 0.13, "duty": 0.92},
			Vector3(-0.38 + i*0.125, h*0.62, 0.062), "fac_win")
		win.visible = working
	w.bx(0.14, 0.13, 0.012, "#3b4248", 0.08, 0.012, 0.062)
	w.bx(0.17, 0.018, 0.02, "#f2b705", 0.08, 0.145, 0.064)
	# dwa lub trzy ceglane kominy z dymem
	var chimneys := [Vector3(0.31, 0, -0.36), Vector3(0.31, 0, -0.17)]
	if level >= 3: chimneys.append(Vector3(0.41, 0, -0.265))
	for i in chimneys.size():
		var p: Vector3 = chimneys[i]
		var top := 0.7 + level*0.07 - i*0.09
		w.cyl(0.048, top, "#9c5a44", p.x, 0, p.z, "taper")
		w.cyl(0.036, 0.035, "#2f2f31", p.x, top, p.z)
		w.cyl(0.04, 0.025, "#e9e6df", p.x, top*0.82, p.z)
		if working:
			var smoke := PP.steam(7 + level*2, Color(0.36, 0.36, 0.39, 0.75), 0.75)
			smoke.position = Vector3(p.x, top, p.z)
			holder.add_child(smoke)
	# silosy i rurociąg
	for x in [0.27, 0.42]:
		w.cyl(0.065, 0.26, "#c8ced2", x, 0.012, 0.05)
		w.cyl(0.067, 0.045, "#8b979e", x, 0.272, 0.05, "cone")
		w.cyl(0.069, 0.02, "#d8a13a", x, 0.13, 0.05)
	w.put("box", Vector3(0.2, 0.028, 0.028), "#d8a13a", 0.245, 0.25, -0.03)
	# wentylator na ścianie hali
	for a in 2:
		part(w, holder, boxm(0.1 if a == 0 else 0.02, 0.008, 0.02 if a == 0 else 0.1), "res://shaders/fan.gdshader", {}, Vector3(0.27, 0.318, 0.05), "fac_fan%d" % a)
	# taśmociąg ze skrzynkami
	w.put("box", Vector3(0.5, 0.025, 0.09), "#3a3f44", -0.2, 0.085, 0.25)
	for x in [-0.42, -0.2, 0.02]:
		w.put("box", Vector3(0.022, 0.07, 0.08), "#777f85", x, 0.047, 0.25)
	for z in [0.198, 0.302]:
		w.put("box", Vector3(0.5, 0.02, 0.012), "#f2b705", -0.2, 0.1, z)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/belt.gdshader")
	m.set_shader_parameter("tex", load("res://models/T_Concrete_BaseColor.png"))
	m.set_shader_parameter("speed", 0.09 if working else 0.0)
	var crate := boxm(0.055, 0.05, 0.055)
	crate.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = crate
	mm.instance_count = 4
	for i in 4:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(i/4.0, 0, 0, 0))
	var belt := MultiMeshInstance3D.new()
	belt.multimesh = mm
	belt.position = Vector3(-0.2, 0.125, 0.25)
	belt.custom_aabb = AABB(Vector3(-0.3, -0.05, -0.05), Vector3(0.6, 0.1, 0.1))
	holder.add_child(belt)
	# ciężarówka przy rampie
	w.bx(0.17, 0.09, 0.11, "#e8e8e8", 0.2, 0.055, 0.36)
	w.bx(0.07, 0.075, 0.11, "#2e6da4", 0.325, 0.045, 0.36)
	w.bx(0.012, 0.03, 0.09, "#27394a", 0.362, 0.08, 0.36)
	for x in [0.14, 0.23, 0.33]:
		for z in [0.3, 0.42]:
			w.put("cyl", Vector3(0.052, 0.022, 0.052), "#15171a", x, 0.04, z, Vector3(PI/2, 0, 0))
	return 0.9

static func ring(w, x: float, z: float, r: float, h: float, color: String) -> void:
	for i in 20:
		var a := TAU*i/20.0
		w.put("box", Vector3(TAU*r/20.0+0.008, h, 0.022), color, x+cos(a)*r, h/2+0.012, z+sin(a)*r, Vector3(0, -a+PI/2, 0))

static func sewage(w, holder: Node3D, level: int) -> float:
	w.put("pad", Vector3(0.98, 0.014, 0.98), "#8d9186", 0, 0.008, 0)
	# dwa okrągłe osadniki z obracającymi się zgarniaczami
	var tanks := [[-0.24, -0.23, 0.215, Color("#6e5a32"), "a"], [0.23, -0.23, 0.2, Color("#3f7a70"), "b"]]
	for t in tanks:
		var r: float = t[2]
		ring(w, t[0], t[1], r, 0.09, "#d6d3c8")
		var disc := CylinderMesh.new()
		disc.top_radius = r; disc.bottom_radius = r; disc.height = 0.012; disc.radial_segments = 24; disc.rings = 1
		part(w, holder, disc, "res://shaders/basin.gdshader", {"color": t[3], "foam": 0.15}, Vector3(t[0], 0.072, t[1]), "sew_disc" + t[4])
		var speed := 0.55 + level*0.15
		part(w, holder, boxm(r*2.05, 0.014, 0.028), "res://shaders/fan.gdshader", {"speed": speed, "color": Color("#c9402f")}, Vector3(t[0], 0.118, t[1]), "sew_arm%s%d" % [t[4], level])
		part(w, holder, boxm(r*2.05, 0.006, 0.008), "res://shaders/fan.gdshader", {"speed": speed, "color": Color("#e8e8e8")}, Vector3(t[0], 0.142, t[1]), "sew_rail%s%d" % [t[4], level])
		w.cyl(0.032, 0.13, "#9aa3a8", t[0], 0.012, t[1])
	# komory napowietrzania z pęcherzami
	for i in 3:
		var z := 0.09 + i*0.13
		var water := part(w, holder, boxm(0.46, 0.012, 0.1), "res://shaders/basin.gdshader", {"color": Color("#7a5f2e"), "foam": 0.9}, Vector3(-0.22, 0.062, z), "sew_air")
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for dz in [-0.062, 0.062]:
			w.put("box", Vector3(0.5, 0.07, 0.022), "#d6d3c8", -0.22, 0.047, z+dz)
		for dx in [-0.24, 0.24]:
			w.put("box", Vector3(0.022, 0.07, 0.11), "#d6d3c8", -0.22+dx, 0.047, z)
	w.put("box", Vector3(0.05, 0.012, 0.42), "#6f777d", -0.22, 0.095, 0.22)
	# komory fermentacyjne z kopułami i pochodnia gazu
	for x in [0.13, 0.31]:
		w.cyl(0.078, 0.17, "#b7c1b0", x, 0.012, 0.09)
		w.ball(0.078, "#5f8f6e", x, 0.182, 0.09, 0.65)
		w.cyl(0.081, 0.018, "#8b979e", x, 0.1, 0.09)
	w.put("box", Vector3(0.18, 0.024, 0.024), "#d8a13a", 0.22, 0.245, 0.09)
	w.cyl(0.012, 0.36, "#8b979e", 0.44, 0.012, 0.02)
	var flame := part(w, holder, SphereMesh.new(), "res://shaders/blink.gdshader", {"color": Color("#ff8a1f"), "jitter": 1.0, "duty": 0.95, "rate": 0.8}, Vector3(0.44, 0.4, 0.02), "sew_flame")
	flame.scale = Vector3(0.045, 0.085, 0.045)
	# budynek pomp i rury
	w.put("brick", Vector3(0.3, 0.15, 0.18), "#ffffff", 0.24, 0.087, 0.33)
	w.put("metal", Vector3(0.33, 0.03, 0.21), "#9fb4c0", 0.24, 0.175, 0.33)
	w.put("blob", Vector3(0.44, 1, 0.3), "#ffffff", 0.24, 0.017, 0.33)
	for i in 3:
		w.bx(0.045, 0.06, 0.006, "#31485c", 0.15+i*0.09, 0.07, 0.421)
	w.put("box", Vector3(0.03, 0.03, 0.2), "#3f8fc4", -0.01, 0.05, -0.1)
	w.put("box", Vector3(0.2, 0.03, 0.03), "#3f8fc4", 0.07, 0.05, 0.22)
	return 0.55
