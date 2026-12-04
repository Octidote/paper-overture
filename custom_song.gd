extends RefCounted

const HOP := 0.01
const MIN_BPM := 45.0
const MAX_BPM := 210.0
const MAX_BYTES := 100 * 1024 * 1024
const MAX_SECONDS := 900.0
const ANALYSIS_RATE := 8000.0
const DECODE_CHUNK := 4096

class Track extends RefCounted:
	var stream: AudioStream
	var title := ""
	var duration := 0.0
	var bpm := 112.0
	var offset := 0.0
	var beats := PackedFloat64Array()
	var automatic := false

	func apply_manual(new_bpm: float, first_beat: float) -> void:
		bpm = clampf(new_bpm, MIN_BPM, MAX_BPM)
		var period := 60.0 / bpm
		offset = fposmod(first_beat, period)
		beats.clear()
		for index in range(ceili(duration / period)):
			var at := offset + index * period
			if at < duration:
				beats.append(at)
		if beats.size() > 2 and duration + beats[0] - beats[-1] < period * 0.47:
			beats.resize(beats.size() - 1)
		automatic = false

	func beat_at(index: int) -> float:
		var cycle := floori(float(index) / beats.size())
		return cycle * duration + beats[posmod(index, beats.size())]

	func nearest_beat(time: float) -> int:
		var cycle := floori(time / duration)
		var next := cycle * beats.size() + beats.bsearch(time - cycle * duration)
		return next if beat_at(next) - time <= time - beat_at(next - 1) else next - 1

	func ruler(time: float) -> float:
		var index := nearest_beat(time)
		var center := beat_at(index)
		var neighbor := beat_at(index - 1 if time < center else index + 1)
		return 0.5 + (time - center) / absf(neighbor - center)

	func set_loop() -> void:
		if stream is AudioStreamWAV:
			stream.loop_begin = 0
			stream.loop_end = roundi(duration * stream.mix_rate)
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		elif stream is AudioStreamOggVorbis:
			stream.loop_offset = 0.0
			stream.loop = true
		elif stream is AudioStreamMP3:
			stream.loop_offset = 0.0
			stream.loop = true

