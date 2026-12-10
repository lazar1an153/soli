extends Control

## Soli Modern Edition(TM): an opt-in parody of what free-to-play solitaire
## turned into. Gemz, energy, a battle pass, paywalled undo, banner ads and an
## ad before every deal, all for invented products. Nothing here is real:
## no purchases, no network, no accounts. Options > Modern Edition turns it
## all off again, for free, forever.

const PixelArt = preload("res://scripts/pixel_art.gd")
const Art = preload("res://scripts/ads_art.gd")

const UNDO_COST := 3
const CRATE_COST := 30
const PASS_COST := 950
const ENERGY_MAX := 5
const XP_PER_TIER := 40
const OFFER_EVERY := 30

# loud "modern app" palette, on purpose clashing with the wood and gold
const BG := Color8(46, 18, 84)
const BG2 := Color8(84, 34, 146)
const HOT := Color8(240, 50, 170)
const LIME := Color8(80, 214, 72)
const LIME2 := Color8(26, 120, 40)
const YEL := Color8(255, 214, 40)
const WHITE := Color8(255, 252, 240)
const DIM := Color8(190, 170, 230)
const FLASH := [Color8(240, 50, 170), Color8(255, 214, 40), Color8(80, 214, 72),
	Color8(110, 230, 245)]

var main: Node
var enabled := false
var pixel := true
var s := 1                  # pixel-unit scale: 1 in the pixel look, 3 in classic

# fake economy (saved)
var gems := 25
var energy := ENERGY_MAX
var xp := 0
var streak := 1
var premium_pass := false
var crates := 0

var moves_since_offer := 0
var offer_index := 0
var ad_index := 0

var _modals: Array = []
var _flashers: Array = []    # StyleBoxFlat borders that cycle colours
var _t := 0.0

var hud: HBoxContainer
var hud_parent: HBoxContainer
var pass_button: Button
var banner: PanelContainer
var banner_art: TextureRect
var banner_label: Label
var banner_t := 0.0
var banner_i := 0

var _ads: Array = []         # ads on screen, newest last; only the top one counts down


func setup(m: Node, hud_box: HBoxContainer) -> void:
	main = m
	hud_parent = hud_box
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Rebuild everything for the current look. Safe to call any time no modal
## is open.
func set_look(px: bool) -> void:
	pixel = px
	s = 1 if px else 3
	theme = main.pixel_theme if px else null
	if hud:
		hud.queue_free()
		hud = null
	if banner:
		banner.queue_free()
		banner = null
	if not enabled:
		return
	_build_hud()
	_build_banner()
	_refresh_hud()


func banner_height() -> float:
	return (26.0 if pixel else 66.0) if enabled else 0.0


func is_blocking() -> bool:
	return not _modals.is_empty()


func _f1() -> int:
	return 8 if pixel else 17


func _f2() -> int:
	return 16 if pixel else 34


# ------------------------------------------------------------- save / load

func load_cfg(cf: ConfigFile) -> void:
	enabled = bool(cf.get_value("modern", "enabled", false))
	gems = int(cf.get_value("modern", "gems", 25))
	energy = clampi(int(cf.get_value("modern", "energy", ENERGY_MAX)), 0, ENERGY_MAX)
	xp = maxi(0, int(cf.get_value("modern", "xp", 0)))
	streak = maxi(1, int(cf.get_value("modern", "streak", 1)))
	premium_pass = bool(cf.get_value("modern", "premium_pass", false))
	crates = int(cf.get_value("modern", "crates", 0))


func save_cfg(cf: ConfigFile) -> void:
	cf.set_value("modern", "enabled", enabled)
	cf.set_value("modern", "gems", gems)
	cf.set_value("modern", "energy", energy)
	cf.set_value("modern", "xp", xp)
	cf.set_value("modern", "streak", streak)
	cf.set_value("modern", "premium_pass", premium_pass)
	cf.set_value("modern", "crates", crates)


