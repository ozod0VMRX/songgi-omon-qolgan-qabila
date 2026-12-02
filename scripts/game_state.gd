class_name GameState
extends RefCounted
## Ŏyinning butun holati va qoidalari. Ekranga bog'liq emas:
## keyinçalik multiplayerda host şu klassni işlatadi.

signal changed
signal message(text: String)
signal levelup_request(city_id: int)
signal game_over(winner: int)
signal anim(ev: Dictionary)
signal toast(text: String)

var radius := 6
var map_seed := 0
var tiles := {}      # Vector2i -> Dictionary
var units := {}      # int -> Dictionary
var cities := {}     # int -> Dictionary
var tribes := []     # Array of Dictionary
var next_id := 1
var turn := 1
var current := 0
var finished := false
var winner := -2
var pending_levelups := []   # city id lar (odam tanlaşi kerak)
var rng := RandomNumberGenerator.new()
var _parents := {}

# ---------------------------------------------------------------- saqlaş / yuboriş

func to_dict() -> Dictionary:
	return {"radius": radius, "map_seed": map_seed, "tiles": tiles, "units": units, "cities": cities,
		"tribes": tribes, "next_id": next_id, "turn": turn, "current": current, "finished": finished,
		"winner": winner, "pending": pending_levelups, "rng": rng.state}

func load_dict(d: Dictionary) -> void:
	radius = d["radius"]
	map_seed = d["map_seed"]
	tiles = d["tiles"]
	units = d["units"]
	cities = d["cities"]
	tribes = d["tribes"]
	next_id = d["next_id"]
	turn = d["turn"]
	current = d["current"]
	finished = d["finished"]
	winner = d["winner"]
	pending_levelups = d["pending"]
	rng.state = d["rng"]

func to_bytes() -> PackedByteArray:
	var raw := var_to_bytes(to_dict())
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, raw.size())
	out.append_array(packed)
	return out

static func dict_from_bytes(b: PackedByteArray) -> Dictionary:
	var size := b.decode_u32(0)
	var raw := b.slice(4).decompress(size, FileAccess.COMPRESSION_ZSTD)
	return bytes_to_var(raw)

# ---------------------------------------------------------------- setup

func setup(size: int, tribe_keys: Array, humans: Array, seed_value: int) -> void:
	radius = size + 4
	map_seed = seed_value
	rng.seed = seed_value
	tribes.clear()
	for i in tribe_keys.size():
		var key: String = tribe_keys[i]
		var techs := {}
		for t in Data.TRIBES[key]["techs"]:
			techs[t] = true
		tribes.append({
			"i": i, "key": key, "human": humans[i], "alive": true, "gold": 5,
			"techs": techs, "masteries": {}, "explored": {}, "city_names": 0, "score": 0,
		})
	_generate_map()
	for t in tribes:
		_update_vision(t["i"])
	current = 0
	turn = 1
	_start_turn(current, true)

func _generate_map() -> void:
	tiles.clear()
	var noise := FastNoiseLite.new()
	noise.seed = map_seed
	noise.frequency = 0.09
	noise.fractal_octaves = 4
	var noise2 := FastNoiseLite.new()
	noise2.seed = map_seed + 77
	noise2.frequency = 0.15
	var coords := Hex.area(Vector2i.ZERO, radius)
	var heights := {}
	for c in coords:
		var w := Hex.to_world(c)
		var h := noise.get_noise_2d(w.x, w.z)
		var edge := float(Hex.dist(c, Vector2i.ZERO)) / float(radius)
		h -= pow(edge, 3.0) * 0.9
		heights[c] = h
	# quruqlik ulushi ~62%
	var sorted: Array = heights.values()
	sorted.sort()
	var sea_level: float = sorted[int(sorted.size() * 0.38)]
	var land := []
	for c in coords:
		if heights[c] > sea_level:
			land.append(heights[c])
	land.sort()
	var mountain_level: float = land[int(land.size() * 0.86)] if land.size() > 0 else 1.0
	for c in coords:
		var h: float = heights[c]
		var t := "field"
		if h <= sea_level:
			t = "ocean"
		elif h >= mountain_level:
			t = "mountain"
		elif noise2.get_noise_2d(c.x * 3.0, c.y * 3.0) > 0.12:
			t = "forest"
		tiles[c] = {"c": c, "t": t, "res": "", "imp": "", "road": false, "city": -1, "village": false, "owner": -1}
	for c in coords:
		if tiles[c]["t"] == "ocean":
			for n in Hex.neighbors(c):
				if tiles.has(n) and _is_land(n):
					tiles[c]["t"] = "shallow"
					break
	# resurslar
	for c in coords:
		var tile: Dictionary = tiles[c]
		var roll := rng.randf()
		match tile["t"]:
			"field":
				if roll < 0.16: tile["res"] = "fruit"
				elif roll < 0.27: tile["res"] = "crop"
				elif roll < 0.35: tile["res"] = "cow"
			"forest":
				if roll < 0.28: tile["res"] = "animal"
			"mountain":
				if roll < 0.30: tile["res"] = "ore"
			"shallow":
				if roll < 0.30: tile["res"] = "fish"
	_place_capitals()
	_place_villages()

