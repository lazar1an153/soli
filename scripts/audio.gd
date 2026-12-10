extends Node
## Every sound in Soli is synthesized here at startup: square, triangle and
## noise voices like an old sound chip. No audio files ship with the game.
## Music is original, composed by a small seeded generator over hand-picked
## chord progressions, and rendered on a worker thread.

const RATE := 22050

signal music_ready

var sfx_enabled := true
var music_enabled := true
var tune_index := 0

var _sfx: Dictionary = {}
var _players: Array = []
var _next_player := 0
var _music_player: AudioStreamPlayer
var _tunes: Array = []          # rendered AudioStreamWAV, filled by the worker
var _tune_names: Array = []
var _last_tick := 0
var _quitting := false

# Each tune: name, tempo, key root (MIDI), scale, chords (root offset from key,
# chord intervals), lead seed. Chords are one bar each, 8 bars, played twice
# with a varied second half.
const MAJOR := [0, 2, 4, 5, 7, 9, 11]
const MINOR := [0, 2, 3, 5, 7, 8, 10]
const MAJ := [0, 4, 7]
const MIN := [0, 3, 7]
const TUNES := [
	{"name": "Green Felt", "bpm": 126, "key": 60, "scale": MAJOR, "seed": 11,
		"chords": [[0, MAJ], [9, MIN], [5, MAJ], [7, MAJ], [0, MAJ], [9, MIN], [2, MIN], [7, MAJ]]},
	{"name": "Vegas After Dark", "bpm": 108, "key": 57, "scale": MINOR, "seed": 29,
		"chords": [[0, MIN], [8, MAJ], [3, MAJ], [10, MAJ], [0, MIN], [8, MAJ], [10, MAJ], [7, MAJ]]},
	{"name": "Shuffle Up", "bpm": 144, "key": 65, "scale": MAJOR, "seed": 7,
		"chords": [[0, MAJ], [9, MIN], [5, MAJ], [7, MAJ], [2, MIN], [7, MAJ], [5, MAJ], [7, MAJ]]},
]

# Lead rhythms: [start step, length] within a 16-step bar.
const RHYTHMS := [
	[[0, 3], [4, 2], [6, 2], [8, 4], [12, 2], [14, 2]],
	[[0, 2], [2, 2], [4, 4], [10, 2], [12, 4]],
	[[0, 6], [6, 2], [8, 2], [10, 2], [12, 4]],
	[[0, 2], [3, 3], [6, 2], [8, 6], [14, 2]],
]
const CADENCE := [[0, 4], [4, 4], [8, 8]]


func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -15.0
	add_child(_music_player)
	_build_sfx()
	for t in TUNES:
		_tune_names.append(t.name)
	WorkerThreadPool.add_task(_render_all_tunes)


func _exit_tree() -> void:
	_quitting = true


func play(name: String) -> void:
	if not sfx_enabled or not _sfx.has(name):
		return
	if name == "tick":  # scrubbing can fire this a lot
		var now := Time.get_ticks_msec()
		if now - _last_tick < 45:
			return
		_last_tick = now
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _sfx[name]
	p.play()


func set_music(on: bool) -> void:
	music_enabled = on
	_update_music()


func next_tune() -> String:
	tune_index = (tune_index + 1) % TUNES.size()
	_music_player.stop()
	_update_music()
	return _tune_names[tune_index]


func tune_name() -> String:
	return _tune_names[tune_index]


func _update_music() -> void:
	if not music_enabled:
		_music_player.stop()
		return
	if tune_index >= _tunes.size() or _tunes[tune_index] == null:
		return  # still rendering; _on_tunes_rendered will start it
	if _music_player.stream != _tunes[tune_index] or not _music_player.playing:
		_music_player.stream = _tunes[tune_index]
		_music_player.play()


# ------------------------------------------------------------------ voices

static func _midi_hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


static func _wave(kind: int, ph: float) -> float:
	var f := ph - floorf(ph)
	match kind:
		0:
			return 1.0 if f < 0.5 else -1.0   # square 50%
		1:
			return 1.0 if f < 0.25 else -1.0  # square 25%
		2:
			return 1.0 if f < 0.125 else -1.0 # square 12.5%
		_:
			return 4.0 * absf(f - 0.5) - 1.0  # triangle


## Add a pitched note into buf. decay is the exponential decay rate (1/s).
static func _note(buf: PackedFloat32Array, start: float, dur: float, hz: float, kind: int,
		vol: float, decay: float, slide := 0.0, vib := 0.0) -> void:
	var s0 := int(start * RATE)
	var n := int(dur * RATE)
	var ph := 0.0
	for i in n:
		var idx := s0 + i
		if idx >= buf.size():
			break
		var t := float(i) / RATE
		var f := hz * (1.0 + slide * t)
		if vib > 0.0 and t > 0.12:
			f *= 1.0 + vib * sin(TAU * 5.5 * t)
		ph += f / RATE
		var env := vol * exp(-t * decay)
		env *= minf(1.0, t * 400.0)                      # 2.5 ms attack
		env *= minf(1.0, float(n - i) / (RATE * 0.01))   # 10 ms release
		buf[idx] += _wave(kind, ph) * env


