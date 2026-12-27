extends Node2D

const Klondike = preload("res://scripts/klondike.gd")
const CardArt = preload("res://scripts/card_art.gd")
const CardNode = preload("res://scripts/card_node.gd")
const Audio = preload("res://scripts/audio.gd")
const PixelArt = preload("res://scripts/pixel_art.gd")
const Modern = preload("res://scripts/modern.gd")
## Soli: table, input, menus, the Rewind Ribbon and the win cascade.

const SETTINGS_PATH := "user://settings.cfg"
const TOP_H := 34.0
const BOTTOM_H := 66.0
const ANIM := 0.14
const WINDOW_SIZE := Vector2(1280, 860)
const MIN_WINDOW := Vector2(640, 430)
const TITLE_BAR := 32.0

enum { M_NEW, M_RESTART, M_CHOOSE, M_UNDO, M_REDO, M_QUIT,
	M_DRAW1 = 10, M_DRAW3, M_STANDARD, M_VEGAS, M_NOSCORE, M_TIMER, M_AUTOFINISH,
	M_SFX, M_MUSIC, M_NEXT_TUNE,
	M_BACK0 = 20,
	M_HOWTO = 30, M_ABOUT,
	M_LOOK0 = 40,
	M_MODERN = 50, M_SHOP, M_PASS }

const LOOKS := ["Classic Look", "16-bit Deluxe Look"]

var game := Klondike.new()
var history: Array = []       # one snapshot per action: the Rewind Ribbon
var cursor := 0
var cards: Array = []          # CardNode per card id
var card_size := Vector2(90, 126)
var gap := 14.0
var pile_pos: Array = []       # Vector2 top-left per pile
var floor_y := 800.0

# options (draw / scoring apply from the next deal)
var opt_draw := 1
var opt_scoring := Klondike.Scoring.STANDARD
var opt_timer := true
var opt_autofinish := true
var opt_back := 0
var opt_sfx := true
var opt_music := true
var opt_tune := 0
var opt_look := 1             # 0 classic, 1 16-bit Deluxe (pixel art)

# sizes that change with the look; ui_k scales classic pixel distances down
# to the pixel look's 3x-smaller logical resolution
var top_h := TOP_H
var bottom_h := BOTTOM_H
var ui_k := 1.0
var screen_k := 1.0           # screen pixels per point: 2 on a Retina Mac, else 1
var felt_tex: Texture2D

var audio: Node
var modern: Modern            # Modern Edition(TM): the opt-in parody mode
var _deal_paid := false       # the pre-deal ad for this deal has been sat through

var elapsed := 0.0
var timer_running := false
var app_focused := true

# dragging
var drag_nodes: Array = []
var drag_offsets: Array = []
var drag_from := -1
var drag_index := -1
var drag_grab := Vector2.ZERO
var press_pos := Vector2.ZERO
var drag_moved := false

var autofinishing := false

# win cascade
var celebrating := false
var bounce_queue: Array = []
var bouncer := -1
var b_pos := Vector2.ZERO
var b_vel := Vector2.ZERO
var b_accum := 0.0
var trail_vp: SubViewport
var trail_painter: Node2D
var trail_sprite: Sprite2D

# ui
var ui_root: Control
var top_panel: PanelContainer
var bottom_panel: PanelContainer
var status_box: HBoxContainer
var win_margin: MarginContainer
var classic_theme: Theme
var pixel_theme: Theme
var game_menu: PopupMenu
var options_menu: PopupMenu
var back_menu: PopupMenu
var help_menu: PopupMenu
var msg_label: Label
var score_label: Label
var deal_label: Label
var time_label: Label
var ribbon: HSlider
var ribbon_label: Label
var win_panel: PanelContainer
var win_label: Label
var help_dialog: AcceptDialog
var deal_dialog: ConfirmationDialog
var deal_spin: SpinBox
var msg_timer := 0.0


func _ready() -> void:
	randomize()
	_load_settings()
	if _is_mac() or _pretend_retina():
		_fit_window()
	audio = Audio.new()
	audio.sfx_enabled = opt_sfx
	audio.tune_index = opt_tune
	add_child(audio)
	audio.set_music(opt_music)
	for c in 52:
		var n := CardNode.new()
		n.card = c
		add_child(n)
		cards.append(n)
	_build_trail()
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	_apply_look()
	_deal_paid = true  # the launch ad covers the first deal
	new_game()
	modern.launch()
	if OS.get_cmdline_user_args().has("--smoke-test"):
		add_child(preload("res://scripts/smoke_test.gd").new())


func _is_mac() -> bool:
	return OS.get_name() == "macOS"


## For checking the Retina sizes on a machine without a Retina display.
func _pretend_retina() -> bool:
	return OS.get_cmdline_user_args().has("--retina")


func _screen_scale() -> float:
	if _pretend_retina():
		return 2.0
	var screen := get_window().current_screen
	if OS.get_name() != "Windows":
		return DisplayServer.screen_get_scale(screen)
	# Godot reports no scale on Windows, so work it out from the display setting
	# (125%, 150%...), but never so large that a comfortable window doesn't fit.
	var room := Vector2(DisplayServer.screen_get_usable_rect(screen).size) / Vector2(960, 640 + TITLE_BAR)
	return clampf(DisplayServer.screen_get_dpi(screen) / 96.0, 1.0, maxf(1.0, minf(room.x, room.y)))


