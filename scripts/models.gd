extends Node
## 3D modellar ombori: yuklaş, keşlaş, qabila rangiga böyaş, ölçamga moslaş.

const Index := preload("res://scripts/asset_index.gd")
const ATLAS := "res://assets/hex/buildings/blue/hexagons_medieval.png"

var _scenes := {}
var _atlas: Image
var _tribe_tex := {}
var _tribe_mat := {}
var _tint_mats := {}
var _meshes := {}

func path(name: String) -> String:
	return Index.PATHS.get(name, "")

func scene(name: String) -> PackedScene:
	if _scenes.has(name):
		return _scenes[name]
	var p := path(name)
	var ps: PackedScene = load(p) if p != "" else null
	_scenes[name] = ps
	return ps

func inst(name: String) -> Node3D:
	var ps := scene(name)
	if ps == null:
		push_warning("Model topilmadi: " + name)
		return Node3D.new()
	return ps.instantiate()

## Modeldagi birinçi mesh (MultiMesh uçun)
func first_mesh(name: String) -> Mesh:
	if _meshes.has(name):
		return _meshes[name]
	var n := inst(name)
	var m: Mesh = null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		m = (mi as MeshInstance3D).mesh
		break
	n.free()
	_meshes[name] = m
	return m

# ------------------------------------------------------------------ qabila rangi

func _atlas_image() -> Image:
	if _atlas == null:
		var tex: Texture2D = load(ATLAS)
		_atlas = tex.get_image()
		if _atlas.is_compressed():
			_atlas.decompress()
		_atlas.convert(Image.FORMAT_RGBA8)
	return _atlas

## Atlasning "kök jamoa" katagini (çap past) qabila rangiga almaştiradi
func tribe_texture(col: Color) -> Texture2D:
	var key := col.to_html()
	if _tribe_tex.has(key):
		return _tribe_tex[key]
	var img: Image = _atlas_image().duplicate()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var x0: int = 0
	var x1: int = w / 8
	var y0: int = h * 3 / 4
	var y1: int = h
	for y in range(y0, y1):
		var t := float(y - y0) / float(y1 - y0)
		var c := col.lightened(0.25).lerp(col.darkened(0.45), t)
		for x in range(x0, x1):
			img.set_pixel(x, y, c)
	var it := ImageTexture.create_from_image(img)
	_tribe_tex[key] = it
	return it

func _recolor_material(orig: Material, col: Color) -> Material:
	var key := "%s_%s" % [orig.get_instance_id(), col.to_html()]
	if _tribe_mat.has(key):
		return _tribe_mat[key]
	var m: Material = orig.duplicate()
	if m is BaseMaterial3D:
		(m as BaseMaterial3D).albedo_texture = tribe_texture(col)
	_tribe_mat[key] = m
	return m

## Bino (kök variant) — qabila rangida
func building(name: String, col: Color) -> Node3D:
	var n := inst(name + "_blue") if path(name + "_blue") != "" else inst(name)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat:
				m.set_surface_override_material(s, _recolor_material(mat, col))
	return n

## Materiallarni rangga tortadi (amount 0..1)
func tint(n: Node, col: Color, amount := 0.6) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat is BaseMaterial3D:
				var key := "%s_%s_%s" % [mat.get_instance_id(), col.to_html(), amount]
				if not _tint_mats.has(key):
					var d: BaseMaterial3D = mat.duplicate()
					d.albedo_color = d.albedo_color.lerp(col, amount)
					_tint_mats[key] = d
				m.set_surface_override_material(s, _tint_mats[key])

# ------------------------------------------------------------------ ölçam

## Modelning mahalliy AABB'si (daraxtga qöşilmagan bölsa ham)
func local_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var tr := Transform3D.IDENTITY
		var p: Node = m
		while p != null and p != root:
			if p is Node3D:
				tr = (p as Node3D).transform * tr
			p = p.get_parent()
		var bb := tr * m.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out

## Modelni gorizontal ölçami `size` bölguncha kiçraytiradi va tagini y=0 ga qöyadi.
## Natija: yangi Node3D (ota), model uning içida.
func fitted(model: Node3D, size: float, by_height := false) -> Node3D:
	var holder := Node3D.new()
	holder.add_child(model)
	var bb := local_aabb(model)
	var dim := bb.size.y if by_height else maxf(bb.size.x, bb.size.z)
	var k := size / maxf(dim, 0.001)
	model.scale = Vector3(k, k, k)
	var center := bb.get_center()
	model.position = Vector3(-center.x * k, -bb.position.y * k, -center.z * k)
	return holder

# ------------------------------------------------------------------ animatsiya

func anim_player(n: Node) -> AnimationPlayer:
	return n.find_child("AnimationPlayer", true, false) as AnimationPlayer

## Nomi qisman mos animatsiyani topadi ("Idle" -> "Armature|Idle")
func find_anim(ap: AnimationPlayer, want: String) -> String:
	if ap == null:
		return ""
	if ap.has_animation(want):
		return want
	for a in ap.get_animation_list():
		if a.ends_with("|" + want) or a.ends_with(want):
			return a
	return ""

func play(n: Node, want: String, loop := false, speed := 1.0, blend := 0.15) -> float:
	var ap := anim_player(n)
	var a := find_anim(ap, want)
	if a == "":
		return 0.0
	var anim := ap.get_animation(a)
	if loop:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play(a, blend, speed)
	return anim.length / maxf(speed, 0.01)
