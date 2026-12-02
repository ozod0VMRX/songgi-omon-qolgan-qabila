extends Node3D
## Xaritani yarim 3D, jonli körinişda çizadi va animatsiyalarni öynaydi.

signal idle
signal cinematic(pos: Vector3, dur: float)
signal sfx(name: String)

const WATER_SH := preload("res://shaders/water.gdshader")
const SWAY_SH := preload("res://shaders/sway.gdshader")
const CLOUD_SH := preload("res://shaders/cloud.gdshader")
const HEX_ROT := PI / 6.0
const TOPS := {"ocean": -0.14, "shallow": -0.07, "field": 0.0, "forest": 0.0, "mountain": 0.06, "fog": 0.0}
const COLORS := {
	"ocean": Color(0.10, 0.47, 0.62), "shallow": Color(0.20, 0.58, 0.66),
	"field": Color(0.60, 0.68, 0.28), "forest": Color(0.42, 0.60, 0.25),
	"mountain": Color(0.60, 0.55, 0.48), "fog": Color(0.86, 0.90, 0.94),
}

var state: GameState
var viewer := 0
var tile_nodes := {}
var deco_nodes := {}
var deco_sig := {}
var unit_nodes := {}      # uid -> Node3D (root)
var unit_rigs := {}       # uid -> {rig, flag, phase, active}
var unit_sig := {}
var city_nodes := {}
var city_sig := {}
var city_flags := []      # [Node3D, phase]
var tall_nodes := {}      # Vector2i -> Node3D (daraxt), unit turganda kiçrayadi
var overlay_root: Node3D
var highlight_root: Node3D
var units_root: Node3D
var cities_root: Node3D
var fx_root: Node3D
var clouds: MultiMeshInstance3D
var cloud_count := -1
var mats := {}
var meshes := {}
var time := 0.0

var queue := []
var busy := false
var dirty := false
var speed := 1.0

func _ready() -> void:
	for n in ["overlay_root", "highlight_root", "cities_root", "units_root", "fx_root"]:
		var nd := Node3D.new()
		add_child(nd)
		set(n, nd)
	# atrofdagi okean
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	pm.subdivide_width = 80
	pm.subdivide_depth = 80
	sea.mesh = pm
	sea.material_override = water_mat("deep", Color(0.07, 0.36, 0.50), 0.05, false)
	sea.position.y = -0.30
	add_child(sea)
	clouds = MultiMeshInstance3D.new()
	add_child(clouds)

# ------------------------------------------------------------------ resurslar

func mat(key: String, color: Color, alpha := 1.0, unshaded := false) -> StandardMaterial3D:
	var k := "%s_%s_%s_%s" % [key, color, alpha, unshaded]
	if mats.has(k):
		return mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.roughness = 0.85
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats[k] = m
	return m

func water_mat(key: String, color: Color, amp: float, only_top := true) -> ShaderMaterial:
	var k := "w_%s_%s" % [key, color]
	if mats.has(k):
		return mats[k]
	var m := ShaderMaterial.new()
	m.shader = WATER_SH
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("amp", amp)
	m.set_shader_parameter("only_top", 1.0 if only_top else 0.0)
	mats[k] = m
	return m

func sway_mat(color: Color, strength := 0.04) -> ShaderMaterial:
	var k := "s_%s_%s" % [color, strength]
	if mats.has(k):
		return mats[k]
	var m := ShaderMaterial.new()
	m.shader = SWAY_SH
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("strength", strength)
	mats[k] = m
	return m

func billboard_mat(color: Color) -> StandardMaterial3D:
	var k := "bb_%s" % color
	if mats.has(k):
		return mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = 1
	mats[k] = m
	return m

func _cyl(k: String, top: float, bottom: float, height: float, seg: int) -> CylinderMesh:
	if meshes.has(k):
		return meshes[k]
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = seg
	m.rings = 1
	meshes[k] = m
	return m

func hex_mesh(radius: float, height: float) -> CylinderMesh:
	return _cyl("hex_%s_%s" % [radius, height], radius, radius, height, 6)

func cone(radius: float, height: float) -> CylinderMesh:
	return _cyl("cone_%s_%s" % [radius, height], 0.0, radius, height, 8)

func disc(radius: float, height := 0.02) -> CylinderMesh:
	return _cyl("disc_%s_%s" % [radius, height], radius, radius, height, 20)

func box(size: Vector3) -> BoxMesh:
	var k := "box_%s" % size
	if meshes.has(k):
		return meshes[k]
	var m := BoxMesh.new()
	m.size = size
	meshes[k] = m
	return m

func sphere(radius: float) -> SphereMesh:
	var k := "sph_%s" % radius
	if meshes.has(k):
		return meshes[k]
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 6
	meshes[k] = m
	return m

func quad(size: Vector2) -> QuadMesh:
	var k := "quad_%s" % size
	if meshes.has(k):
		return meshes[k]
	var m := QuadMesh.new()
	m.size = size
	meshes[k] = m
	return m

func add_mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation.y = rot_y
	if mesh is CylinderMesh and (mesh as CylinderMesh).radial_segments == 6:
		mi.rotation.y += HEX_ROT
	parent.add_child(mi)
	return mi

func _tribe_color(tribe: int) -> Color:
	return Data.TRIBES[state.tribes[tribe]["key"]]["color"]

func _owner_tribe(c: Vector2i) -> int:
	if not state.tiles.has(c):
		return -1
	var o: int = state.tiles[c]["owner"]
	return -1 if o == -1 else state.cities[o]["tribe"]

func top_of(c: Vector2i) -> float:
	return TOPS[state.tiles[c]["t"]]

# ------------------------------------------------------------------ qurish

func build(s: GameState, viewer_tribe: int) -> void:
	state = s
	viewer = viewer_tribe
	for c in state.tiles:
		var mi := MeshInstance3D.new()
		mi.position = Hex.to_world(c)
		mi.rotation.y = HEX_ROT
		add_child(mi)
		tile_nodes[c] = mi
		var d := Node3D.new()
		d.position = Hex.to_world(c)
		add_child(d)
		deco_nodes[c] = d
	refresh()

func refresh() -> void:
	if state == null:
		return
	if busy:
		dirty = true
		return
	var explored: Dictionary = state.tribes[viewer]["explored"]
	for c in state.tiles:
		var t: Dictionary = state.tiles[c]
		var ex := explored.has(c)
		var roads := ""
		if t["road"] or t["city"] != -1:
			for n in Hex.neighbors(c):
				roads += "1" if state.tiles.has(n) and (state.tiles[n]["road"] or state.tiles[n]["city"] != -1) else "0"
		var owner_s := ""
		if t["owner"] != -1:
			var ot := _owner_tribe(c)
			owner_s = str(ot)
			for n in Hex.neighbors(c):
				owner_s += "1" if _owner_tribe(n) != ot else "0"
		var sig := "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [t["t"], t["res"], t["imp"], t["road"], t["village"], ex, roads, owner_s, t["city"]]
		if deco_sig.get(c, "") == sig:
			continue
		deco_sig[c] = sig
		_build_tile(c, ex)
	if explored.size() != cloud_count:
		cloud_count = explored.size()
		_build_clouds(explored)
	_refresh_cities(explored)
	_refresh_units(explored)

