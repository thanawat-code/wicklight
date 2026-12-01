class_name Sfx
extends RefCounted
## Procedural audio: every sound effect is synthesised at runtime (no audio files), plus a slow ambient
## music loop built on a worker thread. Static so any script can call Sfx.play("hit").
## A small pool of players lives under the scene tree root; each sound has a minimum gap so a horde
## can't spam it. Respects the Sound / Music settings in the save.

const RATE := 22050
const MUSIC_RATE := 11025
const POOL := 16

## name -> minimum seconds between plays
const GAP := {"shoot": 0.06, "hit": 0.035, "kill": 0.03, "xp": 0.03, "oil": 0.1, "hurt": 0.15,
	"click": 0.05, "warn": 1.5}

static var _streams := {}
static var _last := {}
static var _players: Array = []
static var _music_player: AudioStreamPlayer
static var _music_thread: Thread
static var _next := 0
static var played := 0           ## total sounds started (tests)


# ---------------------------------------------------------------- playback

static func play(name: String, volume_db := 0.0, pitch := 1.0) -> bool:
	if not _setting("sfx"):
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if GAP.has(name) and now - float(_last.get(name, -99.0)) < float(GAP[name]):
		return false
	_last[name] = now
	var stream := stream(name)
	if stream == null or not _ensure_pool():
		return false
	var p: AudioStreamPlayer = _players[_next]
	if not p.is_inside_tree():
		return false                 # pool is joining the tree this frame
	_next = (_next + 1) % POOL
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()
	played += 1
	return true


## Start the ambient loop (built in the background the first time).
static func music(on := true) -> void:
	if not _ensure_pool():
		return
	if not on or not _setting("music"):
		_music_player.stop()
		return
	if _music_player.playing:
		return
	if _streams.has("music"):
		if not _music_player.is_inside_tree():
			music.call_deferred(on)
			return
		_music_player.stream = _streams["music"]
		_music_player.play()
	elif _music_thread == null:
		_music_thread = Thread.new()
		_music_thread.start(_build_music_async)


static func _build_music_async() -> void:
	var s := _music()
	_streams["music"] = s
	_start_music_deferred.call_deferred()


static func _start_music_deferred() -> void:
	if _music_thread:
		_music_thread.wait_to_finish()
	if _setting("music") and _music_player and is_instance_valid(_music_player) and _music_player.is_inside_tree():
		_music_player.stream = _streams["music"]
		_music_player.play()


static func _ensure_pool() -> bool:
	if not _players.is_empty() and is_instance_valid(_players[0]):
		return true
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	_players.clear()
	var holder := Node.new()
	holder.name = "SfxPool"
	tree.root.add_child.call_deferred(holder)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		holder.add_child(p)
		_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -12.0
	holder.add_child(_music_player)
	return true


static func _setting(key: String) -> bool:
	return Save.setting(key)


# ---------------------------------------------------------------- synthesis

static func stream(name: String) -> AudioStreamWAV:
	if not _streams.has(name):
		var samples := _build(name)
		if samples.is_empty():
			return null
		_streams[name] = _wav(samples, RATE)
	return _streams[name]


static func names() -> Array:
	return ["shoot", "hit", "kill", "xp", "levelup", "hurt", "flare", "brazier", "chest", "evolve", "boss",
		"click", "deny", "oil", "warn"]