func _is_land(c: Vector2i) -> bool:
	return tiles.has(c) and tiles[c]["t"] in ["field", "forest", "mountain"]

func _place_capitals() -> void:
	var cands := []
	for c in tiles:
		if tiles[c]["t"] in ["field", "forest"] and Hex.dist(c, Vector2i.ZERO) <= radius - 2:
			var land_n := 0
			for n in Hex.neighbors(c):
				if _is_land(n):
					land_n += 1
			if land_n >= 4:
				cands.append(c)
	if cands.is_empty():
		for c in tiles:
			if _is_land(c):
				cands.append(c)
	cands.sort()
	var chosen := []
	chosen.append(cands[rng.randi() % cands.size()])
	while chosen.size() < tribes.size():
		var best: Vector2i = cands[0]
		var best_d := -1
		for c in cands:
			var md := 999
			for o in chosen:
				md = mini(md, Hex.dist(c, o))
			md = md * 100 + rng.randi() % 50
			if md > best_d:
				best_d = md
				best = c
		chosen.append(best)
	for i in tribes.size():
		var c: Vector2i = chosen[i]
		tiles[c]["t"] = "field"
		tiles[c]["res"] = ""
		var cid := _make_city(i, c, true)
		# qabila kuçli resursi poytaxt yonida
		var bonus: String = Data.TRIBES[tribes[i]["key"]]["bonus_res"]
		var placed := 0
		var ring := Hex.neighbors(c)
		ring.shuffle()
		for n in ring:
			if placed >= 2 or not tiles.has(n):
				continue
			var tt: String = tiles[n]["t"]
			if bonus == "fish" and tt == "shallow" or bonus == "ore" and tt == "mountain" or bonus == "animal" and tt == "forest" or bonus in ["fruit", "cow", "crop"] and tt == "field":
				tiles[n]["res"] = bonus
				placed += 1
		# kamida bitta meva/ov yaqin
		var easy := 0
		for n in Hex.neighbors(c):
			if tiles.has(n) and tiles[n]["res"] != "":
				easy += 1
		if easy < 2:
			for n in ring:
				if tiles.has(n) and tiles[n]["t"] == "field" and tiles[n]["res"] == "":
					tiles[n]["res"] = "fruit"
					break
		var start_type: String = Data.TRIBES[tribes[i]["key"]]["start_unit"]
		_make_unit(i, start_type, c, cid)
		cities[cid]["level"] = 1