func _build_clouds(explored: Dictionary) -> void:
	var spots := []
	for c in state.tiles:
		if not explored.has(c):
			spots.append(c)
	for c in Hex.area(Vector2i.ZERO, state.radius + 2):
		if Hex.dist(c, Vector2i.ZERO) > state.radius:
			spots.append(c)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cm: Mesh = Models.first_mesh("cloud_big")
	mm.mesh = cm if cm != null else sphere(0.5)
	mm.instance_count = spots.size() * 2
	var rnd := RandomNumberGenerator.new()
	var i := 0
	for c in spots:
		rnd.seed = hash(c) + 11
		var base := Hex.to_world(c)
		for k in 2:
			var off := Vector3(rnd.randf_range(-0.35, 0.35), rnd.randf_range(0.25, 0.55), rnd.randf_range(-0.35, 0.35))
			var sc := rnd.randf_range(0.42, 0.6)
			var b := Basis(Vector3.UP, rnd.randf_range(0, TAU)).scaled(Vector3(sc, sc * 0.8, sc))
			mm.set_instance_transform(i, Transform3D(b, base + off))
			i += 1
	clouds.multimesh = mm
	if not mats.has("cloud"):
		var m := ShaderMaterial.new()
		m.shader = CLOUD_SH
		mats["cloud"] = m
	clouds.material_override = mats["cloud"]

## KayKit modelini katakka qöyadi (kataklar 2 birlik -> bizda 1.73)
func _kk(parent: Node3D, name: String, pos: Vector3, scale := 0.866, rot := 0.0) -> Node3D:
	var n := Models.inst(name)
	n.position = pos
	n.scale = Vector3(scale, scale, scale)
	n.rotation.y = rot
	parent.add_child(n)
	return n

func _fit(parent: Node3D, model: Node3D, size: float, pos: Vector3, by_height := false, rot := 0.0) -> Node3D:
	var h := Models.fitted(model, size, by_height)
	h.position = pos
	h.rotation.y = rot
	parent.add_child(h)
	return h

func _build_tile(c: Vector2i, ex: bool) -> void:
	var t: Dictionary = state.tiles[c]
	var mi: MeshInstance3D = tile_nodes[c]
	var d: Node3D = deco_nodes[c]
	for ch in d.get_children():
		ch.queue_free()
	if not ex:
		mi.visible = true
		mi.mesh = hex_mesh(0.985, 0.30)
		mi.material_override = mat("fog", COLORS["fog"])
		mi.position.y = -0.15
		return
	var top: float = TOPS[t["t"]]
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(c)
	var owner_col := Color(0.6, 0.55, 0.5)
	if t["owner"] != -1:
		owner_col = _tribe_color(_owner_tribe(c))
	if t["t"] in ["shallow", "ocean"]:
		mi.visible = true
		mi.mesh = hex_mesh(0.985, 0.30)
		mi.material_override = water_mat(t["t"], COLORS[t["t"]], 0.025)
		mi.position.y = top - 0.15
	else:
		mi.visible = false
		var g := _kk(d, "hex_grass", Vector3(0, 0, 0), 0.866, HEX_ROT)
		g.scale.y = 0.32
		Models.tint(g, Color(0.62, 0.78, 0.42) if t["t"] != "forest" else Color(0.5, 0.7, 0.36), 1.0)
	# hudud: yengil rang + aniq çegara
	if t["owner"] != -1:
		var ot := _owner_tribe(c)
		var tc := _tribe_color(ot)
		add_mesh(d, hex_mesh(0.975, 0.01), mat("terrfill", tc, 0.14, true), Vector3(0, top + 0.006, 0))
		for n in Hex.neighbors(c):
			if _owner_tribe(n) == ot:
				continue
			var dir := (Hex.to_world(n) - Hex.to_world(c)) * 0.5
			var edge := add_mesh(d, box(Vector3(0.98, 0.04, 0.09)), mat("terr", tc.lightened(0.2), 1.0, true), dir * 0.9 + Vector3(0, top + 0.02, 0))
			edge.rotation.y = atan2(dir.x, dir.z)
	var busy_tile: bool = t["city"] != -1 or t["village"]
	match t["t"]:
		"forest":
			if not busy_tile:
				var tn: String = ["trees_A_medium", "trees_A_large", "trees_B_medium", "trees_B_large", "trees_A_small"][rnd.randi() % 5]
				var tr := _kk(d, tn, Vector3(0, top, 0), 0.72, rnd.randf_range(0, TAU))
				tr.scale.y = 0.55
				tr.set_meta("base_scale", tr.scale)
				tall_nodes[c] = tr
		"mountain":
			var mn: String = ["mountain_A", "mountain_B", "mountain_C"][rnd.randi() % 3]
			var mt := _kk(d, mn, Vector3(0, top - 0.02, 0), 0.8, rnd.randi() % 6 * PI / 3.0)
			mt.scale.y = 0.42
			Models.tint(mt, Color(0.74, 0.7, 0.66), 1.0)
		"field":
			if not busy_tile and t["res"] == "" and t["imp"] == "":
				var roll := rnd.randf()
				if roll < 0.10:
					_kk(d, ["rock_single_A", "rock_single_B", "rock_single_D"][rnd.randi() % 3], Vector3(rnd.randf_range(-0.4, 0.4), top, rnd.randf_range(-0.4, 0.4)), 0.7)
				elif roll < 0.30:
					_kk(d, "tree_single_A", Vector3(rnd.randf_range(-0.45, 0.45), top, rnd.randf_range(-0.45, 0.45)), 0.75)
				for i in 3:
					var gp := Vector3(rnd.randf_range(-0.6, 0.6), top + 0.04, rnd.randf_range(-0.6, 0.6))
					add_mesh(d, cone(0.04, 0.09), sway_mat(Color(0.42, 0.62, 0.25), 0.15), gp)
		"shallow":
			if t["res"] == "" and t["imp"] == "" and rnd.randf() < 0.25:
				_kk(d, ["waterlily_A", "waterlily_B", "waterplant_A"][rnd.randi() % 3], Vector3(rnd.randf_range(-0.3, 0.3), top, rnd.randf_range(-0.3, 0.3)), 0.8)
	# resurslar
	match t["res"]:
		"fruit":
			_kk(d, "tree_single_B", Vector3(0.15, top, 0.05), 0.9)
			for i in 5:
				add_mesh(d, sphere(0.045), mat("fruit", Color(0.95, 0.22, 0.12)), Vector3(0.15 + rnd.randf_range(-0.16, 0.16), top + rnd.randf_range(0.35, 0.55), 0.05 + rnd.randf_range(-0.16, 0.16)))
		"crop":
			for i in 9:
				add_mesh(d, cone(0.05, 0.3), sway_mat(Color(0.95, 0.80, 0.30), 0.2), Vector3(rnd.randf_range(-0.45, 0.45), top + 0.15, rnd.randf_range(-0.45, 0.45)))
		"cow":
			var cow := _fit(d, Models.inst("Cow"), 0.55, Vector3(0.1, top, 0.1), false, rnd.randf_range(0, TAU))
			Models.play(cow, "Idle", true, rnd.randf_range(0.7, 1.0))
		"animal":
			var boar := Models.inst("Pig")
			Models.tint(boar, Color(0.45, 0.28, 0.15), 0.75)
			var bh := _fit(d, boar, 0.45, Vector3(0.05, top, 0.0), false, rnd.randf_range(0, TAU))
			Models.play(bh, "Idle", true, 0.8)
			_kk(d, "trees_A_small", Vector3(-0.3, top, -0.25), 0.45)
		"ore":
			_kk(d, "rock_single_C", Vector3(-0.25, top + 0.25, 0.25), 0.6)
			add_mesh(d, box(Vector3(0.16, 0.2, 0.16)), mat("ore", Color(0.40, 0.75, 1.0), 1.0, true), Vector3(-0.15, top + 0.35, 0.4), 0.6)
			add_mesh(d, box(Vector3(0.1, 0.14, 0.1)), mat("ore", Color(0.40, 0.75, 1.0), 1.0, true), Vector3(-0.38, top + 0.32, 0.42), 0.2)
		"fish":
			add_mesh(d, box(Vector3(0.28, 0.05, 0.1)), mat("fish", Color(0.95, 0.97, 1.0)), Vector3(0.1, top + 0.05, 0.1), 0.5)
			add_mesh(d, box(Vector3(0.2, 0.04, 0.08)), mat("fish", Color(0.95, 0.97, 1.0)), Vector3(-0.25, top + 0.05, -0.15), -0.7)
	# qurilmalar
	match t["imp"]:
		"farm":
			_fit(d, Models.inst("building_grain"), 1.2, Vector3(0, top, 0))
		"mine":
			_fit(d, Models.building("building_mine", owner_col), 0.9, Vector3(-0.15, top + 0.1, 0.15))
		"lumber":
			_fit(d, Models.building("building_lumbermill", owner_col), 0.85, Vector3(0.1, top, -0.05))
		"windmill":
			_fit(d, Models.building("building_windmill", owner_col), 0.9, Vector3(0, top, 0))
		"sawmill":
			_kk(d, "building_scaffolding", Vector3(0, top, 0), 0.5)
			_kk(d, "resource_lumber", Vector3(0.35, top, 0.3), 0.6)
		"port":
			_fit(d, Models.inst("structure-platform-dock-small"), 1.0, Vector3(0, top - 0.05, 0))
			_kk(d, "crate_A_small", Vector3(0.2, top + 0.05, 0.1), 0.6)
		"fishfarm":
			_kk(d, "waterplant_B", Vector3(-0.2, top, 0.1), 0.9)
			_kk(d, "crate_long_A", Vector3(0.2, top, -0.1), 0.6)
			_kk(d, "waterlily_A", Vector3(0.2, top, 0.3), 0.8)
		"pasture":
			_kk(d, "fence_wood_straight", Vector3(0, top, -0.45), 0.5)
			_kk(d, "fence_wood_straight", Vector3(0, top, 0.45), 0.5)
			var sh := _fit(d, Models.inst("Sheep"), 0.4, Vector3(0.05, top, 0.0), false, rnd.randf_range(0, TAU))
			Models.play(sh, "Idle", true, 0.8)
		"quarry":
			_kk(d, "resource_stone", Vector3(0.2, top + 0.2, 0.25), 0.7)
	if t["road"] and t["city"] == -1:
		var rm := mat("road", Color(0.72, 0.58, 0.40))
		add_mesh(d, disc(0.15), rm, Vector3(0, top + 0.012, 0))
		for n in Hex.neighbors(c):
			if state.tiles.has(n) and (state.tiles[n]["road"] or state.tiles[n]["city"] != -1):
				var dir2 := (Hex.to_world(n) - Hex.to_world(c)) * 0.5
				var seg := add_mesh(d, box(Vector3(0.2, 0.02, dir2.length())), rm, dir2 * 0.5 + Vector3(0, top + 0.012, 0))
				seg.rotation.y = atan2(dir2.x, dir2.z)
	if t["village"]:
		var vc := Color(0.62, 0.55, 0.48)
		_fit(d, Models.building("building_home_A", vc), 0.42, Vector3(-0.25, top, -0.15), false, 0.4)
		_fit(d, Models.building("building_home_B", vc), 0.4, Vector3(0.28, top, -0.05), false, -0.6)
		_kk(d, "tent", Vector3(0.0, top, 0.32), 0.45, 0.3)
		var smoke := Node3D.new()
		smoke.position = Vector3(-0.25, top + 0.5, -0.15)
		d.add_child(smoke)
		_smoke(smoke)

func _smoke(parent: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.amount = 6
	p.lifetime = 2.2
	p.mesh = _particle_mesh(Color(0.9, 0.9, 0.9, 0.6), 0.06)
	p.direction = Vector3.UP
	p.spread = 12
	p.gravity = Vector3(0.15, 0.3, 0)
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.25
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.8
	parent.add_child(p)

func _particle_mesh(color: Color, radius: float) -> SphereMesh:
	var k := "pm_%s_%s" % [color, radius]
	if meshes.has(k):
		return meshes[k]
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 6
	m.rings = 3
	m.material = mat("particle", color, color.a, true)
	meshes[k] = m
	return m


func _flag(parent: Node3D, col: Color, pos: Vector3, height: float, size: float) -> Node3D:
	add_mesh(parent, box(Vector3(0.022, height, 0.022)), mat("pole", Color(0.35, 0.25, 0.15)), pos + Vector3(0, height / 2.0, 0))
	var pivot := Node3D.new()
	pivot.position = pos + Vector3(0.011, height - size / 2.0, 0)
	parent.add_child(pivot)
	add_mesh(pivot, box(Vector3(size * 1.4, size, 0.015)), mat("flag", col, 1.0, true), Vector3(size * 0.7, 0, 0))
	return pivot

const HOUSES := ["building_home_A", "building_home_B", "building_market", "building_tavern", "building_blacksmith",
	"building_church", "building_barracks", "building_archeryrange", "building_well"]

func _refresh_cities(explored: Dictionary) -> void:
	var seen := {}
	for cid in state.cities:
		var city: Dictionary = state.cities[cid]
		var c: Vector2i = city["c"]
		if not explored.has(c):
			continue
		seen[cid] = true
		var sig := "%s|%s|%s|%s|%s|%s" % [city["tribe"], city["level"], city["capital"], city["wall"], city["name"], city["pop"]]
		if city_sig.get(cid, "") == sig:
			continue
		city_sig[cid] = sig
		if city_nodes.has(cid):
			city_nodes[cid].queue_free()
		var n := Node3D.new()
		n.position = Hex.to_world(c)
		cities_root.add_child(n)
		city_nodes[cid] = n
		var col := _tribe_color(city["tribe"])
		var top := top_of(c)
		var lv: int = city["level"]
		var rnd := RandomNumberGenerator.new()
		rnd.seed = cid * 7919
		# markaziy bino: poytaxt yoki katta şahar — qal'a
		var center := "building_castle" if (city["capital"] or lv >= 5) else ("building_tower_A" if lv >= 3 else "building_home_B")
		var csize := 0.95 if center == "building_castle" else (0.5 if center == "building_tower_A" else 0.42)
		_fit(n, Models.building(center, col), csize, Vector3(0, top, -0.05), false, PI)
		# atrofdagi uylar: daraja oşgan sari köpayadi
		var count := mini(lv + 1, 6)
		for i in count:
			var ang := i * TAU / 6.0 + 0.5
			var p := Vector3(cos(ang) * 0.6, top, sin(ang) * 0.6)
			var hn: String = HOUSES[(i + cid) % HOUSES.size()] if i >= 2 else ["building_home_A", "building_home_B"][i]
			_fit(n, Models.building(hn, col), 0.34, p, false, -ang + PI / 2.0)
		if city["wall"]:
			for i in 6:
				var a := i * TAU / 6.0 + PI / 6.0
				var wp := Vector3(cos(a) * 0.82, top, sin(a) * 0.82)
				var w := _fit(n, Models.building("wall_straight", col), 0.9, wp)
				w.rotation.y = -a + PI / 2.0
		var fl := _flag(n, col, Vector3(0.38, top, 0.38), 0.75, 0.2)
		city_flags.append([fl, float(cid)])
		# lenta: rangli plaşka + nom
		var name_txt := "%s%s" % ["★ " if city["capital"] else "", city["name"]]
		var w2 := name_txt.length() * 0.13 + 0.35
		var plate := MeshInstance3D.new()
		plate.mesh = quad(Vector2(w2, 0.3))
		plate.material_override = billboard_mat(Color(col.darkened(0.2), 0.95))
		plate.position = Vector3(0, top + 0.3, 1.0)
		n.add_child(plate)
		var lbl := Label3D.new()
		lbl.text = name_txt
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 40
		lbl.outline_size = 8
		lbl.outline_modulate = col.darkened(0.6)
		lbl.position = Vector3(0, top + 0.3, 1.0)
		lbl.no_depth_test = true
		lbl.render_priority = 3
		lbl.pixel_size = 0.006
		n.add_child(lbl)
		var pips := ""
		for i in state.pop_needed(cid):
			pips += "●" if i < city["pop"] else "○"
		var sub := Label3D.new()
		sub.text = "%d · %s" % [lv, pips]
		sub.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sub.font_size = 30
		sub.outline_size = 8
		sub.modulate = Color(1.0, 0.92, 0.55)
		sub.outline_modulate = Color(0.1, 0.1, 0.1)
		sub.position = Vector3(0, top + 0.05, 1.22)
		sub.no_depth_test = true
		sub.render_priority = 3
		sub.pixel_size = 0.006
		n.add_child(sub)
	for cid in city_nodes.keys():
		if not seen.has(cid):
			city_nodes[cid].queue_free()
			city_nodes.erase(cid)
			city_sig.erase(cid)

# ------------------------------------------------------------------ unitlar

func _unit_pos(c: Vector2i) -> Vector3:
	var p := Hex.to_world(c) + Vector3(0, top_of(c), 0)
	if state.tiles[c]["t"] == "mountain" and state.tiles[c]["city"] == -1:
		p.y += 0.5
	if state.tiles[c]["city"] != -1:
		p += Vector3(0.0, 0.0, 0.5)
	return p

func _unit_sig(uid: int) -> String:
	var u: Dictionary = state.units[uid]
	var done: bool = u["moved"] and u["attacked"] and u["tribe"] == state.current
	return "%s|%s|%s|%s|%s" % [u["type"], u["boat"], int(u["hp"]), u["vet"], done]

func _refresh_units(vis: Dictionary) -> void:
	var seen := {}
	for uid in state.units:
		var u: Dictionary = state.units[uid]
		if u["tribe"] != viewer and not vis.has(u["c"]):
			continue
		seen[uid] = true
		var sig := _unit_sig(uid)
		var target_pos := _unit_pos(u["c"])
		if unit_sig.get(uid, "") != sig:
			var only_label: bool = unit_sig.has(uid) and unit_sig[uid].get_slice("|", 0) == u["type"] and unit_sig[uid].get_slice("|", 1) == str(u["boat"])
			unit_sig[uid] = sig
			if only_label and unit_rigs.has(uid):
				_update_unit_label(uid)
			else:
				var old_pos := target_pos
				var old_rot := 0.0
				if unit_nodes.has(uid):
					old_pos = unit_nodes[uid].position
					old_rot = unit_rigs[uid]["rig"].rotation.y
					unit_nodes[uid].queue_free()
				var fresh := not unit_nodes.has(uid)
				_make_unit_node(uid)
				unit_nodes[uid].position = old_pos
				unit_rigs[uid]["rig"].rotation.y = old_rot
				if fresh and u["tribe"] != viewer:
					var nn: Node3D = unit_nodes[uid]
					nn.scale = Vector3(0.2, 0.2, 0.2)
					var tw0 := create_tween()
					tw0.tween_property(nn, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var node: Node3D = unit_nodes[uid]
		if node.position.distance_to(target_pos) > 0.01:
			var tw := create_tween()
			tw.tween_property(node, "position", target_pos, 0.25)
	for uid in unit_nodes.keys():
		if not seen.has(uid):
			_remove_unit_node(uid)
	_shrink_trees()

## Unit turgan katakdagi daraxtlar kiçrayadi — unit körinib turadi
func _shrink_trees() -> void:
	var occ := {}
	for uid in unit_nodes:
		if state.units.has(uid):
			occ[state.units[uid]["c"]] = true
	for c in tall_nodes.keys():
		var t = tall_nodes[c]
		if not is_instance_valid(t):
			tall_nodes.erase(c)
			continue
		var base: Vector3 = t.get_meta("base_scale")
		var want: Vector3 = base * (0.42 if occ.has(c) else 1.0)
		if t.scale.distance_to(want) > 0.01:
			var tw := create_tween()
			tw.tween_property(t, "scale", want, 0.25)

func _update_unit_label(uid: int) -> void:
	var u: Dictionary = state.units[uid]
	var r: Dictionary = unit_rigs[uid]
	var lbl: Label3D = r["label"]
	var done: bool = u["moved"] and u["attacked"] and u["tribe"] == state.current
	lbl.text = "%d%s" % [int(u["hp"]), " ★" if u["vet"] else ""]
	lbl.modulate = Color(0.75, 0.75, 0.75) if done else Color.WHITE
	r["done"] = done
	var model: Node3D = r["model"]
	if r["kind"] == "char":
		Models.play(model, "Idle" if not done else "2H_Melee_Idle", true)

## Qahramon (KayKit) — qurollari va qabila rangi bilan
func _make_char(md: Dictionary, col: Color) -> Node3D:
	var ch := Models.inst(md.get("char", "Barbarian"))
	var sk: Skeleton3D = ch.find_child("Skeleton3D", true, false)
	var show: Array = md.get("show", [])
	if sk:
		for c in sk.get_children():
			if c is BoneAttachment3D:
				c.visible = String(c.name) in show
				if c.visible and (String(c.name).ends_with("_Cape") or String(c.name).ends_with("_Hat")):
					Models.tint(c, col, 0.8)
				if c.visible and String(c.name).find("Shield") >= 0 and md.get("tint", "") == "shield":
					Models.tint(c, Color(0.35, 0.85, 0.55), 0.7)
		var extra: String = md.get("extra", "")
		if extra in ["spear", "musket"]:
			var ba := BoneAttachment3D.new()
			ba.bone_name = "handslot.r"
			sk.add_child(ba)
			var wood := mat("wood", Color(0.5, 0.33, 0.18))
			if extra == "spear":
				add_mesh(ba, box(Vector3(0.07, 2.6, 0.07)), wood, Vector3(0, 0.6, 0))
				add_mesh(ba, cone(0.13, 0.4), mat("steel", Color(0.85, 0.87, 0.92)), Vector3(0, 2.05, 0))
			else:
				add_mesh(ba, box(Vector3(0.1, 0.12, 1.9)), mat("iron", Color(0.2, 0.2, 0.22)), Vector3(0, 0.1, 0.6))
				add_mesh(ba, box(Vector3(0.14, 0.2, 0.7)), wood, Vector3(0, 0.05, -0.2))
		elif extra == "eagle":
			var ba2 := BoneAttachment3D.new()
			ba2.bone_name = "handslot.l"
			sk.add_child(ba2)
			var eg := Models.fitted(Models.inst("Eagle"), 1.6)
			eg.position = Vector3(0, 0.25, 0)
			ba2.add_child(eg)
			Models.play(eg, "Idle", true)
	return ch

func _make_unit_node(uid: int) -> Node3D:
	var u: Dictionary = state.units[uid]
	var d: Dictionary = Data.UNITS[u["type"]]
	var md: Dictionary = d.get("model", {})
	var col := _tribe_color(u["tribe"])
	var n := Node3D.new()
	units_root.add_child(n)
	var rig := Node3D.new()
	n.add_child(rig)
	var done: bool = u["moved"] and u["attacked"] and u["tribe"] == state.current
	var kind := "char"
	var model: Node3D
	var y := 0.0
	var flyer: bool = d.get("fly", false)
	var gscale: float = md.get("scale", 1.0)
	if d.get("kind", "") == "naval" or u["boat"]:
		# kemalar
		var ship: String = md.get("ship", "boat") if not u["boat"] else "boat"
		var sname: String = {"boat": "ship-pirate-small", "bomber": "ship-pirate-small", "war": "ship-pirate-medium", "admiral": "ship-pirate-large"}[ship]
		var ssize: float = {"boat": 0.8, "bomber": 0.95, "war": 1.1, "admiral": 1.3}[ship]
		model = _fit(rig, Models.inst(sname), ssize, Vector3(0, -0.08, 0))
		Models.tint(model, col, 0.3)
		kind = "ship"
		if u["boat"]:
			var rider := _make_char(Data.UNITS[u["type"]].get("model", {}), col)
			var rh := Models.fitted(rider, 0.4, true)
			rh.position = Vector3(0, 0.12, 0.12)
			rig.add_child(rh)
			Models.play(rh, "Sit_Floor_Idle", true)
		_flag(rig, col, Vector3(0, 0.1, -0.15), 0.8 if ship != "boat" else 0.55, 0.16)
	elif md.has("beast"):
		kind = "beast"
		var beast: String = md["beast"]
		var bname: String = {"wolf": "Wolf", "eagle": "Eagle", "horse": "Horse", "dragon": "Dragon", "mammoth": "Cow"}[beast]
		var bm := Models.inst(bname)
		if md.has("color"):
			Models.tint(bm, md["color"], 0.55)
		var bsize: float = {"wolf": 0.6, "eagle": 0.7, "horse": 0.75, "dragon": 0.75, "mammoth": 0.9}[beast] * gscale * 0.65
		y = 0.45 if flyer else 0.0
		model = _fit(rig, bm, bsize, Vector3(0, y, 0), beast == "dragon")
		if beast == "mammoth":
			model.scale = Vector3(1.1, 1.25, 1.1)
			for sx in [-0.09, 0.09]:
				var tusk := add_mesh(rig, cone(0.035, 0.32), mat("tusk", Color(0.96, 0.93, 0.85)), Vector3(sx, 0.32, 0.42))
				tusk.rotation.x = 1.9
		if md.get("wings", false):
			for sx in [-1, 1]:
				var wing := add_mesh(rig, box(Vector3(0.45, 0.03, 0.22)), mat("wing", Color(1, 1, 1)), Vector3(sx * 0.25, y + 0.42, 0.0))
				wing.rotation.z = sx * 0.4
		Models.play(model, "Flying" if flyer and beast != "dragon" else ("Dragon_Flying" if beast == "dragon" else "Idle"), true)
		# Qöriqçi: oltin halqa
		add_mesh(n, disc(0.42, 0.015), mat("gring", Color(1.0, 0.85, 0.3), 0.8, true), Vector3(0, 0.01, 0))
	else:
		var ch := _make_char(md, col)
		var height := 0.82 * gscale
		if md.get("mount", "") == "horse":
			var horse := Models.inst("Horse")
			var hh := _fit(rig, horse, 0.95, Vector3(0, 0, 0))
			Models.play(hh, "Idle", true)
			model = Models.fitted(ch, 0.62, true)
			model.position = Vector3(0, 0.36, -0.04)
			rig.add_child(model)
			Models.play(model, "Sit_Chair_Idle", true)
			kind = "rider"
			unit_rigs[uid] = {"horse": hh}
		else:
			model = Models.fitted(ch, height, true)
			rig.add_child(model)
			if md.get("extra", "") == "cannon":
				_fit(rig, Models.inst("cannon-mobile"), 0.55, Vector3(0, 0, 0.35))
				model.position = Vector3(-0.18, 0, -0.15)
			Models.play(model, "Idle", true, randf_range(0.85, 1.1))
	# tagidagi rangli halqa
	add_mesh(n, disc(0.34, 0.01), mat("ring_dark", Color(0.06, 0.06, 0.08), 0.55), Vector3(0, 0.01, 0))
	add_mesh(n, disc(0.3, 0.012), mat("ring", col.lightened(0.15), 0.75, true), Vector3(0, 0.02, 0))
	add_mesh(n, disc(0.24, 0.014), mat("ring_in", col.darkened(0.2), 0.5), Vector3(0, 0.024, 0))
	var fl: Node3D = null
	if kind != "ship":
		fl = _flag(rig, col, Vector3(-0.22, 0.0, -0.18), 0.72, 0.12)
	var lbl := Label3D.new()
	lbl.text = "%d%s" % [int(u["hp"]), " ★" if u["vet"] else ""]
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 34
	lbl.outline_size = 10
	lbl.modulate = Color(0.75, 0.75, 0.75) if done else Color.WHITE
	lbl.outline_modulate = col.darkened(0.55)
	lbl.pixel_size = 0.006
	lbl.no_depth_test = true
	lbl.render_priority = 2
	lbl.position = Vector3(0, 1.15 + y, 0)
	n.add_child(lbl)
	unit_nodes[uid] = n
	var extra_info: Dictionary = unit_rigs.get(uid, {})
	unit_rigs[uid] = {"rig": rig, "flag": fl, "phase": float(uid) * 1.37, "model": model, "kind": kind,
		"label": lbl, "done": done, "fly": flyer, "base_y": y, "horse": extra_info.get("horse", null)}
	if done and kind == "char":
		Models.play(model, "2H_Melee_Idle", true)
	return n

func _process(delta: float) -> void:
	time += delta
	for uid in unit_rigs:
		var r: Dictionary = unit_rigs[uid]
		var rig = r.get("rig")
		if rig == null or not is_instance_valid(rig):
			continue
		var ph: float = r["phase"]
		if r.get("kind", "") == "ship":
			rig.rotation.z = sin(time * 1.3 + ph) * 0.05
			rig.position.y = sin(time * 1.7 + ph) * 0.02
		elif r.get("fly", false):
			var m = r.get("model")
			if m != null and is_instance_valid(m):
				m.position.y = r["base_y"] + sin(time * 2.0 + ph) * 0.08
		var fl = r.get("flag")
		if fl != null and is_instance_valid(fl):
			fl.rotation.y = sin(time * 3.2 + ph) * 0.35
	var cleanup := false
	for f in city_flags:
		var nd = f[0]
		if not is_instance_valid(nd):
			cleanup = true
			continue
		nd.rotation.y = sin(time * 2.6 + f[1]) * 0.3
	if cleanup:
		city_flags = city_flags.filter(func(x): return is_instance_valid(x[0]))
	for h in highlight_root.get_children():
		if h.has_meta("pulse"):
			var sc := 1.0 + sin(time * 5.0) * 0.12
			h.scale = Vector3(sc, 1, sc)

func _hl_mat(key: String, col: Color, alpha: float) -> StandardMaterial3D:
	var k := "hl_%s" % key
	if mats.has(k):
		return mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = 1
	mats[k] = m
	return m

## Katakni töliq böyaş + yorqin çegara (daraxt va toğ ustidan ham körinadi)
func _hl_hex(c: Vector2i, key: String, col: Color, alpha: float) -> Node3D:
	var n := Node3D.new()
	n.position = Hex.to_world(c) + Vector3(0, top_of(c) + 0.05, 0)
	highlight_root.add_child(n)
	add_mesh(n, hex_mesh(0.93, 0.01), _hl_mat(key + "_f", col, alpha), Vector3.ZERO)
	for nb in Hex.neighbors(c):
		var dir := (Hex.to_world(nb) - Hex.to_world(c)) * 0.5
		var e := add_mesh(n, box(Vector3(0.95, 0.02, 0.06)), _hl_mat(key + "_e", col.lightened(0.35), 0.95), dir * 0.9)
		e.rotation.y = atan2(dir.x, dir.z)
	return n

func show_highlights(selected: Vector2i, moves: Dictionary, attacks: Array) -> void:
	for ch in highlight_root.get_children():
		ch.queue_free()
	if state == null:
		return
	if state.tiles.has(selected):
		var sel := _hl_hex(selected, "sel", Color(1.0, 0.85, 0.2), 0.35)
		sel.set_meta("pulse", true)
	for c in moves:
		_hl_hex(c, "mv", Color(0.15, 0.6, 1.0), 0.42)
	for uid in attacks:
		var c: Vector2i = state.units[uid]["c"]
		var a := _hl_hex(c, "atk", Color(0.95, 0.12, 0.08), 0.5)
		a.set_meta("pulse", true)

func pick(camera: Camera3D, screen_pos: Vector2) -> Vector2i:
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return Vector2i(9999, 9999)
	var t := -origin.y / dir.y
	return Hex.from_world(origin + dir * t)

# ------------------------------------------------------------------ animatsiyalar

func push_anim(ev: Dictionary) -> void:
	queue.append(ev)
	if not busy:
		_run_queue()

func _run_queue() -> void:
	busy = true
	while not queue.is_empty():
		var ev: Dictionary = queue.pop_front()
		await _play(ev)
	busy = false
	if dirty:
		dirty = false
		refresh()
	idle.emit()

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec / speed).timeout

func _seen(cells: Array) -> bool:
	var vis: Dictionary = state.tribes[viewer]["explored"]
	for c in cells:
		if vis.has(c):
			return true
	return false

func _mine(ev: Dictionary) -> bool:
	return ev.get("tribe", -1) == viewer

func _play(ev: Dictionary) -> void:
	if state == null:
		return
	speed = 1.0 if _mine(ev) else 1.9
	match ev["t"]:
		"move":
			await _anim_move(ev)
		"attack":
			await _anim_attack(ev)
		"spawn":
			await _anim_spawn(ev)
		"capture":
			if _seen([ev["c"]]):
				var p := Hex.to_world(ev["c"]) + Vector3(0, 0.4, 0)
				var involves_me: bool = _mine(ev) or _owner_tribe(ev["c"]) == viewer
				if involves_me:
					cinematic.emit(p, 1.4)
				sfx.emit("capture")
				burst(p, Color(1.0, 0.85, 0.3), 40, 3.0, 0.9)
				burst(p, _tribe_color(ev["tribe"]), 24, 2.4, 0.8)
				ring_wave(ev["c"], Color(1.0, 0.85, 0.3))
				var uid := state.unit_at(ev["c"])
				if unit_rigs.has(uid) and unit_rigs[uid]["kind"] == "char":
					Models.play(unit_rigs[uid]["model"], "Cheer", false)
				await _wait(0.9)
		"levelup":
			if _seen([ev["c"]]):
				var p2 := Hex.to_world(ev["c"]) + Vector3(0, 0.6, 0)
				sfx.emit("levelup")
				burst(p2, Color(1.0, 0.9, 0.4), 30, 2.6, 1.0)
				ring_wave(ev["c"], Color(1.0, 0.95, 0.5))
				await _wait(0.3)
		"build":
			if _seen([ev["c"]]):
				var p3 := Hex.to_world(ev["c"]) + Vector3(0, 0.2, 0)
				sfx.emit("build")
				burst(p3, Color(0.75, 0.6, 0.4), 16, 1.6, 0.6)
				burst(p3, Color(0.5, 0.9, 0.4), 12, 2.0, 0.7)
				float_text(p3 + Vector3(0, 0.4, 0), "+", Color(0.6, 1.0, 0.5))
				await _wait(0.2)

## Unit turiga mos animatsiya nomlari
func _anim_name(uid: int, action: String) -> String:
	if not unit_rigs.has(uid):
		return ""
	var r: Dictionary = unit_rigs[uid]
	var kind: String = r["kind"]
	var type := _type_of(uid)
	var d: Dictionary = Data.UNITS.get(type, {})
	match kind:
		"char", "rider":
			match action:
				"attack": return d.get("attack_anim", "1H_Melee_Attack_Chop")
				"hit": return "Block_Hit" if _has_shield(d) else ["Hit_A", "Hit_B"][randi() % 2]
				"die": return ["Death_A", "Death_B"][randi() % 2]
				"walk": return "Running_A" if kind == "char" else "Sit_Chair_Idle"
				"idle": return "Idle" if kind == "char" else "Sit_Chair_Idle"
				"cheer": return "Cheer"
		"beast":
			match action:
				"attack": return "Dragon_Attack" if d.get("model", {}).get("beast", "") == "dragon" else "Jump"
				"hit": return "Dragon_Hit"
				"die": return "Dragon_Death" if d.get("model", {}).get("beast", "") == "dragon" else "Death"
				"walk": return "Walking" if d.get("model", {}).get("beast", "") == "wolf" else "Run"
				"idle": return "Idle"
	return ""

func _type_of(uid: int) -> String:
	if state.units.has(uid):
		return state.units[uid]["type"]
	if unit_sig.has(uid):
		return unit_sig[uid].get_slice("|", 0)
	return ""

func _has_shield(d: Dictionary) -> bool:
	for s in d.get("model", {}).get("show", []):
		if String(s).find("Shield") >= 0:
			return true
	return false

func _do(uid: int, action: String, loop := false) -> float:
	if not unit_rigs.has(uid):
		return 0.0
	var r: Dictionary = unit_rigs[uid]
	var a := _anim_name(uid, action)
	var t := 0.0
	if a != "":
		t = Models.play(r["model"], a, loop, speed)
	var horse = r.get("horse")
	if horse != null and is_instance_valid(horse):
		match action:
			"walk": Models.play(horse, "Run", true, speed)
			"die": Models.play(horse, "Death", false, speed)
			"idle": Models.play(horse, "Idle", true)
	return t

func _face(uid: int, target: Vector3) -> void:
	if not unit_nodes.has(uid):
		return
	var rig: Node3D = unit_rigs[uid]["rig"]
	var dir: Vector3 = target - unit_nodes[uid].position
	if dir.length() > 0.01:
		var tw := create_tween()
		tw.tween_property(rig, "rotation:y", _angle_to(rig.rotation.y, atan2(dir.x, dir.z)), 0.15 / speed)

func _angle_to(from: float, to: float) -> float:
	return from + wrapf(to - from, -PI, PI)

func _anim_move(ev: Dictionary) -> void:
	var uid: int = ev["uid"]
	var path: Array = ev["path"]
	if not unit_nodes.has(uid) or path.size() < 2:
		return
	if not _seen(path):
		return
	var node: Node3D = unit_nodes[uid]
	_do(uid, "walk", true)
	for i in range(1, path.size()):
		var a: Vector3 = node.position
		var b := _unit_pos(path[i])
		_face(uid, b)
		var tw := create_tween()
		tw.tween_property(node, "position", b, 0.32 / speed)
		await tw.finished
		if _mine(ev):
			sfx.emit("step")
		burst(b + Vector3(0, 0.05, 0), Color(0.85, 0.78, 0.6, 0.8), 5, 0.7, 0.4)
	_do(uid, "idle", true)

## Duel: hujumçi çegaraga borib uradi, himoyaçi javob qaytaradi
func _anim_attack(ev: Dictionary) -> void:
	var uid: int = ev["uid"]
	var tid: int = ev["target"]
	var from: Vector2i = ev["from"]
	var to: Vector2i = ev["to"]
	if not _seen([from, to]) or not unit_nodes.has(uid) or not unit_nodes.has(tid):
		_drop_dead(ev)
		return
	var an: Node3D = unit_nodes[uid]
	var dn: Node3D = unit_nodes[tid]
	var pa := an.position
	var pd := dn.position
	var involves_me: bool = _mine(ev) or _tribe_of_node(tid) == viewer
	var cine: bool = involves_me and (ev["killed"] or ev["died"])
	_face(uid, pd)
	_face(tid, pa)
	await _wait(0.12)
	if ev["ranged"]:
		var t := _do(uid, "attack")
		await _wait(minf(0.45, t * 0.45))
		await _projectile(pa + Vector3(0, 0.45, 0), pd + Vector3(0, 0.35, 0), _proj_kind(ev["type"]))
	else:
		# çegaragaça yuguriş
		var meet := pa.lerp(pd, 0.42)
		_do(uid, "walk", true)
		var tw := create_tween()
		tw.tween_property(an, "position", meet, 0.25 / speed)
		await tw.finished
		var t2 := _do(uid, "attack")
		await _wait(minf(0.4, t2 * 0.4))
		sfx.emit("clash" if _has_shield(Data.UNITS.get(ev.get("def_type", ""), {})) else "swing")
		if cine and ev["killed"]:
			cinematic.emit((meet + pd) * 0.5, 1.3)
	_hit(tid, ev["dmg"], ev["killed"])
	for sp in ev.get("splash", []):
		if unit_nodes.has(sp["uid"]):
			_hit(sp["uid"], sp["dmg"], sp["killed"])
	await _wait(0.35)
	for sp in ev.get("splash", []):
		if sp["killed"]:
			_die(sp["uid"])
	if ev["killed"]:
		await _die(tid)
		if ev["advance"] and unit_nodes.has(uid):
			_do(uid, "walk", true)
			var tw2 := create_tween()
			tw2.tween_property(an, "position", _unit_pos(to), 0.25 / speed)
			await tw2.finished
		elif not ev["ranged"] and unit_nodes.has(uid):
			await _step_back(uid, pa)
	elif ev["ret"] > 0:
		await _wait(0.1)
		if ev["def_ranged"] and ev["ranged"]:
			var t3 := _do(tid, "attack")
			await _wait(minf(0.45, t3 * 0.45))
			await _projectile(pd + Vector3(0, 0.45, 0), pa + Vector3(0, 0.35, 0), _proj_kind(ev.get("def_type", "")))
		else:
			var t4 := _do(tid, "attack")
			await _wait(minf(0.4, t4 * 0.4))
			sfx.emit("clash")
			if cine and ev["died"]:
				cinematic.emit(an.position, 1.3)
		_hit(uid, ev["ret"], ev["died"])
		await _wait(0.35)
		if ev["died"]:
			await _die(uid)
		elif not ev["ranged"]:
			await _step_back(uid, pa)
	elif not ev["ranged"]:
		await _wait(0.2)
		await _step_back(uid, pa)
	if unit_nodes.has(uid):
		_do(uid, "idle", true)
	if unit_nodes.has(tid):
		_do(tid, "idle", true)

func _tribe_of_node(uid: int) -> int:
	if state.units.has(uid):
		return state.units[uid]["tribe"]
	return -1

func _proj_kind(type: String) -> String:
	return Data.UNITS.get(type, {}).get("ranged", "arrow")

func _step_back(uid: int, home: Vector3) -> void:
	if not unit_nodes.has(uid):
		return
	var tw := create_tween()
	tw.tween_property(unit_nodes[uid], "position", home, 0.25 / speed)
	await tw.finished

func _drop_dead(ev: Dictionary) -> void:
	if ev["killed"] and unit_nodes.has(ev["target"]):
		_remove_unit_node(ev["target"])
	if ev["died"] and unit_nodes.has(ev["uid"]):
		_remove_unit_node(ev["uid"])
	for sp in ev.get("splash", []):
		if sp["killed"]:
			_remove_unit_node(sp["uid"])

func _remove_unit_node(uid: int) -> void:
	if unit_nodes.has(uid):
		unit_nodes[uid].queue_free()
		unit_nodes.erase(uid)
	unit_rigs.erase(uid)
	unit_sig.erase(uid)

func _hit(uid: int, dmg: int, lethal: bool) -> void:
	if not unit_nodes.has(uid):
		return
	var node: Node3D = unit_nodes[uid]
	float_text(node.position + Vector3(0, 1.1, 0), "-%d" % dmg, Color(1.0, 0.3, 0.25))
	burst(node.position + Vector3(0, 0.4, 0), Color(1.0, 0.9, 0.5), 18, 2.4, 0.4)
	burst(node.position + Vector3(0, 0.1, 0), Color(0.8, 0.72, 0.58, 0.8), 10, 1.2, 0.5)
	if not lethal:
		_do(uid, "hit")
	# orqaga turtiliş
	var rig: Node3D = unit_rigs[uid]["rig"]
	var back := Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y)) * -0.08
	var tw := create_tween()
	tw.tween_property(rig, "position", back, 0.07)
	tw.tween_property(rig, "position", Vector3.ZERO, 0.2)
	if unit_rigs[uid].has("label") and state.units.has(uid):
		_update_unit_label(uid)

func _die(uid: int) -> void:
	if not unit_nodes.has(uid):
		return
	var node: Node3D = unit_nodes[uid]
	sfx.emit("die")
	var t := _do(uid, "die")
	if t <= 0.0:
		var rig: Node3D = unit_rigs[uid]["rig"]
		var tw0 := create_tween()
		tw0.tween_property(rig, "rotation:x", -PI / 2.0, 0.3)
		t = 0.4
	await _wait(minf(t, 1.0) + 0.25)
	if not is_instance_valid(node):
		return
	burst(node.position + Vector3(0, 0.15, 0), Color(0.6, 0.6, 0.6, 0.8), 16, 1.2, 0.7)
	var tw := create_tween()
	tw.tween_property(node, "position:y", node.position.y - 0.35, 0.45 / speed)
	tw.parallel().tween_property(node, "scale", Vector3(0.7, 0.7, 0.7), 0.45 / speed)
	await tw.finished
	_remove_unit_node(uid)

func _anim_spawn(ev: Dictionary) -> void:
	var uid: int = ev["uid"]
	if not state.units.has(uid) or not _seen([ev["c"]]):
		return
	if unit_nodes.has(uid):
		_remove_unit_node(uid)
	var u: Dictionary = state.units[uid]
	_make_unit_node(uid)
	unit_sig[uid] = _unit_sig(uid)
	var node: Node3D = unit_nodes[uid]
	node.position = _unit_pos(u["c"])
	node.scale = Vector3(0.01, 0.01, 0.01)
	var gold: bool = ev.get("guardian", false)
	if gold:
		cinematic.emit(node.position, 1.5)
		sfx.emit("levelup")
		burst(node.position + Vector3(0, 0.5, 0), Color(1.0, 0.85, 0.3), 50, 3.0, 1.2)
		ring_wave(u["c"], Color(1.0, 0.85, 0.3))
	sfx.emit("spawn")
	burst(node.position + Vector3(0, 0.3, 0), _tribe_color(u["tribe"]).lightened(0.3), 20, 2.0, 0.6)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3.ONE, 0.4 / speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if unit_rigs[uid]["kind"] == "char":
		Models.play(unit_rigs[uid]["model"], "Cheer", false)
	await tw.finished
	await _wait(0.3)
	_do(uid, "idle", true)

