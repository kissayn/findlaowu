class_name RSMusic
extends RefCounted
## 程序化合成的环境系背景音乐（与项目内音效一样，全部由代码生成，无外部素材）。
## 结构：暖 pad 和弦 + 柔和五声音阶拨弦旋律 + 低音，8 小节循环。
## 所有音符的衰减尾部都会按环形缓冲回卷到循环开头，因此首尾无缝衔接。

const RATE := 22050
const BPM := 76.0
const BEATS := 32
const TABLE_SIZE := 2048
const VERSION := 5
const CACHE_PATH := "user://roomshift_bgm.res"

const C4 := 261.63
const D4 := 293.66
const E4 := 329.63
const F4 := 349.23
const G4 := 392.0
const A4 := 440.0
const B4 := 493.88
const C5 := 523.25
const D5 := 587.33
const E5 := 659.25
const G5 := 783.99
const A5 := 880.0

## 每小节一个和弦（C → Am → F → G，循环两遍）。
## 音区整体抬到 C4 以上，低频交给低音轨，避免 pad 和低音在低中频打架。
const CHORDS := [
	[C4, E4, G4, C5],
	[C4, E4, A4, C5],
	[F4, A4, C5],
	[D4, G4, B4],
]
const BASS_ROOTS := [130.81, 110.0, 87.31, 98.0]
## 旋律：[起始拍, 频率, 时值(拍)]，C 大调五声音阶
const MELODY := [
	[0.0, E5, 1.5], [1.5, G5, 0.5], [2.0, A5, 1.0], [3.0, G5, 1.0],
	[4.0, E5, 1.0], [5.0, D5, 1.0], [6.0, C5, 2.0],
	[8.0, A4, 1.0], [9.0, C5, 1.0], [10.0, D5, 1.0], [11.0, E5, 1.0],
	[12.0, D5, 1.5], [13.5, C5, 0.5], [14.0, A4, 2.0],
	[16.0, E5, 1.0], [17.0, G5, 1.0], [18.0, A5, 2.0],
	[20.0, G5, 1.0], [21.0, E5, 1.0], [22.0, D5, 2.0],
	[24.0, C5, 1.0], [25.0, A4, 1.0], [26.0, C5, 1.0], [27.0, D5, 1.0],
	[28.0, G5, 1.5], [29.5, E5, 0.5], [30.0, D5, 2.0],
]

## 生成（或读取缓存）BGM 流。
static func make_stream() -> AudioStreamWAV:
	if ResourceLoader.exists(CACHE_PATH):
		var cached: Resource = ResourceLoader.load(CACHE_PATH)
		if cached is AudioStreamWAV and cached.get_meta("version", 0) == VERSION:
			return cached
	var stream := _synthesize()
	stream.set_meta("version", VERSION)
	ResourceSaver.save(stream, CACHE_PATH)
	return stream

static func _synthesize() -> AudioStreamWAV:
	var beat := 60.0 / BPM
	var count := int(RATE * BEATS * beat)
	var buf := PackedFloat32Array()
	buf.resize(count)

	# 波形表：一个周期内叠加若干次谐波，之后每采样只做查表。
	# pad 谐波收得较干净，减少低中频堆积带来的浑浊感。
	var pad_wave := _wave_table([1.0, 0.3, 0.1, 0.04])
	var pluck_wave := _wave_table([1.0, 0.35, 0.12, 0.05])
	var bass_wave := _wave_table([1.0, 0.22])

	# 包络表（按下标取用，超出后为 0）。
	var pad_env := _pad_env()
	var pluck_env := _decay_env(0.004, 2.4)
	var bass_env := _decay_env(0.04, 0.9)

	# pad：每小节一个和弦，尾音略延入下一小节衔接，但不拖沓。
	# 和弦内音符起音略微错开，弱化相位抵消，听感更透。
	for bar in 8:
		var voice := 0
		for freq: float in CHORDS[bar % 4]:
			_render(buf, pad_wave, pad_env, bar * 4.0 + voice * 0.03, 4.6, freq, 0.075)
			voice += 1

	# 低音：每小节根音两下，轻而稳。
	for bar in 8:
		var root: float = BASS_ROOTS[bar % 4]
		_render(buf, bass_wave, bass_env, bar * 4.0, 2.0, root, 0.15)
		_render(buf, bass_wave, bass_env, bar * 4.0 + 2.0, 2.0, root, 0.11)

	# 旋律：柔和拨弦，尾部自然衰减并回卷。
	for note: Array in MELODY:
		_render(buf, pluck_wave, pluck_env, note[0], note[2] + 6.0, note[1], 0.20)

	# 归一化并写为 16 位 PCM。
	var peak := 0.0
	for v in buf:
		peak = maxf(peak, absf(v))
	var scale := 0.82 / peak if peak > 0.0001 else 1.0
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(clampf(buf[i] * scale, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	return wav

## 叠加谐波生成一个周期的波形表。
static func _wave_table(harmonics: Array) -> PackedFloat32Array:
	var table := PackedFloat32Array()
	table.resize(TABLE_SIZE)
	var peak := 0.0
	for i in TABLE_SIZE:
		var t := TAU * float(i) / TABLE_SIZE
		var v := 0.0
		for h in harmonics.size():
			v += harmonics[h] * sin(t * (h + 1))
		table[i] = v
		peak = maxf(peak, absf(v))
	if peak > 0.0:
		for i in TABLE_SIZE:
			table[i] /= peak
	return table

## pad 包络：0.5s 起音、平段、结尾 0.7s 收尾，之后为 0。
static func _pad_env() -> PackedFloat32Array:
	var dur := 4.6 * 60.0 / BPM
	var n := int(RATE * dur)
	var env := PackedFloat32Array()
	env.resize(n + 1)
	for i in n:
		var t := float(i) / RATE
		var attack := minf(1.0, t / 0.5)
		var release := clampf((dur - t) / 0.7, 0.0, 1.0)
		env[i] = attack * release
	return env

## 通用衰减包络：短起音 + 指数衰减，衰减到 0.0005 后截断为 0。
static func _decay_env(attack: float, decay: float) -> PackedFloat32Array:
	var n := int(RATE * 4.0)
	var env := PackedFloat32Array()
	env.resize(n + 1)
	for i in n:
		var t := float(i) / RATE
		var v := minf(1.0, t / attack) * exp(-t * decay)
		env[i] = 0.0 if v < 0.0005 else v
	return env

## 把一个音符渲染进循环缓冲：超出循环长度的尾部回卷到开头，保证无缝。
static func _render(buf: PackedFloat32Array, wave: PackedFloat32Array, env: PackedFloat32Array, start_beat: float, dur_beats: float, freq: float, vol: float) -> void:
	var count := buf.size()
	var env_size := env.size()
	var start := (int(start_beat * 60.0 / BPM * RATE) % count + count) % count
	var total := int(dur_beats * 60.0 / BPM * RATE)
	var phase := 0.0
	var step := freq * TABLE_SIZE / RATE
	for i in total:
		var e := env[i] if i < env_size else 0.0
		if e > 0.0:
			buf[(start + i) % count] += wave[int(phase)] * e * vol
		phase += step
		if phase >= TABLE_SIZE:
			phase -= TABLE_SIZE
