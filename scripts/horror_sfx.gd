extends RefCounted

const MIX_RATE: int = 22050
const AUDIO_EXTS: PackedStringArray = [".wav", ".ogg", ".mp3"]

static func load_audio_by_name(base_name: String) -> AudioStream:
	for ext in AUDIO_EXTS:
		var path := "res://assets/audio/%s%s" % [base_name, ext]
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is AudioStream:
				return res
	return null

static func load_folder_streams(folder_path: String) -> Array[AudioStream]:
	var result: Array[AudioStream] = []
	var dir := DirAccess.open(folder_path)
	if dir == null:
		return result
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and not file_name.ends_with(".import"):
			var low := file_name.to_lower()
			if low.ends_with(".wav") or low.ends_with(".ogg") or low.ends_with(".mp3"):
				var full_path := folder_path.path_join(file_name)
				if ResourceLoader.exists(full_path):
					var res := load(full_path)
					if res is AudioStream:
						result.append(res)
		file_name = dir.get_next()
	dir.list_dir_end()
	return result

static func create_glass_shatter_sound() -> AudioStreamWAV:
	var duration := 0.58
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var prev := 0.0
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var raw := randf_range(-1.0, 1.0)
		var hp := raw - prev * 0.86
		prev = raw
		var burst := hp * exp(-t * 11.0) * 0.85
		var tinkle := (sin(TAU * 3400.0 * t) + sin(TAU * 4750.0 * t) + sin(TAU * 6120.0 * t)) * exp(-t * 8.5) * 0.22
		var late := (1.0 if randf() < 0.08 else 0.0) * raw * exp(-t * 3.5) * 0.5
		var val := clampf(burst + tinkle + late, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_alarm_siren_sound() -> AudioStreamWAV:
	var duration := 1.6
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var sweep := 420.0 + sin(TAU * 0.625 * t) * 190.0
		var env := 0.85 if fmod(t, 0.8) < 0.62 else 0.15
		var tone := (sin(TAU * sweep * t) * 0.55 + sin(TAU * sweep * 1.5 * t) * 0.2) * env
		var val := clampf(tone * 0.72, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	var wav := _build_wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	return wav

static func create_power_down_sound() -> AudioStreamWAV:
	var duration := 1.4
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var freq := maxf(24.0, 180.0 * exp(-t * 1.7))
		var hum := sin(TAU * freq * t) * exp(-t * 1.2) * 0.8
		var click := randf_range(-1.0, 1.0) * exp(-t * 25.0) * 0.7
		var val := clampf(hum + click, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_radio_static_sound() -> AudioStreamWAV:
	var duration := 2.4
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var prev := 0.0
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var raw := randf_range(-1.0, 1.0)
		var bp := (raw - prev * 0.65)
		prev = raw
		var mod := 0.45 + 0.55 * absf(sin(TAU * 1.3 * t) * sin(TAU * 4.7 * t))
		var ghost := sin(TAU * (380.0 + sin(TAU * 3.1 * t) * 40.0) * t) * 0.08
		var val := clampf((bp * 0.24 * mod + ghost), -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	var wav := _build_wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	return wav

static func create_footstep_sound() -> AudioStreamWAV:
	var duration := 0.14
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var last_noise := 0.0
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var heel := sin(TAU * (78.0 - t * 240.0) * t) * exp(-t * 34.0) * 0.85
		last_noise = lerpf(last_noise, randf_range(-1.0, 1.0), 0.22)
		var grit := last_noise * exp(-t * 26.0) * 0.45
		var val := clampf((heel + grit) * 0.9, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_panting_sound() -> AudioStreamWAV:
	var duration := 0.46
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var env := sin(PI * clampf(t / duration, 0.0, 1.0))
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.24)
		var val := clampf(lp * env * 0.55, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_door_creak_sound() -> AudioStreamWAV:
	var duration := 0.55
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var env := sin(PI * clampf(t / duration, 0.0, 1.0))
		var freq := 210.0 + sin(TAU * 7.0 * t) * 55.0 + t * 90.0
		var creak := (sin(TAU * freq * t) * 0.45 + sin(TAU * freq * 2.02 * t) * 0.22) * env
		var latch := sin(TAU * 120.0 * t) * exp(-t * 28.0) * 0.5
		var val := clampf((creak + latch) * 0.85, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_monster_step_sound() -> AudioStreamWAV:
	var duration := 0.28
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var stomp := sin(TAU * (48.0 - t * 75.0) * t) * exp(-t * 14.0) * 1.1
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.18)
		var rumble := lp * exp(-t * 18.0) * 0.65
		var val := clampf(tanh(stomp + rumble), -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_monster_roar_sound() -> AudioStreamWAV:
	var duration := 1.2
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var env := clampf(t / 0.05, 0.0, 1.0) * exp(-t * 2.2)
		var growl := sin(TAU * (82.0 + sin(TAU * 24.0 * t) * 14.0) * t) * 0.8
		var scream := sin(TAU * (310.0 - t * 90.0 + sin(TAU * 38.0 * t) * 22.0) * t) * 0.55
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.35)
		var rasp := lp * 0.6
		var val := clampf(tanh((growl + scream + rasp) * env * 1.5), -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_heartbeat_sound() -> AudioStreamWAV:
	var duration := 0.42
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var lub := sin(TAU * 46.0 * t) * exp(-t * 22.0) * 0.95
		var dub := 0.0
		if t > 0.16:
			var t2 := t - 0.16
			dub = sin(TAU * 52.0 * t2) * exp(-t2 * 26.0) * 0.72
		var val := clampf((lub + dub) * 0.95, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_ambience_drone() -> AudioStreamWAV:
	var duration := 4.0
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var drone := sin(TAU * 42.0 * t) * 0.42 + sin(TAU * 43.5 * t) * 0.35 + sin(TAU * 63.0 * t) * 0.18
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.03)
		var val := clampf((drone * 0.55 + lp * 0.35) * 0.45, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	var wav := _build_wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	return wav

static func create_spark_sound() -> AudioStreamWAV:
	var duration := 0.5
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var env := exp(-t * 9.0)
		var pop := sin(TAU * 90.0 * t) * exp(-t * 35.0) * 0.9
		var crackle := randf_range(-1.0, 1.0) * (1.0 if randf() < 0.4 else 0.2)
		var val := clampf((pop + crackle * env * 0.85) * 0.9, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_door_slam_sound() -> AudioStreamWAV:
	var duration := 0.75
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var boom := sin(TAU * (58.0 - t * 32.0) * t) * exp(-t * 7.5) * 1.1
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.35)
		var slam := lp * exp(-t * 14.0) * 0.9
		var val := clampf(tanh(boom + slam), -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_stinger_sound() -> AudioStreamWAV:
	var duration := 1.15
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var env := clampf(t / 0.015, 0.0, 1.0) * exp(-t * 3.1)
		var sub := sin(TAU * (46.0 - t * 14.0) * t) * 0.95
		var screech := sin(TAU * (740.0 + sin(TAU * 18.0 * t) * 28.0) * t) * 0.45
		var clash := sin(TAU * 783.0 * t) * 0.4 + sin(TAU * 1110.0 * t) * 0.3
		var grit := randf_range(-1.0, 1.0) * 0.35
		var val := clampf(tanh((sub + screech + clash + grit) * env * 1.4), -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_pickup_sound() -> AudioStreamWAV:
	var duration := 0.28
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var ch1 := sin(TAU * 1320.0 * t) * exp(-t * 16.0) * 0.45
		var ch2 := sin(TAU * 1980.0 * t) * exp(-t * 22.0) * 0.35
		var click := randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.3
		var val := clampf((ch1 + ch2 + click) * 0.9, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_locked_door_sound() -> AudioStreamWAV:
	var duration := 0.32
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var r1 := sin(TAU * 140.0 * t) * exp(-t * 28.0) * 0.7
		var r2 := 0.0
		if t > 0.12:
			var t2 := t - 0.12
			r2 = sin(TAU * 165.0 * t2) * exp(-t2 * 30.0) * 0.6
		var metal := randf_range(-1.0, 1.0) * exp(-t * 20.0) * 0.25
		var val := clampf((r1 + r2 + metal) * 0.9, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_unlock_sound() -> AudioStreamWAV:
	var duration := 0.55
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var latch := sin(TAU * 420.0 * t) * exp(-t * 18.0) * 0.6
		var slide := sin(TAU * (180.0 + t * 140.0) * t) * exp(-t * 7.0) * 0.5
		var val := clampf((latch + slide) * 0.85, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_locker_sound() -> AudioStreamWAV:
	var duration := 0.38
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var creak := sin(TAU * (260.0 + sin(TAU * 14.0 * t) * 45.0) * t) * exp(-t * 9.0) * 0.38
		var clank := sin(TAU * 95.0 * t) * exp(-t * 24.0) * 0.65
		var val := clampf((creak + clank) * 0.85, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_paper_sound() -> AudioStreamWAV:
	var duration := 0.24
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var prev := 0.0
	for i in range(samples):
		var t := float(i) / MIX_RATE
		var env := sin(PI * clampf(t / duration, 0.0, 1.0))
		var raw := randf_range(-1.0, 1.0)
		var hp := raw - prev * 0.75
		prev = raw
		var val := clampf(hp * env * 0.45, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_metal_bang_sound() -> AudioStreamWAV:
	var duration := 0.7
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / float(MIX_RATE)
		var ring := sin(TAU * (210.0 + sin(TAU * 9.0 * t) * 18.0) * t) * exp(-t * 4.2) * 0.55
		var clang := sin(TAU * 740.0 * t) * exp(-t * 11.0) * 0.35
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.4)
		var hit := lp * exp(-t * 16.0) * 0.8
		var val := clampf(hit + ring + clang, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_water_drip_sound() -> AudioStreamWAV:
	var duration := 0.55
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / float(MIX_RATE)
		var drop := 0.0
		if t < 0.08:
			drop = sin(TAU * 980.0 * t) * exp(-t * 40.0) * 0.7
		var echo := 0.0
		if t > 0.16:
			var t2 := t - 0.16
			echo = sin(TAU * 640.0 * t2) * exp(-t2 * 14.0) * 0.28
		var val := clampf(drop + echo, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func create_low_rumble_sound() -> AudioStreamWAV:
	var duration := 1.6
	var samples := int(MIX_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / float(MIX_RATE)
		var env := sin(PI * clampf(t / duration, 0.0, 1.0))
		var sub := sin(TAU * (36.0 + sin(TAU * 0.7 * t) * 4.0) * t) * 0.7
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.05)
		var val := clampf((sub + lp * 0.35) * env * 0.85, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(val * 32767.0), -32768, 32767))
	return _build_wav(data)

static func play_distant_horror(parent: Node, world_pos: Vector3, kind: int) -> void:
	var stream: AudioStream
	if kind == 0:
		stream = create_metal_bang_sound()
	elif kind == 1:
		stream = create_water_drip_sound()
	else:
		stream = create_low_rumble_sound()
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.position = world_pos
	player.volume_db = -5.0
	player.unit_size = 7.0
	player.max_distance = 30.0
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

static func _build_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav
