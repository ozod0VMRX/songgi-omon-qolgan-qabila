extends Node
## Asosiy sahna: menyu, kamera, interfeys va navbatlar.

const WorldView := preload("res://scripts/world_view.gd")
const TURN_SECONDS := 60.0
const NONE := Vector2i(9999, 9999)
const TEAL := Color(0.06, 0.24, 0.29, 0.94)
const TEAL_L := Color(0.10, 0.38, 0.44)
const GOLD := Color(0.98, 0.80, 0.36)
const GREEN := Color(0.20, 0.62, 0.30)

var state: GameState
var world: Node3D
var cam_pivot: Node3D
var camera: Camera3D
var cam_dist := 11.0
var cam_yaw := 0.0
var cam_pitch := deg_to_rad(52.0)
var dragging := false
var drag_moved := 0.0
var cam_tween: Tween

var ui: CanvasLayer
var menu: Control
var hud: Control
var lbl_tribe: Label
var lbl_turn: Label
var lbl_gold: Label
var lbl_timer: Label
var lbl_score: Label
var btn_end: HexButton
var btn_next: HexButton
var btn_tech: HexButton
var btn_tribe: HexButton
var panel_info: PanelContainer
var lbl_info_title: Label
var lbl_info: Label
var box_actions: HFlowContainer
var tribes_box: VBoxContainer
var tech_win: PanelContainer
var tech_grid: GridContainer
var lvl_win: PanelContainer
var over_win: PanelContainer
var tribe_win: PanelContainer
var toast_box: VBoxContainer
var banner: Label
var waiting_label: Label

var sel_tile := NONE
var sel_unit := -1
var sel_city := -1
var human := 0
var time_left := TURN_SECONDS
var ai_running := false
var game_on := false
var demo := false

# tarmoq va saqlaş
const SAVE_PATH := "user://oxirgi_oyin.sav"
var mode := "single"          # single | host | client
var in_game := false
var controllers := {}         # host: qabila -> peer id
var controlled := []          # boşqarilayotgan qabilalar (klient uçun)
var names := {}               # qabila -> öyinçi ismi
var pending_events := []
var sync_planned := false
var turn_is_human := false
var over_shown := false
var defeat_shown := false
var lobby_mode := "new"       # new | resume | ingame
var lobby_players := []       # [{peer, name, key, slot}]
var lobby_data := {}
var resume_state: GameState
var resume_names := {}
var ed_name: LineEdit
var menu_panel: PanelContainer
var lobby_win: PanelContainer
var join_win: PanelContainer
var join_list: VBoxContainer
var ed_ip: LineEdit
var lbl_join_status: Label
var btn_continue: HexButton

var sp_size: SpinBox
var sp_tribes: SpinBox
var opt_tribe: OptionButton
var ed_seed: LineEdit
var lbl_history: Label

func _ready() -> void:
	_setup_audio()
	_setup_3d()
	_setup_ui()
	_show_menu()

# ------------------------------------------------------------------ 3D

func _setup_3d() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.36, 0.62, 0.70)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.88, 0.92)
	e.ambient_light_energy = 0.32
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.95
	e.fog_enabled = true
	e.fog_light_color = Color(0.55, 0.75, 0.82)
	e.fog_density = 0.004
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.72
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.6
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	cam_pivot = Node3D.new()
	add_child(cam_pivot)
	camera = Camera3D.new()
	camera.fov = 45
	camera.far = 300
	cam_pivot.add_child(camera)
	_update_camera()

func _update_camera() -> void:
	cam_pivot.rotation.y = cam_yaw
	camera.position = Vector3(0, sin(cam_pitch) * cam_dist, cos(cam_pitch) * cam_dist)
	camera.look_at(cam_pivot.global_position, Vector3.UP)

func _process(delta: float) -> void:
	if demo:
		cam_yaw += delta * 0.06
	var move := Vector3.ZERO
	if not _typing() and game_on:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move.z -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move.z += 1
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move.x += 1
		if Input.is_key_pressed(KEY_Q): cam_yaw += delta * 1.5
		if Input.is_key_pressed(KEY_E): cam_yaw -= delta * 1.5
	if move != Vector3.ZERO:
		cam_pivot.position += move.normalized().rotated(Vector3.UP, cam_yaw) * delta * cam_dist * 0.9
		_clamp_pivot()
	_update_camera()
	if in_game and state != null and not state.finished and turn_is_human and not ai_running:
		time_left -= delta
		lbl_timer.text = "⏱ %d" % maxi(0, int(ceil(time_left)))
		lbl_timer.add_theme_color_override("font_color", Color(1, 0.45, 0.35) if time_left < 10 else Color.WHITE)
		if time_left <= 0 and mode != "client":
			time_left = TURN_SECONDS
			_do_end_turn()

func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit

func _clamp_pivot() -> void:
	if state == null:
		return
	var lim := state.radius * 1.6
	cam_pivot.position.x = clampf(cam_pivot.position.x, -lim, lim)
	cam_pivot.position.z = clampf(cam_pivot.position.z, -lim, lim)

