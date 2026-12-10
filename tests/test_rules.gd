extends SceneTree

const Klondike = preload("res://scripts/klondike.gd")
func _init():
	var fails := 0
	var g := Klondike.new()
	g.deal(42, 1, Klondike.Scoring.STANDARD)
	var total := 0
	for p in g.piles: total += p.size()
	if total != 52: fails += 1; print("FAIL total ", total)
	if g.piles[Klondike.STOCK].size() != 24: fails += 1; print("FAIL stock")
	for t in 7:
		if g.piles[6+t].size() != t+1: fails += 1; print("FAIL col ", t)
	# determinism
	var g2 := Klondike.new(); g2.deal(42, 1, Klondike.Scoring.STANDARD)
	if g2.piles != g.piles: fails += 1; print("FAIL determinism")
	print("deal 42 col0 top: ", g.piles[6])
	# draw / recycle
	for i in 24: g.draw()
	if not g.piles[0].is_empty() or g.piles[1].size() != 24: fails += 1; print("FAIL draw")
	g.draw()
	if g.piles[0].size() != 24: fails += 1; print("FAIL recycle")
	# vegas draw1 no recycle
	var v := Klondike.new(); v.deal(5, 1, Klondike.Scoring.VEGAS)
	if v.score != -52: fails += 1; print("FAIL vegas start")
	for i in 24: v.draw()
	if v.draw(): fails += 1; print("FAIL vegas recycle")
	# random play: greedy simulation over many deals to check invariants and wins
	var wins := 0
	for d in range(1, 301):
		var s := Klondike.new(); s.deal(d, 1, Klondike.Scoring.STANDARD)
		var steps := 0
		while steps < 2000 and not s.is_won():
			steps += 1
			if s.sweep_to_foundations() > 0: continue
			var moved := false
			for from in [1] + range(6, 13):
				var p: Array = s.piles[from]
				if p.is_empty(): continue
				for idx in range(p.size()):
					if not s.is_face_up(p[idx]): continue
					if from != 1 and idx > 0 and s.is_face_up(p[idx-1]) and false: pass
					for to in range(6, 13):
						# avoid pointless king shuffles
						if idx == 0 and s.piles[to].is_empty(): continue
						if s.can_move(from, idx, to) and (from == 1 or idx == 0 or not s.is_face_up(p[idx-1])):
							s.move(from, idx, to); moved = true; break
					if moved: break
				if moved: break
			if moved: continue
			if s.passes > 30 or not s.draw(): break
			var plan := s.autofinish_plan()
			if not plan.is_empty():
				for st in plan:
					if st[0] < 0: s.draw()
					else: s.move(st[0], s.piles[st[0]].size()-1, st[1])
		var c := 0
		for p in s.piles: c += p.size()
		if c != 52: fails += 1; print("FAIL count deal ", d)
		if s.is_won(): wins += 1
	print("greedy wins: ", wins, "/300")
	# snapshot/restore
	var a := Klondike.new(); a.deal(7, 3, Klondike.Scoring.STANDARD)
	var snap := a.snapshot(); a.draw(); a.restore(snap)
	if a.piles[1].size() != 0: fails += 1; print("FAIL restore")
	print("FAILS: ", fails)
	quit(fails)