# ------------------------------------------------------- turning it on/off

func toggle() -> void:
	if not enabled:
		enabled = true
		main._apply_look()
		popup("WELCOME TO SOLI MODERN EDITION(TM)",
			"By continuing you agree to watch ads for products that don't exist, "
			+ "and to buy Gemz that don't exist with money that never leaves your pocket.\n\n"
			+ "Nothing here is real, nothing is for sale and nothing goes online. "
			+ "Here are 25 free Gemz to get you hooked.",
			[["I AGREE", func(): _after_welcome(), true],
			["I AGREE (BUT LOUDER)", func(): _after_welcome(), true]],
			"gem")
	else:
		popup("ARE YOU SURE?",
			"If you leave Modern Edition you will lose:\n- your %d day streak\n- %d Gemz\n- Tier %d of the Soli Pass\n- the ads you love" \
				% [streak, gems, tier()],
			[["NO, I LOVE ADS", Callable(), true],
			["yes, give me my game back", func(): _turn_off()]],
			"trophy")


func _after_welcome() -> void:
	main.audio.play("cash")
	main.new_game()


func _turn_off() -> void:
	enabled = false
	main._apply_look()
	main._save_settings()
	main._update_ui()
	main._flash("Ahh. Peace and quiet.")


# ------------------------------------------------------------ game hooks

## Called instead of dealing. Runs the pre-deal ad gauntlet, then `deal`.
func before_deal(deal: Callable) -> void:
	if energy <= 0:
		popup("OUT OF ENERGY!",
			"Each deal costs 1 Energy. Yours refills in 23h 59m 59s.\n\n"
			+ "Or watch a short ad (or two) to refill it right now!",
			[["WATCH AD", func(): show_ads(1, func(): _refill_and(deal)), true],
			["BUY ENERGY DRINK (40 GEMZ)", func(): _buy_drink(deal)],
			["wait 24 hours", func(): main._flash("See you tomorrow, then. (Or just press F2.)")]],
			"heart")
		return
	energy -= 1
	_refresh_hud()
	show_ads(randi_range(1, 2), deal)


func _refill_and(deal: Callable) -> void:
	energy = ENERGY_MAX
	_spend_energy_and(deal)


func _buy_drink(deal: Callable) -> void:
	if spend(40, "Energy Drink"):
		_refill_and(deal)


func _refill() -> void:
	energy = ENERGY_MAX
	_refresh_hud()


func _spend_energy_and(deal: Callable) -> void:
	energy -= 1
	_refresh_hud()
	deal.call()


## An ad at launch, because of course.
func launch() -> void:
	if enabled:
		show_ads(1, func(): _daily_streak())


func _daily_streak() -> void:
	popup("DAILY LOGIN BONUS!",
		"Day %d streak! Here is 1 Gem.\nCome back tomorrow or lose EVERYTHING." % streak,
		[["CLAIM 1 GEM", func(): add_gems(1), true],
		["WATCH AD TO CLAIM 2", func(): show_ads(1, func(): add_gems(2))]],
		"gem")


func try_undo() -> bool:
	if not enabled:
		return true
	if spend(UNDO_COST, "Premium Undo(TM)"):
		return true
	return false


func on_move() -> void:
	if not enabled:
		return
	_add_xp(1)
	moves_since_offer += 1
	if moves_since_offer >= OFFER_EVERY and not is_blocking() and not main.autofinishing:
		moves_since_offer = 0
		_next_offer()


func on_win() -> void:
	if not enabled:
		return
	await get_tree().create_timer(2.5).timeout
	if not enabled or not main.celebrating:
		return
	popup("EPIC VICTORY!",
		"You earned 5 Gemz and 25 XP.\nWatch an ad to DOUBLE it?",
		[["WATCH AD (X2)", func(): show_ads(1, func(): _reward(10, 50)), true],
		["claim 1x like a loser", func(): _reward(5, 25)],
		["SHARE WITH 0 FRIENDS", func(): main._flash("Shared with nobody. Nice.")]],
		"trophy")