## macOS counts window sizes in screen pixels, so on a Retina display the
## window and the classic look would come out at half size without this.
func _fit_window() -> void:
	var w := get_window()
	screen_k = _screen_scale()
	w.min_size = Vector2i(MIN_WINDOW * screen_k)
	var area := DisplayServer.screen_get_usable_rect(w.current_screen)
	var bar := int(TITLE_BAR * screen_k)
	w.size = Vector2i(WINDOW_SIZE * screen_k).min(area.size - Vector2i(0, bar))
	w.position = area.position + (area.size - Vector2i(0, bar) - w.size) / 2 + Vector2i(0, bar)
	w.dpi_changed.connect(func():
		screen_k = _screen_scale()
		w.min_size = Vector2i(MIN_WINDOW * screen_k)
		_apply_look())


# ---------------------------------------------------------------- game flow

func new_game(number := -1) -> void:
	if number < 1:
		number = randi_range(1, 999999)
	if modern.enabled and not _deal_paid:
		modern.before_deal(func():
			_deal_paid = true
			new_game(number))
		return
	_deal_paid = false
	_stop_celebration()
	autofinishing = false
	_cancel_drag()
	game.deal(number, opt_draw, opt_scoring)
	audio.play("shuffle")
	history = [game.snapshot()]
	cursor = 0
	elapsed = 0.0
	timer_running = false
	for n in cards:
		if n.tween:
			n.tween.kill()
		n.visible = true
		n.face_up = false
		n.position = pile_pos[Klondike.STOCK]
	_sync(true, true)
	_update_ui()


func _commit(check := true) -> void:
	history.resize(cursor + 1)
	history.append(game.snapshot())
	cursor += 1
	if not timer_running:
		timer_running = true
	_sync(true)
	_update_ui()
	if check:
		modern.on_move()
		_check_end()


func _goto(index: int) -> void:
	index = clampi(index, 0, history.size() - 1)
	if index == cursor or celebrating:
		return
	autofinishing = false
	_cancel_drag()
	cursor = index
	audio.play("tick")
	game.restore(history[cursor])
	_sync(true)
	_update_ui()


func undo() -> void:
	if cursor == 0 or celebrating:
		return
	if modern.try_undo():
		_goto(cursor - 1)


func redo() -> void:
	_goto(cursor + 1)


func _check_end() -> void:
	if game.is_won():
		_start_celebration()
		return
	if opt_autofinish and not autofinishing:
		var plan := game.autofinish_plan()
		if not plan.is_empty():
			_run_autofinish(plan)


func _run_autofinish(plan: Array) -> void:
	autofinishing = true
	_flash("Finishing up...")
	var start_cursor := cursor
	for step in plan:
		await get_tree().create_timer(0.07).timeout
		if not autofinishing or cursor != start_cursor:
			autofinishing = false
			return
		if step[0] < 0:
			game.draw()
			audio.play("draw")
		else:
			game.move(step[0], game.piles[step[0]].size() - 1, step[1])
			audio.play("home")
		_commit(false)
		start_cursor = cursor
	autofinishing = false
	_check_end()


# ------------------------------------------------------------------ layout

func _layout() -> void:
	var vs := get_viewport_rect().size
	var top := top_h + roundf(14.0 * ui_k)
	floor_y = vs.y - bottom_h
	var by_w := (vs.x - 40.0 * ui_k) / (7.0 + 6.0 * 0.16)
	var by_h := (floor_y - top - 10.0 * ui_k) / (1.4 * 3.6)
	var cw := clampf(minf(by_w, by_h), 40.0 * ui_k, 170.0)
	card_size = Vector2(roundf(cw), roundf(cw * 1.4))
	gap = roundf(cw * 0.16)
	var total := 7.0 * card_size.x + 6.0 * gap
	var x0 := roundf((vs.x - total) / 2.0)
	var col := func(i): return x0 + i * (card_size.x + gap)
	pile_pos.resize(Klondike.PILE_COUNT)
	pile_pos[Klondike.STOCK] = Vector2(col.call(0), top)
	pile_pos[Klondike.WASTE] = Vector2(col.call(1), top)
	for f in 4:
		pile_pos[Klondike.FOUNDATION_FIRST + f] = Vector2(col.call(3 + f), top)
	var ty := top + card_size.y + gap * 1.4
	for t in 7:
		pile_pos[Klondike.TABLEAU_FIRST + t] = Vector2(col.call(t), ty)
	for n in cards:
		n.size = card_size
	_size_trail()
	if CardArt.pixel:
		felt_tex = ImageTexture.create_from_image(
			PixelArt.felt_image(int(vs.x), int(vs.y), int(top_h), int(bottom_h)))
	else:
		felt_tex = null
	queue_redraw()
	if not game.piles.is_empty():
		_sync(false)


