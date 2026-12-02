extends Control
## Bitta texnologiya yöli: ildiz -> ikki şox -> mahorat (çiziqlar bilan)

var links := []   # [[Vector2, Vector2, bool]]  (boşlanğiç, oxir, oçilganmi)

func _draw() -> void:
	for l in links:
		var col := Color(0.98, 0.8, 0.36, 0.95) if l[2] else Color(0.55, 0.62, 0.65, 0.6)
		draw_line(l[0], l[1], Color(0, 0, 0, 0.35), 7.0, true)
		draw_line(l[0], l[1], col, 4.0, true)
