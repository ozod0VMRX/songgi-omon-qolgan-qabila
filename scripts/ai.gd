class_name AI
extends RefCounted
## Oddiy sun'iy intellekt: resurs yiğadi, texnologiya oladi, unit sotib oladi,
## qişloq va şaharlarni bosib oladi, duşmanga hujum qiladi.

const TECH_PREF := ["meva", "chorva", "baliq", "otcilik", "kamon", "dehqon", "tog", "kon", "nayza",
	"pishloq", "ormon", "temir", "qalqon", "yol", "zirh", "mexanika", "kemasozlik", "yaylov", "karvon",
	"tegirmon", "harbiy", "dengiztop", "porox", "qorgon", "duradgor", "tosh", "chavandoz", "baliqferma", "admiral", "rasadxona"]

static func play(s: GameState, tribe: int) -> void:
	if s.finished:
		return
	var rng := s.rng
	# 1. Hujum va bosib oliş (birinçi)
	_units_act(s, tribe)
	if s.finished:
		return
	# 2. Resurslar (arzon aholi)
	for cid in s.tribe_cities(tribe):
		for c in Hex.area(s.cities[cid]["c"], 1):
			if not s.tiles.has(c):
				continue
			for o in s.tile_actions(tribe, c):
				if o["ok"] and o["id"] != "road" and s.tribes[tribe]["gold"] - o["cost"] >= 2:
					s.do_tile_action(tribe, c, o["id"])
	# 3. Texnologiya
	if s.tribes[tribe]["gold"] >= 10 or rng.randf() < 0.3:
		for key in TECH_PREF:
			if s.can_research(tribe, key) and s.tribes[tribe]["gold"] - s.tech_cost(tribe, key) >= 1:
				s.research(tribe, key)
				break
	for p in Data.PATHS:
		if s.can_mastery(tribe, p["key"]) and s.tribes[tribe]["gold"] >= Data.MASTERY_COST + 6:
			s.buy_mastery(tribe, p["key"])
	# 4. Unit sotib oliş
	var cids := s.tribe_cities(tribe)
	cids.shuffle()
	for cid in cids:
		var opts := s.train_options(cid)
		var best := ""
		var best_cost := -1
		for o in opts:
			if o["ok"] and o["cost"] > best_cost and (o["cost"] <= 5 or s.tribes[tribe]["gold"] > 14):
				best = o["type"]
				best_cost = o["cost"]
		if best != "" and (rng.randf() < 0.75 or s.tribe_units(tribe).size() < 3):
			s.train(cid, best)
	# 5. Yangi unitlar ham harakat qilmaydi (ular keyingi navbatda yuradi)

static func _units_act(s: GameState, tribe: int) -> void:
	var uids := s.tribe_units(tribe)
	for uid in uids:
		if not s.units.has(uid) or s.finished:
			continue
		# bosib oliş
		if s.can_capture(uid):
			s.capture(uid)
			continue
		# şahar yoki qişloq ustida turgan bölsa, keyingi navbat bosib oliş uçun qoladi
		var here: Vector2i = s.units[uid]["c"]
		var tile: Dictionary = s.tiles[here]
		if tile["village"] or (tile["city"] != -1 and s.cities[tile["city"]]["tribe"] != tribe):
			_try_attack(s, uid)
			continue
		if _try_attack(s, uid):
			continue
		if not s.units.has(uid):
			continue
		# poytaxt himoyasi
		if tile["city"] != -1 and s.cities[tile["city"]]["tribe"] == tribe and _enemy_near(s, here, tribe, 2) and s.units[uid]["hp"] > 4:
			continue
		var target := _pick_target(s, uid)
		if target != Vector2i(9999, 9999):
			_move_toward(s, uid, target)
		if s.units.has(uid):
			_try_attack(s, uid)

static func _try_attack(s: GameState, uid: int) -> bool:
	if not s.units.has(uid):
		return false
	var targets := s.attack_targets(uid)
	if targets.is_empty():
		return false
	var best: int = targets[0]
	var best_hp := 999.0
	for t in targets:
		if s.units[t]["hp"] < best_hp:
			best_hp = s.units[t]["hp"]
			best = t
	# zaif unit kuçli duşmanga hujum qilmaydi
	if s.units[uid]["hp"] < 4 and best_hp > 6:
		return false
	return s.attack(uid, best)

static func _enemy_near(s: GameState, c: Vector2i, tribe: int, r: int) -> bool:
	for uid in s.units:
		if s.units[uid]["tribe"] != tribe and Hex.dist(s.units[uid]["c"], c) <= r:
			return true
	return false

static func _pick_target(s: GameState, uid: int) -> Vector2i:
	var u: Dictionary = s.units[uid]
	var tribe: int = u["tribe"]
	var best := Vector2i(9999, 9999)
	var best_score := 99999.0
	for c in s.tiles:
		var t: Dictionary = s.tiles[c]
		var val := 0.0
		if t["village"]:
			val = 1.0
		elif t["city"] != -1 and s.cities[t["city"]]["tribe"] != tribe:
			val = 1.6
		else:
			continue
		var occ := s.unit_at(c)
		if occ != -1 and occ != uid and s.units[occ]["tribe"] == tribe:
			continue
		var d := float(Hex.dist(c, u["c"])) / val
		if d < best_score:
			best_score = d
			best = c
	for oid in s.units:
		var o: Dictionary = s.units[oid]
		if o["tribe"] == tribe:
			continue
		var d2 := float(Hex.dist(o["c"], u["c"])) * 1.2
		if d2 < best_score and d2 <= 6:
			best_score = d2
			best = o["c"]
	return best

static func _move_toward(s: GameState, uid: int, target: Vector2i) -> void:
	var moves := s.move_targets(uid)
	if moves.is_empty():
		return
	var cur: Vector2i = s.units[uid]["c"]
	var best := cur
	var best_d := Hex.dist(cur, target) * 10
	for c in moves:
		var d := Hex.dist(c, target) * 10
		if s.tiles[c]["t"] in ["shallow", "ocean"]:
			d += 5
		if s.tiles[c]["t"] == "mountain":
			d -= 1
		if d < best_d:
			best_d = d
			best = c
	if best != cur:
		s.move_unit(uid, best)