## Where every card should sit right now: card id -> [position, z].
func _targets() -> Dictionary:
	var out := {}
	var p: Array = game.piles[Klondike.STOCK]
	for i in p.size():
		out[p[i]] = [pile_pos[Klondike.STOCK] + Vector2(1, 1) * floorf(i / 8.0) * 1.5, i]
	p = game.piles[Klondike.WASTE]
	var fan_from := p.size() - (3 if game.draw_count == 3 else 1)
	for i in p.size():
		var k := maxi(0, i - fan_from)
		out[p[i]] = [pile_pos[Klondike.WASTE] + Vector2(k * card_size.x * 0.22, 0), 100 + i]
	for f in range(Klondike.FOUNDATION_FIRST, Klondike.TABLEAU_FIRST):
		p = game.piles[f]
		for i in p.size():
			out[p[i]] = [pile_pos[f], 200 + i]
	for t in range(Klondike.TABLEAU_FIRST, Klondike.PILE_COUNT):
		p = game.piles[t]
		var offs := _fan_offsets(t)
		var y := 0.0
		for i in p.size():
			out[p[i]] = [pile_pos[t] + Vector2(0, y), 300 + i]
			y += offs[0] if not game.is_face_up(p[i]) else offs[1]
	return out


## [face-down step, face-up step] for a tableau column, squeezed to fit.
func _fan_offsets(t: int) -> Array:
	var down := card_size.y * 0.11
	var up := card_size.y * 0.27
	var p: Array = game.piles[t]
	var nd := 0
	var nu := 0
	for i in maxi(0, p.size() - 1):
		if game.is_face_up(p[i]):
			nu += 1
		else:
			nd += 1
	var room: float = floor_y - 8.0 * ui_k - (pile_pos[t] as Vector2).y - card_size.y
	var need := nd * down + nu * up
	if need > room and need > 0.0:
		var k := room / need
		down *= k
		up *= k
	return [down, up]


func _sync(animate: bool, dealing := false) -> void:
	var targets := _targets()
	var order := 0
	for card in targets:
		var n: CardNode = cards[card]
		var target: Vector2 = targets[card][0]
		var z: int = targets[card][1]
		n.back_style = opt_back
		var up := game.is_face_up(card)
		if n.tween:
			n.tween.kill()
			n.tween = null
		if animate and n.position.distance_to(target) > 0.5:
			n.z_index = 900 + z
			var tw := create_tween()
			n.tween = tw
			if dealing:
				# deal row by row, like a person would
				order = (z - 300) * 7 + (_pile_of(card) - Klondike.TABLEAU_FIRST)
				tw.tween_interval(order * 0.025)
				n.face_up = false
			else:
				n.face_up = up
			tw.tween_property(n, "position", target, 0.2 if dealing else ANIM) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func():
				n.z_index = z
				n.face_up = game.is_face_up(card))
		else:
			n.position = target
			n.z_index = z
			n.face_up = up
	queue_redraw()


func _pile_of(card: int) -> int:
	for p in Klondike.PILE_COUNT:
		if game.piles[p].has(card):
			return p
	return -1


func _draw() -> void:
	if CardArt.pixel:
		_draw_pixel_table()
		return
	var line := Color(1, 1, 1, 0.28)
	var rad := int(card_size.x * 0.07)
	var slot := CardArt._box(Color(0, 0, 0, 0.12), line, rad, 2)
	for p in Klondike.PILE_COUNT:
		if p == Klondike.WASTE:
			continue
		var r := Rect2(pile_pos[p], card_size)
		draw_style_box(slot, r)
		var c := r.get_center()
		if p == Klondike.STOCK:
			if game.can_recycle() or game.piles[Klondike.WASTE].is_empty():
				draw_arc(c, card_size.x * 0.22, 0.4, TAU - 0.2, 32, line,
					maxf(2.0, card_size.x * 0.04), true)
			else:
				var d := card_size.x * 0.18
				draw_line(c - Vector2(d, d), c + Vector2(d, d), line, 3.0, true)
				draw_line(c + Vector2(-d, d), c + Vector2(d, -d), line, 3.0, true)
		elif Klondike.is_foundation(p):
			var fs := int(card_size.x * 0.42)
			draw_string(ThemeDB.fallback_font, Vector2(r.position.x, c.y + fs * 0.35), "A",
				HORIZONTAL_ALIGNMENT_CENTER, card_size.x, fs, line)


func _draw_pixel_table() -> void:
	if felt_tex:
		draw_texture(felt_tex, Vector2.ZERO)
	var size := Vector2i(card_size)
	for p in Klondike.PILE_COUNT:
		if p == Klondike.WASTE or Klondike.is_tableau(p):
			continue
		var kind := 0
		if p == Klondike.STOCK:
			kind = 1 if game.can_recycle() or game.piles[Klondike.WASTE].is_empty() else 2
		draw_texture(PixelArt.slot_texture(kind, size), (pile_pos[p] as Vector2).round())


