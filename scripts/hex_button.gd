class_name HexButton
extends Control
## Olti burçak şaklidagi tugma (belgi + yozuv).

signal pressed

var glyph := ""
var caption := ""
var sub := ""
var fill := Color(0.08, 0.36, 0.42)
var border := Color(0.95, 0.80, 0.40)
var disabled := false:
	set(v):
		disabled = v
		queue_redraw()
var highlight := false:
	set(v):
		highlight = v
		queue_redraw()
var hovered := false
var hex_size := 34.0
var font: Font
var glyph_size := 26
var caption_size := 13

func _init(g := "", cap := "", sz := 34.0, col := Color(0.08, 0.36, 0.42)) -> void:
	glyph = g
	caption = cap
	hex_size = sz
	fill = col
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(sz * 2.2, sz * 2.0 + (18 if cap != "" else 0))
	tooltip_text = cap

func _ready() -> void:
	font = get_theme_default_font()
	mouse_entered.connect(func(): hovered = true; queue_redraw())
	mouse_exited.connect(func(): hovered = false; queue_redraw())

func _hex_points(center: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := deg_to_rad(60.0 * i - 90.0)
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts

func _draw() -> void:
	var center := Vector2(size.x / 2.0, hex_size + 2.0)
	var f := fill
	if disabled:
		f = Color(0.25, 0.30, 0.32)
	elif hovered:
		f = fill.lightened(0.15)
	var shadow := _hex_points(center + Vector2(0, 4), hex_size)
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	draw_colored_polygon(_hex_points(center, hex_size), border if not disabled else Color(0.45, 0.45, 0.45))
	draw_colored_polygon(_hex_points(center, hex_size - 3.5), f)
	var inner := _hex_points(center, hex_size - 9)
	inner.append(inner[0])
	draw_polyline(inner, Color(1, 1, 1, 0.12), 1.5)
	if highlight and not disabled:
		var ring := _hex_points(center, hex_size + 4)
		ring.append(ring[0])
		draw_polyline(ring, Color(1.0, 0.95, 0.5, 0.9), 3.0)
	var tc := Color.WHITE if not disabled else Color(0.7, 0.7, 0.7)
	if glyph != "":
		var gs := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size)
		var gc := center - Vector2(0, hex_size * 0.18 if sub != "" else 0.0)
		draw_string_outline(font, gc + Vector2(-gs.x / 2.0, gs.y * 0.32), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size, 4, Color(0, 0, 0, 0.5))
		draw_string(font, gc + Vector2(-gs.x / 2.0, gs.y * 0.32), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size, tc)
	if sub != "":
		var ss := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		var pos := center + Vector2(-ss.x / 2.0 - 6, hex_size * 0.55)
		draw_rect(Rect2(pos + Vector2(0, -12), Vector2(ss.x + 12, 17)), Color(0.75, 0.2, 0.15) if not disabled else Color(0.35, 0.35, 0.35))
		draw_string(font, pos + Vector2(6, 1), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	if caption != "":
		var cs := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size)
		var cp := Vector2(size.x / 2.0 - cs.x / 2.0, hex_size * 2.0 + 16)
		draw_string_outline(font, cp, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, 4, Color(0, 0, 0, 0.8))
		draw_string(font, cp, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, tc)

func _gui_input(ev: InputEvent) -> void:
	if disabled:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		pressed.emit()
		accept_event()