static func analyse(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() == 0:
		return {"error": "无法读取这段音乐。"}
	if file.get_length() > MAX_BYTES:
		return {"error": "请选择不超过 100 MB 的音乐。"}
	var bytes := file.get_buffer(file.get_length())
	var stream: AudioStream
	match path.get_extension().to_lower():
		"mp3": stream = AudioStreamMP3.load_from_buffer(bytes)
		"ogg": stream = AudioStreamOggVorbis.load_from_buffer(bytes)
		"wav": stream = AudioStreamWAV.load_from_buffer(bytes)
	if stream == null or not is_finite(stream.get_length()) or stream.get_length() < 4.0:
		return {"error": "请选择至少 4 秒的有效 MP3、WAV 或 Ogg Vorbis 音乐。"}
	if stream.get_length() > MAX_SECONDS:
		return {"error": "请选择 15 分钟以内的音乐。"}
	var track := Track.new()
	track.stream = stream
	track.title = path.get_file()
	track.duration = stream.get_length()
	track.apply_manual(112.0, 0.0)
	var onsets := _onsets(stream, track.duration)
	var estimate := _tempo(onsets)
	if not estimate.is_empty():
		var period: float = estimate.period
		var start: float = estimate.start
		track.bpm = 60.0 / (period * HOP)
		track.offset = start * HOP
		track.beats = _follow(onsets, period, start, track.duration)
		track.automatic = track.beats.size() >= 2
		if track.automatic:
			track.offset = track.beats[0]
		else:
			track.apply_manual(track.bpm, track.offset)
	track.set_loop()
	return {"track": track}

static func _onsets(stream: AudioStream, duration: float) -> PackedFloat32Array:
	var playback := stream.instantiate_playback()
	if playback == null:
		return PackedFloat32Array()
	var speed := AudioServer.get_mix_rate() / ANALYSIS_RATE
	var hop_samples := roundi(ANALYSIS_RATE * HOP)
	var remaining := ceili(duration * ANALYSIS_RATE)
	var count := 0
	var low := Vector2.ZERO
	var middle := Vector2.ZERO
	var energy := Vector3.ZERO
	var previous := Vector3.ZERO
	var envelope := PackedFloat32Array()
	playback.start()
	while remaining > 0:
		var block := playback.mix_audio(speed, mini(remaining, DECODE_CHUNK))
		if block.is_empty():
			break
		remaining -= block.size()
		for sample: Vector2 in block:
			low += (sample - low) * 0.13
			middle += (sample - middle) * 0.48
			energy += Vector3(low.length_squared(), (middle - low).length_squared(), (sample - middle).length_squared())
			count += 1
			if count < hop_samples:
				continue
			var bands := Vector3(log(1.0 + energy.x * 30.0), log(1.0 + energy.y * 70.0),
				log(1.0 + energy.z * 110.0))
			var change := (bands - previous).max(Vector3.ZERO)
			envelope.append(change.dot(Vector3(1.4, 1.0, 0.75)))
			previous = bands
			energy = Vector3.ZERO
			count = 0
	playback.stop()
	var baseline := 0.0
	for index in range(envelope.size()):
		var strength := envelope[index]
		baseline = lerpf(baseline, strength, 0.07)
		envelope[index] = maxf(0.0, strength - baseline * 1.18)
	return envelope

static func _tempo(onsets: PackedFloat32Array) -> Dictionary:
	var end := mini(onsets.size(), roundi(75.0 / HOP))
	var start := 0
	while start < end and onsets[start] < 0.015:
		start += 1
	var power := 0.0
	for index in range(start, end):
		power += onsets[index] * onsets[index]
	if end - start < 350 or power < 0.04:
		return {}
	var shortest := 60.0 / MAX_BPM / HOP
	var longest := 60.0 / MIN_BPM / HOP
	var low := roundi(shortest)
	var high := roundi(longest)
	var best_lag := 0
	var best_score := 0.0
	for lag in range(low, high + 1):
		var score := 0.0
		for index in range(start + lag + 1, end):
			var neighbor := maxf(onsets[index - lag], 0.8 * maxf(onsets[index - lag - 1], onsets[index - lag + 1]))
			score += onsets[index] * neighbor
		var bpm := 60.0 / (lag * HOP)
		score *= lerpf(1.0, 0.89, minf(1.0, absf(log(bpm / 113.0)) * 1.2))
		if score > best_score:
			best_lag = lag
			best_score = score
	if best_score / power < 0.18:
		return {}
	# Fit the phase on the strongest onsets, with fractional hops to avoid drift between hits.
	var fit_end := mini(end - 1, start + 3200)
	var best_phase := 0.0
	var best_period := float(best_lag)
	var best_fit := 0.0
	for step in range(-8, 9):
		var period := clampf(best_lag + step * 0.20, shortest, longest)
		for phase in range(ceili(period)):
			var score := 0.0
			var at := float(start + phase)
			while at < fit_end:
				var index := roundi(at)
				for shift in range(-3, 4):
					if index + shift >= 0 and index + shift < end:
						score += onsets[index + shift] * (1.0 - absf(shift) * 0.18)
				at += period
			if score > best_fit:
				best_fit = score
				best_period = period
				best_phase = fposmod(start + phase, period)
	return {"period": best_period, "start": best_phase}

static func _follow(onsets: PackedFloat32Array, period: float, start: float, duration: float) -> PackedFloat64Array:
	var beats := PackedFloat64Array()
	var width := roundi(period * 0.19)
	var average := 0.0
	for strength in onsets:
		average += strength
	average /= float(onsets.size())
	var next := start
	var pace := period
	var previous_peak := -1
	while next * HOP < duration:
		var center := roundi(next)
		var peak := -1
		var peak_score := maxf(0.012, average * 2.7)
		for index in range(maxi(0, center - width), mini(onsets.size(), center + width + 1)):
			var score := onsets[index] * (1.0 - 0.55 * absf(index - center) / maxf(1.0, width))
			if score > peak_score:
				peak_score = score
				peak = index
		var at := next
		if peak >= 0:
			at = lerpf(next, peak, 0.74)
			var gap := peak - previous_peak
			if previous_peak >= 0 and gap > period * 0.79 and gap < period * 1.21:
				pace = lerpf(pace, gap, 0.20)
			previous_peak = peak
		# The envelope describes the chunk ending at this hop.
		beats.append(clampf(at * HOP + HOP * 0.5, 0.0, duration - 0.001))
		next = at + pace
	if beats.size() > 2 and duration + beats[0] - beats[-1] < period * HOP * 0.47:
		beats.resize(beats.size() - 1)
	return beats
