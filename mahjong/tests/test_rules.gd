extends SceneTree
## godot --headless --path mahjong -s res://tests/test_rules.gd

const Rules = preload("res://scripts/rules.gd")
const Layouts = preload("res://scripts/layouts.gd")
var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL ", what)


func _init() -> void:
	_layouts()
	_deals()
	_moves()
	_assured()
	_records()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)


func _layouts() -> void:
	for id in Layouts.ORDER:
		var s := Layouts.slots(id)
		ok(s.size() % 2 == 0 and s.size() <= 144, "%s size %d" % [id, s.size()])
		for i in s.size():
			var held := 0
			for j in s.size():
				var d: Vector3i = s[j] - s[i]
				if i < j:
					ok(not (d.z == 0 and absi(d.x) < 2 and absi(d.y) < 2), "%s overlap" % id)
				if d.z == -1:
					held += maxi(0, 2 - absi(d.x)) * maxi(0, 2 - absi(d.y))
			ok(s[i].z == 0 or held == 4, "%s tile %s is not fully supported" % [id, s[i]])
	ok(Layouts.slots("turtle").size() == 144, "turtle has 144 tiles")


func _boards(variant: int) -> Array:
	return Layouts.GRID_ORDER if variant == Rules.Variant_.RIVERS else Layouts.ORDER


## A budgeted search for a win, to confirm that deals really are winnable.
func _solve(r, rng) -> bool:
	for i in 400:
		if r.win_rate(1, rng) > 0.0:
			return true
	return false


func _deals() -> void:
	var rng := RandomNumberGenerator.new()
	for v in 4:
		for id in _boards(v):
			var r := Rules.new()
			r.deal(v, id, Rules.Level.MEDIUM, 5)
			var need := 3 if v == Rules.Variant_.TRAY else 2
			var count := {}
			for f in r.faces:
				var g := Rules.group_of(f)
				count[g] = count.get(g, 0) + 1
			for g in count:
				ok(count[g] % need == 0, "%d %s: set %d has %d" % [v, id, g, count[g]])
			var again := Rules.new()
			again.deal(v, id, Rules.Level.MEDIUM, 5)
			ok(again.faces == r.faces, "%d %s deal is repeatable" % [v, id])
			again.deal(v, id, Rules.Level.MEDIUM, 6)
			ok(again.faces != r.faces, "%d %s deals differ" % [v, id])


func _moves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for v in 4:
		var r := Rules.new()
		r.deal(v, "medium" if v == 3 else "turtle", Rules.Level.EASY, 12)
		var first: Array = [r.alive.duplicate(), r.tray.duplicate(), r.faces.duplicate()]
		var steps := 0
		while not r.is_won() and not r.is_stuck():
			var h: Array = r.hint(5)
			ok(not h.is_empty(), "variant %d offers a hint" % v)
			var before: int = r.remaining
			if v == Rules.Variant_.TRAY:
				r.take_to_tray(h[0])
				ok(r.remaining == before - 1, "tray takes one tile")
			else:
				ok(r.take_pair(h[0], h[1]), "hinted pair is legal")
				ok(r.remaining == before - 2, "pair takes two tiles")
			steps += 1
			if steps == 9 and v != Rules.Variant_.TRAY:
				ok(r.shuffle_rest(4), "shuffle works")
				r.undo()
		while r.undo():
			pass
		ok([r.alive, r.tray, r.faces] == first, "variant %d undoes to the start" % v)
		var redone := 0
		while r.redo():
			redone += 1
		ok(redone == steps, "variant %d redoes everything" % v)
		var back := Rules.new()
		ok(back.from_save(r.to_save()) and back.alive == r.alive and back.tray == r.tray, "variant %d saves and loads" % v)
		back.restart()
		ok([back.alive, back.tray, back.faces] == first, "variant %d restarts after loading" % v)
	# A tray never clears early or late.
	var t := Rules.new()
	t.deal(Rules.Variant_.TRAY, "courtyard", Rules.Level.EXPERT, 1)
	while not t.is_stuck() and not t.is_won():
		for i in t.alive.size():
			if t.is_free(i):
				t.take_to_tray(i)
				break
		var c := {}
		for x in t.tray:
			c[t.faces[x]] = c.get(t.faces[x], 0) + 1
			ok(c[t.faces[x]] < 3, "three alike never stay in the tray")
	# Path rules on a tiny made-up river board.
	var p := Rules.new()
	p.deal(Rules.Variant_.RIVERS, "small", 0, 1)
	p.faces.fill(0)
	ok(p.can_pair(0, 1), "neighbours connect")
	ok(p.can_pair(0, 11), "corners connect around the outside")
	ok(not p.can_pair(13, 28), "buried tiles don't")