# ------------------------------------------------------------ economy

func _reward(g: int, x: int) -> void:
	_add_xp(x)
	add_gems(g)


func tier() -> int:
	return mini(xp / XP_PER_TIER + 1, Art.PASS_REWARDS.size())


func _add_xp(n: int) -> void:
	var before := tier()
	xp += n
	if tier() > before:
		main._flash("SOLI PASS TIER %d! Unlocked: %s" % [tier(), Art.PASS_REWARDS[tier() - 1]])
		main.audio.play("cash")
	_refresh_hud()


func add_gems(n: int) -> void:
	gems += n
	main.audio.play("cash")
	main._flash("+%d Gemz! (worth nothing)" % n)
	_refresh_hud()
	main._save_settings()


## Spend Gemz on something, or get sent to the shop.
func spend(n: int, what: String) -> bool:
	if gems >= n:
		gems -= n
		main._flash("%s: -%d Gemz" % [what, n])
		main.audio.play("cash")
		_refresh_hud()
		return true
	shop("NOT ENOUGH GEMZ! %s costs %d. You have %d." % [what, n, gems])
	return false


func _fake_purchase(what: String) -> void:
	popup("PURCHASE FAILED SUCCESSFULLY",
		"Thanks for trying to buy %s!\n\nSoli is a parody, so nothing was charged and nothing ever will be. " % what
		+ "Watch an ad for 15 free Gemz instead?",
		[["WATCH AD", func(): show_ads(1, func(): add_gems(15)), true],
		["no thanks, i hate free stuff", Callable()]],
		"gem")


# ------------------------------------------------------------ screens

func shop(reason := "") -> void:
	var rows: Array = []
	for item in Art.SHOP:
		var tag: String = item[3]
		rows.append(["%s  %d GEMZ  %s%s" % [item[0], item[1], item[2],
			("  [" + tag + "]") if tag != "" else ""],
			func(): _fake_purchase(item[0])])
	rows.append(["MYSTERY CRATE  (%d GEMZ)" % CRATE_COST, func(): _open_crate()])
	rows.append(["REMOVE ADS  $9.99 / MONTH", func(): _remove_ads()])
	rows.append(["WATCH AD FOR 15 FREE GEMZ", func(): show_ads(1, func(): add_gems(15))])
	var body := ""
	if reason != "":
		body = reason + "\n\n"
	body += "You have %d Gemz.\n*Best value is not a value." % gems
	popup("GEM SHOP", body, [["CLOSE", Callable()]], "gem", rows)


func _open_crate() -> void:
	if not spend(CRATE_COST, "Mystery Crate"):
		return
	crates += 1
	var loot: Array = Art.LOOT[randi() % Art.LOOT.size()]
	popup("CRATE OPENED!",
		"You got:\n%s\n(%s)\n\nCrates opened: %d. The next one is probably the good one." \
			% [loot[0], loot[1], crates],
		[["OPEN ANOTHER", func(): _open_crate(), true], ["COOL", Callable()]],
		"crate")


func _remove_ads() -> void:
	popup("REMOVE ADS?",
		"Soli Premium removes ads for just $9.99 a month!\n"
		+ "(Soli Premium has ads too, just fewer, and they are premium ads.)\n\n"
		+ "Real talk: Options > Modern Edition turns all of this off for free.",
		[["SUBSCRIBE", func(): _fake_purchase("Soli Premium"), true], ["maybe later", Callable()]],
		"air")