# ------------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if modern.is_blocking():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_press(mb.position, mb.double_click)
			else:
				_on_release()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and not celebrating:
			if not autofinishing and game.sweep_to_foundations() > 0:
				audio.play("home")
				_commit()
	elif event is InputEventMouseMotion and not drag_nodes.is_empty():
		var pos: Vector2 = event.position
		if pos.distance_to(press_pos) > maxf(2.0, 4.0 * ui_k):
			drag_moved = true
		for i in drag_nodes.size():
			drag_nodes[i].position = pos - drag_grab + drag_offsets[i]
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F2:
				new_game()
			KEY_N:
				if _is_mac() and event.meta_pressed:
					new_game()
			KEY_Z:
				if event.is_command_or_control_pressed():
					if event.shift_pressed:
						redo()
					else:
						undo()
			KEY_Y:
				if event.is_command_or_control_pressed():
					redo()
			KEY_LEFT:
				undo()
			KEY_RIGHT:
				redo()
			KEY_SPACE:
				if not celebrating and not autofinishing:
					_draw_stock()
			KEY_M:
				_on_menu(M_MUSIC)


func _on_press(pos: Vector2, double: bool) -> void:
	if celebrating:
		new_game()
		return
	if autofinishing:
		return
	var hit := _hit(pos)
	var pile := hit.x
	var idx := hit.y
	if pile < 0:
		return
	if pile == Klondike.STOCK:
		_draw_stock()
		return
	if idx < 0:
		return
	var p: Array = game.piles[pile]
	var card: int = p[idx]
	if not game.is_face_up(card):
		return
	if double and idx == p.size() - 1 and not Klondike.is_foundation(pile):
		var f := game.foundation_for(pile)
		if f >= 0:
			_cancel_drag()
			game.move(pile, idx, f)
			audio.play("home")
			_commit()
			return
	if (pile == Klondike.WASTE or Klondike.is_foundation(pile)) and idx != p.size() - 1:
		return
	drag_from = pile
	drag_index = idx
	drag_moved = false
	press_pos = pos
	drag_nodes.clear()
	drag_offsets.clear()
	var first: CardNode = cards[card]
	drag_grab = pos - first.position
	audio.play("pick")
	for i in range(idx, p.size()):
		var n: CardNode = cards[p[i]]
		if n.tween:
			n.tween.kill()
			n.tween = null
		n.z_index = 1000 + i
		drag_nodes.append(n)
		drag_offsets.append(n.position - first.position)


func _on_release() -> void:
	if drag_nodes.is_empty():
		return
	var target := _best_drop() if drag_moved else -1
	var from := drag_from
	var index := drag_index
	var moved := drag_moved
	_cancel_drag()
	if target >= 0 and game.move(from, index, target):
		audio.play("home" if Klondike.is_foundation(target) else "place")
		_commit()
	else:
		if moved:
			audio.play("bad")
		_sync(true)


func _draw_stock() -> void:
	var recycling: bool = game.piles[Klondike.STOCK].is_empty()
	if game.draw():
		audio.play("shuffle" if recycling else "draw")
		_commit()


func _cancel_drag() -> void:
	drag_nodes.clear()
	drag_offsets.clear()
	drag_from = -1
	drag_index = -1


func _best_drop() -> int:
	var r: Rect2 = drag_nodes[0].rect()
	var best := -1
	var best_area := 0.0
	for p in range(Klondike.FOUNDATION_FIRST, Klondike.PILE_COUNT):
		if not game.can_move(drag_from, drag_index, p):
			continue
		var dr := Rect2(pile_pos[p], card_size)
		var tp := game.top(p)
		if tp >= 0:
			dr = cards[tp].rect()
		var inter := r.intersection(dr)
		var area := inter.get_area()
		if area > best_area:
			best_area = area
			best = p
	return best


## Topmost card under `pos` as (pile, index); index -1 means an empty slot.
func _hit(pos: Vector2) -> Vector2i:
	for pile in Klondike.PILE_COUNT:
		var p: Array = game.piles[pile]
		for i in range(p.size() - 1, -1, -1):
			if cards[p[i]].rect().has_point(pos):
				return Vector2i(pile, i)
	for pile in Klondike.PILE_COUNT:
		if Rect2(pile_pos[pile], card_size).has_point(pos):
			return Vector2i(pile, -1)
	return Vector2i(-1, -1)