static func _build(name: String) -> PackedFloat32Array:
	match name:
		"shoot": return _tone(880, 620, 0.06, "square", 0.18)
		"hit": return _mix([_tone(0, 0, 0.035, "noise", 0.22), _tone(240, 160, 0.04, "tri", 0.2)])
		"kill": return _mix([_tone(500, 1100, 0.07, "square", 0.14), _tone(0, 0, 0.05, "noise", 0.12)])
		"xp": return _tone(1250, 1650, 0.05, "sine", 0.18)
		"levelup": return _seq([523, 659, 784, 1047], 0.075, "square", 0.16)
		"hurt": return _mix([_tone(190, 80, 0.18, "square", 0.22), _tone(0, 0, 0.1, "noise", 0.2)])
		"flare": return _mix([_tone(0, 0, 0.45, "noise", 0.28), _tone(140, 50, 0.5, "sine", 0.4)])
		"brazier": return _mix([_tone(660, 660, 0.7, "sine", 0.22), _tone(990, 990, 0.6, "sine", 0.14),
			_tone(1320, 1320, 0.4, "sine", 0.08)])
		"chest": return _seq([784, 988, 1175, 1568], 0.06, "tri", 0.2)
		"evolve": return _seq([392, 523, 659, 784, 1047, 1319], 0.08, "square", 0.15)
		"boss": return _tone(55, 48, 1.3, "saw", 0.3, 6.0)
		"click": return _tone(1000, 900, 0.03, "square", 0.12)
		"deny": return _seq([220, 160], 0.07, "square", 0.15)
		"oil": return _seq([300, 480], 0.06, "sine", 0.2)
		"warn": return _seq([880, 0, 880], 0.07, "tri", 0.12)
	return PackedFloat32Array()


## One tone: frequency glides f0 -> f1, quick attack, decay to silence. tremolo in Hz (0 = none).
static func _tone(f0: float, f1: float, dur: float, wave: String, vol: float, tremolo := 0.0,
		rate := RATE) -> PackedFloat32Array:
	var n := int(dur * rate)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var seed_v := 12345
	for i in n:
		var k := float(i) / n
		var f := lerpf(f0, f1, k)
		phase += f / rate
		var x := 0.0
		match wave:
			"sine": x = sin(TAU * phase)
			"square": x = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			"tri": x = 4.0 * absf(fmod(phase, 1.0) - 0.5) - 1.0
			"saw": x = 2.0 * fmod(phase, 1.0) - 1.0
			"noise":
				seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
				x = float(seed_v) / 0x3fffffff - 1.0
		var env := minf(1.0, i / (rate * 0.004)) * pow(1.0 - k, 1.6)
		if tremolo > 0.0:
			env *= 0.6 + 0.4 * sin(TAU * tremolo * i / rate)
		out[i] = x * env * vol
	return out


## Notes one after another (0 = rest).
static func _seq(freqs: Array, step: float, wave: String, vol: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for f in freqs:
		if f == 0:
			var rest := PackedFloat32Array()
			rest.resize(int(step * RATE))
			out.append_array(rest)
		else:
			out.append_array(_tone(f, f, step * 1.6, wave, vol).slice(0, int(step * RATE * 1.6)))
	return out


static func _mix(parts: Array) -> PackedFloat32Array:
	var n := 0
	for p in parts:
		n = maxi(n, p.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for p in parts:
		for i in p.size():
			out[i] += p[i]
	return out


## 16 s ambient loop: soft minor pads (Am F C G) with a slow plucked arpeggio.
static func _music() -> AudioStreamWAV:
	var r := MUSIC_RATE
	var bar := 4.0
	var chords := [[220.0, 261.6, 329.6], [174.6, 220.0, 261.6], [130.8, 196.0, 261.6], [196.0, 246.9, 293.7]]
	var n := int(bar * chords.size() * r)
	var out := PackedFloat32Array()
	out.resize(n)
	for c in chords.size():
		var start := int(c * bar * r)
		var len := int(bar * r)
		for v in chords[c]:
			var f: float = v
			for i in len:
				var k := float(i) / len
				var env := sin(PI * k)            # swell in and out, so bars blend
				out[start + i] += sin(TAU * f * i / r) * env * 0.06 + sin(TAU * f * 0.5 * i / r) * env * 0.03
		# plucks: chord tones an octave up, one every half second
		for step in 8:
			var f: float = chords[c][step % 3] * 2.0
			var s0 := start + int(step * 0.5 * r)
			var pl := int(0.45 * r)
			for i in pl:
				if s0 + i < n:
					out[s0 + i] += sin(TAU * f * i / r) * pow(1.0 - float(i) / pl, 3.0) * 0.05
	var w := _wav(out, r)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


static func _wav(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w