func _unhandled_input(ev: InputEvent) -> void:
	if not game_on:
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_dist = maxf(4.0, cam_dist * 0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam_dist = minf(40.0, cam_dist * 1.1)
		elif mb.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				drag_moved = 0.0
				dragging = true
			else:
				dragging = false
				if drag_moved < 8.0:
					_click(world.pick(camera, mb.position))
	elif ev is InputEventMouseMotion and dragging:
		var mm := ev as InputEventMouseMotion
		drag_moved += mm.relative.length()
		if drag_moved >= 8.0:
			if cam_tween and cam_tween.is_valid():
				cam_tween.kill()
			var k := cam_dist * 0.0022
			cam_pivot.position -= Vector3(mm.relative.x, 0, mm.relative.y).rotated(Vector3.UP, cam_yaw) * k
			_clamp_pivot()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE:
			_select(NONE)
		elif ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			_end_human_turn()
		elif ev.keycode == KEY_SPACE or ev.keycode == KEY_TAB:
			_next_unit()

func _focus_on(c: Vector2i, smooth := false) -> void:
	var target := Hex.to_world(c)
	if smooth:
		if cam_tween and cam_tween.is_valid():
			cam_tween.kill()
		cam_tween = create_tween()
		cam_tween.tween_property(cam_pivot, "position", target, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		cam_pivot.position = target

# ------------------------------------------------------------------ UI yordamçilar

func _style(bg := TEAL, border := GOLD, radius := 14, bw := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb

func _panel(parent: Control, bg := TEAL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(bg))
	parent.add_child(p)
	return p

func _label(parent: Control, text: String, size := 17, color := Color.WHITE, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", outline)
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 17
	var normal := _style(TEAL_L, GOLD.darkened(0.2), 10, 2)
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	normal.shadow_size = 2
	var hover := normal.duplicate()
	hover.bg_color = TEAL_L.lightened(0.15)
	hover.border_color = GOLD
	var pressed := normal.duplicate()
	pressed.bg_color = TEAL_L.darkened(0.2)
	var dis := normal.duplicate()
	dis.bg_color = Color(0.2, 0.26, 0.28, 0.9)
	dis.border_color = Color(0.4, 0.4, 0.4)
	for t in ["Button", "OptionButton"]:
		th.set_stylebox("normal", t, normal)
		th.set_stylebox("hover", t, hover)
		th.set_stylebox("pressed", t, pressed)
		th.set_stylebox("disabled", t, dis)
		th.set_stylebox("focus", t, StyleBoxEmpty.new())
		th.set_color("font_color", t, Color.WHITE)
		th.set_color("font_disabled_color", t, Color(0.6, 0.62, 0.64))
	var le := _style(Color(0.03, 0.14, 0.17), GOLD.darkened(0.35), 8, 1)
	le.content_margin_top = 4
	le.content_margin_bottom = 4
	le.shadow_size = 0
	th.set_stylebox("normal", "LineEdit", le)
	th.set_stylebox("focus", "LineEdit", le)
	var tip := _style(Color(0.04, 0.16, 0.2, 0.97), GOLD, 8, 1)
	th.set_stylebox("panel", "TooltipPanel", tip)
	th.set_color("font_color", "TooltipLabel", Color.WHITE)
	return th

func _setup_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	ui.add_child(root)
	_build_menu(root)
	_build_hud(root)

# ------------------------------------------------------------------ menyu

func _build_menu(root: Control) -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	var p := _panel(center)
	menu_panel = p
	p.custom_minimum_size = Vector2(640, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var title := _label(v, "Sönggi Omon Qolgan Qabila", 36, GOLD, 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(v, "Turkiy qabilalar strategiyasi · 0.4.2", 15, Color(0.75, 0.88, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	_label(g, "Ismingiz:")
	ed_name = LineEdit.new()
	ed_name.text = "Öyinçi"
	ed_name.max_length = 16
	g.add_child(ed_name)
	_label(g, "Xarita ölçami (2–15):")
	sp_size = SpinBox.new()
	sp_size.min_value = 2
	sp_size.max_value = 15
	sp_size.value = 3
	sp_size.value_changed.connect(_on_size_changed)
	g.add_child(sp_size)
	_label(g, "Qabilalar soni:")
	sp_tribes = SpinBox.new()
	sp_tribes.min_value = 3
	sp_tribes.max_value = 4
	sp_tribes.value = 4
	g.add_child(sp_tribes)
	_label(g, "Sizning qabilangiz:")
	opt_tribe = OptionButton.new()
	for k in Data.TRIBE_ORDER:
		opt_tribe.add_item(Data.tribe_name(k))
	opt_tribe.item_selected.connect(_on_tribe_changed)
	g.add_child(opt_tribe)
	_label(g, "Xarita kodi (ixtiyoriy):")
	ed_seed = LineEdit.new()
	ed_seed.placeholder_text = "tasodifiy"
	g.add_child(ed_seed)
	var hp := _panel(v, Color(0.03, 0.15, 0.18, 0.9))
	lbl_history = _label(hp, "", 15, Color(0.92, 0.92, 0.86))
	lbl_history.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_history.custom_minimum_size = Vector2(570, 86)
	_on_tribe_changed(0)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var bstart := HexButton.new("▶", "Yolğiz öynaş", 38, GREEN)
	bstart.glyph_size = 30
	bstart.custom_minimum_size.x = 110
	bstart.pressed.connect(_on_start)
	row.add_child(bstart)
	var bhost := HexButton.new("⌂", "Öyin oçiş", 34)
	bhost.custom_minimum_size.x = 100
	bhost.pressed.connect(_on_host)
	row.add_child(bhost)
	var bjoin := HexButton.new("⇄", "Qöşiliş", 34)
	bjoin.custom_minimum_size.x = 100
	bjoin.pressed.connect(_on_join_open)
	row.add_child(bjoin)
	btn_continue = HexButton.new("↻", "Davom ettiriş", 34, Color(0.45, 0.35, 0.12))
	btn_continue.custom_minimum_size.x = 110
	btn_continue.pressed.connect(_on_continue)
	row.add_child(btn_continue)
	var bquit := HexButton.new("✕", "Çiqiş", 28, Color(0.55, 0.2, 0.18))
	bquit.custom_minimum_size.x = 80
	bquit.pressed.connect(func(): get_tree().quit())
	row.add_child(bquit)
	var help := _label(v, "Siçqonça bilan tanlaş · öng tugma yoki sudraş — xaritani suriş · ğildirak — yaqinlaştiriş · Q/E — aylantiriş · Probel — keyingi unit · Enter — navbatni tugatiş", 13, Color(0.75, 0.85, 0.88))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(570, 0)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_lobby_windows(center)

func _on_size_changed(v: float) -> void:
	var mx := mini(int(v) + 1, 8)
	sp_tribes.max_value = mx
	if sp_tribes.value > mx:
		sp_tribes.value = mx

func _on_tribe_changed(i: int) -> void:
	var k: String = Data.TRIBE_ORDER[i]
	var d: Dictionary = Data.TRIBES[k]
	var techs := []
	for t in d["techs"]:
		techs.append(Data.TECHS[t]["name"])
	lbl_history.text = "%s\n%s\nBoşlanğiç texnologiya: %s · Boşlanğiç unit: %s" % [d["name"], d["history"], ", ".join(techs), Data.UNITS[d["start_unit"]]["name"]]
	lbl_history.add_theme_color_override("font_color", Color(0.92, 0.92, 0.86))

func _show_menu() -> void:
	menu.visible = true
	menu_panel.visible = true
	lobby_win.visible = false
	join_win.visible = false
	hud.visible = false
	game_on = false
	in_game = false
	btn_continue.disabled = not FileAccess.file_exists(SAVE_PATH)
	_start_demo()

func _start_demo() -> void:
	# menyu ortida jonli xarita
	if world:
		world.queue_free()
	var s := GameState.new()
	var keys: Array = Data.TRIBE_ORDER.duplicate()
	keys.shuffle()
	s.setup(4, keys.slice(0, 5), [false, false, false, false, false], randi() % 100000)
	for c in s.tiles:
		s.tribes[0]["explored"][c] = true
	world = WorldView.new()
	add_child(world)
	world.build(s, 0)
	state = null
	demo = true
	cam_pivot.position = Vector3.ZERO
	cam_dist = 17.0

# ------------------------------------------------------------------ HUD

func _build_hud(root: Control) -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	root.add_child(hud)
	# yuqori: markazdagi pill
	var topc := CenterContainer.new()
	topc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	topc.offset_top = 8
	topc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(topc)
	var top := PanelContainer.new()
	var ts := _style(TEAL, GOLD, 22, 2)
	ts.content_margin_left = 22
	ts.content_margin_right = 22
	ts.content_margin_top = 6
	ts.content_margin_bottom = 6
	top.add_theme_stylebox_override("panel", ts)
	topc.add_child(top)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	top.add_child(h)
	lbl_tribe = _label(h, "", 19, GOLD, 4)
	lbl_score = _label(h, "", 18, Color(1.0, 0.92, 0.55), 4)
	lbl_turn = _label(h, "", 18, Color.WHITE, 4)
	lbl_timer = _label(h, "", 18, Color.WHITE, 4)
	lbl_gold = _label(h, "", 18, Color(1.0, 0.82, 0.25), 4)
	# çap yuqori: menyu tugmasi
	var bm := HexButton.new("≡", "", 24, TEAL_L)
	bm.position = Vector2(12, 8)
	bm.tooltip_text = "Menyu"
	bm.pressed.connect(_back_to_menu)
	hud.add_child(bm)
	var bs := HexButton.new("♪", "", 20, TEAL_L)
	bs.position = Vector2(64, 14)
	bs.tooltip_text = "Ovoz / musiqa"
	bs.pressed.connect(_toggle_sound)
	hud.add_child(bs)
	# öng yuqori: qabilalar
	var tp := _panel(hud, Color(0.06, 0.24, 0.29, 0.85))
	tp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tp.offset_top = 64
	tp.offset_right = -10
	tp.offset_left = -220
	tp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tribes_box = VBoxContainer.new()
	tp.add_child(tribes_box)
	# pastki öng: hex tugmalar
	var bar := HBoxContainer.new()
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -30
	bar.offset_bottom = -8
	bar.add_theme_constant_override("separation", 6)
	bar.alignment = BoxContainer.ALIGNMENT_END
	hud.add_child(bar)
	btn_next = HexButton.new("»", "Keyingi unit", 34)
	btn_next.pressed.connect(_next_unit)
	btn_next.custom_minimum_size.x = 104
	bar.add_child(btn_next)
	btn_tribe = HexButton.new("♛", "Qabila", 34)
	btn_tribe.pressed.connect(_toggle_tribe)
	btn_tribe.custom_minimum_size.x = 104
	bar.add_child(btn_tribe)
	btn_tech = HexButton.new("⚗", "Texnologiya", 34)
	btn_tech.pressed.connect(_toggle_tech)
	btn_tech.custom_minimum_size.x = 104
	bar.add_child(btn_tech)
	btn_end = HexButton.new("✔", "Navbatni tugatiş", 40, GREEN)
	btn_end.glyph_size = 32
	btn_end.pressed.connect(_end_human_turn)
	btn_end.custom_minimum_size.x = 136
	bar.add_child(btn_end)
	# pastki çap: ma'lumot paneli
	panel_info = _panel(hud)
	panel_info.anchor_top = 1.0
	panel_info.anchor_bottom = 1.0
	panel_info.offset_left = 12
	panel_info.offset_bottom = -10
	panel_info.offset_top = -20
	panel_info.offset_right = 600
	panel_info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	panel_info.add_child(v)
	lbl_info_title = _label(v, "", 19, GOLD)
	lbl_info = _label(v, "", 15, Color(0.9, 0.95, 0.96))
	lbl_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_info.custom_minimum_size = Vector2(540, 0)
	box_actions = HFlowContainer.new()
	box_actions.add_theme_constant_override("h_separation", 8)
	box_actions.add_theme_constant_override("v_separation", 6)
	v.add_child(box_actions)
	# xabarlar (faqat muhim voqealar, qisqa)
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_box.offset_top = 70
	toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)
	var wc := CenterContainer.new()
	wc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	wc.offset_top = 64
	wc.offset_bottom = 100
	wc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(wc)
	waiting_label = _label(wc, "", 20, Color.WHITE, 6)
	var bc := CenterContainer.new()
	bc.set_anchors_preset(Control.PRESET_FULL_RECT)
	bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bc)
	banner = _label(bc, "", 46, GOLD, 10)
	banner.modulate.a = 0.0
	tech_win = _window()
	lvl_win = _window()
	over_win = _window()
	tribe_win = _window()

func _window() -> PanelContainer:
	var w := PanelContainer.new()
	w.add_theme_stylebox_override("panel", _style(Color(0.05, 0.21, 0.26, 0.97)))
	w.set_anchors_preset(Control.PRESET_CENTER)
	w.grow_horizontal = Control.GROW_DIRECTION_BOTH
	w.grow_vertical = Control.GROW_DIRECTION_BOTH
	w.visible = false
	hud.add_child(w)
	return w

func _clear(n: Node) -> void:
	for ch in n.get_children():
		n.remove_child(ch)
		ch.queue_free()

func _pop_in(c: Control) -> void:
	c.visible = true
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(0.85, 0.85)
	c.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.15)

func _toast(text: String) -> void:
	var p := _panel(toast_box, Color(0.05, 0.21, 0.26, 0.92))
	var l := _label(p, text, 17, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_interval(2.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

func _show_banner(text: String) -> void:
	banner.text = text
	banner.pivot_offset = banner.size / 2.0
	banner.scale = Vector2(0.7, 0.7)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(banner, "modulate:a", 1.0, 0.25)
	tw.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.8)
	tw.chain().tween_property(banner, "modulate:a", 0.0, 0.4)

# ------------------------------------------------------------------ öyin oqimi

func _back_to_menu() -> void:
	game_on = false
	in_game = false
	ai_running = false
	Net.leave()
	Net.stop_discovery()
	mode = "single"
	controllers.clear()
	state = null
	_show_menu()

func _my_name() -> String:
	var n := ed_name.text.strip_edges()
	return n if n != "" else "Öyinçi"

func _seed() -> int:
	if ed_seed.text.strip_edges().is_valid_int():
		return int(ed_seed.text.strip_edges())
	return randi() % 1000000

func _on_start() -> void:
	mode = "single"
	Net.leave()
	var mine: String = Data.TRIBE_ORDER[opt_tribe.selected]
	_start_new(int(sp_size.value), int(sp_tribes.value), [{"peer": 1, "key": mine, "name": _my_name()}], _seed())

## Yangi öyin (yolğiz yoki host). players[0] — host.
func _start_new(size: int, n: int, players: Array, seed_value: int) -> void:
	n = clampi(maxi(n, players.size()), 3, 8)
	size = maxi(size, n - 1)
	var used := []
	for pl in players:
		used.append(pl["key"])
	var others: Array = []
	for k in Data.TRIBE_ORDER:
		if not k in used:
			others.append(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 5
	for i in range(others.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = others[i]
		others[i] = others[j]
		others[j] = tmp
	var keys := []
	var humans := []
	for pl in players:
		keys.append(pl["key"])
		humans.append(true)
	while keys.size() < n:
		keys.append(others.pop_front())
		humans.append(false)
	var st := GameState.new()
	st.setup(size, keys, humans, seed_value)
	controllers = {}
	names = {}
	for i in players.size():
		controllers[i] = players[i]["peer"]
		names[i] = players[i]["name"]
	_enter_game(st, 0)
	var snap := st.to_bytes()
	for i in players.size():
		if players[i]["peer"] != 1:
			Net.start.rpc_id(players[i]["peer"], snap, i, names)
	Net.host_info["state"] = "game"
	_toast("Xarita kodi: %d · Omad, %s!" % [seed_value, Data.tribe_name(keys[0])])
	_begin_turn()

func _enter_game(st: GameState, my_tribe: int) -> void:
	demo = false
	cam_yaw = 0.0
	state = st
	human = my_tribe
	in_game = true
	game_on = true
	over_shown = false
	defeat_shown = false
	pending_events.clear()
	if mode != "client":
		state.toast.connect(_on_state_toast)
		state.levelup_request.connect(_on_levelup)
		state.game_over.connect(_on_game_over)
		state.changed.connect(_on_state_changed)
		state.anim.connect(_on_state_anim)
	if world:
		world.queue_free()
	world = WorldView.new()
	add_child(world)
	world.build(state, human)
	world.cinematic.connect(_on_cinematic)
	world.sfx.connect(play_sfx)
	menu.visible = false
	hud.visible = true
	for w in [over_win, tech_win, lvl_win, tribe_win]:
		w.visible = false
	var caps := state.tribe_cities(human)
	if not caps.is_empty():
		_focus_on(state.cities[caps[0]]["c"])
	cam_dist = 10.0
	_select(NONE)
	_update_hud()

func _my_turn() -> bool:
	return state != null and in_game and not state.finished and state.current == human \
		and state.tribes[human]["alive"] and not ai_running

func _wait_world() -> void:
	if world and world.busy:
		await world.idle

func _tribe_label(t: int) -> String:
	var nm := Data.tribe_name(state.tribes[t]["key"])
	if names.has(t):
		nm = "%s (%s)" % [names[t], nm]
	return nm

## ---------------- host: navbatlar

func _begin_turn() -> void:
	if state == null or state.finished or mode == "client":
		return
	_autosave()
	var t: int = state.current
	if controllers.has(t):
		time_left = TURN_SECONDS
		turn_is_human = true
		if controllers[t] == 1:
			waiting_label.text = ""
			_select(NONE)
			_show_banner("Navbat %d" % state.turn)
		else:
			waiting_label.text = "%s yurmoqda..." % _tribe_label(t)
		_update_hud()
		_plan_sync()
	else:
		_run_ai()

func _run_ai() -> void:
	ai_running = true
	turn_is_human = false
	_select(NONE)
	_update_hud()
	while state != null and not state.finished and not controllers.has(state.current):
		var t: int = state.current
		var s := state
		waiting_label.text = "%s yurmoqda..." % _tribe_label(t)
		_update_hud()
		_plan_sync()
		await get_tree().create_timer(0.2).timeout
		if state != s:
			return
		_auto_levelups()
		AI.play(state, t)
		await _wait_world()
		world.refresh()
		await get_tree().create_timer(0.15).timeout
		if state != s:
			return
		state.end_turn()
	ai_running = false
	if state != null:
		waiting_label.text = ""
		_begin_turn()

func _do_end_turn() -> void:
	if state == null or state.finished or ai_running:
		return
	ai_running = true
	await _wait_world()
	if state == null:
		return
	var t: int = state.current
	for cid in state.pending_levelups.duplicate():
		if state.cities[cid]["tribe"] == t:
			state.apply_levelup(cid, state.levelup_choices(cid)[0][0])
	if t == human:
		for w in [lvl_win, tech_win, tribe_win]:
			w.visible = false
	ai_running = false
	state.end_turn()
	world.refresh()
	_begin_turn()

func _end_human_turn() -> void:
	if not _my_turn():
		return
	_act({"a": "end_turn"})

func _auto_levelups() -> void:
	if state == null:
		return
	for cid in state.pending_levelups.duplicate():
		if not state.cities.has(cid):
			state.pending_levelups.erase(cid)
			continue
		if not controllers.has(state.cities[cid]["tribe"]):
			state.apply_levelup(cid, state.levelup_choices(cid)[0][0])

## ---------------- buyruqlar

func _act(a: Dictionary) -> void:
	if mode == "client":
		Net.act.rpc_id(1, a)
	else:
		_apply_action(1, a)

func _tribe_of(peer: int) -> int:
	for t in controllers:
		if controllers[t] == peer:
			return t
	return -1

func _apply_action(peer: int, a: Dictionary) -> void:
	var kind: String = a.get("a", "")
	if kind == "pick":
		_lobby_pick(peer, a)
		return
	if state == null or state.finished or not in_game:
		return
	var t := _tribe_of(peer)
	if t == -1:
		return
	if kind == "levelup":
		var cid: int = a["cid"]
		if state.cities.has(cid) and state.cities[cid]["tribe"] == t and cid in state.pending_levelups:
			state.apply_levelup(cid, a["choice"])
		return
	if state.current != t or ai_running:
		return
	var own := func(uid) -> bool: return state.units.has(uid) and state.units[uid]["tribe"] == t
	match kind:
		"move":
			if own.call(a["uid"]):
				state.move_unit(a["uid"], a["to"])
		"attack":
			if own.call(a["uid"]):
				state.attack(a["uid"], a["target"])
		"capture":
			if own.call(a["uid"]):
				state.capture(a["uid"])
		"tile":
			state.do_tile_action(t, a["c"], a["id"])
		"train":
			if state.cities.has(a["cid"]) and state.cities[a["cid"]]["tribe"] == t:
				state.train(a["cid"], a["type"])
		"city":
			if state.cities.has(a["cid"]) and state.cities[a["cid"]]["tribe"] == t:
				state.do_city_action(a["cid"], a["id"])
		"research":
			state.research(t, a["key"])
		"mastery":
			state.buy_mastery(t, a["key"])
		"end_turn":
			_do_end_turn()

## ---------------- host: holat özgarişi va sinxronlaş

func _on_state_anim(ev: Dictionary) -> void:
	if world:
		world.push_anim(ev)
	if mode == "host":
		pending_events.append(ev)
		_plan_sync()

func _on_state_toast(text: String) -> void:
	_toast(text)
	if mode == "host":
		pending_events.append({"t": "toast", "text": text})

func _on_state_changed() -> void:
	if world:
		world.refresh()
	_update_hud()
	_refresh_selection()
	if mode == "host":
		_plan_sync()
	if state != null and not state.tribes[human]["alive"] and not state.finished and not defeat_shown:
		_show_defeat()

func _plan_sync() -> void:
	if mode != "host" or sync_planned:
		return
	sync_planned = true
	call_deferred("_flush_sync")

func _flush_sync() -> void:
	sync_planned = false
	if mode != "host" or state == null or not in_game:
		return
	var meta := {"time_left": time_left, "human_turn": controllers.has(state.current) and not ai_running,
		"names": names, "ctrl": controllers.keys()}
	Net.send_sync(state.to_bytes(), pending_events.duplicate(), meta)
	pending_events.clear()

## ---------------- klient

func _on_start_received(snap: PackedByteArray, my_tribe: int, nm: Dictionary) -> void:
	if mode != "client":
		return
	var st := GameState.new()
	st.load_dict(GameState.dict_from_bytes(snap))
	names = nm
	lobby_win.visible = false
	_enter_game(st, my_tribe)
	_toast("Öyinga qöşildingiz: %s" % Data.tribe_name(st.tribes[my_tribe]["key"]))

func _on_sync_received(snap: PackedByteArray, events: Array, meta: Dictionary) -> void:
	if mode != "client" or not in_game or state == null:
		return
	var prev: int = state.current
	state.load_dict(GameState.dict_from_bytes(snap))
	names = meta.get("names", names)
	controlled = meta.get("ctrl", [])
	for ev in events:
		if ev.get("t", "") == "toast":
			_toast(ev["text"])
		else:
			world.push_anim(ev)
	world.refresh()
	time_left = meta.get("time_left", TURN_SECONDS)
	turn_is_human = meta.get("human_turn", false)
	if state.current != prev and state.current == human:
		_select(NONE)
		_show_banner("Navbat %d" % state.turn)
	waiting_label.text = "" if state.current == human else "%s yurmoqda..." % _tribe_label(state.current)
	_update_hud()
	_refresh_selection()
	if not lvl_win.visible:
		for cid in state.pending_levelups:
			if state.cities.has(cid) and state.cities[cid]["tribe"] == human:
				_on_levelup(cid)
				break
	if state.finished and not over_shown:
		_on_game_over(state.winner)
	elif not state.tribes[human]["alive"] and not defeat_shown:
		_show_defeat()

## ---------------- saqlaş

func _autosave() -> void:
	if mode == "client" or state == null or state.finished:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_var({"v": 1, "state": state.to_bytes(), "names": names, "multi": mode == "host"})
	f.close()

func _load_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = f.get_var()
	f.close()
	return d if typeof(d) == TYPE_DICTIONARY else {}

func _on_continue() -> void:
	var d := _load_save()
	if d.is_empty():
		_toast("Saqlangan öyin topilmadi")
		return
	var st := GameState.new()
	st.load_dict(GameState.dict_from_bytes(d["state"]))
	var saved_names: Dictionary = d.get("names", {})
	var human_slots := []
	for t in st.tribes:
		if t["human"] and t["alive"]:
			human_slots.append(t["i"])
	if human_slots.is_empty():
		_toast("Bu öyinda tirik öyinçi qolmagan")
		return
	if not d.get("multi", false) or human_slots.size() == 1:
		mode = "single"
		Net.leave()
		controllers = {human_slots[0]: 1}
		names = {human_slots[0]: _my_name()}
		_enter_game(st, human_slots[0])
		_toast("Öyin davom etmoqda · Navbat %d" % st.turn)
		_begin_turn()
		return
	# köp kişilik öyinni davom ettiriş: lobbi
	if Net.host_game(_my_name()) != OK:
		_toast("Tarmoq portini oçib bölmadi")
		return
	mode = "host"
	lobby_mode = "resume"
	resume_state = st
	resume_names = saved_names
	var my_slot: int = human_slots[0]
	for t in human_slots:
		if saved_names.get(t, "") == _my_name():
			my_slot = t
	lobby_players = [{"peer": 1, "name": _my_name(), "key": "", "slot": my_slot}]
	_open_lobby()

func _update_hud() -> void:
	if state == null:
		return
	var t: Dictionary = state.tribes[human]
	lbl_tribe.text = Data.tribe_name(t["key"])
	lbl_score.text = "★ %d" % state.score(human)
	lbl_turn.text = "Navbat %d" % state.turn
	lbl_gold.text = "● %d  +%d" % [t["gold"], state.income(human)]
	var mine := _my_turn()
	btn_end.disabled = not mine
	btn_next.disabled = not mine
	btn_end.highlight = mine and _idle_units().is_empty()
	if not turn_is_human or ai_running:
		lbl_timer.text = "⏱ —"
	_clear(tribes_box)
	_label(tribes_box, "Qabilalar", 16, GOLD)
	for tt in state.tribes:
		var col: Color = Data.TRIBES[tt["key"]]["color"]
		var known := false
		for cid in state.tribe_cities(tt["i"]):
			if state.tribes[human]["explored"].has(state.cities[cid]["c"]):
				known = true
		var txt := ""
		var cur := "▶ " if state.current == tt["i"] else "   "
		if not tt["alive"]:
			txt = "✕ %s" % Data.tribe_name(tt["key"])
		elif tt["i"] == human or known:
			txt = "%s%s · %d" % [cur, Data.tribe_name(tt["key"]), state.tribe_cities(tt["i"]).size()]
			if names.has(tt["i"]) and mode != "single":
				var ctrl: bool = controllers.has(tt["i"]) if mode == "host" else (tt["i"] in controlled)
				txt += "  %s%s" % [names[tt["i"]], "" if ctrl else " (AI)"]
		else:
			txt = "%s???" % cur
		_label(tribes_box, txt, 15, col.lightened(0.35) if tt["alive"] else Color(0.55, 0.55, 0.55), 4)
	if tech_win.visible:
		_fill_tech()

func _idle_units() -> Array:
	var out := []
	if state == null:
		return out
	for uid in state.tribe_units(human):
		var u: Dictionary = state.units[uid]
		if not u["moved"] and (not state.move_targets(uid).is_empty() or not state.attack_targets(uid).is_empty() or state.can_capture(uid)):
			out.append(uid)
		elif not u["attacked"] and not state.attack_targets(uid).is_empty():
			out.append(uid)
	return out

func _next_unit() -> void:
	if not _my_turn():
		return
	var idle := _idle_units()
	if idle.is_empty():
		_toast("Barça unitlar harakat qildi. Navbatni tugating.")
		return
	var i := idle.find(sel_unit)
	var uid: int = idle[(i + 1) % idle.size()]
	var c: Vector2i = state.units[uid]["c"]
	_select(c, true)
	_focus_on(c, true)

# ------------------------------------------------------------------ tanlov

func _click(c: Vector2i) -> void:
	if state == null or (world and world.busy):
		return
	if not state.tiles.has(c):
		_select(NONE)
		return
	if _my_turn() and sel_unit != -1 and state.units.has(sel_unit):
		var u: Dictionary = state.units[sel_unit]
		if u["tribe"] == human:
			var target := state.unit_at(c)
			if target != -1 and state.units[target]["tribe"] != human and state.attack_targets(sel_unit).has(target):
				var uid0 := sel_unit
				_act({"a": "attack", "uid": uid0, "target": target})
				if state.units.has(uid0):
					_select(state.units[uid0]["c"], true)
				else:
					_select(NONE)
				return
			if state.move_targets(sel_unit).has(c):
				var uid := sel_unit
				_act({"a": "move", "uid": uid, "to": c})
				sel_tile = c
				sel_unit = uid if state.units.has(uid) else -1
				_refresh_selection()
				return
	var uid2 := state.unit_at(c)
	var visible_unit: bool = uid2 != -1 and (state.units[uid2]["tribe"] == human or state.tribes[human]["explored"].has(c))
	if c == sel_tile and sel_unit != -1:
		sel_unit = -1
		_select(c, false)
		return
	_select(c, visible_unit)

func _select(c: Vector2i, prefer_unit := true) -> void:
	sel_tile = c
	sel_unit = -1
	sel_city = -1
	if state != null and state.tiles.has(c):
		var uid := state.unit_at(c)
		if prefer_unit and uid != -1:
			sel_unit = uid
		var cid := state.city_at(c)
		if cid != -1:
			sel_city = cid
	_refresh_selection()

func _refresh_selection() -> void:
	if state == null or world == null:
		return
	if sel_unit != -1 and not state.units.has(sel_unit):
		sel_unit = -1
	_clear(box_actions)
	var moves := {}
	var attacks := []
	if not state.tiles.has(sel_tile) or not state.tribes[human]["explored"].has(sel_tile):
		panel_info.visible = false
		world.show_highlights(NONE, moves, attacks)
		return
	panel_info.visible = true
	var tile: Dictionary = state.tiles[sel_tile]
	if sel_unit != -1:
		var u: Dictionary = state.units[sel_unit]
		var d: Dictionary = Data.UNITS[u["type"]]
		var owner_name := Data.tribe_name(state.tribes[u["tribe"]]["key"])
		lbl_info_title.text = "%s%s — %s%s" % [d["name"], " (qayiqda)" if u["boat"] else "", owner_name, "  ★ tajribali" if u["vet"] else ""]
		var status := ""
		if u["tribe"] == human and _my_turn():
			if u["moved"] and u["attacked"]:
				status = "Bu navbatda harakat qilib böldi."
			elif u["moved"]:
				status = "Yurdi, hali hujum qila oladi."
			else:
				status = "Tayyor."
		var desc: String = d.get("desc", "")
		if d.get("kind", "") == "guardian":
			desc = "Qöriqçi. " + desc
		lbl_info.text = "♥ %d/%d   ⚔ %.1f   ⛨ %.1f   ➜ %d   ◎ %d   Ğalabalar: %d%s\n%s" % [
			int(u["hp"]), int(state.max_hp(sel_unit)), state.unit_stat(sel_unit, "atk"), state.unit_stat(sel_unit, "def"),
			int(state.unit_stat(sel_unit, "move")), int(state.unit_stat(sel_unit, "range")), u["kills"],
			("\n" + desc) if desc != "" else "", status]
		if u["tribe"] == human and _my_turn():
			moves = state.move_targets(sel_unit)
			attacks = state.attack_targets(sel_unit)
			if state.can_capture(sel_unit):
				var txt := "Qişloqni egallaş" if tile["village"] else "Şaharni bosib oliş"
				_button(box_actions, "⚑ " + txt, _act.bind({"a": "capture", "uid": sel_unit}))
			if sel_city != -1:
				_button(box_actions, "Şaharni körsat", func(): _select(sel_tile, false))
			elif tile["res"] != "" or tile["owner"] != -1:
				_button(box_actions, "Katakni körsat", func(): _select(sel_tile, false))
	elif sel_city != -1:
		var city: Dictionary = state.cities[sel_city]
		var cname := Data.tribe_name(state.tribes[city["tribe"]]["key"])
		lbl_info_title.text = "%s%s — %s, %d-daraja" % ["★ " if city["capital"] else "", city["name"], cname, city["level"]]
		if city["tribe"] == human:
			lbl_info.text = "Aholi: %d/%d · Daromad: +%d oltin · Unitlar: %d/%d%s" % [
				city["pop"], state.pop_needed(sel_city), state.city_income(sel_city), state.units_of_city(sel_city),
				state.unit_cap(sel_city), " · Qörğon devori bor" if city["wall"] else ""]
			for o in state.train_options(sel_city):
				var ud: Dictionary = Data.UNITS[o["type"]]
				var b := _button(box_actions, "%s%s ● %d" % ["★ " if o["special"] else "", o["name"], o["cost"]], _train.bind(sel_city, o["type"]))
				b.disabled = not o["ok"] or not _my_turn()
				b.tooltip_text = "♥ %d  ⚔ %.1f  ⛨ %.1f  ➜ %d  ◎ %d%s" % [ud["hp"], ud["atk"], ud["def"], ud["move"], ud["range"],
					("\n" + ud.get("desc", "")) if ud.has("desc") else ""]
				if o["special"]:
					b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
			for ca in state.city_actions(sel_city):
				var cb := _button(box_actions, "%s ● %d" % [ca["name"], ca["cost"]], _act.bind({"a": "city", "cid": sel_city, "id": ca["id"]}))
				cb.disabled = not ca["ok"] or not _my_turn()
			if state.unit_at(city["c"]) != -1:
				_button(box_actions, "Unitni tanlaş", func(): _select(sel_tile, true))
		else:
			lbl_info.text = "Begona şahar. Bosib oliş uçun unit şahar ustida bir navbat turişi kerak."
	else:
		var tname: String = Data.TERRAIN[tile["t"]]
		var extra := ""
		if tile["res"] != "":
			extra += " · " + Data.RESOURCES[tile["res"]]
		if tile["imp"] != "":
			extra += " · " + Data.IMP_NAMES.get(tile["imp"], tile["imp"])
		if tile["road"]:
			extra += " · Yöl"
		if tile["village"]:
			extra += " · Qişloq"
		lbl_info_title.text = tname + extra
		var owner: int = tile["owner"]
		if owner != -1:
			lbl_info.text = "Hudud: %s (%s)" % [state.cities[owner]["name"], Data.tribe_name(state.tribes[state.cities[owner]["tribe"]]["key"])]
		else:
			lbl_info.text = "Hech kimga tegişli emas." if not tile["village"] else "Qişloq. Unit bilan kirib, keyingi navbatda egallang."
		for o in state.tile_actions(human, sel_tile):
			var label := "%s ● %d" % [o["name"], o["cost"]]
			if not o["tech_ok"]:
				label += " — kerak: " + Data.TECHS[o["tech"]]["name"]
			var b := _button(box_actions, label, _tile_action.bind(sel_tile, o["id"]))
			b.disabled = not o["ok"] or not _my_turn()
		if state.unit_at(sel_tile) != -1:
			_button(box_actions, "Unitni tanlaş", func(): _select(sel_tile, true))
	world.show_highlights(sel_tile, moves, attacks)

func _train(cid: int, type: String) -> void:
	play_sfx("coin")
	_act({"a": "train", "cid": cid, "type": type})

func _tile_action(c: Vector2i, action: String) -> void:
	_act({"a": "tile", "c": c, "id": action})

# ------------------------------------------------------------------ oynalar

func _win_header(w: PanelContainer, title: String) -> VBoxContainer:
	_clear(w)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	w.add_child(v)
	var hh := HBoxContainer.new()
	v.add_child(hh)
	var t := _label(hh, title, 24, GOLD, 5)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(hh, "✕", func(): w.visible = false)
	return v

func _toggle_tech() -> void:
	if tech_win.visible:
		tech_win.visible = false
		return
	_fill_tech()
	_pop_in(tech_win)

func _fill_tech() -> void:
	var v := _win_header(tech_win, "Texnologiya")
	_label(v, "● %d oltin · Har yöl ildizdan boşlanib ikki şoxga bölinadi. Bitta şoxni tugatsangiz — mahorat oçiladi." % state.tribes[human]["gold"], 14, Color(1.0, 0.85, 0.35))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	tech_grid = grid
	for p in Data.PATHS:
		grid.add_child(_tech_block(p))

func _tech_block(p: Dictionary) -> Control:
	var TB := preload("res://scripts/tech_block.gd")
	var blk: Control = TB.new()
	blk.custom_minimum_size = Vector2(470, 168)
	var title := _label(blk, p["name"], 17, GOLD, 4)
	title.position = Vector2(4, 0)
	var pos := {p["root"]: Vector2(70, 92), p["a"][0]: Vector2(170, 48), p["a"][1]: Vector2(270, 48),
		p["b"][0]: Vector2(170, 132), p["b"][1]: Vector2(270, 132), "_m": Vector2(385, 92)}
	var sz := 25.0
	var lnk := []
	var pairs := [[p["root"], p["a"][0]], [p["a"][0], p["a"][1]], [p["root"], p["b"][0]], [p["b"][0], p["b"][1]], [p["a"][1], "_m"], [p["b"][1], "_m"]]
	for pr in pairs:
		var on: bool = state.has_tech(human, pr[0]) and (pr[1] == "_m" or state.has_tech(human, pr[1]))
		lnk.append([pos[pr[0]], pos[pr[1]], on])
	blk.links = lnk
	for key in [p["root"], p["a"][0], p["a"][1], p["b"][0], p["b"][1]]:
		var td: Dictionary = Data.TECHS[key]
		var hb := HexButton.new(_tech_glyph(key), td["name"], sz)
		hb.caption_size = 12
		hb.glyph_size = 20
		hb.size = Vector2(96, sz * 2.0 + 20)
		hb.position = pos[key] - Vector2(48, sz + 2)
		var unl: Array = Data.units_of_tech(key)
		var tip: String = td["desc"]
		if not unl.is_empty():
			tip += "\nOçadi: " + ", ".join(unl.map(func(u): return Data.UNITS[u]["name"]))
		hb.tooltip_text = tip
		if state.has_tech(human, key):
			hb.fill = Color(0.12, 0.55, 0.55)
			hb.sub = "✓"
		else:
			var can := _my_turn() and state.can_research(human, key)
			var pre := Data.tech_prereq(key)
			var avail := pre == "" or state.has_tech(human, pre)
			hb.sub = "● %d" % state.tech_cost(human, key)
			hb.disabled = not can
			hb.highlight = can
			hb.fill = Color(0.70, 0.22, 0.16) if can else (TEAL_L if avail else Color(0.2, 0.26, 0.28))
			hb.pressed.connect(_research.bind(key))
		blk.add_child(hb)
	var mb := HexButton.new("✦", "Mahorat", sz, Color(0.30, 0.25, 0.55))
	mb.caption_size = 12
	mb.glyph_size = 20
	mb.size = Vector2(96, sz * 2.0 + 20)
	mb.position = pos["_m"] - Vector2(48, sz + 2)
	mb.tooltip_text = "Mahorat: " + p["mastery"]
	if state.has_mastery(human, p["key"]):
		mb.sub = "✓"
		mb.fill = Color(0.45, 0.35, 0.75)
	else:
		var canm := _my_turn() and state.can_mastery(human, p["key"])
		mb.sub = "● %d" % Data.MASTERY_COST
		mb.disabled = not canm
		mb.highlight = canm
		mb.pressed.connect(_mastery.bind(p["key"]))
	blk.add_child(mb)
	return blk

func _tech_glyph(key: String) -> String:
	return {"otcilik": "♞", "yol": "═", "karvon": "⛟", "zirh": "♜", "chavandoz": "»",
		"baliq": "≈", "kemasozlik": "⛵", "admiral": "⚓", "dengiztop": "✹", "baliqferma": "❀",
		"meva": "●", "dehqon": "❦", "tegirmon": "✣", "ormon": "♣", "duradgor": "⚒",
		"kamon": "➶", "mexanika": "⚙", "porox": "✸", "qalqon": "⛨", "qorgon": "▦",
		"chorva": "♉", "pishloq": "◒", "yaylov": "❧", "nayza": "↟", "harbiy": "✚",
		"tog": "▲", "kon": "◆", "temir": "⚔", "tosh": "■", "rasadxona": "☉"}.get(key, "?")

func _research(key: String) -> void:
	if _my_turn() and state.can_research(human, key):
		_act({"a": "research", "key": key})
		play_sfx("research")
		_toast("Yangi texnologiya: %s" % Data.TECHS[key]["name"])
		if mode != "client":
			_fill_tech()

func _mastery(key: String) -> void:
	if _my_turn() and state.can_mastery(human, key):
		_act({"a": "mastery", "key": key})
		_toast("Mahorat oçildi!")
		if mode != "client":
			_fill_tech()

func _toggle_tribe() -> void:
	if tribe_win.visible:
		tribe_win.visible = false
		return
	var t: Dictionary = state.tribes[human]
	var d: Dictionary = Data.TRIBES[t["key"]]
	var v := _win_header(tribe_win, d["name"])
	var l := _label(v, d["history"], 16, Color(0.93, 0.93, 0.88))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520, 0)
	_label(v, "Şaharlar: %d · Unitlar: %d · Texnologiyalar: %d · Oçko: %d" % [
		state.tribe_cities(human).size(), state.tribe_units(human).size(), t["techs"].size(), state.score(human)], 15, Color(1.0, 0.9, 0.55))
	_pop_in(tribe_win)

func _on_levelup(cid: int) -> void:
	if state == null or not state.cities.has(cid) or state.cities[cid]["tribe"] != human:
		return
	var v := _win_header(lvl_win, "%s %d-darajaga çiqdi!" % [state.cities[cid]["name"], state.cities[cid]["level"]])
	_label(v, "Bonusni tanlang:", 16)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	for ch in state.levelup_choices(cid):
		var b := _button(h, ch[1], _choose_level.bind(cid, ch[0]))
		b.custom_minimum_size = Vector2(220, 56)
	_pop_in(lvl_win)

func _choose_level(cid: int, choice: String) -> void:
	_act({"a": "levelup", "cid": cid, "choice": choice})
	lvl_win.visible = false
	if mode != "client":
		for c2 in state.pending_levelups:
			if state.cities[c2]["tribe"] == human:
				_on_levelup(c2)
				break

func _show_defeat() -> void:
	defeat_shown = true
	var v := _win_header(over_win, "Qabilangiz yöq böldi")
	_label(v, "Siz mağlub böldingiz, lekin öyinni tomoşa qiliş mumkin.", 17)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	_button(h, "Tomoşa qiliş", func(): over_win.visible = false)
	_button(h, "Boş menyu", _back_to_menu)
	_pop_in(over_win)

func _on_game_over(winner: int) -> void:
	over_shown = true
	if mode == "host":
		_plan_sync()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	var won := winner == human
	var v := _win_header(over_win, "Ğalaba!" if won else "Mağlubiyat...")
	if won:
		_label(v, "Siz sönggi omon qolgan qabilasiz!", 20, Color.WHITE)
	elif winner >= 0:
		_label(v, "Ğolib: %s" % Data.tribe_name(state.tribes[winner]["key"]), 18)
	_label(v, "Navbatlar: %d · Oçko: %d" % [state.turn, state.score(human)], 16)
	_button(v, "Boş menyu", _back_to_menu)
	_pop_in(over_win)

# ------------------------------------------------------------------ lobbi va ulaniş

func _build_lobby_windows(center: Control) -> void:
	lobby_win = PanelContainer.new()
	lobby_win.add_theme_stylebox_override("panel", _style())
	lobby_win.custom_minimum_size = Vector2(620, 0)
	lobby_win.visible = false
	center.add_child(lobby_win)
	join_win = PanelContainer.new()
	join_win.add_theme_stylebox_override("panel", _style())
	join_win.custom_minimum_size = Vector2(560, 0)
	join_win.visible = false
	center.add_child(join_win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	join_win.add_child(v)
	_label(v, "Öyinga qöşiliş", 26, GOLD, 5)
	_label(v, "Bir xil Wi-Fi tarmoğidagi oçiq öyinlar:", 15, Color(0.85, 0.92, 0.94))
	join_list = VBoxContainer.new()
	join_list.custom_minimum_size = Vector2(0, 120)
	v.add_child(join_list)
	var h := HBoxContainer.new()
	v.add_child(h)
	_label(h, "Yoki manzil (IP):")
	ed_ip = LineEdit.new()
	ed_ip.placeholder_text = "192.168.1.5"
	ed_ip.custom_minimum_size = Vector2(200, 0)
	h.add_child(ed_ip)
	_button(h, "Ulaniş", func(): _join(ed_ip.text.strip_edges()))
	lbl_join_status = _label(v, "", 15, Color(1.0, 0.75, 0.5))
	_button(v, "← Orqaga", _back_to_menu)
	Net.games_changed.connect(_refresh_join_list)
	Net.joined_ok.connect(_on_joined)
	Net.join_failed.connect(func(r): lbl_join_status.text = r)
	Net.server_lost.connect(_on_server_lost)
	Net.lobby_received.connect(_on_lobby_received)
	Net.start_received.connect(_on_start_received)
	Net.sync_received.connect(_on_sync_received)
	Net.peer_joined.connect(_on_peer_joined)
	Net.peer_left.connect(_on_peer_left)
	Net.action_received.connect(_apply_action)

## Host: yangi öyin uçun lobbi oçiş
func _on_host() -> void:
	if Net.host_game(_my_name()) != OK:
		_toast("Tarmoq portini oçib bölmadi (port %d band bölişi mumkin)" % Net.PORT)
		return
	mode = "host"
	lobby_mode = "new"
	lobby_players = [{"peer": 1, "name": _my_name(), "key": Data.TRIBE_ORDER[opt_tribe.selected], "slot": -1}]
	_open_lobby()

func _open_lobby() -> void:
	menu_panel.visible = false
	join_win.visible = false
	lobby_win.visible = true
	_send_lobby()

func _lobby_snapshot() -> Dictionary:
	var slots := []
	var st: GameState = resume_state if lobby_mode == "resume" else state
	if lobby_mode != "new" and st != null:
		for t in st.tribes:
			if t["human"] and t["alive"]:
				var taken := ""
				if lobby_mode == "ingame" and controllers.has(t["i"]):
					taken = names.get(t["i"], "?")
				for pl in lobby_players:
					if pl["slot"] == t["i"]:
						taken = pl["name"]
				var saved: String = resume_names.get(t["i"], names.get(t["i"], ""))
				slots.append({"slot": t["i"], "key": t["key"], "saved": saved, "taken": taken})
	return {"mode": lobby_mode, "players": lobby_players, "slots": slots,
		"size": int(sp_size.value), "count": int(sp_tribes.value), "ips": Net.local_ips()}

func _send_lobby() -> void:
	if mode != "host":
		return
	var d := _lobby_snapshot()
	if lobby_mode != "ingame":
		Net.send_lobby(d)
		lobby_data = d
		_render_lobby()

func _on_peer_joined(id: int) -> void:
	var nm: String = Net.peer_names.get(id, "?")
	if in_game:
		# öyin ketmoqda: böş öyinçi örinlarini taklif qiliş
		lobby_mode = "ingame"
		lobby_players = lobby_players.filter(func(p): return p["peer"] != id)
		lobby_players.append({"peer": id, "name": nm, "key": "", "slot": -1})
		var d := _lobby_snapshot()
		var free := []
		for sl in d["slots"]:
			if sl["taken"] == "":
				free.append(sl)
		d["slots"] = free
		Net.lobby.rpc_id(id, d)
		_toast("%s ulandi — qabila tanlamoqda" % nm)
		return
	var key := ""
	if lobby_mode == "new":
		var used := []
		for pl in lobby_players:
			used.append(pl["key"])
		for k in Data.TRIBE_ORDER:
			if not k in used:
				key = k
				break
	var slot := -1
	if lobby_mode == "resume":
		for t in resume_state.tribes:
			if t["human"] and t["alive"] and resume_names.get(t["i"], "") == nm and not _slot_taken(t["i"]):
				slot = t["i"]
	lobby_players.append({"peer": id, "name": nm, "key": key, "slot": slot})
	_send_lobby()

func _slot_taken(slot: int) -> bool:
	for pl in lobby_players:
		if pl["slot"] == slot:
			return true
	return in_game and controllers.has(slot)

func _on_peer_left(id: int) -> void:
	var nm := "Öyinçi"
	for pl in lobby_players:
		if pl["peer"] == id:
			nm = pl["name"]
	lobby_players = lobby_players.filter(func(p): return p["peer"] != id)
	if in_game:
		var t := _tribe_of(id)
		if t != -1:
			controllers.erase(t)
			_toast("%s uzildi — uning qabilasini vaqtinça AI boşqaradi" % nm)
			pending_events.append({"t": "toast", "text": "%s uzildi — qabilasini AI boşqaradi" % nm})
			_update_hud()
			if state.current == t and not ai_running:
				_begin_turn()
			_plan_sync()
	else:
		_send_lobby()

func _lobby_pick(peer: int, a: Dictionary) -> void:
	if mode != "host":
		return
	var me := {}
	for pl in lobby_players:
		if pl["peer"] == peer:
			me = pl
	if me.is_empty():
		return
	if a.has("key"):
		for pl in lobby_players:
			if pl["peer"] != peer and pl["key"] == a["key"]:
				return
		me["key"] = a["key"]
	if a.has("slot"):
		var sl: int = a["slot"]
		for pl in lobby_players:
			if pl["peer"] != peer and pl["slot"] == sl:
				return
		if in_game:
			if controllers.has(sl) or not state.tribes[sl]["alive"]:
				return
			controllers[sl] = peer
			names[sl] = me["name"]
			lobby_players = lobby_players.filter(func(p): return p["peer"] != peer)
			Net.start.rpc_id(peer, state.to_bytes(), sl, names)
			_toast("%s öyinga qaytdi: %s" % [me["name"], Data.tribe_name(state.tribes[sl]["key"])])
			pending_events.append({"t": "toast", "text": "%s öyinga qöşildi" % me["name"]})
			_update_hud()
			_plan_sync()
			return
		me["slot"] = sl
	_send_lobby()

func _host_start() -> void:
	if mode != "host":
		return
	Net.host_info["state"] = "game"
	if lobby_mode == "new":
		var players := []
		for pl in lobby_players:
			if pl["key"] != "":
				players.append({"peer": pl["peer"], "key": pl["key"], "name": pl["name"]})
		lobby_win.visible = false
		lobby_players.clear()
		_start_new(int(sp_size.value), int(sp_tribes.value), players, _seed())
		return
	# davom ettiriş
	controllers = {}
	names = resume_names.duplicate()
	var my_slot := -1
	for pl in lobby_players:
		if pl["slot"] >= 0:
			controllers[pl["slot"]] = pl["peer"]
			names[pl["slot"]] = pl["name"]
			if pl["peer"] == 1:
				my_slot = pl["slot"]
	if my_slot == -1:
		_toast("Avval öz qabilangizni tanlang")
		return
	lobby_win.visible = false
	var st := resume_state
	resume_state = null
	_enter_game(st, my_slot)
	var snap := st.to_bytes()
	for pl in lobby_players:
		if pl["slot"] >= 0 and pl["peer"] != 1:
			Net.start.rpc_id(pl["peer"], snap, pl["slot"], names)
	lobby_players.clear()
	lobby_mode = "ingame"
	_toast("Öyin davom etmoqda · Navbat %d" % st.turn)
	_begin_turn()

func _on_lobby_received(d: Dictionary) -> void:
	if mode != "client":
		return
	lobby_data = d
	lobby_mode = d.get("mode", "new")
	_render_lobby()

func _render_lobby() -> void:
	lobby_win.visible = true
	menu_panel.visible = false
	join_win.visible = false
	_clear(lobby_win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	lobby_win.add_child(v)
	var d := lobby_data
	var title: String = {"new": "Lobbi — yangi öyin", "resume": "Lobbi — öyinni davom ettiriş", "ingame": "Öyin ketmoqda — qabilangizni tanlang"}.get(d.get("mode", "new"), "Lobbi")
	_label(v, title, 24, GOLD, 5)
	if mode == "host":
		var ips: Array = d.get("ips", [])
		_label(v, "Sizning manzilingiz: %s" % (", ".join(ips) if not ips.is_empty() else "topilmadi"), 15, Color(0.8, 0.95, 1.0))
		if d.get("mode", "new") == "new":
			_label(v, "Xarita: %d · Qabilalar: %d (böş örinlarni AI egallaydi)" % [d["size"], maxi(d["count"], d["players"].size())], 15, Color(0.85, 0.9, 0.9))
	var my_id := Net.my_id()
	var list := VBoxContainer.new()
	v.add_child(list)
	if d.get("mode", "new") == "new":
		var used := {}
		for pl in d["players"]:
			used[pl["key"]] = pl["peer"]
		for pl in d["players"]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			list.add_child(row)
			var nm := _label(row, ("★ " if pl["peer"] == 1 else "• ") + pl["name"], 18, Color.WHITE)
			nm.custom_minimum_size = Vector2(200, 0)
			if pl["peer"] == my_id:
				var ob := OptionButton.new()
				var idx := 0
				for k in Data.TRIBE_ORDER:
					if used.has(k) and used[k] != my_id:
						continue
					ob.add_item(Data.tribe_name(k))
					ob.set_item_metadata(ob.item_count - 1, k)
					if k == pl["key"]:
						idx = ob.item_count - 1
				ob.select(idx)
				ob.item_selected.connect(func(i): _act({"a": "pick", "key": ob.get_item_metadata(i)}))
				row.add_child(ob)
			else:
				var key: String = pl["key"]
				var col: Color = Data.TRIBES[key]["color"] if key != "" else Color.GRAY
				_label(row, Data.tribe_name(key) if key != "" else "—", 18, col.lightened(0.3), 4)
	else:
		var my_slot := -1
		for pl in d.get("players", []):
			if pl["peer"] == my_id:
				my_slot = pl["slot"]
		var ob2 := OptionButton.new()
		ob2.add_item("— tanlang —")
		ob2.set_item_metadata(0, -1)
		for sl in d.get("slots", []):
			var row2 := HBoxContainer.new()
			row2.add_theme_constant_override("separation", 12)
			list.add_child(row2)
			var col2: Color = Data.TRIBES[sl["key"]]["color"]
			var l1 := _label(row2, Data.tribe_name(sl["key"]), 18, col2.lightened(0.3), 4)
			l1.custom_minimum_size = Vector2(140, 0)
			var who: String = sl["taken"] if sl["taken"] != "" else "böş (AI)"
			_label(row2, "avval: %s · hozir: %s" % [sl["saved"] if sl["saved"] != "" else "—", who], 15, Color(0.85, 0.9, 0.9))
			if sl["taken"] == "" or sl["slot"] == my_slot:
				ob2.add_item(Data.tribe_name(sl["key"]))
				ob2.set_item_metadata(ob2.item_count - 1, sl["slot"])
				if sl["slot"] == my_slot:
					ob2.select(ob2.item_count - 1)
		var hh := HBoxContainer.new()
		v.add_child(hh)
		_label(hh, "Mening qabilam:")
		ob2.item_selected.connect(func(i):
			var sv = ob2.get_item_metadata(i)
			if sv >= 0:
				_act({"a": "pick", "slot": sv}))
		hh.add_child(ob2)
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 12)
	v.add_child(row3)
	if mode == "host":
		var bs := _button(row3, "▶ Boşlaş", _host_start)
		bs.custom_minimum_size = Vector2(180, 44)
	else:
		_label(row3, "Host öyinni boşlaşini kutilmoqda...", 15, Color(0.85, 0.92, 0.94))
	var bb := _button(row3, "Çiqiş", _back_to_menu)
	bb.custom_minimum_size = Vector2(110, 44)

## Klient: qöşiliş oynasi
func _on_join_open() -> void:
	mode = "client"
	Net.leave()
	Net.start_discovery()
	menu_panel.visible = false
	lobby_win.visible = false
	join_win.visible = true
	lbl_join_status.text = ""
	_refresh_join_list()

func _refresh_join_list() -> void:
	if join_list == null:
		return
	_clear(join_list)
	if Net.found.is_empty():
		_label(join_list, "Qidirilmoqda... (host \"Öyin oçiş\"ni bosgan bölişi kerak)", 15, Color(0.75, 0.85, 0.88))
		return
	for ip in Net.found:
		var g: Dictionary = Net.found[ip]
		var st_txt := "lobbi" if g.get("state", "") == "lobby" else "öyin ketmoqda"
		var b := _button(join_list, "%s · %d kişi · %s · %s" % [g.get("name", "?"), int(g.get("players", 1)), st_txt, ip], _join.bind(ip))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT

func _join(ip: String) -> void:
	if ip == "":
		lbl_join_status.text = "Manzilni kiriting"
		return
	mode = "client"
	lbl_join_status.text = "Ulanmoqda: %s ..." % ip
	if Net.join_game(ip, _my_name()) != OK:
		lbl_join_status.text = "Ulanib bölmadi"
		return
	Net.stop_discovery()

func _on_joined() -> void:
	lbl_join_status.text = "Ulandi!"
	lobby_data = {"mode": "new", "players": [], "slots": []}
	_render_lobby()

func _on_server_lost() -> void:
	var was := in_game
	_back_to_menu()
	_toast("Host bilan aloqa uzildi" if was else "Aloqa uzildi")

# ------------------------------------------------------------------ ovoz va kamera

const SFX := {
	"clash": ["sword_clash.1", "sword_clash.2", "sword_clash.3", "sword_clash.4", "sword_clash.5", "sword_clash.6", "sword_clash.7", "sword_clash.8", "sword_clash.9", "sword_clash.10"],
	"swing": ["sword.1", "sword.2", "sword.3", "sword.4", "sword.5", "sword.6", "sword.7", "sword.8", "sword.9", "sword.10"],
	"step": ["footstep00", "footstep01", "footstep02", "footstep03"],
	"arrow": ["drawKnife1", "drawKnife2", "knifeSlice"],
	"cannon": ["metalPot1"],
	"fire": ["knifeSlice"],
	"die": ["dropLeather"],
	"capture": ["handleCoins2", "creak1"],
	"levelup": ["handleCoins2"],
	"build": ["chop"],
	"spawn": ["cloth1"],
	"coin": ["handleCoins"],
	"research": ["bookFlip1", "bookFlip2"],
}
const SFX_VOL := {"step": -16.0, "cannon": -4.0, "arrow": -8.0, "spawn": -10.0, "research": -6.0}
const SFX_PITCH := {"cannon": 0.45, "fire": 0.6, "die": 0.8}
var sfx_players := []
var sfx_cache := {}
var music: AudioStreamPlayer
var sound_on := true
var cine_busy := false

func _setup_audio() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)
	music = AudioStreamPlayer.new()
	var st: AudioStreamMP3 = load("res://assets/music/desert_loop.mp3")
	if st:
		st.loop = true
		music.stream = st
	music.volume_db = -13.0
	add_child(music)
	music.play()

func play_sfx(name: String) -> void:
	if not sound_on or not SFX.has(name):
		return
	var list: Array = SFX[name]
	var file: String = list[randi() % list.size()]
	if not sfx_cache.has(file):
		sfx_cache[file] = load("res://assets/sfx/%s.ogg" % file)
	var p: AudioStreamPlayer = null
	for pl in sfx_players:
		if not pl.playing:
			p = pl
			break
	if p == null:
		p = sfx_players[0]
	p.stream = sfx_cache[file]
	p.volume_db = SFX_VOL.get(name, -5.0)
	p.pitch_scale = SFX_PITCH.get(name, 1.0) * randf_range(0.92, 1.08)
	p.play()
	if name == "capture" and list.size() > 1:
		pass

func _toggle_sound() -> void:
	sound_on = not sound_on
	music.stream_paused = not sound_on
	_toast("Ovoz yoqildi" if sound_on else "Ovoz öçirildi")

## Muhim lahzada kamera yaqinlaşadi va vaqt biroz sekinlaşadi
func _on_cinematic(pos: Vector3, dur: float) -> void:
	if cine_busy or not in_game:
		return
	cine_busy = true
	var old_pos := cam_pivot.position
	var old_dist := cam_dist
	if cam_tween and cam_tween.is_valid():
		cam_tween.kill()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(cam_pivot, "position", Vector3(pos.x, 0, pos.z), 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "cam_dist", clampf(old_dist * 0.6, 4.5, 7.0), 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	Engine.time_scale = 0.55
	await get_tree().create_timer(dur * 0.55, true, false, true).timeout
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.35, true, false, true).timeout
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(cam_pivot, "position", old_pos, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw2.tween_property(self, "cam_dist", old_dist, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw2.finished
	cine_busy = false