# ------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	if timer_running and app_focused and not celebrating:
		elapsed += delta
		if opt_timer:
			time_label.text = "Time %s" % _fmt_time(elapsed)
	if msg_timer > 0.0:
		msg_timer -= delta
		if msg_timer <= 0.0:
			msg_label.text = ""
	if celebrating:
		_step_cascade(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		app_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		app_focused = true
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_settings()


func _fmt_time(t: float) -> String:
	var s := int(t)
	return "%d:%02d" % [s / 60, s % 60]


# ------------------------------------------------------------- win cascade

func _build_trail() -> void:
	trail_vp = SubViewport.new()
	trail_vp.transparent_bg = true
	trail_vp.disable_3d = true
	trail_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(trail_vp)
	trail_painter = preload("res://scripts/trail_painter.gd").new()
	trail_vp.add_child(trail_painter)
	trail_sprite = Sprite2D.new()
	trail_sprite.centered = false
	trail_sprite.texture = trail_vp.get_texture()
	trail_sprite.z_index = 2000
	trail_sprite.visible = false
	add_child(trail_sprite)


## The trails are drawn at full screen resolution, whatever the scale.
func _size_trail() -> void:
	if not trail_vp:
		return
	var vs := get_viewport_rect().size
	var k := get_window().content_scale_factor
	trail_vp.size = Vector2i(vs * k)
	trail_vp.size_2d_override = Vector2i(vs)
	trail_vp.size_2d_override_stretch = true
	trail_sprite.scale = Vector2.ONE / k


func _start_celebration() -> void:
	celebrating = true
	timer_running = false
	audio.play("win")
	var bonus := 0
	if game.scoring == Klondike.Scoring.STANDARD and elapsed >= 30.0:
		bonus = int(700000.0 / elapsed)
	var final_score := game.score + bonus
	var text := "You won!\n"
	match game.scoring:
		Klondike.Scoring.STANDARD:
			text += "Score %d" % final_score
			if bonus > 0:
				text += "  (time bonus %d)" % bonus
			text += "\n"
		Klondike.Scoring.VEGAS:
			text += "Winnings $%d\n" % game.score
	text += "Time %s  ·  %d moves\nClick anywhere to deal again." % [_fmt_time(elapsed), cursor]
	win_label.text = text
	_record_win()
	modern.on_win()
	bounce_queue.clear()
	for rank in range(13, 0, -1):
		for f in range(Klondike.FOUNDATION_FIRST, Klondike.TABLEAU_FIRST):
			bounce_queue.append(game.piles[f][rank - 1])
	bouncer = -1
	b_accum = 0.0
	_size_trail()
	trail_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	trail_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	trail_painter.back_style = opt_back
	trail_sprite.visible = true
	_update_ui()
	await get_tree().create_timer(0.6).timeout
	if celebrating:
		win_panel.visible = true


func _stop_celebration() -> void:
	celebrating = false
	bouncer = -1
	bounce_queue.clear()
	if trail_sprite:
		trail_sprite.visible = false
		trail_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		trail_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	if win_panel:
		win_panel.visible = false


func _step_cascade(delta: float) -> void:
	var k := card_size.x / 90.0
	b_accum += delta
	var vs := get_viewport_rect().size
	while b_accum >= 1.0 / 60.0:
		b_accum -= 1.0 / 60.0
		if bouncer < 0:
			if bounce_queue.is_empty():
				return
			bouncer = bounce_queue.pop_front()
			var n: CardNode = cards[bouncer]
			n.visible = false
			b_pos = n.position
			var dir := -1.0 if randf() < 0.5 else 1.0
			b_vel = Vector2(randf_range(2.0, 6.5) * dir, randf_range(-7.0, 1.0)) * k
		b_vel.y += 0.42 * k
		b_pos += b_vel
		if b_pos.y + card_size.y > floor_y:
			b_pos.y = floor_y - card_size.y
			b_vel.y = -b_vel.y * 0.78
		trail_painter.stamps.append([Rect2(b_pos, card_size), bouncer])
		if b_pos.x + card_size.x < 0.0 or b_pos.x > vs.x:
			bouncer = -1
	trail_painter.queue_redraw()


# ------------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	classic_theme = _make_theme()
	pixel_theme = PixelArt.theme()
	ui_root.theme = classic_theme
	layer.add_child(ui_root)

	# --- top bar with classic menus
	var top := PanelContainer.new()
	top_panel = top
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = TOP_H
	ui_root.add_child(top)
	var hb := HBoxContainer.new()
	top.add_child(hb)
	var gm := _menu(hb, "Game")
	game_menu = gm
	gm.add_item("New Game", M_NEW, (KEY_MASK_META | KEY_N) if _is_mac() else KEY_F2)
	gm.add_item("Restart This Deal", M_RESTART)
	gm.add_item("Choose Deal Number...", M_CHOOSE)
	gm.add_separator()
	gm.add_item("Undo", M_UNDO, KEY_MASK_CMD_OR_CTRL | KEY_Z)
	gm.add_item("Redo", M_REDO, (KEY_MASK_META | KEY_MASK_SHIFT | KEY_Z) if _is_mac()
		else (KEY_MASK_CTRL | KEY_Y))
	gm.add_separator()
	gm.add_item("Quit Soli" if _is_mac() else "Exit", M_QUIT)
	var om := _menu(hb, "Options")
	options_menu = om
	om.add_radio_check_item("Draw One", M_DRAW1)
	om.add_radio_check_item("Draw Three", M_DRAW3)
	om.add_separator()
	om.add_radio_check_item("Standard Scoring", M_STANDARD)
	om.add_radio_check_item("Vegas Scoring", M_VEGAS)
	om.add_radio_check_item("No Scoring", M_NOSCORE)
	om.add_separator()
	om.add_check_item("Show Timer", M_TIMER)
	om.add_check_item("Auto-finish", M_AUTOFINISH)
	om.add_separator()
	om.add_check_item("Sound Effects", M_SFX)
	om.add_check_item("Music", M_MUSIC, KEY_M)
	om.add_item("Next Tune", M_NEXT_TUNE)
	back_menu = PopupMenu.new()
	for i in CardArt.BACKS.size():
		back_menu.add_radio_check_item(CardArt.BACKS[i].name, M_BACK0 + i)
	back_menu.id_pressed.connect(_on_menu)
	om.add_separator()
	om.add_submenu_node_item("Card Back", back_menu)
	om.add_separator()
	for i in LOOKS.size():
		om.add_radio_check_item(LOOKS[i], M_LOOK0 + i)
	om.add_separator()
	om.add_check_item("Modern Edition(TM) (parody)", M_MODERN)
	var hm := _menu(hb, "Help")
	help_menu = hm
	hm.add_item("How to Play", M_HOWTO)
	hm.add_item("About Soli", M_ABOUT)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)
	modern = Modern.new()
	var mlayer := CanvasLayer.new()
	mlayer.layer = 20
	add_child(mlayer)
	mlayer.add_child(modern)
	modern.setup(self, hb)
	modern.load_cfg(_settings_file())
	msg_label = Label.new()
	hb.add_child(msg_label)
	var pad := Control.new()
	pad.custom_minimum_size.x = 8
	hb.add_child(pad)

	# --- bottom: Rewind Ribbon + status bar
	var bottom := PanelContainer.new()
	bottom_panel = bottom
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -BOTTOM_H
	ui_root.add_child(bottom)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	bottom.add_child(vb)
	var rb := HBoxContainer.new()
	vb.add_child(rb)
	var rl := Label.new()
	rl.text = "Rewind"
	rl.tooltip_text = "Drag to scrub back and forth through every move of this game.\n" \
		+ "Play from any point to branch off a new line."
	rl.mouse_filter = Control.MOUSE_FILTER_PASS
	rb.add_child(rl)
	ribbon = HSlider.new()
	ribbon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ribbon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ribbon.step = 1
	ribbon.min_value = 0
	ribbon.focus_mode = Control.FOCUS_NONE
	ribbon.value_changed.connect(func(v): _goto(int(v)))
	rb.add_child(ribbon)
	ribbon_label = Label.new()
	ribbon_label.custom_minimum_size.x = 210
	ribbon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rb.add_child(ribbon_label)
	var sb := HBoxContainer.new()
	status_box = sb
	sb.add_theme_constant_override("separation", 24)
	vb.add_child(sb)
	score_label = Label.new()
	sb.add_child(score_label)
	deal_label = Label.new()
	sb.add_child(deal_label)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.add_child(sp2)
	time_label = Label.new()
	sb.add_child(time_label)

	# --- win banner
	win_panel = PanelContainer.new()
	win_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	win_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	win_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	win_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win_panel.visible = false
	ui_root.add_child(win_panel)
	var wm := MarginContainer.new()
	win_margin = wm
	for side in ["left", "right", "top", "bottom"]:
		wm.add_theme_constant_override("margin_" + side, 18)
	wm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win_panel.add_child(wm)
	win_label = Label.new()
	win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_label.add_theme_font_size_override("font_size", 20)
	wm.add_child(win_label)

	# --- dialogs (kept outside the light theme)
	help_dialog = AcceptDialog.new()
	help_dialog.title = "Soli"
	layer.add_child(help_dialog)
	deal_dialog = ConfirmationDialog.new()
	deal_dialog.title = "Choose Deal"
	var dv := VBoxContainer.new()
	var dl := Label.new()
	dl.text = "Deal number (1 - 999999). The same number always\ngives the same cards, so you can share a tough one."
	dv.add_child(dl)
	deal_spin = SpinBox.new()
	deal_spin.min_value = 1
	deal_spin.max_value = 999999
	dv.add_child(deal_spin)
	deal_dialog.add_child(dv)
	deal_dialog.confirmed.connect(func(): new_game(int(deal_spin.value)))
	layer.add_child(deal_dialog)
	_refresh_menu_checks()


