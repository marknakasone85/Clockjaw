extends Node
## Builds every one of the forest's own sounds and checks there's something in them. --out=/folder also writes .wav files.

func _ready() -> void:
	var bad := 0
	var n := 0
	var t0 := Time.get_ticks_msec()
	for k: String in Sfx.SOUNDS:
		if int(Sfx.SOUNDS[k][0]) != 5:
			continue
		for v in int(Sfx.SOUNDS[k][1]):
			var t := Time.get_ticks_msec()
			var b: PackedFloat32Array = Sfx.raw(k, v)
			var peak := 0.0
			var sum := 0.0
			var ok := b.size() > 100
			for x in b:
				if not is_finite(x):
					ok = false
				peak = maxf(peak, absf(x))
				sum += x * x
			ok = ok and peak > 0.2 and peak <= 1.0
			n += 1
			bad += 0 if ok else 1
			if v == 0 or not ok:
				print("%s %-12s %.1f s  peak %.2f  loud %.3f  %d ms" % ["ok    " if ok else "FAILED", k, b.size() / float(Sfx.SOUNDS[k][2]), peak, sqrt(sum / maxi(1, b.size())), Time.get_ticks_msec() - t])
			if Settings.has_arg("out"):
				Sfx.S.to_wav(b, Sfx.SOUNDS[k][2]).save_to_wav("%s/%s_%d.wav" % [Settings.arg("out"), k, v])
	print("RESULT sounds: %d ok, %d FAILED (%d ms)" % [n - bad, bad, Time.get_ticks_msec() - t0])
	get_tree().quit()