func battle_pass() -> void:
	var t := tier()
	var into := xp % XP_PER_TIER
	var filled := int(round(16.0 * into / XP_PER_TIER))
	var bar := "[" + "=".repeat(filled) + "-".repeat(16 - filled) + "]"
	var lines := "SEASON 1: THE GRIND\nTier %d   XP %s %d/%d\n\n" % [t, bar, into, XP_PER_TIER]
	for i in range(maxi(0, t - 2), mini(Art.PASS_REWARDS.size(), t + 3)):
		var mark := "GOT" if i < t else "   "
		lines += "%s  T%d  %s%s\n" % [mark, i + 1, Art.PASS_REWARDS[i],
			"" if premium_pass or i % 2 == 0 else "  [PREMIUM]"]
	lines += "\nEarn XP by moving cards. Or by paying."
	popup("SOLI PASS", lines,
		[["PREMIUM PASS (%d GEMZ)" % PASS_COST, func(): _buy_pass(), true],
		["SKIP 10 TIERS  $24.99", func(): _fake_purchase("10 tier skips")],
		["CLOSE", Callable()]],
		"trophy")


func _buy_pass() -> void:
	if spend(PASS_COST, "Premium Pass"):
		premium_pass = true


const OFFERS := [
	["LIMITED TIME OFFER!", "60 Gemz for $9.99 $9.99!\nThat's 0% off!\nOffer ends in 00:04:59 (it never ends).",
		"gem", "BUY NOW"],
	["ENJOYING SOLI?", "Rate us 5 stars! Every button below is 5 stars.",
		"trophy", "RATE"],
	["YOUR GEMZ ARE EXPIRING", "Your Gemz will expire in 3 days unless you spend them.\n(They won't. But you didn't know that.)",
		"gem", "SPEND THEM"],
	["SIGN IN TO SOLI CLOUD(TM)", "Sync your solitaire across all 0 of your devices!",
		"toaster", "SIGN IN"],
	["WE UPDATED OUR TERMS", "By continuing to breathe you agree to the new Terms of Service (412 pages).",
		"brick", "I AGREE"],
	["NEW CARD BACKS IN STORE!", "Card back: Beige. Card back: Slightly Darker Beige.\nOnly 400 Gemz each.",
		"crate", "VISIT STORE"],
]


func _next_offer() -> void:
	var o: Array = OFFERS[offer_index % OFFERS.size()]
	offer_index += 1
	var title: String = o[0]
	var buttons: Array = []
	match title:
		"ENJOYING SOLI?":
			for i in 5:
				buttons.append(["*****" if i == 0 else "%d STAR%s" % [5 - i, "" if i == 4 else "S"],
					func(): main._flash("Thanks for your 5 star review!"), i == 0])
			popup(title, o[1], buttons, o[2])
			return
		"SIGN IN TO SOLI CLOUD(TM)":
			buttons = [["SIGN IN", func(): popup("SIGN IN",
					"Soli accounts don't exist. That's the point of Soli.", [["OK", Callable(), true]],
					"rock"), true],
				["maybe later", Callable()],
				["remind me every 5 minutes", func(): main._flash("Will do!")]]
		"WE UPDATED OUR TERMS":
			buttons = [["I AGREE", Callable(), true], ["I ALSO AGREE", Callable(), true]]
		_:
			buttons = [[o[3], func(): shop(), true], ["no thanks", Callable()]]
	popup(title, o[1], buttons, o[2])


# ---------------------------------------------------------------- HUD