## Switch between the classic smooth look and the 16-bit Deluxe pixel look.
## The pixel look renders the whole window at a small logical resolution and
## scales it up by a whole number, so every pixel stays square and crisp.
func _apply_look() -> void:
	var px := opt_look == 1
	CardArt.pixel = px
	var root := get_tree().root
	if px:
		root.content_scale_size = PixelArt.BASE
		root.content_scale_factor = 1.0  # already scaled up by whole pixels
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
		root.canvas_item_default_texture_filter = \
			Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	else:
		root.content_scale_factor = screen_k
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		root.canvas_item_default_texture_filter = \
			Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.snap_2d_transforms_to_pixel = px
	root.snap_2d_vertices_to_pixel = px
	root.theme = pixel_theme if px else null
	ui_root.theme = pixel_theme if px else classic_theme
	# dialogs sit outside ui_root, so they need the theme handed to them
	help_dialog.theme = pixel_theme if px else null
	deal_dialog.theme = pixel_theme if px else null
	ui_k = 1.0 / 3.0 if px else 1.0
	top_h = 14.0 if px else TOP_H
	bottom_h = base_bottom_h() + modern.banner_height()
	top_panel.offset_bottom = top_h
	bottom_panel.offset_top = -base_bottom_h()
	modern.set_look(px)
	ribbon_label.custom_minimum_size.x = roundf(210.0 * ui_k)
	status_box.add_theme_constant_override("separation", roundi(24.0 * ui_k))
	win_label.add_theme_font_size_override("font_size", 16 if px else 20)
	for side in ["left", "right", "top", "bottom"]:
		win_margin.add_theme_constant_override("margin_" + side, roundi(18.0 * ui_k))
	_refresh_labels(ui_root)
	_refresh_labels(deal_dialog)
	_layout()
	for n in cards:
		n.queue_redraw()