func _place_villages() -> void:
	var want := int(tiles.size() / 14.0)
	var cands := []
	for c in tiles:
		if tiles[c]["t"] in ["field", "forest"] and tiles[c]["city"] == -1:
			cands.append(c)
	cands.sort()
	# deterministik aralaştiriş
	for i in range(cands.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = cands[i]
		cands[i] = cands[j]
		cands[j] = tmp
	var placed := 0
	for c in cands:
		if placed >= want:
			break
		var ok := true
		for oc in tiles:
			var ot: Dictionary = tiles[oc]
			if (ot["village"] or ot["city"] != -1) and Hex.dist(c, oc) < 3:
				ok = false
				break
		if ok:
			tiles[c]["village"] = true
			tiles[c]["res"] = ""
			placed += 1

func _make_city(tribe: int, c: Vector2i, capital: bool) -> int:
	var cid := next_id
	next_id += 1
	var t: Dictionary = tribes[tribe]
	var names: Array = Data.TRIBES[t["key"]]["cities"]
	var nm: String = names[t["city_names"] % names.size()]
	if t["city_names"] >= names.size():
		nm += " " + str(t["city_names"] / names.size() + 1)
	t["city_names"] += 1
	cities[cid] = {"id": cid, "name": nm, "tribe": tribe, "c": c, "level": 1, "pop": 0,
		"capital": capital, "wall": false, "sight": 0, "extra_gold": 0}
	tiles[c]["city"] = cid
	tiles[c]["village"] = false
	tiles[c]["road"] = true
	for n in Hex.area(c, 1):
		if tiles.has(n) and tiles[n]["owner"] == -1:
			tiles[n]["owner"] = cid
	tiles[c]["owner"] = cid
	return cid

func _make_unit(tribe: int, type: String, c: Vector2i, home: int) -> int:
	var uid := next_id
	next_id += 1
	units[uid] = {"id": uid, "type": type, "tribe": tribe, "c": c, "hp": float(Data.UNITS[type]["hp"]),
		"moved": true, "attacked": true, "rested": false, "kills": 0, "vet": false, "boat": false, "home": home}
	return uid

# ---------------------------------------------------------------- queries

func has_tech(tribe: int, key: String) -> bool:
	return tribes[tribe]["techs"].has(key)

func has_mastery(tribe: int, key: String) -> bool:
	return tribes[tribe]["masteries"].has(key)

func unit_at(c: Vector2i) -> int:
	for uid in units:
		if units[uid]["c"] == c:
			return uid
	return -1

func city_at(c: Vector2i) -> int:
	if tiles.has(c):
		return tiles[c]["city"]
	return -1

func tribe_cities(tribe: int) -> Array:
	var out := []
	for cid in cities:
		if cities[cid]["tribe"] == tribe:
			out.append(cid)
	return out

func tribe_units(tribe: int) -> Array:
	var out := []
	for uid in units:
		if units[uid]["tribe"] == tribe:
			out.append(uid)
	return out

func city_income(cid: int) -> int:
	var city: Dictionary = cities[cid]
	var g: int = city["level"] + 1 + city["extra_gold"]
	if city["capital"]:
		g += 1
	if has_tech(city["tribe"], "karvon"):
		g += 1
	return g

func income(tribe: int) -> int:
	var g := 0
	for cid in tribe_cities(tribe):
		g += city_income(cid)
	return g

func pop_needed(cid: int) -> int:
	return cities[cid]["level"] + 1

func unit_cap(cid: int) -> int:
	return cities[cid]["level"] + 1

func units_of_city(cid: int) -> int:
	var n := 0
	for uid in units:
		if units[uid]["home"] == cid:
			n += 1
	return n

func tech_cost(tribe: int, key: String) -> int:
	var n := tribe_cities(tribe).size()
	var tier := Data.tech_tier(key)
	return [4, 6, 8][tier] + (tier + 1) * n

func can_research(tribe: int, key: String) -> bool:
	if has_tech(tribe, key):
		return false
	var pre := Data.tech_prereq(key)
	if pre != "" and not has_tech(tribe, pre):
		return false
	return tribes[tribe]["gold"] >= tech_cost(tribe, key)

## Mahorat: ildiz + bitta şox töliq tugagan bölişi kerak
func mastery_ready(tribe: int, path_key: String) -> bool:
	for p in Data.PATHS:
		if p["key"] == path_key:
			if not has_tech(tribe, p["root"]):
				return false
			for br in ["a", "b"]:
				var all := true
				for s in p[br]:
					if not has_tech(tribe, s):
						all = false
				if all:
					return true
	return false

func can_mastery(tribe: int, path_key: String) -> bool:
	if has_mastery(tribe, path_key):
		return false
	return mastery_ready(tribe, path_key) and tribes[tribe]["gold"] >= Data.MASTERY_COST

func udata(uid: int) -> Dictionary:
	return Data.UNITS[units[uid]["type"]]

func kind_of(uid: int) -> String:
	return udata(uid).get("kind", "land")

func unit_stat(uid: int, stat: String) -> float:
	var u: Dictionary = units[uid]
	var base: Dictionary = Data.UNITS[u["type"]]
	var tribe: int = u["tribe"]
	if u["boat"]:
		var v: float = Data.BOAT[stat] if Data.BOAT.has(stat) else float(base[stat])
		if stat == "atk" and has_mastery(tribe, "suv"):
			v += 1.0
		return v
	var val := float(base[stat])
	if stat == "move" and has_mastery(tribe, "shamol") and base.get("kind", "land") != "guardian":
		val += 1.0
	if stat == "atk":
		if u["vet"]:
			val += 0.5
		if u["type"] == "top" and has_tech(tribe, "porox"):
			val += 1.0
		if base.get("kind", "") == "naval" and has_mastery(tribe, "suv"):
			val += 1.0
	return val

func max_hp(uid: int) -> float:
	var u: Dictionary = units[uid]
	return float(Data.UNITS[u["type"]]["hp"]) + (5.0 if u["vet"] else 0.0)

func sight(uid: int) -> int:
	var u: Dictionary = units[uid]
	var d := udata(uid)
	var s := 2
	if tiles[u["c"]]["t"] == "mountain" or d.get("fly", false):
		s += 1
	if u["type"] in ["kamonci", "top", "mergan"] and has_mastery(u["tribe"], "tuproq"):
		s += 1
	if u["type"] in ["berkutci", "burgut"]:
		s += 1
	return s

func city_sight(cid: int) -> int:
	var s: int = 3 + cities[cid]["sight"]
	if has_tech(cities[cid]["tribe"], "rasadxona"):
		s += 3
	return s

func visible_set(tribe: int) -> Dictionary:
	var vis := {}
	for uid in tribe_units(tribe):
		for c in Hex.area(units[uid]["c"], sight(uid)):
			vis[c] = true
	for cid in tribe_cities(tribe):
		for c in Hex.area(cities[cid]["c"], city_sight(cid)):
			vis[c] = true
	return vis

func _update_vision(tribe: int) -> void:
	var ex: Dictionary = tribes[tribe]["explored"]
	for c in visible_set(tribe):
		if tiles.has(c):
			ex[c] = true

func is_enemy_adjacent(c: Vector2i, tribe: int) -> bool:
	for n in Hex.neighbors(c):
		var o := unit_at(n)
		if o != -1 and units[o]["tribe"] != tribe:
			return true
	return false

## Unit qayerga bora oladi: {Vector2i: true}
func move_targets(uid: int) -> Dictionary:
	var u: Dictionary = units[uid]
	var out := {}
	if u["moved"] or u["tribe"] != current:
		return out
	var tribe: int = u["tribe"]
	var start: Vector2i = u["c"]
	var mp := unit_stat(uid, "move")
	var best := {start: mp}
	_parents = {}
	var frontier := [start]
	var flyer: bool = udata(uid).get("fly", false)
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_front()
		var left: float = best[c]
		if c != start and not flyer and is_enemy_adjacent(c, tribe):
			continue
		for n in Hex.neighbors(c):
			if not tiles.has(n) or unit_at(n) != -1:
				continue
			var cost := _step_cost(uid, tribe, c, n)
			if cost < 0:
				continue
			if cost > left + 0.001:
				continue
			var remain := left - cost
			if _stops_movement(uid, tribe, c, n):
				remain = 0.0
			if not best.has(n) or best[n] < remain:
				best[n] = remain
				_parents[n] = c
				out[n] = true
				if remain > 0.001:
					frontier.append(n)
	out.erase(start)
	return out

func path_to(uid: int, to: Vector2i) -> Array:
	var targets := move_targets(uid)
	if not targets.has(to):
		return []
	var path := [to]
	var c := to
	var guard := 0
	while _parents.has(c) and guard < 64:
		c = _parents[c]
		path.push_front(c)
		guard += 1
		if c == units[uid]["c"]:
			break
	return path

func _step_cost(uid: int, tribe: int, from: Vector2i, to: Vector2i) -> float:
	var u: Dictionary = units[uid]
	var d := udata(uid)
	var t: String = tiles[to]["t"]
	var water: bool = t in ["shallow", "ocean"]
	if d.get("fly", false):
		return 1.0
	if d.get("kind", "land") == "naval":
		if not water:
			return -1.0
		if t == "ocean" and not has_tech(tribe, "kemasozlik"):
			return -1.0
		return 1.0
	if water:
		if t == "ocean" and not has_tech(tribe, "kemasozlik"):
			return -1.0
		if not u["boat"]:
			# suvga faqat portdan yoki öz şahridan, baliqçilik bilan
			if not has_tech(tribe, "baliq"):
				return -1.0
			if tiles[to]["imp"] != "port" and tiles[from]["city"] == -1:
				return -1.0
		return 1.0
	if t == "mountain" and not has_tech(tribe, "tog") and not d.get("mountain", false) and not d.get("forest", false):
		return -1.0
	if _road_like(from) and _road_like(to):
		return 0.5
	return 1.0

func _road_like(c: Vector2i) -> bool:
	return tiles[c]["road"] or tiles[c]["city"] != -1

func _stops_movement(uid: int, tribe: int, from: Vector2i, to: Vector2i) -> bool:
	var u: Dictionary = units[uid]
	var d := udata(uid)
	if d.get("fly", false) or d.get("kind", "land") == "naval":
		return false
	var t: String = tiles[to]["t"]
	var water: bool = t in ["shallow", "ocean"]
	if water != u["boat"]:
		return true   # suvga tuşiş yoki qirğoqqa çiqiş
	if d.get("forest", false):
		return false
	if t == "mountain" and d.get("mountain", false):
		return false
	if (t == "forest" or t == "mountain") and not (_road_like(from) and _road_like(to)):
		return true
	return false

func attack_targets(uid: int) -> Array:
	var u: Dictionary = units[uid]
	var out := []
	if u["attacked"] or u["tribe"] != current:
		return out
	var rng_ := int(unit_stat(uid, "range"))
	var vis: Dictionary = tribes[u["tribe"]]["explored"]
	for oid in units:
		var o: Dictionary = units[oid]
		if o["tribe"] != u["tribe"] and Hex.dist(o["c"], u["c"]) <= rng_ and vis.has(o["c"]):
			out.append(oid)
	return out

func can_capture(uid: int) -> bool:
	var u: Dictionary = units[uid]
	if u["moved"] or u["attacked"] or u["tribe"] != current or u["boat"] or kind_of(uid) == "naval":
		return false
	var tile: Dictionary = tiles[u["c"]]
	if tile["village"]:
		return true
	if tile["city"] != -1 and cities[tile["city"]]["tribe"] != u["tribe"]:
		return true
	return false

## Katakdagi yiğiş/quriş imkoniyatlari: [{id, name, cost, ok, tech_ok, tech}]
func tile_actions(tribe: int, c: Vector2i) -> Array:
	var out := []
	var tile: Dictionary = tiles[c]
	var owner: int = tile["owner"]
	if owner == -1 or cities[owner]["tribe"] != tribe:
		return out
	if tile["res"] != "" and Data.HARVEST.has(tile["res"]):
		var h: Dictionary = Data.HARVEST[tile["res"]]
		var ok := has_tech(tribe, h["tech"])
		out.append({"id": "res", "name": h["name"], "cost": h["cost"], "tech_ok": ok,
			"ok": ok and tribes[tribe]["gold"] >= h["cost"], "tech": h["tech"]})
	if tile["imp"] == "" and tile["res"] == "" and tile["city"] == -1 and not tile["village"]:
		for b in Data.BUILD:
			if b == "road":
				continue
			var bd: Dictionary = Data.BUILD[b]
			if bd["terrain"] != tile["t"]:
				continue
			if bd.has("near") and _adjacent_imp(c, bd["near"]) == 0:
				continue
			if b == "port" and not _next_to_land(c):
				continue
			var ok2 := has_tech(tribe, bd["tech"])
			if not ok2 and bd.has("near"):
				continue
			out.append({"id": b, "name": bd["name"], "cost": bd["cost"], "tech_ok": ok2,
				"ok": ok2 and tribes[tribe]["gold"] >= bd["cost"], "tech": bd["tech"]})
	if not tile["road"] and tile["city"] == -1 and _is_land(c) and has_tech(tribe, "yol"):
		var rd: Dictionary = Data.BUILD["road"]
		out.append({"id": "road", "name": rd["name"], "cost": rd["cost"], "tech_ok": true,
			"ok": tribes[tribe]["gold"] >= rd["cost"], "tech": "yol"})
	return out

func _next_to_land(c: Vector2i) -> bool:
	for n in Hex.neighbors(c):
		if _is_land(n):
			return true
	return false

func _adjacent_imp(c: Vector2i, imp: String) -> int:
	var n := 0
	for nb in Hex.neighbors(c):
		if tiles.has(nb) and tiles[nb]["imp"] == imp:
			n += 1
	return n

## Şahar hududidagi böş port (kemalar şu yerda paydo böladi)
func city_port(cid: int) -> Vector2i:
	for c in Hex.area(cities[cid]["c"], 1):
		if tiles.has(c) and tiles[c]["imp"] == "port" and tiles[c]["owner"] == cid:
			if unit_at(c) == -1:
				return c
	return Vector2i(9999, 9999)

func city_has_port(cid: int) -> bool:
	for c in Hex.area(cities[cid]["c"], 1):
		if tiles.has(c) and tiles[c]["imp"] == "port" and tiles[c]["owner"] == cid:
			return true
	return false

func train_options(cid: int) -> Array:
	var city: Dictionary = cities[cid]
	var tribe: int = city["tribe"]
	var out := []
	var keys: Array = Data.UNIT_ORDER.duplicate()
	var special: String = Data.SPECIAL.get(tribes[tribe]["key"], "")
	if special != "":
		keys.insert(1, special)
	var cap_ok := units_of_city(cid) < unit_cap(cid)
	for key in keys:
		var d: Dictionary = Data.UNITS[key]
		if not d.get("buyable", true):
			continue
		var tech: String = d.get("tech", "")
		if tech != "" and not has_tech(tribe, tech):
			continue
		var naval: bool = d.get("kind", "land") == "naval"
		if naval and not city_has_port(cid):
			continue
		var spot_free := (city_port(cid) != Vector2i(9999, 9999)) if naval else (unit_at(city["c"]) == -1)
		var ok: bool = tribes[tribe]["gold"] >= d["cost"] and spot_free and cap_ok
		out.append({"type": key, "name": d["name"], "cost": d["cost"], "ok": ok and tribe == current, "special": key == special})
	return out

func city_actions(cid: int) -> Array:
	var city: Dictionary = cities[cid]
	var tribe: int = city["tribe"]
	var out := []
	if has_tech(tribe, "qorgon") and not city["wall"]:
		out.append({"id": "wall", "name": "Qörğon devori", "cost": 5, "ok": tribes[tribe]["gold"] >= 5 and tribe == current})
	return out

func do_city_action(cid: int, action: String) -> bool:
	for o in city_actions(cid):
		if o["id"] == action and o["ok"]:
			var city: Dictionary = cities[cid]
			tribes[city["tribe"]]["gold"] -= o["cost"]
			if action == "wall":
				city["wall"] = true
			anim.emit({"t": "build", "c": city["c"], "tribe": city["tribe"], "kind": action})
			changed.emit()
			return true
	return false

# ---------------------------------------------------------------- actions

func move_unit(uid: int, to: Vector2i) -> bool:
	if not units.has(uid) or not move_targets(uid).has(to):
		return false
	var u: Dictionary = units[uid]
	var path := path_to(uid, to)
	u["c"] = to
	u["moved"] = true
	u["rested"] = false
	var water: bool = tiles[to]["t"] in ["shallow", "ocean"]
	var was_boat: bool = u["boat"]
	if kind_of(uid) == "land" and not udata(uid).get("fly", false):
		u["boat"] = water
	anim.emit({"t": "move", "uid": uid, "path": path, "tribe": u["tribe"], "boat_change": was_boat != u["boat"]})
	_update_vision(u["tribe"])
	changed.emit()
	return true

func _strength(uid: int, vs: int, attacking: bool) -> float:
	var s := unit_stat(uid, "atk" if attacking else "def")
	if not attacking:
		s *= _def_bonus(uid, vs)
	# nayzaçi otliqlarga qarşi ikki barobar
	if udata(uid).get("anti_horse", false) and Data.UNITS[units[vs]["type"]].get("mounted", false):
		s *= 2.0
	return s

func attack(uid: int, target: int) -> bool:
	if not units.has(uid) or not units.has(target) or not attack_targets(uid).has(target):
		return false
	var a: Dictionary = units[uid]
	var d: Dictionary = units[target]
	var was_moved: bool = a["moved"]
	var atk := _strength(uid, target, true)
	var def := _strength(target, uid, false)
	var af: float = atk * (a["hp"] / max_hp(uid))
	var df: float = def * (d["hp"] / max_hp(target))
	var total: float = af + df
	var dmg := roundf(af / total * atk * 4.5)
	d["hp"] -= dmg
	a["moved"] = true
	a["attacked"] = true
	a["rested"] = false
	var ad := udata(uid)
	# hujumdan keyin yuriş (Mamluk, Çavandozlik)
	if not was_moved and (ad.get("dash", false) or (ad.get("mounted", false) and has_tech(a["tribe"], "chavandoz"))):
		a["moved"] = false
	var an: String = ad["name"]
	var dn: String = Data.UNITS[d["type"]]["name"]
	var ev := {"t": "attack", "uid": uid, "target": target, "from": a["c"], "to": d["c"], "tribe": a["tribe"],
		"ranged": Hex.dist(a["c"], d["c"]) > 1, "type": a["type"], "def_type": d["type"], "dmg": int(dmg), "ret": 0,
		"killed": false, "died": false, "advance": false, "def_hp": maxf(0.0, d["hp"]),
		"def_ranged": int(unit_stat(target, "range")) > 1, "splash": []}
	# olov purkaş: yonidagi duşmanlarga ham
	if ad.get("splash", false):
		for n in Hex.neighbors(d["c"]):
			var o := unit_at(n)
			if o != -1 and o != uid and units[o]["tribe"] != a["tribe"]:
				var sd := roundf(dmg * 0.5)
				units[o]["hp"] -= sd
				var dead: bool = units[o]["hp"] <= 0
				ev["splash"].append({"uid": o, "dmg": int(sd), "killed": dead})
				if dead:
					units.erase(o)
					a["kills"] += 1
	if d["hp"] <= 0:
		ev["killed"] = true
		var dc: Vector2i = d["c"]
		units.erase(target)
		a["kills"] += 1
		message.emit("%s (%s) %sni yöq qildi." % [an, Data.tribe_name(tribes[a["tribe"]]["key"]), dn])
		# yaqin jang: ğolib katakka kiradi
		if int(unit_stat(uid, "range")) == 1 and not a["boat"] and kind_of(uid) != "naval" and _can_enter_after_kill(uid, dc):
			a["c"] = dc
			ev["advance"] = true
	else:
		var ret := 0.0
		if Hex.dist(a["c"], d["c"]) <= int(unit_stat(target, "range")):
			var ret_def := _strength(target, uid, false)
			ret = roundf(df / total * ret_def * 4.5)
			a["hp"] -= ret
		ev["ret"] = int(ret)
		if a["hp"] <= 0:
			units.erase(uid)
			ev["died"] = true
	if units.has(uid) and a["kills"] >= 3 and not a["vet"]:
		a["vet"] = true
		a["hp"] += 5.0
		if tribes[a["tribe"]]["human"]:
			toast.emit("%s tajribali bölib qoldi!" % an)
	anim.emit(ev)
	_update_vision(current)
	changed.emit()
	return true

func _can_enter_after_kill(uid: int, c: Vector2i) -> bool:
	var u: Dictionary = units[uid]
	var t: String = tiles[c]["t"]
	if udata(uid).get("fly", false):
		return true
	if t == "mountain" and not has_tech(u["tribe"], "tog") and not udata(uid).get("mountain", false):
		return false
	return t in ["field", "forest", "mountain"]

func _def_bonus(uid: int, attacker := -1) -> float:
	var u: Dictionary = units[uid]
	var tile: Dictionary = tiles[u["c"]]
	var b := 1.0
	var breaker: bool = attacker != -1 and units.has(attacker) and units[attacker]["type"] == "mamont"
	if tile["city"] != -1 and cities[tile["city"]]["tribe"] == u["tribe"]:
		b = 4.0 if cities[tile["city"]]["wall"] and not breaker else 1.5
	elif tile["t"] == "mountain":
		b = 1.5
	elif tile["t"] == "forest":
		b = 1.25
	if u["type"] in ["askar", "nefrit"] and has_mastery(u["tribe"], "yashil"):
		b *= 1.2
	if Data.UNITS[u["type"]].get("mounted", false) and has_mastery(u["tribe"], "olov"):
		b *= 1.5
	return b

func capture(uid: int) -> bool:
	if not units.has(uid) or not can_capture(uid):
		return false
	var u: Dictionary = units[uid]
	var tribe: int = u["tribe"]
	var c: Vector2i = u["c"]
	var tile: Dictionary = tiles[c]
	if tile["village"]:
		var cid := _make_city(tribe, c, false)
		message.emit("%s yangi şahar qurdi: %s." % [Data.tribe_name(tribes[tribe]["key"]), cities[cid]["name"]])
		if tribes[tribe]["human"]:
			toast.emit("Yangi şahar: %s!" % cities[cid]["name"])
	else:
		var cid: int = tile["city"]
		var old: int = cities[cid]["tribe"]
		cities[cid]["tribe"] = tribe
		cities[cid]["capital"] = false
		message.emit("%s %s şahrini bosib oldi!" % [Data.tribe_name(tribes[tribe]["key"]), cities[cid]["name"]])
		toast.emit("%s %s şahrini bosib oldi!" % [Data.tribe_name(tribes[tribe]["key"]), cities[cid]["name"]])
		for uu in units.values():
			if uu["home"] == cid:
				uu["home"] = -1
		_check_elimination(old)
	u["moved"] = true
	u["attacked"] = true
	u["home"] = tiles[c]["city"]
	anim.emit({"t": "capture", "c": c, "tribe": tribe})
	_update_vision(tribe)
	changed.emit()
	return true

func _check_elimination(tribe: int) -> void:
	if not tribes[tribe]["alive"]:
		return
	if tribe_cities(tribe).is_empty():
		tribes[tribe]["alive"] = false
		for uid in tribe_units(tribe):
			units.erase(uid)
		message.emit("%s qabilasi yöq böldi!" % Data.tribe_name(tribes[tribe]["key"]))
		toast.emit("%s qabilasi yöq böldi!" % Data.tribe_name(tribes[tribe]["key"]))
		var alive := []
		for t in tribes:
			if t["alive"]:
				alive.append(t["i"])
		if alive.size() == 1:
			finished = true
			winner = alive[0]
			game_over.emit(alive[0])
		else:
			var humans_alive := false
			for t in tribes:
				if t["alive"] and t["human"]:
					humans_alive = true
			if not humans_alive:
				finished = true
				winner = -1
				game_over.emit(-1)

func _yashil_bonus(tribe: int, imp: String) -> int:
	return 1 if has_mastery(tribe, "yashil") and imp in ["farm", "lumber"] else 0

func do_tile_action(tribe: int, c: Vector2i, action: String) -> bool:
	if tribe != current:
		return false
	var opt: Dictionary = {}
	for o in tile_actions(tribe, c):
		if o["id"] == action:
			opt = o
	if opt.is_empty() or not opt["ok"]:
		return false
	var tile: Dictionary = tiles[c]
	var cid: int = tile["owner"]
	tribes[tribe]["gold"] -= opt["cost"]
	var pop := 0
	var kind := action
	if action == "res":
		var h: Dictionary = Data.HARVEST[tile["res"]]
		kind = tile["res"]
		pop = h["pop"]
		if h.has("imp"):
			tile["imp"] = h["imp"]
		tile["res"] = ""
		if tile["imp"] == "farm":
			pop += _adjacent_imp(c, "windmill") + _yashil_bonus(tribe, "farm")
	elif action == "road":
		tile["road"] = true
	else:
		var bd: Dictionary = Data.BUILD[action]
		pop = bd["pop"]
		tile["imp"] = action
		if bd.has("near"):
			pop = _adjacent_imp(c, bd["near"])
		if action == "lumber":
			pop += _adjacent_imp(c, "sawmill") + _yashil_bonus(tribe, "lumber")
	anim.emit({"t": "build", "c": c, "tribe": tribe, "kind": kind})
	if pop > 0:
		add_pop(cid, pop)
	changed.emit()
	return true

func add_pop(cid: int, amount: int) -> void:
	var city: Dictionary = cities[cid]
	city["pop"] += amount
	while city["pop"] >= pop_needed(cid):
		city["pop"] -= pop_needed(cid)
		city["level"] += 1
		anim.emit({"t": "levelup", "c": city["c"], "tribe": city["tribe"], "level": city["level"]})
		if city["level"] >= 5:
			_spawn_guardian(cid)
		if tribes[city["tribe"]]["human"]:
			pending_levelups.append(cid)
			levelup_request.emit(cid)
		else:
			_ai_levelup(cid)

## Qöriqçi: qabilaning afsonaviy jonzoti (bir vaqtda bitta)
func _spawn_guardian(cid: int) -> void:
	var tribe: int = cities[cid]["tribe"]
	var gkey: String = Data.GUARDIAN.get(tribes[tribe]["key"], "")
	if gkey == "":
		return
	for uid in tribe_units(tribe):
		if units[uid]["type"] == gkey:
			return
	var spot := _free_spot_near(cities[cid]["c"])
	if spot == Vector2i(9999, 9999):
		return
	var uid2 := _make_unit(tribe, gkey, spot, -1)
	units[uid2]["moved"] = false
	units[uid2]["attacked"] = false
	anim.emit({"t": "spawn", "uid": uid2, "c": spot, "tribe": tribe, "guardian": true})
	toast.emit("%s: %s paydo böldi!" % [Data.tribe_name(tribes[tribe]["key"]), Data.UNITS[gkey]["name"]])

func levelup_choices(cid: int) -> Array:
	var lv: int = cities[cid]["level"]
	match lv:
		2: return [["gold5", "+5 oltin"], ["sight", "+2 köriş"]]
		3: return [["wall", "Qörğon devori"], ["income", "+1 oltin har navbat"]]
		4: return [["unit", "Bepul jangçi"], ["pop", "+3 aholi"]]
		_: return [["income", "+1 oltin har navbat"], ["gold5", "+5 oltin"]]

func apply_levelup(cid: int, choice: String) -> void:
	pending_levelups.erase(cid)
	var city: Dictionary = cities[cid]
	var tribe: int = city["tribe"]
	match choice:
		"gold5": tribes[tribe]["gold"] += 5
		"sight":
			city["sight"] += 2
			_update_vision(tribe)
		"wall": city["wall"] = true
		"income": city["extra_gold"] += 1
		"unit":
			var spot := _free_spot_near(city["c"])
			if spot != Vector2i(9999, 9999):
				var uid := _make_unit(tribe, "jangci", spot, cid)
				anim.emit({"t": "spawn", "uid": uid, "c": spot, "tribe": tribe})
				units[uid]["moved"] = false
				units[uid]["attacked"] = false
		"pop": add_pop(cid, 3)
	changed.emit()

func _ai_levelup(cid: int) -> void:
	var ch := levelup_choices(cid)
	apply_levelup(cid, ch[0][0] if rng.randf() < 0.6 else ch[1][0])

func _free_spot_near(c: Vector2i) -> Vector2i:
	for cc in Hex.area(c, 1):
		if tiles.has(cc) and _is_land(cc) and unit_at(cc) == -1:
			return cc
	return Vector2i(9999, 9999)

func train(cid: int, type: String) -> bool:
	var city: Dictionary = cities[cid]
	var ok := false
	for o in train_options(cid):
		if o["type"] == type and o["ok"]:
			ok = true
	if not ok:
		return false
	tribes[city["tribe"]]["gold"] -= Data.UNITS[type]["cost"]
	var spot: Vector2i = city["c"]
	if Data.UNITS[type].get("kind", "land") == "naval":
		spot = city_port(cid)
	var nu := _make_unit(city["tribe"], type, spot, cid)
	anim.emit({"t": "spawn", "uid": nu, "c": spot, "tribe": city["tribe"]})
	changed.emit()
	return true

func research(tribe: int, key: String) -> bool:
	if tribe != current or not can_research(tribe, key):
		return false
	tribes[tribe]["gold"] -= tech_cost(tribe, key)
	tribes[tribe]["techs"][key] = true
	if key == "rasadxona":
		_update_vision(tribe)
	changed.emit()
	return true

func buy_mastery(tribe: int, path_key: String) -> bool:
	if tribe != current or not can_mastery(tribe, path_key):
		return false
	tribes[tribe]["gold"] -= Data.MASTERY_COST
	tribes[tribe]["masteries"][path_key] = true
	changed.emit()
	return true

# ---------------------------------------------------------------- turns

func end_turn() -> void:
	if finished:
		return
	var n := tribes.size()
	var nxt := current
	for i in n:
		nxt = (nxt + 1) % n
		if nxt == 0:
			turn += 1
		if tribes[nxt]["alive"]:
			break
	current = nxt
	_start_turn(current, false)
	changed.emit()

func _start_turn(tribe: int, first: bool) -> void:
	var t: Dictionary = tribes[tribe]
	if not first:
		t["gold"] += income(tribe)
	for uid in tribe_units(tribe):
		var u: Dictionary = units[uid]
		if u["rested"] and not first:
			var heal := 2.0
			var owner: int = tiles[u["c"]]["owner"]
			if owner != -1 and cities[owner]["tribe"] == tribe:
				heal = 4.0
			if has_tech(tribe, "harbiy"):
				heal += 2.0
			if u["type"] in ["nayzaci", "qilichboz"] and has_mastery(tribe, "temir"):
				heal *= 1.5
			u["hp"] = minf(max_hp(uid), u["hp"] + heal)
		u["moved"] = false
		u["attacked"] = false
		u["rested"] = true
	# Humo: yonidagi öz unitlarini davolaydi
	for uid in tribe_units(tribe):
		if udata(uid).get("heal", false):
			for n in Hex.neighbors(units[uid]["c"]):
				var o := unit_at(n)
				if o != -1 and units[o]["tribe"] == tribe:
					units[o]["hp"] = minf(max_hp(o), units[o]["hp"] + 3.0)
	_update_vision(tribe)

func score(tribe: int) -> int:
	var s := 0
	for cid in tribe_cities(tribe):
		s += 10 * cities[cid]["level"]
	s += tribe_units(tribe).size() * 2
	s += tribes[tribe]["techs"].size() * 3
	return s