func _hud_button(text: String, icon: Texture2D, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = icon
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var n := _box(BG2, HOT, 1 if pixel else 2, 0)
	n.content_margin_left = 2 * s
	n.content_margin_right = 2 * s
	n.content_margin_top = 0 if pixel else 2
	n.content_margin_bottom = 0 if pixel else 2
	var h := n.duplicate()
	h.bg_color = HOT
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("hover_pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_constant_override("h_separation", s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, WHITE)
	b.add_theme_font_size_override("font_size", _f1() if pixel else 14)
	b.pressed.connect(func(): if not is_blocking(): cb.call())
	return b


func _build_hud() -> void:
	hud = HBoxContainer.new()
	hud.add_theme_constant_override("separation", 2 * s)
	hud_parent.add_child(hud)
	hud_parent.move_child(hud, 3)
	hud.add_child(_hud_button("0 +", Art.texture(Art.GEM_SMALL, 1 if pixel else 2), func(): shop()))
	hud.add_child(_hud_button("5", Art.texture(Art.HEART_SMALL, 1 if pixel else 2),
		func(): popup("ENERGY",
			"You have %d/%d Energy. Every deal costs 1.\nIt refills in 23h 59m. Or now, with an ad." \
				% [energy, ENERGY_MAX],
			[["WATCH AD", func(): show_ads(1, func(): _refill()), true],
			["CLOSE", Callable()]], "heart")))
	pass_button = _hud_button("PASS", Art.texture(Art.STAR_SMALL, 1 if pixel else 2),
		func(): battle_pass())
	hud.add_child(pass_button)
	hud.add_child(_hud_button("SHOP", null, func(): shop()))


func _refresh_hud() -> void:
	if not hud:
		return
	var kids := hud.get_children()
	(kids[0] as Button).text = "%d +" % gems
	(kids[1] as Button).text = "%d/%d" % [energy, ENERGY_MAX]
	pass_button.text = "T%d" % tier()


func _build_banner() -> void:
	banner = PanelContainer.new()
	var sb := _box(Color8(250, 250, 250), HOT, 1 if pixel else 2, 2 * s)
	_flashers.append(sb)
	banner.add_theme_stylebox_override("panel", sb)
	banner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	var base: float = main.base_bottom_h()
	banner.offset_bottom = -base
	banner.offset_top = -base - banner_height()
	banner.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(banner)
	move_child(banner, 0)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4 * s)
	banner.add_child(hb)
	var tag := Label.new()
	tag.text = "AD"
	tag.add_theme_color_override("font_color", Color.BLACK)
	var tb := _box(YEL, Color.BLACK, 0, s)
	tag.add_theme_stylebox_override("normal", tb)
	tag.add_theme_font_size_override("font_size", _f1())
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(tag)
	banner_art = TextureRect.new()
	banner_art.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	banner_art.custom_minimum_size = Vector2(16, 16) * s
	hb.add_child(banner_art)
	banner_label = Label.new()
	banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	banner_label.add_theme_color_override("font_color", BG)
	banner_label.add_theme_font_size_override("font_size", _f1())
	banner_label.clip_text = true
	hb.add_child(banner_label)
	var close := Button.new()
	close.text = "x"
	close.flat = true
	close.focus_mode = Control.FOCUS_NONE
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	close.add_theme_color_override("font_hover_color", HOT)
	close.add_theme_font_size_override("font_size", _f1())
	close.tooltip_text = "Remove ads"
	close.pressed.connect(func(): if not is_blocking(): _remove_ads())
	hb.add_child(close)
	banner_i = randi() % Art.BANNERS.size()
	_show_banner()


func _show_banner() -> void:
	var b: Array = Art.BANNERS[banner_i % Art.BANNERS.size()]
	banner_art.texture = Art.texture(Art.SPRITES[b[0]], s)
	banner_label.text = b[1]
	banner_t = 0.0


# ---------------------------------------------------------------- ads

## Play `count` interstitial ads back to back, then call `done`.
func show_ads(count: int, done: Callable) -> void:
	_show_ad(1, count, done)


func _show_ad(n: int, count: int, done: Callable) -> void:
	var ad: Array = Art.ADS[ad_index % Art.ADS.size()]
	ad_index += 1 + randi() % 3
	var root := _modal_base(Color(0, 0, 0, 0.82))
	var w := 300 * s if pixel else 760
	var panel := PanelContainer.new()
	var sb := _box(BG, HOT, 2 * s if pixel else 4, 8 * s if pixel else 18)
	_flashers.append(sb)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size.x = w
	root.get_child(1).add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4 * s if pixel else 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)
	var top := Label.new()
	top.text = "ADVERTISEMENT  -  AD %d OF %d" % [n, count]
	top.add_theme_color_override("font_color", DIM)
	top.add_theme_font_size_override("font_size", _f1())
	vb.add_child(top)
	vb.add_child(_label(ad[1], _f2(), YEL))
	var art := Bobber.new()
	art.tex = Art.texture(Art.SPRITES[ad[0]], 1)
	art.k = 4 * s if pixel else 8
	art.custom_minimum_size = Vector2(16, 18) * art.k
	vb.add_child(art)
	vb.add_child(_label(ad[2], _f1(), WHITE, w - 20 * s))
	vb.add_child(_label(ad[3], _f2() if pixel else 28, LIME))
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6 * s)
	vb.add_child(hb)
	var note := _label("", _f1(), HOT)
	var buy := _button("BUY NOW", true)
	buy.pressed.connect(func():
		note.text = "Nothing to buy. It's a joke. Keep watching!"
		main.audio.play("bad"))
	hb.add_child(buy)
	var rm := _button("REMOVE ADS", false)
	rm.pressed.connect(func(): _remove_ads())
	hb.add_child(rm)
	vb.add_child(note)
	vb.add_child(_label("Not a real product. Nothing here is for sale. Soli Modern Edition is a parody.",
		_f1(), DIM, w - 20 * s))

	var skip := _button("SKIP IN 5", false)
	skip.disabled = true
	skip.add_theme_font_size_override("font_size", _f1())
	root.add_child(skip)
	var cd := 5.0 if n == 1 else 3.0
	var state := {"root": root, "panel": panel, "skip": skip, "left": cd, "n": n,
		"count": count, "done": done, "dodged": false, "rewound": randf() < 0.35, "corner": 1,
		"unskippable": n > 1}
	_ads.append(state)
	skip.pressed.connect(_on_skip.bind(state))
	main.audio.play("jingle")


