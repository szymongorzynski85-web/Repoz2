# Elektrownia: chłodnie kominowe, maszynownia, komin, transformator i animacje
extends RefCounted

# hiperboloida chłodni (powłoka zewnętrzna i wewnętrzna)
static func tower_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 24
	var rings := 10
	var radius := func(h: float) -> float: return 0.5 * sqrt(0.36 + pow((h - 0.72) / 0.62, 2.0) * 0.48)
	for side in [1.0, -1.0]:
		var k := 1.0 if side > 0 else 0.9
		for j in rings:
			for i in seg:
				var quad := []
				for c in [[0,0],[1,0],[1,1],[0,1]]:
					var h: float = float(j + c[1]) / rings
					var a: float = TAU * (i + c[0]) / seg
					var r: float = radius.call(h) * k
					var slope: float = (radius.call(h + 0.01) - radius.call(h - 0.01)) / 0.02
					var n: Vector3 = Vector3(cos(a), -slope, sin(a)).normalized() * side
					quad.append([Vector3(cos(a) * r, h, sin(a) * r), n, Vector2(2.0 * (i + c[0]) / seg, 1.0 - h)])
				var order := [0,1,2,0,2,3] if side > 0 else [0,2,1,0,3,2]
				for v in order:
					st.set_normal(quad[v][1])
					st.set_uv(quad[v][2])
					st.set_color(Color.WHITE)
					st.add_vertex(quad[v][0])
	st.set_material(mat)
	return st.commit()

static func steam(count: int, color: Color, rise: float) -> MultiMeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/steam.gdshader")
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("rise", rise)
	var q := QuadMesh.new()
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(float(i) / count, 0, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2.5, rise + 1.2, 2))
	return node

static func shader_part(mesh: PrimitiveMesh, shader: String, params: Dictionary, pos: Vector3, cache: Dictionary, key: String) -> MeshInstance3D:
	if not cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(shader)
		for p in params: m.set_shader_parameter(p, params[p])
		mesh.material = m
		cache[key] = mesh
	var node := MeshInstance3D.new()
	node.mesh = cache[key]
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

# w = świat (world.gd), holder = węzeł pola na animacje
static func build(w, holder: Node3D, level: int) -> float:
	w.put("pad", Vector3(0.98, 0.014, 0.98), "#8d8f8c", 0, 0.008, 0)
	# chłodnie
	var towers := [Vector3(-0.24, 0.0, -0.22), Vector3(0.22, 0.0, -0.25)]
	var h := 0.68
	for i in towers.size():
		var p: Vector3 = towers[i]
		var s := 0.42 if i == 0 else 0.36
		w.put("tower", Vector3(s, h, s), "#ffffff", p.x, 0.012, p.z)
		w.put("blob", Vector3(s*1.5, 1, s*1.5), "#ffffff", p.x, 0.017, p.z)
		var cloud := steam(10 + level*3, Color(0.96, 0.97, 0.99, 0.85), 0.9 + level*0.15)
		cloud.position = Vector3(p.x, h - 0.02, p.z)
		holder.add_child(cloud)
	# maszynownia z cegły, okna i dach
	w.put("brick", Vector3(0.52, 0.22, 0.28), "#ffffff", -0.16, 0.12, 0.26)
	w.put("metal", Vector3(0.55, 0.035, 0.31), "#b9c2c8", -0.16, 0.248, 0.26)
	w.put("blob", Vector3(0.72, 1, 0.45), "#ffffff", -0.16, 0.017, 0.26)
	for k in 5:
		holder.add_child(shader_part(BoxMesh.new(), "res://shaders/blink.gdshader", {"color": Color("#ffd97a"), "rate": 0.11, "duty": 0.9},
			Vector3(-0.36 + k*0.1, 0.13, 0.401), w.mats, "pp_window"))
		var win: MeshInstance3D = holder.get_child(holder.get_child_count()-1)
		win.scale = Vector3(0.05, 0.09, 0.006)
	# rury z chłodni do maszynowni
	for x in [-0.24, 0.02]:
		w.put("metal", Vector3(0.045, 0.045, 0.26), "#d8a13a", x, 0.07, 0.03)
	# wentylatory na dachu
	for x in [-0.3, -0.04]:
		w.cyl(0.062, 0.03, "#5b646b", x, 0.265, 0.26)
		for a in 2:
			var blade := BoxMesh.new()
			blade.size = Vector3(0.11 if a == 0 else 0.022, 0.008, 0.022 if a == 0 else 0.11)
			holder.add_child(shader_part(blade, "res://shaders/fan.gdshader", {}, Vector3(x, 0.302, 0.26), w.mats, "pp_fan%d" % a))
	# komin w pasy, z lampą ostrzegawczą i dymem
	var top := 0.75 + level*0.12
	for k in 6:
		w.cyl(0.042 - k*0.003, top/6.0, "#c9362c" if k % 2 == 1 else "#e9e6df", 0.37, k*top/6.0, 0.1)
	holder.add_child(shader_part(SphereMesh.new(), "res://shaders/blink.gdshader", {"rate": 0.9, "jitter": 1.0, "duty": 0.5, "color": Color("#ff2a12")},
		Vector3(0.37, top + 0.025, 0.14), w.mats, "pp_lamp"))
	var lamp: MeshInstance3D = holder.get_child(holder.get_child_count()-1)
	lamp.scale = Vector3.ONE*0.045
	var smoke := steam(8, Color(0.55, 0.57, 0.6, 0.6), 0.8)
	smoke.position = Vector3(0.37, top, 0.1)
	holder.add_child(smoke)
	# transformatory i iskry
	for x in [0.18, 0.36]:
		w.put("metal", Vector3(0.11, 0.1, 0.13), "#6f8590", x, 0.064, 0.33)
		for dx in [-0.03, 0.03]:
			w.cyl(0.012, 0.07, "#e8d9b0", x+dx, 0.11, 0.33)
	w.put("box", Vector3(0.24, 0.006, 0.006), "#2b2f33", 0.27, 0.182, 0.33)
	for x in [0.24, 0.31]:
		var spark := shader_part(BoxMesh.new(), "res://shaders/blink.gdshader", {"rate": 0.7, "jitter": 1.0, "duty": 0.14, "color": Color("#7fd4ff")},
			Vector3(x, 0.19, 0.33), w.mats, "pp_spark")
		spark.scale = Vector3(0.045, 0.045, 0.045)
		spark.rotation = Vector3(0.6, 0.4, 0.7)
		holder.add_child(spark)
	return top