func _projectile(a: Vector3, b: Vector3, kind: String) -> void:
	var p := Node3D.new()
	fx_root.add_child(p)
	p.position = a
	match kind:
		"ball":
			add_mesh(p, sphere(0.06), mat("ball", Color(0.12, 0.12, 0.12)), Vector3.ZERO)
			sfx.emit("cannon")
			burst(a, Color(0.6, 0.6, 0.6, 0.8), 16, 1.5, 0.6)
			burst(a, Color(1.0, 0.7, 0.2), 10, 2.0, 0.25)
		"fire":
			add_mesh(p, sphere(0.1), mat("fireball", Color(1.0, 0.45, 0.1), 1.0, true), Vector3.ZERO)
			sfx.emit("fire")
		"eagle":
			var eg := Models.fitted(Models.inst("Eagle"), 0.35)
			p.add_child(eg)
			Models.play(eg, "Flying", true, 2.0)
			sfx.emit("arrow")
		_:
			add_mesh(p, box(Vector3(0.02, 0.02, 0.3)), mat("arrow", Color(0.35, 0.22, 0.1)), Vector3.ZERO)
			add_mesh(p, cone(0.025, 0.06), mat("steel", Color(0.85, 0.87, 0.92)), Vector3(0, 0, 0.17)).rotation.x = PI / 2.0
			sfx.emit("arrow")
	var height := 0.4 + a.distance_to(b) * 0.22
	var dur := (0.45 if kind == "ball" else 0.35) / speed
	var tw := create_tween()
	tw.tween_method(func(t: float):
		var pos := a.lerp(b, t) + Vector3(0, sin(t * PI) * height, 0)
		var t2 := minf(t + 0.02, 1.0)
		var nxt := a.lerp(b, t2) + Vector3(0, sin(t2 * PI) * height, 0)
		p.position = pos
		if nxt.distance_to(pos) > 0.0001:
			p.look_at(nxt, Vector3.UP)
		if kind == "fire":
			burst(pos, Color(1.0, 0.6, 0.15), 2, 0.3, 0.3)
		, 0.0, 1.0, dur)
	await tw.finished
	if kind in ["ball", "fire"]:
		burst(b, Color(1.0, 0.6, 0.2), 20, 2.5, 0.4)
	p.queue_free()

func burst(pos: Vector3, color: Color, amount: int, vel: float, life: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.mesh = _particle_mesh(color, 0.045)
	p.direction = Vector3.UP
	p.spread = 75
	p.initial_velocity_min = vel * 0.5
	p.initial_velocity_max = vel
	p.gravity = Vector3(0, -5.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	fx_root.add_child(p)
	p.position = pos
	p.emitting = true
	get_tree().create_timer(life + 0.6).timeout.connect(p.queue_free)

func ring_wave(c: Vector2i, color: Color) -> void:
	var r := add_mesh(fx_root, disc(0.5, 0.02), mat("wave", color, 0.7, true), Hex.to_world(c) + Vector3(0, top_of(c) + 0.06, 0))
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(r, "scale", Vector3(2.4, 1, 2.4), 0.6)
	tw.tween_property(r, "transparency", 1.0, 0.6)
	tw.chain().tween_callback(r.queue_free)

func float_text(pos: Vector3, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 64
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color(0.1, 0.05, 0.05)
	l.pixel_size = 0.006
	l.no_depth_test = true
	l.render_priority = 5
	fx_root.add_child(l)
	l.position = pos
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position", pos + Vector3(0, 0.7, 0), 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)
