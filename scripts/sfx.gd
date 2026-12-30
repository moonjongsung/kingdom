class_name Sfx
extends Node
## 짧은 효과음을 코드로 합성한다. 소리 파일이 필요 없다. M 키로 끈다.

const RATE := 22050
var sounds := {}
var players: Array[AudioStreamPlayer] = []
var last := {}
var muted := false

func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = -12
		add_child(p)
		players.append(p)
	#                 길이  시작  끝 Hz  잡음  음량
	sounds = {
		"slash": _make(0.07, 900, 300, 0.8, 0.25),
		"bow": _make(0.06, 700, 1100, 0.3, 0.18),
		"cast": _make(0.14, 420, 760, 0.1, 0.22),
		"boom": _make(0.35, 140, 40, 0.75, 0.8),
		"die": _make(0.12, 320, 90, 0.4, 0.3),
		"raise": _make(0.2, 180, 420, 0.1, 0.25),
		"wall": _make(0.1, 120, 70, 0.6, 0.5),
		"click": _make(0.04, 660, 660, 0.0, 0.35),
		"place": _make(0.12, 220, 330, 0.2, 0.5),
		"level": _tune([523, 659, 784]),
		"win": _tune([523, 659, 784, 1047]),
		"lose": _tune([392, 330, 262, 196]),
		"horn": _tune([196, 294, 294]),
	}

func _make(length: float, f0: float, f1: float, noise: float, vol: float) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var hold := 0.0
	for i in n:
		var k := float(i) / n
		phase += lerpf(f0, f1, k) / RATE
		if i % 5 == 0: hold = randf_range(-1, 1)
		var sq := 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		var v := lerpf(sq * 0.6, hold, noise) * vol * (1.0 - k) * (1.0 - k)
		data.encode_s16(i * 2, int(clampf(v, -1, 1) * 30000))
	return _wav(data)

func _tune(notes: Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	var each := int(0.1 * RATE)
	data.resize(each * (notes.size() + 1) * 2)
	for i in each * (notes.size() + 1):
		var idx := mini(i / each, notes.size() - 1)
		var k := float(i - idx * each) / (each * (2 if idx == notes.size() - 1 else 1))
		var tri := absf(fmod(i * float(notes[idx]) / RATE, 1.0) * 4.0 - 2.0) - 1.0
		data.encode_s16(i * 2, int(tri * 0.5 * (1.0 - k) * 30000))
	return _wav(data)

func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s

func play(id: String) -> void:
	if muted or not sounds.has(id): return
	var now := Time.get_ticks_msec()
	if now - last.get(id, -1000) < 60: return  # 같은 소리가 한꺼번에 겹치지 않게
	last[id] = now
	for p in players:
		if not p.playing:
			p.stream = sounds[id]
			p.pitch_scale = randf_range(0.92, 1.08) if sounds[id].data.size() < 16000 else 1.0
			p.play()
			return