## Labels keep their old measured size after a theme swap; nudge each one.
func _refresh_labels(node: Node) -> void:
	for c in node.get_children():
		if c is Label:
			var l := c as Label
			var t := l.text
			l.text = t + " "
			l.text = t
		_refresh_labels(c)


func _menu(parent: Control, text: String) -> PopupMenu:
	var mb := MenuButton.new()
	mb.text = text
	mb.switch_on_hover = true
	mb.flat = true
	parent.add_child(mb)
	var pm := mb.get_popup()
	pm.id_pressed.connect(_on_menu)
	return pm


func _make_theme() -> Theme:
	var t := Theme.new()
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(0.93, 0.92, 0.89)
	bar.border_color = Color(0.7, 0.69, 0.66)
	bar.set_content_margin_all(5)
	bar.content_margin_left = 8
	bar.content_margin_right = 8
	t.set_stylebox("panel", "PanelContainer", bar)
	var ink := Color(0.1, 0.1, 0.12)
	t.set_color("font_color", "Label", ink)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		t.set_color(c, "MenuButton", ink)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.78, 0.84, 0.95)
	hover.set_content_margin_all(4)
	hover.content_margin_left = 10
	hover.content_margin_right = 10
	var plain := hover.duplicate()
	plain.bg_color = Color(0, 0, 0, 0)
	t.set_stylebox("normal", "MenuButton", plain)
	t.set_stylebox("hover", "MenuButton", hover)
	t.set_stylebox("pressed", "MenuButton", hover)
	t.set_font_size("font_size", "Label", 15)
	t.set_font_size("font_size", "MenuButton", 15)
	return t


func _on_menu(id: int) -> void:
	match id:
		M_NEW:
			new_game()
		M_RESTART:
			new_game(game.deal_number)
		M_CHOOSE:
			deal_spin.value = game.deal_number
			deal_dialog.reset_size()
			deal_dialog.popup_centered()
		M_UNDO:
			undo()
		M_REDO:
			redo()
		M_QUIT:
			_save_settings()
			get_tree().quit()
		M_DRAW1, M_DRAW3:
			opt_draw = 1 if id == M_DRAW1 else 3
			_next_deal_note()
		M_STANDARD, M_VEGAS, M_NOSCORE:
			opt_scoring = [Klondike.Scoring.STANDARD, Klondike.Scoring.VEGAS,
				Klondike.Scoring.NONE][id - M_STANDARD]
			_next_deal_note()
		M_TIMER:
			opt_timer = not opt_timer
		M_SFX:
			opt_sfx = not opt_sfx
			audio.sfx_enabled = opt_sfx
		M_MUSIC:
			opt_music = not opt_music
			audio.set_music(opt_music)
			_flash("Music on: %s" % audio.tune_name() if opt_music else "Music off")
		M_NEXT_TUNE:
			if not opt_music:
				opt_music = true
			audio.tune_index = (audio.tune_index + 1) % Audio.TUNES.size()
			audio.set_music(true)
			opt_tune = audio.tune_index
			_flash("Now playing: %s" % audio.tune_name())
		M_MODERN:
			modern.toggle()
		M_AUTOFINISH:
			opt_autofinish = not opt_autofinish
			if opt_autofinish and not celebrating:
				_check_end()
		M_HOWTO:
			_show_help(_how_to())
		M_ABOUT:
			_show_help(ABOUT % _stat("won"))
		_:
			if id >= M_LOOK0 and id < M_LOOK0 + LOOKS.size():
				opt_look = id - M_LOOK0
				_apply_look()
			if id >= M_BACK0 and id < M_BACK0 + CardArt.BACKS.size():
				opt_back = id - M_BACK0
				_sync(false)
	_refresh_menu_checks()
	_save_settings()
	_update_ui()


func _next_deal_note() -> void:
	if game.moves == 0:
		new_game(game.deal_number)
	else:
		_flash("Takes effect on the next deal (%s)" % ("Cmd+N" if _is_mac() else "F2"))


func _flash(text: String) -> void:
	msg_label.text = text
	msg_timer = 3.5


func _show_help(text: String) -> void:
	help_dialog.dialog_text = ""  # measured afresh, in case the look has changed
	help_dialog.dialog_text = text
	help_dialog.reset_size()
	help_dialog.popup_centered()


func _refresh_menu_checks() -> void:
	var om := options_menu
	om.set_item_checked(om.get_item_index(M_DRAW1), opt_draw == 1)
	om.set_item_checked(om.get_item_index(M_DRAW3), opt_draw == 3)
	om.set_item_checked(om.get_item_index(M_STANDARD), opt_scoring == Klondike.Scoring.STANDARD)
	om.set_item_checked(om.get_item_index(M_VEGAS), opt_scoring == Klondike.Scoring.VEGAS)
	om.set_item_checked(om.get_item_index(M_NOSCORE), opt_scoring == Klondike.Scoring.NONE)
	om.set_item_checked(om.get_item_index(M_TIMER), opt_timer)
	om.set_item_checked(om.get_item_index(M_AUTOFINISH), opt_autofinish)
	om.set_item_checked(om.get_item_index(M_SFX), opt_sfx)
	om.set_item_checked(om.get_item_index(M_MUSIC), opt_music)
	for i in CardArt.BACKS.size():
		back_menu.set_item_checked(i, opt_back == i)
	for i in LOOKS.size():
		om.set_item_checked(om.get_item_index(M_LOOK0 + i), opt_look == i)
	om.set_item_checked(om.get_item_index(M_MODERN), modern.enabled)


