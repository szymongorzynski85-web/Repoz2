# Świat 3D: teren, budowle (paczki MultiMesh po sektorach 8x8), samochody
extends Node3D

const Game := preload("res://game.gd")
const N := 96
const H := (N-1)/2.0
const CH := 8
const LANE := 0.14

var game: Game
var meshes := {}          # klucz -> Mesh
var items := {}           # indeks pola -> [[klucz, Transform3D, Color]]
var keys := {}            # indeks pola -> stan (do wykrywania zmian)
var chunks := {}          # numer sektora -> Node3D
var extras := {}          # indeks pola -> Node3D (napisy, wiatraki)
var heights := {}         # indeks pola -> wysokość budynku (do dotyku)
var rotors := []
var veil := Node3D.new()
var veil_key := ""
var cars := []
var mats := {}

func mat(color := Color.WHITE, tex: Texture2D = null, instanced := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if tex: m.albedo_texture = tex
	m.vertex_color_use_as_albedo = instanced
	return m

const PowerPlant := preload("res://powerplant.gd")
const Industry := preload("res://industry.gd")
const SOLID := preload("res://shaders/solid.gdshader")

func solid(color := Color.WHITE, tex: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOLID
	m.set_shader_parameter("tint", color)
	if tex: m.set_shader_parameter("tex", tex)
	return m

func blob_mesh() -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/blob.gdshader")
	p.material = m
	return p

func noise_tex(a: Color, b: Color, freq: float, size := 512) -> Texture2D:
	var nz := FastNoiseLite.new()
	nz.frequency = freq
	nz.fractal_octaves = 4
	var img := nz.get_seamless_image(size, size)
	img.convert(Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, a.lerp(b, clamp((img.get_pixel(x,y).r-0.3)*2.2 + randf()*0.15, 0, 1)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func first_mesh(n: Node) -> Mesh:
	if n is MeshInstance3D: return n.mesh
	for c in n.get_children():
		var m := first_mesh(c)
		if m: return m
	return null

func _init_meshes() -> void:
	var white := solid()
	meshes.blob = blob_mesh()
	var wb := BoxMesh.new(); wb.size = Vector3.ONE
	var water := ShaderMaterial.new(); water.shader = load("res://shaders/water.gdshader")
	wb.material = water
	meshes.water = wb
	var box := BoxMesh.new(); box.size = Vector3.ONE; box.material = white
	meshes.box = box
	meshes.pad = box
	meshes.tower = PowerPlant.tower_mesh(solid(Color("#e4e2dc"), load("res://models/T_Concrete_BaseColor.png")))
	var saw := PrismMesh.new(); saw.size = Vector3.ONE; saw.left_to_right = 1.0
	saw.material = solid(Color.WHITE, load("res://models/T_MetalConcrete_BaseColor.png"))
	meshes.saw = saw
	for k in [["brick","T_RedBrick"],["metal","T_MetalConcrete"]]:
		var b := BoxMesh.new(); b.size = Vector3.ONE
		b.material = solid(Color.WHITE, load("res://models/%s_BaseColor.png" % k[1]))
		meshes[k[0]] = b
	for k in [["cyl",1.0],["taper",0.6],["flare",1.4]]:
		var c := CylinderMesh.new(); c.bottom_radius = 0.5; c.top_radius = 0.5*k[1]; c.height = 1.0; c.radial_segments = 12; c.rings = 1; c.material = white
		meshes[k[0]] = c
	var cone := CylinderMesh.new(); cone.top_radius = 0.0; cone.bottom_radius = 0.5; cone.height = 1.0; cone.radial_segments = 8; cone.rings = 1; cone.material = white
	meshes.cone = cone
	var roof := CylinderMesh.new(); roof.top_radius = 0.0; roof.bottom_radius = sqrt(0.5); roof.height = 1.0; roof.radial_segments = 4; roof.rings = 1; roof.material = white
	meshes.roof = roof
	var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 8; s.rings = 5; s.material = white
	meshes.ball = s
	for i in 3:
		var p := PlaneMesh.new(); p.size = Vector2.ONE; p.material = solid(Color.WHITE, load("res://tex/road%d.jpg" % i))
		meshes["road%d" % i] = p
	for k in ["small","medium","large"]:
		var scene: Node = load("res://models/%s.gltf" % k).instantiate()
		var mesh: Mesh = first_mesh(scene).duplicate()
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i) as BaseMaterial3D
			var m := solid(src.albedo_color, src.albedo_texture)
			var name_: String = src.resource_name
			var glass := "Glass" in name_
			var inside := "FakeInterior" in name_
			m.set_shader_parameter("rough", 0.12 if glass else 0.85)
			m.set_shader_parameter("metal", 0.4 if glass else 0.0)
			m.set_shader_parameter("glow", 0.3 if inside else 0.0)
			m.set_shader_parameter("window", 1.0 if inside else 0.0)
			mesh.surface_set_material(i, m)
		meshes[k] = mesh
		scene.free()

func setup(g: Game) -> void:
	game = g
	_init_meshes()
	var grass := solid(Color.WHITE, noise_tex(Color("#46702f"), Color("#7c9c48"), 0.012))
	grass.set_shader_parameter("world_uv", 1.0/14.0)
	for r in Game.ISL:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new(); b.size = Vector3(r.size.x, 0.3, r.size.y); b.material = grass
		m.mesh = b
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(r.position.x + (r.size.x-1)/2.0 - H, -0.15, r.position.y + (r.size.y-1)/2.0 - H)
		add_child(m)
	var sea := MeshInstance3D.new()
	var p := PlaneMesh.new(); p.size = Vector2(700,700)
	p.material = meshes.water.material
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.mesh = p; sea.position.y = -0.12
	add_child(sea)
	add_child(veil)

func rnd(x: int, y: int, k := 0) -> float:
	var v := sin(x*127.1 + y*311.7 + k*74.7)*43758.5
	return v - floor(v)

# --- budowanie listy brył dla jednego pola ---
var cur: Array
var org: Vector3

func put(key: String, size: Vector3, color: String, x := 0.0, y := 0.0, z := 0.0, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot) * Basis.from_scale(size)
	cur.append([key, Transform3D(b, org + Vector3(x,y,z)), Color(color)])

func bx(w: float, h: float, d: float, color: String, x := 0.0, y := 0.0, z := 0.0) -> void:
	put("box", Vector3(w,h,d), color, x, y+h/2, z)

func cyl(r: float, h: float, color: String, x := 0.0, y := 0.0, z := 0.0, key := "cyl") -> void:
	put(key, Vector3(r*2,h,r*2), color, x, y+h/2, z)

func ball(r: float, color: String, x: float, y: float, z: float, sy := 1.0) -> void:
	put("ball", Vector3(r*2,r*2*sy,r*2), color, x, y, z)

func roof(w: float, d: float, h: float, color: String, y: float, z := 0.0) -> void:
	put("roof", Vector3(w,h,d), color, 0, y+h/2, z, Vector3.ZERO) 
	var last: Array = cur[-1]
	last[1].basis = Basis.from_scale(Vector3(w,h,d)) * Basis(Vector3.UP, PI/4)

func block(w: float, h: float, d: float, wall: String, floors: int, x := 0.0, z := 0.0) -> void:
	bx(w, h, d, wall, x, 0, z)
	put("blob", Vector3(w*1.45, 1, d*1.45), "#ffffff", x, 0.015, z)
	for f in floors:
		var y := h*(f+0.3)/floors
		bx(w+0.006, h*0.4/floors, d*0.7, "#31485c", x, y, z)
		bx(w*0.75, h*0.4/floors, d+0.006, "#31485c", x, y, z)

func tree(x: float, z: float, k: float, seed_: float) -> void:
	cyl(0.035*k, 0.2*k, "#5d4330", x, 0, z)
	put("blob", Vector3(0.42*k, 1, 0.42*k), "#ffffff", x, 0.008, z)
	if seed_ > 0.6:
		for a in [[0.19,0.3,0.1,"#24502f"],[0.15,0.27,0.24,"#2d5e37"],[0.1,0.24,0.38,"#3a7042"]]:
			cyl(a[0]*k, a[1]*k, a[3], x, a[2]*k, z, "cone")
	else:
		for a in [[0.16,0.0,0.27,0.0,"#356a39"],[0.11,0.1,0.33,0.05,"#4a8440"],[0.11,-0.09,0.35,-0.04,"#3f7a40"],[0.1,0.01,0.46,0.0,"#62984a"]]:
			ball(a[0]*k, a[4], x+a[1]*k, a[2]*k, z+a[3]*k)

func kit(key: String, s: float, sy: float, tint: String) -> float:
	var bb: AABB = meshes[key].get_aabb()
	var c := bb.get_center()
	var basis_ := Basis.from_scale(Vector3(s, s*sy, s))
	cur.append([key, Transform3D(basis_, org - basis_*Vector3(c.x, bb.position.y, c.z)), Color(tint)])
	put("blob", Vector3(bb.size.x*s*1.5, 1, bb.size.z*s*1.5), "#ffffff", 0, 0.015, 0)
	return bb.size.y*s*sy

func label(holder: Node3D, text: String, y: float, color := Color("#ffd43b"), size := 40) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size*2
	l.outline_size = 24
	l.modulate = color
	l.pixel_size = 0.0025
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position.y = y
	holder.add_child(l)

func model(i: int, pipes_view: bool) -> void:
	var x := i % N
	var y := i / N
	var q: Dictionary = game.g[i]
	var t: String = q.t
	var l: int = q.l
	cur = []
	org = Vector3(x-H, 0, y-H)
	var holder := Node3D.new()
	holder.position = org
	var top := 0.0
	match t:
		"water":
			put("water", Vector3(1, 0.012, 1), "#ffffff", 0, -0.002, 0)
			for d in Game.DIRS:
				var nx: int = x+d.x
				var ny: int = y+d.y
				if game.inside(nx,ny) and game.g[ny*N+nx].t != "water" and game.g[ny*N+nx].br == "":
					bx(0.16 if d.x != 0 else 1.0, 0.02, 0.16 if d.y != 0 else 1.0, "#c9b584", d.x*0.42, 0, d.y*0.42)
		"tree":
			tree(-0.2, -0.15, 0.8+rnd(x,y,2)*0.4, rnd(x,y,7))
			tree(0.2, 0.2, 0.9+rnd(x,y,3)*0.4, rnd(x,y,8))
		"road":
			road(x, y, q)
		"house":
			top = kit("small", [0.04,0.048,0.056][l-1], 1.0, ["#ffffff","#ffd9c0","#d5e4f2","#fff0c4"][int(rnd(x,y,5)*4)])
			tree(-0.38, 0.34, 0.55, rnd(x,y,9))
		"shop":
			var v := int(rnd(x,y,14)*3)
			var s: float = [0.037,0.043,0.049][l-1]
			top = kit("medium", s, 0.78, "#ffffff")
			var w: float = 15.0*s
			var z: float = 13.1*s/2 + 0.05
			bx(w, 0.03, 0.13, ["#8a4b24","#3d7a4a","#2f5f9e"][v], 0, 0.17, z)
			for k in [-2,0,2]: bx(w/8, 0.032, 0.132, "#f4efe4", k*w/5, 0.17, z)
			label(holder, "SKLEP", top+0.2)
		"office":
			top = kit("large", 0.044, 1.0+(l-1)*0.25, "#ffffff")
			cyl(0.01, 0.35, "#555555", 0, top, 0)
		"hotel":
			top = kit("medium", 0.054, 0.85+l*0.15, "#e8f0ff")
			label(holder, "HOTEL", top+0.2)
		"fac":
			top = Industry.factory(self, holder, l, q.on)
		"power":
			top = PowerPlant.build(self, holder, l)
		"park":
			bx(0.94, 0.03, 0.94, "#86b85a")
			cyl(0.24, 0.08, "#d8c9a3"); cyl(0.17, 0.1, "#5aa9d6"); cyl(0.035, 0.3, "#d8c9a3")
			for a in [Vector2(-0.33,-0.33),Vector2(0.33,-0.3),Vector2(0,0.35)]: tree(a.x, a.y, 0.8, 0.0)
		"pump":
			block(0.55, 0.4, 0.55, "#d9a066", 1)
			roof(0.66, 0.66, 0.3, "#2e6da4", 0.42)
			cyl(0.14, 0.3, "#4aa8e0", 0.32, 0, 0.3)
			top = 0.7
		"sew":
			top = Industry.sewage(self, holder, l)
		"wind":
			cyl(0.05, 1.5, "#eef1f2", 0, 0, 0, "taper")
			var r := Node3D.new()
			r.position = Vector3(0,1.5,0.08)
			for k in 3:
				var p := Node3D.new()
				p.rotation.z = k*TAU/3
				var blade := MeshInstance3D.new()
				var bm := BoxMesh.new(); bm.size = Vector3(0.07,0.62,0.02); bm.material = mats.get_or_add("blade", mat(Color("#f7f9fa")))
				blade.mesh = bm; blade.position.y = 0.31
				p.add_child(blade); r.add_child(p)
			holder.add_child(r)
			r.add_to_group("rotor")
			ball(0.06, "#c0392b", 0, 1.5, 0.09)
			top = 1.8
		"school":
			block(0.86, 0.55, 0.5, "#e8b44c", 2, 0, -0.12)
			roof(0.92, 0.56, 0.2, "#9a5a45", 0.57, -0.12)
			cyl(0.012, 0.8, "#555555", 0.3, 0, 0.32); bx(0.18, 0.11, 0.01, "#dd3333", 0.39, 0.68, 0.32)
			top = 0.8
		"kinder":
			block(0.7, 0.36, 0.5, "#f6d365", 1, 0, -0.14)
			roof(0.8, 0.6, 0.28, "#3f9d8f", 0.38, -0.14)
			var k := 0
			for c in ["#e5484d","#3b82f6","#f2b705"]:
				ball(0.07, c, -0.25+k*0.22, 0.07, 0.3); k += 1
			top = 0.65
		"clinic":
			block(0.76, 0.75, 0.6, "#f4f6f7", 3)
			bx(0.26, 0.02, 0.08, "#d62f2f", -0.1, 0.75, 0.1); bx(0.08, 0.021, 0.26, "#d62f2f", -0.1, 0.75, 0.1)
			top = 0.8
		"fire":
			block(0.62, 0.5, 0.6, "#d2483a", 1, 0.08, 0)
			for k in [-0.06,0.22]: bx(0.22, 0.28, 0.02, "#f4efe4", k, 0, 0.31)
			block(0.2, 1.0, 0.2, "#d2483a", 4, -0.34, -0.2)
			top = 1.0
		"airport":
			bx(0.98, 0.02, 0.98, "#8f9296"); bx(0.24, 0.01, 0.96, "#3f4347", -0.3, 0.02)
			for k in 5: bx(0.03, 0.005, 0.09, "#ffffff", -0.3, 0.031, -0.36+k*0.18)
			block(0.34, 0.22, 0.5, "#e8e8e8", 1, 0.26, 0.2)
			cyl(0.07, 0.8, "#dddddd", 0.3, 0, -0.28, "taper"); cyl(0.09, 0.14, "#9fd0e6", 0.3, 0.8, -0.28, "flare")
			bx(0.08, 0.08, 0.5, "#f5f7f8", -0.02, 0.1, 0); bx(0.46, 0.02, 0.1, "#dfe5e8", -0.02, 0.13, 0.03)
			bx(0.2, 0.02, 0.07, "#2e6da4", -0.02, 0.15, -0.21); bx(0.02, 0.14, 0.08, "#2e6da4", -0.02, 0.16, -0.22)
			top = 1.0
	if t in ["house","shop","fac","office","hotel","clinic","school","kinder","fire","pump","sew","power"]:
		put("pad", Vector3(0.96, 0.012, 0.96), "#aba89f", 0, 0.006, 0)
	if l > 1 and t != "" and t != "road": label(holder, "★".repeat(l-1), max(top,0.3)+0.15 if t in ["fac","sew","power"] else 0.14, Color("#ffd43b"), 30)
	if t in Game.BIZ:
		var warn := "!" if not q.on else ("" if not pipes_view else ("BRAK WODY" if not q.water else ("BRAK KANAL." if not q.sew else "")))
		if warn != "": label(holder, warn, max(top,0.3)+0.45, Color("#ff5a4f"), 56 if warn == "!" else 28)
	if pipes_view and (q.p or t == "pump" or t == "sew"):
		var color := Color("#1597e5") if q.wet else Color("#3d4148")
		var segs := [Vector4(0,0,0.22,0.22)]
		for d in Game.DIRS:
			var nx: int = x+d.x
			var ny: int = y+d.y
			if game.inside(nx,ny) and game.node_cell(game.g[ny*N+nx]):
				segs.append(Vector4(d.x*0.25, d.y*0.25, 0.5 if d.x != 0 else 0.11, 0.5 if d.y != 0 else 0.11))
		for s in segs:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new(); b.size = Vector3(s.z, 0.05, s.w)
			var pm := mat(color); pm.no_depth_test = true; pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; pm.render_priority = 1
			b.material = mats.get_or_add("pipe"+color.to_html(), pm)
			m.mesh = b; m.position = Vector3(s.x, 0.08, s.y)
			holder.add_child(m)
	items[i] = cur
	heights[i] = top
	if extras.has(i): extras[i].queue_free(); extras.erase(i)
	if holder.get_child_count() > 0:
		add_child(holder); extras[i] = holder
	else:
		holder.free()

func road(x: int, y: int, q: Dictionary) -> void:
	var n := []
	for d in Game.DIRS:
		if game.type_at(x+d.x, y+d.y) == "road": n.append(d)
	var hz := n.any(func(d): return d.x != 0)
	var vt := n.any(func(d): return d.y != 0)
	var br: String = q.br
	if br != "":
		var along_z := vt and not hz
		var yaw := PI/2 if along_z else 0.0
		var b := Basis(Vector3.UP, yaw)
		var part := func(w: float, h: float, d: float, color: String, px: float, py: float, pz: float, roll := 0.0):
			cur.append(["box", Transform3D(b * Basis(Vector3.BACK, roll) * Basis.from_scale(Vector3(w,h,d)), org + b*Vector3(px, py+h/2, pz)), Color(color)])
		put("water", Vector3(1, 0.012, 1), "#ffffff", 0, -0.002, 0)
		part.call(1.0, 0.02, 0.6, "#6b3f2a" if br == "bwood" else "#474b4f", 0, 0, 0)
		for z in [-0.31,0.31]:
			if br == "bwood":
				part.call(1.0,0.025,0.025,"#6b3f2a",0,0.16,z)
				for k in [-0.4,0.0,0.4]: part.call(0.045,0.2,0.045,"#5d4330",k,0,z)
			elif br == "bstone":
				part.call(1.0,0.13,0.07,"#a5553f",0,0,z); part.call(1.0,0.03,0.1,"#d5d3ca",0,0.13,z)
				for k in [-0.46,0.46]: part.call(0.1,0.22,0.12,"#cfcdc6",k,0,z)
			elif br == "bsteel":
				part.call(1.0,0.04,0.04,"#b0452f",0,0.42,z)
				for k in [-0.48,0.0,0.48]: part.call(0.04,0.44,0.04,"#b0452f",k,0,z)
				for k in [-0.24,0.24]: part.call(0.64,0.03,0.03,"#b0452f",k,0.21,z,0.72 if k < 0 else -0.72)
			else:
				for k in [-0.48,0.48]: part.call(0.05,0.8,0.05,"#d2483a",k,0,z)
				for k in [-0.24,0.24]: part.call(0.78,0.025,0.025,"#d2483a",k,0.43,z,-0.9 if k < 0 else 0.9)
				for k in [-0.24,0.0,0.24]: part.call(0.012,0.14+abs(k)*1.25,0.012,"#eeeeee",k,0,z)
		if br == "bwood": return
	var k := 0
	var rot := PI/2 if hz else 0.0
	if hz and vt:
		k = 1; rot = 0.0
		if n.size() == 2:
			k = 2
			var dx: int = n[0].x + n[1].x
			var dz: int = n[0].y + n[1].y
			rot = PI/2 * ((0 if dz > 0 else 1) if dx > 0 else (2 if dz < 0 else 3))
	var width := 1.0
	if br != "":
		k = 0; rot = 0.0 if (vt and not hz) else PI/2; width = 0.6
	cur.append(["road%d" % k, Transform3D(Basis(Vector3.UP, rot) * Basis.from_scale(Vector3(width,1,1)), org + Vector3(0,0.024,0)), Color.WHITE])

func state_key(i: int, pipes_view: bool) -> String:
	var q: Dictionary = game.g[i]
	var x := i % N
	var y := i / N
	var extra := ""
	if q.t == "road" or q.t == "water":
		for d in Game.DIRS:
			var nx: int = x+d.x
			var ny: int = y+d.y
			if game.inside(nx,ny): extra += "%s%s," % ["r" if game.g[ny*N+nx].t == "road" else ("w" if game.g[ny*N+nx].t == "water" else "l"), game.g[ny*N+nx].br]
	var pv := ""
	if pipes_view:
		pv = "%s%s%s" % [q.p, q.wet, q.water and q.sew]
		for j in game.near(i): pv += "1" if game.node_cell(game.g[j]) else "0"
		pv += "%s%s" % [q.water, q.sew]
	return "%s|%d|%s|%s|%s|%s" % [q.t, q.l, q.on, q.br, extra, pv]

func sync(tool: String) -> void:
	var pv := tool in ["pipe","pump","sew"]
	var dirty := {}
	for i in game.g.size():
		var k := state_key(i, pv)
		if keys.get(i, "") == k: continue
		keys[i] = k
		model(i, pv)
		dirty[(i/N/CH)*100 + (i%N)/CH] = true
	for c in dirty: bake(c)
	locks()
	traffic()

func bake(c: int) -> void:
	if chunks.has(c): chunks[c].queue_free()
	var node := Node3D.new()
	var by := {}
	var cx: int = c % 100
	var cy: int = c / 100
	for y in range(cy*CH, min(N,(cy+1)*CH)):
		for x in range(cx*CH, min(N,(cx+1)*CH)):
			for it in items.get(y*N+x, []):
				if not by.has(it[0]): by[it[0]] = []
				by[it[0]].append(it)
	for key in by:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[key]
		mm.instance_count = by[key].size()
		for j in by[key].size():
			mm.set_instance_transform(j, by[key][j][1])
			mm.set_instance_color(j, by[key][j][2])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if key.begins_with("road") or key in ["blob","water","pad"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	add_child(node)
	chunks[c] = node

func locks() -> void:
	var key := str(game.own)
	if key == veil_key: return
	veil_key = key
	for c in veil.get_children(): c.queue_free()
	for r in range(1, Game.ISL.size()):
		if not game.locked(r): continue
		var rc: Rect2i = Game.ISL[r]
		var pos := Vector3(rc.position.x+(rc.size.x-1)/2.0-H, 1.0, rc.position.y+(rc.size.y-1)/2.0-H)
		var m := MeshInstance3D.new()
		var p := PlaneMesh.new(); p.size = Vector2(rc.size)
		var vm := mat(Color(0.87,0.91,0.93,0.55)); vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p.material = vm; m.mesh = p; m.position = pos
		veil.add_child(m)
		var holder := Node3D.new(); holder.position = pos
		veil.add_child(holder)
		label(holder, "ZABLOKOWANE\n%d zł" % Game.PRICE[game.own.size()], 2.0, Color("#ffd43b"), 40)
		(holder.get_child(0) as Label3D).pixel_size = 0.025

# --- samochody ---
func is_road(c: Vector2i) -> bool:
	return game.type_at(c.x, c.y) == "road"

func exits(c: Vector2i) -> Array:
	return Game.DIRS.filter(func(d): return is_road(c+d))

func plan(a: Dictionary) -> void:
	var inn := Vector2(a.din)
	var opts := exits(a.c).filter(func(d): return d != -a.din)
	a.dout = opts.pick_random() if opts.size() > 0 else -a.din
	var out := Vector2(a.dout)
	var c := Vector2(a.c) - Vector2(H,H)
	var p0 := c - inn*0.5 + Vector2(-inn.y, inn.x)*LANE
	var p3 := c + out*0.5 + Vector2(-out.y, out.x)*LANE
	var p1: Vector2
	var p2: Vector2
	if a.dout == -a.din:
		p1 = p0 + inn*0.7; p2 = p3 + inn*0.7
	elif a.dout == a.din:
		p1 = p0 + inn/3; p2 = p3 - out/3
	else:
		var k := c + Vector2(-(inn.y+out.y), inn.x+out.x)*LANE
		p1 = p0.lerp(k, 0.55); p2 = p3.lerp(k, 0.55)
	a.p = [p0,p1,p2,p3]
	a.len = 0.0
	var q := p0
	for s in range(1,9):
		var n := bez(a.p, s/8.0)
		a.len += q.distance_to(n)
		q = n

func bez(p: Array, t: float) -> Vector2:
	return (p[0] as Vector2).bezier_interpolate(p[1], p[2], p[3], t)

func make_car() -> Node3D:
	var v := Node3D.new()
	var bus := randf() < 0.12
	var color := Color("#f2b705") if bus else Color(["#c0392b","#2e6da4","#e8e8e8","#e0a81e","#2f7d55"].pick_random())
	var parts := [[Vector3(0.44 if bus else 0.34, 0.07, 0.17), Vector3(0,0.065,0), color]]
	if bus:
		parts.append([Vector3(0.42,0.09,0.165), Vector3(0,0.145,0), color])
		parts.append([Vector3(0.38,0.045,0.17), Vector3(0.01,0.15,0), Color("#27394a")])
	else:
		parts.append([Vector3(0.17,0.065,0.155), Vector3(-0.02,0.13,0), Color("#27394a")])
		parts.append([Vector3(0.12,0.012,0.158), Vector3(-0.025,0.168,0), color])
	for wx in [-0.11,0.11]:
		for wz in [-0.085,0.085]: parts.append([Vector3(0.065,0.065,0.028), Vector3(wx,0.033,wz), Color("#15171a")])
	for p in parts:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new(); b.size = p[0]
		var cm := solid(p[2]); cm.set_shader_parameter("rough", 0.3)
		b.material = mats.get_or_add("car"+(p[2] as Color).to_html(), cm)
		m.mesh = b; m.position = p[1]
		v.add_child(m)
	var shade := MeshInstance3D.new()
	shade.mesh = mats.get_or_add("carblob", blob_mesh())
	shade.scale = Vector3(0.62 if bus else 0.5, 1, 0.3)
	shade.position.y = 0.002
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.add_child(shade)
	return v

func traffic() -> void:
	var roads: Array = []
	for i in game.g.size():
		if game.g[i].t == "road":
			var c := Vector2i(i%N, i/N)
			if exits(c).size() > 0: roads.append(c)
	var want: int = min(60, ceili(roads.size()*0.12))
	for i in range(cars.size()-1, -1, -1):
		var a: Dictionary = cars[i]
		if i >= want or not is_road(a.c) or not is_road(a.c + a.dout):
			a.v.queue_free(); cars.remove_at(i)
	for tries in 200:
		if cars.size() >= want: break
		var c: Vector2i = roads.pick_random()
		if cars.any(func(a): return a.c == c): continue
		var a := {"c":c, "din":exits(c).pick_random(), "t":randf()*0.5, "v":make_car(), "speed":0.7+randf()*0.35, "wait":0.0, "h":Vector2.RIGHT}
		add_child(a.v)
		plan(a)
		pose(a)
		cars.append(a)

func pose(a: Dictionary) -> void:
	var q := bez(a.p, a.t)
	a.h = (bez(a.p, min(1.0,a.t+0.02)) - bez(a.p, max(0.0,a.t-0.02))).normalized()
	a.v.position = Vector3(q.x, 0.026, q.y)
	a.v.rotation.y = atan2(-a.h.y, a.h.x)

func animate(dt: float) -> void:
	dt = min(dt, 0.05)
	for r in get_tree().get_nodes_in_group("rotor"): r.rotation.z += dt*2.0
	for a in cars:
		var blocked := false
		if a.wait < 2.0:
			for b in cars:
				if is_same(a,b) or a.h.dot(b.h) < 0.5: continue
				var d := Vector2(b.v.position.x - a.v.position.x, b.v.position.z - a.v.position.z)
				var f := d.dot(a.h)
				if f > 0 and f < 0.5 and abs(d.cross(a.h)) < 0.15:
					blocked = true
					break
		if blocked:
			a.wait += dt
			continue
		a.wait = 0.0
		a.t += dt*a.speed/a.len
		if a.t >= 1.0:
			var nx: Vector2i = a.c + a.dout
			if not is_road(nx): a.t = 1.0
			else:
				a.c = nx; a.din = a.dout; a.t -= 1.0
				plan(a)
		pose(a)