static func _noise(buf: PackedFloat32Array, start: float, dur: float, vol: float, decay: float,
		rng: RandomNumberGenerator, bright := false) -> void:
	var s0 := int(start * RATE)
	var n := int(dur * RATE)
	var prev := 0.0
	var hold := 0.0
	for i in n:
		var idx := s0 + i
		if idx >= buf.size():
			break
		if i % (1 if bright else 3) == 0:  # sample-and-hold gives that crunchy chip noise
			hold = rng.randf() * 2.0 - 1.0
		var v := hold - prev if bright else hold
		prev = hold
		var t := float(i) / RATE
		buf[idx] += v * vol * exp(-t * decay)


static func _kick(buf: PackedFloat32Array, start: float, vol: float) -> void:
	var s0 := int(start * RATE)
	var n := int(0.16 * RATE)
	var ph := 0.0
	for i in n:
		var idx := s0 + i
		if idx >= buf.size():
			break
		var t := float(i) / RATE
		ph += lerpf(140.0, 42.0, minf(1.0, t / 0.1)) / RATE
		buf[idx] += _wave(3, ph) * vol * exp(-t * 22.0)


static func _to_wav(buf: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		var x := buf[i] * 0.8
		var v := clampf(x / (1.0 + absf(x) * 0.25), -1.0, 1.0)  # gentle soft clip
		bytes.encode_s16(i * 2, int(v * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w


static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


# --------------------------------------------------------------- effects

func _build_sfx() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var b: PackedFloat32Array

	b = _buf(0.05)  # pick up: tiny bright click
	_noise(b, 0, 0.04, 0.35, 90.0, rng, true)
	_note(b, 0, 0.03, 1800, 1, 0.12, 80.0)
	_sfx.pick = _to_wav(b)

	b = _buf(0.09)  # put down: soft thump
	_noise(b, 0, 0.06, 0.45, 60.0, rng)
	_note(b, 0, 0.08, 140, 3, 0.5, 40.0, -0.8)
	_sfx.place = _to_wav(b)

	b = _buf(0.08)  # turn a card from the deck: swish
	_noise(b, 0, 0.07, 0.3, 35.0, rng, true)
	_note(b, 0.0, 0.05, 900, 2, 0.1, 50.0, 2.0)
	_sfx.draw = _to_wav(b)

	b = _buf(0.22)  # card goes home: rising two-note blip
	_note(b, 0.0, 0.08, _midi_hz(88), 1, 0.28, 12.0)
	_note(b, 0.07, 0.15, _midi_hz(95), 1, 0.28, 14.0)
	_sfx.home = _to_wav(b)

	b = _buf(0.24)  # nope
	_note(b, 0.0, 0.1, _midi_hz(50), 0, 0.22, 8.0)
	_note(b, 0.1, 0.13, _midi_hz(46), 0, 0.22, 10.0)
	_sfx.bad = _to_wav(b)

	b = _buf(0.55)  # shuffle / deal: a riffle of ticks
	for i in 14:
		var t := i * 0.034 + rng.randf() * 0.01
		_noise(b, t, 0.03, 0.3 * (1.0 - i / 18.0), 110.0, rng, true)
	_sfx.shuffle = _to_wav(b)

	b = _buf(0.03)  # rewind ribbon notch
	_note(b, 0, 0.025, 2400, 2, 0.12, 120.0)
	_sfx.tick = _to_wav(b)

	b = _buf(1.6)  # win fanfare
	var fan := [72, 76, 79, 84, 79, 84, 88]
	for i in fan.size():
		_note(b, i * 0.09, 0.2 if i < fan.size() - 1 else 0.9, _midi_hz(fan[i]), 1, 0.25, 4.0,
			0.0, 0.01 if i == fan.size() - 1 else 0.0)
	for m in [60, 64, 67]:
		_note(b, 0.63, 0.9, _midi_hz(m), 3, 0.22, 2.5)
	_kick(b, 0.63, 0.5)
	_sfx.win = _to_wav(b)

	b = _buf(0.45)  # ka-ching (Modern Edition)
	_noise(b, 0, 0.05, 0.3, 70.0, rng, true)
	_note(b, 0.04, 0.12, _midi_hz(96), 1, 0.22, 10.0)
	_note(b, 0.1, 0.32, _midi_hz(100), 1, 0.22, 6.0, 0.0, 0.01)
	_sfx.cash = _to_wav(b)

	b = _buf(0.75)  # cheesy ad sting (Modern Edition)
	var sting := [79, 84, 88, 91, 96]
	for i in sting.size():
		_note(b, i * 0.07, 0.12 if i < sting.size() - 1 else 0.4, _midi_hz(sting[i]), 0, 0.18,
			6.0)
	_note(b, 0.28, 0.4, _midi_hz(60), 3, 0.25, 4.0)
	_sfx.jingle = _to_wav(b)


# ------------------------------------------------------------------ music

func _render_all_tunes() -> void:
	for t in TUNES:
		if _quitting:
			return
		var w := _render_tune(t)
		if _quitting:
			return
		call_deferred("_on_tune_rendered", w)


func _on_tune_rendered(w: AudioStreamWAV) -> void:
	_tunes.append(w)
	if _tunes.size() == tune_index + 1:
		_update_music()
	if _tunes.size() == TUNES.size():
		music_ready.emit()


static func _render_tune(tune: Dictionary) -> AudioStreamWAV:
	var step: float = 60.0 / float(tune.bpm) / 4.0   # 16th note
	var chords: Array = tune.chords
	var bars := chords.size() * 2
	var buf := _buf(bars * 16 * step)
	var rng := RandomNumberGenerator.new()
	rng.seed = tune.seed
	var key: int = tune.key
	var scale: Array = tune.scale
	var lead := _compose_lead(tune, rng)

	for bar in bars:
		var ch: Array = chords[bar % chords.size()]
		var root: int = key + ch[0]
		var ivs: Array = ch[1]
		var t0: float = bar * 16 * step
		# bass: triangle, root / octave bounce on 8ths
		var pat := [0, 0, 12, 0, 0, 12, 7, 12]
		for i in 8:
			_note(buf, t0 + i * 2 * step, step * 1.8, _midi_hz(root - 24 + pat[i]), 3, 0.42, 3.0)
		# arpeggio: quiet, fast, chord tones climbing
		var arp := [0, 1, 2, 1]
		for i in 16:
			var iv: int = ivs[arp[i % 4]] + (12 if i % 8 >= 4 else 0)
			_note(buf, t0 + i * step, step * 0.9, _midi_hz(root + iv), 2, 0.06, 10.0)
		# drums
		for i in 16:
			var t: float = t0 + i * step
			if i == 0 or i == 8 or (i == 10 and bar % 2 == 1):
				_kick(buf, t, 0.55)
			if i == 4 or i == 12:
				_noise(buf, t, 0.12, 0.28, 24.0, rng)
			if i % 2 == 0:
				_noise(buf, t, 0.03, 0.12 if i % 4 == 2 else 0.07, 70.0, rng, true)
		if bar == bars - 1:
			_noise(buf, t0 + 14 * step, 0.2, 0.22, 14.0, rng)  # little fill before the loop
	for n in lead:
		_note(buf, n[0] * step, n[1] * step * 0.95, _midi_hz(n[2]), 1, 0.2, 2.2, 0.0, 0.008)
	# echo channel: the lead an octave down, softer, half a beat late
	for n in lead:
		_note(buf, (n[0] + 3) * step, n[1] * step * 0.8, _midi_hz(n[2] - 12), 0, 0.05, 4.0)
	return _to_wav(buf, true)


## Lead melody: [step, length, midi]. Rhythms repeat as motifs; pitches are
## picked from chord tones on strong beats and scale steps in between.
static func _compose_lead(tune: Dictionary, rng: RandomNumberGenerator) -> Array:
	var chords: Array = tune.chords
	var key: int = tune.key
	var scale: Array = tune.scale
	var out: Array = []
	var prev := key + 12
	var motif := [rng.randi_range(0, 3), rng.randi_range(0, 3)]
	for half in 2:
		for b in chords.size():
			var bar := half * chords.size() + b
			var ch: Array = chords[b]
			var root: int = key + ch[0]
			var rhythm: Array
			if b == chords.size() - 1:
				rhythm = CADENCE
			elif half == 1 and b >= 4:
				rhythm = RHYTHMS[(motif[b % 2] + 1) % RHYTHMS.size()]
			else:
				rhythm = RHYTHMS[motif[b % 2]]
			for r in rhythm:
				var st: int = r[0]
				var strong := st % 4 == 0
				var cands: Array = []
				for o in [0, 12, 24]:
					if strong:
						for iv in ch[1]:
							cands.append(root + iv + o)
					else:
						for d in scale:
							cands.append(key + d + o)
				# stay roughly in the C5..C6 range and move by small steps
				var best := prev
				var best_score := 1e9
				for c in cands:
					if c < key + 5 or c > key + 21:
						continue
					var dist := absf(c - prev)
					var score := absf(dist - rng.randf_range(1.0, 5.0)) + (8.0 if c == prev else 0.0)
					if score < best_score:
						best_score = score
						best = c
				if b == chords.size() - 1 and r == rhythm.back():
					best = key + 12 if half == 1 else root + 12 + ch[1][1]
				out.append([bar * 16 + st, r[1], best])
				prev = best
	return out