## Whether a losing line exists, by brute force with no shortcuts.
func _can_lose(r, up: PackedByteArray, seen: Dictionary) -> bool:
	var key := up.hex_encode()
	if seen.has(key):
		return false
	seen[key] = true
	var p: Array = r._pairs(up)
	var all: Array = []
	for g in Rules.GROUPS:
		var m: Array = Array(r._members[g]).filter(func(i): return up[i])
		for a in m.size():
			for b in range(a + 1, m.size()):
				var legal: bool = (not r._path(r._occupied(up), r._cell[m[a]], r._cell[m[b]]).is_empty()) \
					if r.variant == Rules.Variant_.RIVERS else (r._is_free(up, m[a]) and r._is_free(up, m[b]))
				if legal:
					all.append([m[a], m[b]])
	if all.is_empty():
		return up.find(1) >= 0
	for x in all:
		var n := up.duplicate()
		n[x[0]] = 0
		n[x[1]] = 0
		if _can_lose(r, n, seen):
			return true
	return false


## Compares the assured-victory check with brute force on endgames.
func _assured() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var yes := 0
	var no := 0
	for v in [0, 3]:
		for n in 60:
			var r := Rules.new()
			r.deal(v, "small" if v == 3 else ["courtyard", "bridge", "four_winds"][n % 3], Rules.Level.MEDIUM, n)
			while r.remaining > 18:
				var pairs: Array = r.available_pairs()
				if pairs.is_empty():
					break
				var x: Array = pairs[rng.randi_range(0, pairs.size() - 1)]
				r.take_pair(x[0], x[1])
			if r.remaining > 18:
				continue
			var truth := not _can_lose(r, r.alive, {})
			ok(r.victory_assured(5000) == truth, "assured check, variant %d deal %d" % [v, n])
			if truth: yes += 1
			else: no += 1
	print("assured vs brute force: %d assured, %d not" % [yes, no])
	ok(yes > 5 and no > 5, "both outcomes were covered")
	# Triple Tray: once assured, even random picks win.
	for n in 40:
		var r := Rules.new()
		r.deal(Rules.Variant_.TRAY, "courtyard", Rules.Level.EASY, n)
		while not r.is_stuck() and not r.victory_assured():
			r.take_to_tray(r._tray_choice(r.alive, r._tray_counts(), rng))
		if r.is_stuck():
			continue
		while not r.is_won() and not r.is_stuck():
			var open := range(r.alive.size()).filter(func(i): return r.is_free(i))
			r.take_to_tray(open[rng.randi_range(0, open.size() - 1)])
		ok(r.is_won(), "assured tray deal %d is won by random picks" % n)


func _records() -> void:
	var r = load("res://scripts/records.gd").new()
	r.path = "user://test_records.cfg"
	ok(r.game_won(0, "turtle", 0, 100.0, 3, false).size() == 2, "a first win sets quickest and fastest")
	var b: Array = r.game_won(0, "bridge", 0, 120.0, 3, false)
	ok(b.size() == 2 and b[0][0] == "Fastest Bridge, Easy" and b[1][1] == "2 in a row", "board record and streak, not quickest")
	b = r.game_won(0, "turtle", 0, 10.0, 6, true)
	ok(r.best_time(0, "turtle", 0) == 100.0, "helped wins don't set times")
	ok(b.size() == 2 and b[1][0] == "Longest quick chain", "chains count with help")
	r.game_lost(0)
	ok(r.game_won(0, "turtle", 0, 100.0, 1, false).is_empty(), "an equal time is not a record")
	b = r.game_won(0, "turtle", 0, 99.5, 1, false)
	ok(b.size() == 2 and b[0][2] == "was 1:40.0", "beating it is")
	ok(r.stat(0, "best_streak") == 3 and r.stat(0, "won") == 5, "streak and wins")
	var again = load("res://scripts/records.gd").new()
	again.path = r.path
	again.load_file()
	ok(again.best_time(0, "turtle", 0) == 99.5, "records survive a restart")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(r.path))