func _update_ui() -> void:
	if not ribbon:
		return
	match game.scoring:
		Klondike.Scoring.STANDARD:
			score_label.text = "Score %d" % game.score
		Klondike.Scoring.VEGAS:
			score_label.text = ("Vegas -$%d" % -game.score) if game.score < 0 \
				else ("Vegas $%d" % game.score)
		_:
			score_label.text = ""
	deal_label.text = "Deal #%d  ·  Draw %s" % [game.deal_number,
		"One" if game.draw_count == 1 else "Three"]
	time_label.visible = opt_timer
	time_label.text = "Time %s" % _fmt_time(elapsed)
	ribbon.max_value = maxi(1, history.size() - 1)
	ribbon.set_value_no_signal(cursor)
	ribbon.editable = history.size() > 1 and not celebrating and not modern.enabled
	var last := history.size() - 1
	if modern.enabled:
		ribbon_label.text = "Rewind is VIP only  ·  Undo %d Gemz" % Modern.UNDO_COST
	elif cursor < last:
		ribbon_label.text = "Move %d of %d  ·  rewound" % [cursor, last]
	else:
		ribbon_label.text = "Move %d" % cursor
	var gi := game_menu.get_item_index(M_UNDO)
	game_menu.set_item_disabled(gi, cursor == 0 or celebrating)
	game_menu.set_item_disabled(game_menu.get_item_index(M_REDO), cursor >= last or celebrating)
	queue_redraw()


# -------------------------------------------------------------- settings

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	opt_draw = 3 if int(cf.get_value("options", "draw", 1)) == 3 else 1
	opt_scoring = clampi(int(cf.get_value("options", "scoring", 0)), 0, 2) as Klondike.Scoring
	opt_timer = bool(cf.get_value("options", "timer", true))
	opt_autofinish = bool(cf.get_value("options", "autofinish", true))
	opt_back = clampi(int(cf.get_value("options", "back", 0)), 0, CardArt.BACKS.size() - 1)
	opt_sfx = bool(cf.get_value("options", "sfx", true))
	opt_music = bool(cf.get_value("options", "music", true))
	opt_tune = clampi(int(cf.get_value("options", "tune", 0)), 0, Audio.TUNES.size() - 1)
	opt_look = clampi(int(cf.get_value("options", "look", 1)), 0, LOOKS.size() - 1)


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("options", "draw", opt_draw)
	cf.set_value("options", "scoring", int(opt_scoring))
	cf.set_value("options", "timer", opt_timer)
	cf.set_value("options", "autofinish", opt_autofinish)
	cf.set_value("options", "back", opt_back)
	cf.set_value("options", "sfx", opt_sfx)
	cf.set_value("options", "music", opt_music)
	cf.set_value("options", "tune", opt_tune)
	cf.set_value("options", "look", opt_look)
	if modern:
		modern.save_cfg(cf)
	cf.save(SETTINGS_PATH)


func _settings_file() -> ConfigFile:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	return cf


func base_bottom_h() -> float:
	return 22.0 if opt_look == 1 else BOTTOM_H


func _stat(key: String) -> int:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	return int(cf.get_value("stats", key, 0))


func _record_win() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("stats", "won", int(cf.get_value("stats", "won", 0)) + 1)
	cf.save(SETTINGS_PATH)


## The instructions, with this computer's own shortcuts.
func _how_to() -> String:
	if not _is_mac():
		return HOW_TO
	return HOW_TO.replace("Ctrl+Z / Ctrl+Y", "Cmd+Z / Shift+Cmd+Z") \
		.replace("Right-click anywhere", "Right-click (or two-finger click) anywhere") \
		.replace("F2 new game", "Cmd+N new game")


const HOW_TO := """Build four foundation piles up by suit, Ace to King.

- Drag cards between the seven columns, building down in alternating colours.
- Only a King (or a run starting with one) can go into an empty column.
- Click the deck to turn cards. Click the empty deck spot to turn the pile over.
- Double-click a card to send it to its foundation.
- Right-click anywhere to send every card that can go up.

Rewind Ribbon
The slider at the bottom is your whole game, one notch per move. Drag it
back to any earlier moment and look around. Make a different move from
there and you branch off a new line; the old future is dropped.
Ctrl+Z / Ctrl+Y or the Left / Right arrow keys step one notch.

Keys: F2 new game, Space turns the deck, M music on/off.
Pick a different tune with Options > Next Tune."""

const ABOUT := """Soli 1.3
Classic Klondike solitaire. No ads, no accounts, no daily nags.
All cards are drawn in code; nothing is borrowed from any other game.

Games won on this computer: %d"""