func _on_skip(a: Dictionary) -> void:
	if a.left > 0.0:
		return
	if not a.dodged and randf() < 0.45:
		a.dodged = true
		a.corner = 0
		main.audio.play("bad")
		(a.skip as Button).text = "OOPS! >"
		return
	_ads.erase(a)
	close(a.root)
	if a.n < a.count:
		_show_ad(a.n + 1, a.count, a.done)
	elif a.done.is_valid():
		a.done.call()


func _process(delta: float) -> void:
	_t += delta
	var fc: Color = FLASH[int(_t * 4.0) % FLASH.size()]
	for sb in _flashers:
		if is_instance_valid(sb):
			(sb as StyleBoxFlat).border_color = fc
	if banner:
		banner_t += delta
		if banner_t > 7.0:
			banner_i += 1
			_show_banner()
	if not _ads.is_empty():
		var top: Dictionary = _ads[-1]
		if _modals.size() > 0 and _modals[-1] == top.root:
			_tick_ad(top, delta)


func _tick_ad(_ad: Dictionary, delta: float) -> void:
	var skip: Button = _ad.skip
	var prev: float = _ad.left
	_ad.left = maxf(0.0, prev - delta)
	if _ad.rewound and prev > 1.0 and _ad.left <= 1.0:
		_ad.rewound = false
		_ad.left = 3.0
		skip.text = "BUFFERING..."
	elif _ad.left > 0.0:
		if skip.text != "BUFFERING..." or _ad.left < 2.0:
			skip.text = ("UNSKIPPABLE %d" if _ad.unskippable else "SKIP IN %d") % ceili(_ad.left)
		skip.disabled = true
	elif skip.disabled:
		skip.disabled = false
		skip.text = "SKIP AD >"
	# park the skip button on a corner of the ad, tiny, as tradition demands
	var pr: Rect2 = (_ad.panel as Control).get_global_rect()
	var bs := skip.get_combined_minimum_size()
	skip.size = bs
	var y := pr.position.y - bs.y - 2 * s
	if _ad.corner == 1:
		skip.position = Vector2(pr.end.x - bs.x, y)
	else:
		skip.position = Vector2(pr.position.x, y)


# ------------------------------------------------------------- popups

## A modal popup. buttons: [[text, callable, highlighted?], ...]. Each button
## closes the popup first, then runs its callable. `rows` adds a vertical list
## of wide buttons (the shop).
func popup(title: String, body: String, buttons: Array, art := "", rows: Array = []) -> Control:
	var root := _modal_base(Color(0, 0, 0, 0.6))
	var w := 280 * s if pixel else 700
	var panel := PanelContainer.new()
	var sb := _box(BG, HOT, 2 * s if pixel else 4, 8 * s if pixel else 18)
	_flashers.append(sb)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size.x = w
	root.get_child(1).add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4 * s if pixel else 10)
	panel.add_child(vb)
	vb.add_child(_label(title, _f2() if title.length() < 22 else _f1(), YEL))
	if art != "":
		var b := Bobber.new()
		b.tex = Art.texture(Art.HEART_SMALL if art == "heart" else Art.SPRITES[art],
			2 if art == "heart" else 1)
		b.k = 2 * s if pixel else 5
		b.custom_minimum_size = Vector2(16, 18) * b.k
		vb.add_child(b)
	vb.add_child(_label(body, _f1(), WHITE, w - 20 * s))
	for r in rows:
		var rb := _button(r[0], false)
		rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var cb: Callable = r[1]
		rb.pressed.connect(func():
			close(root)
			cb.call())
		vb.add_child(rb)
	var bf := HFlowContainer.new()
	bf.alignment = FlowContainer.ALIGNMENT_CENTER
	bf.add_theme_constant_override("h_separation", 4 * s)
	bf.add_theme_constant_override("v_separation", 3 * s)
	vb.add_child(bf)
	for b in buttons:
		var btn := _button(b[0], b.size() > 2 and b[2])
		var cb: Callable = b[1]
		btn.pressed.connect(func():
			close(root)
			if cb.is_valid():
				cb.call())
		bf.add_child(btn)
	main.audio.play("jingle" if _modals.size() == 1 else "pick")
	return root


func close(root: Control) -> void:
	_modals.erase(root)
	if is_instance_valid(root):
		root.queue_free()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _modal_base(dim: Color) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = dim
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	add_child(root)
	_modals.append(root)
	return root


func _box(bg: Color, border: Color, bw: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = false
	if not pixel:
		sb.set_corner_radius_all(10)
	return sb


func _label(text: String, size: int, col: Color, wrap_w := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", size)
	if wrap_w > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap_w
	return l


func _button(text: String, hot: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var n := _box(LIME if hot else BG2, LIME2 if hot else DIM, 1 if pixel else 2, 3 * s)
	n.content_margin_top = 2 * s if pixel else 6
	n.content_margin_bottom = 2 * s if pixel else 6
	n.content_margin_left = 5 * s
	n.content_margin_right = 5 * s
	var h := n.duplicate()
	h.bg_color = HOT
	var d := n.duplicate()
	d.bg_color = Color8(60, 50, 80)
	d.border_color = Color8(90, 80, 110)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("hover_pressed", h)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var fc := Color.BLACK if hot else WHITE
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", WHITE)
	b.add_theme_color_override("font_pressed_color", WHITE)
	b.add_theme_color_override("font_hover_pressed_color", WHITE)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.add_theme_font_size_override("font_size", _f1())
	return b


## A sprite that bobs up and down like it really wants your money.
class Bobber extends Control:
	var tex: Texture2D
	var k := 4
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		if not tex:
			return
		var sz := tex.get_size() * k
		var bob := roundf(sin(t * 5.0) * k * 0.5)
		draw_texture_rect(tex, Rect2(Vector2(roundf((size.x - sz.x) / 2.0), k + bob), sz), false)
