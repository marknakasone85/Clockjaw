extends RefCounted
## The forest's own sounds, all made in code: Clockjaw's ticking, bells and voices, its footsteps, the axe, the harpoon,
## the elevator, birds and crickets. make(name, variant, rate, rng) returns finished samples; clock_tick, clock_hunt, reel, lift,
## birds and crickets are loops.

const S := preload("res://scripts/audio/synth.gd")
const M := preload("res://scripts/audio/sounds_monster.gd")
const W := preload("res://scripts/audio/sounds_weapons.gd")
const RADIO := preload("res://scripts/audio/radio_voice.gd")
const CAVE := preload("res://scripts/audio/sounds_cave.gd")
const WORDS := ["What time. Is it?", "You are. Late.", "No more. Sleeping.", "Time. To get. Up.", "I. Hear. You.", "Tick. Tock. Tick. Tock."]


static func make(name: String, v: int, rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	match name:
		"clock_wail": return wail(rate, rng, v)
		"clock_blast": return blast(rate, rng)
		"clock_chirp": return chirp(rate, rng)
		"clock_voice": return voice(rate, rng, v)
		"clock_hunt": return hunt(rate, rng)
		"clock_tick": return tick(rate, rng)
		"clock_wake": return wake(rate, rng, v)
		"light_shriek": return shriek(rate, rng)
		"giant_step": return giant_step(rate, rng, 1.0)
		"giant_hand": return giant_step(rate, rng, 0.55)
		"chop": return chop(rate, rng)
		"harpoon": return harpoon(rate, rng)
		"hook_hit": return hook_hit(rate, rng)
		"reel": return reel(rate, rng)
		"zip": return zip(rate, rng)
		"lift": return lift(rate, rng)
		"button": return button(rate, rng)
		"creak": return creak(rate, rng)
		"faker": return faker(rate, rng)
		"birds": return birds(rate, rng)
		"crickets": return crickets(rate, rng)
		"owl": return owl(rate, rng)
		"crow": return crow(rate, rng)
		"twig": return twig(rate, rng)
		"noise_box": return noise_box(rate, rng)
		"cry": return cry(rate, rng, v)
		"hum_big": return hum_big(rate, rng)
		"boss_roar": return boss_roar(rate, rng)
		"quake": return quake(rate, rng)
		"gulp": return gulp(rate, rng)
		"happy": return happy(rate, rng)
	return CAVE.make(name, v, rate, rng)          # (or it's one from down in the caves)


static func pf(a: Array) -> PackedFloat32Array:
	return PackedFloat32Array(a)


## One blow on one of his bells: big, cracked, a bit out of tune with itself. f: how high.
static func _bell(b: PackedFloat32Array, rate: int, at: float, gain: float, f: float, tau: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	b = S.ring(b, rate, at, gain, pf([f * 0.5, 0.35, tau * 1.3, f, 1.0, tau, f * 1.013, 0.6, tau * 0.8, f * 2.07, 0.65, tau * 0.6, f * 2.76, 0.5, tau * 0.45, f * 4.1, 0.32, tau * 0.28, f * 5.43, 0.2, tau * 0.18]))
	return S.burst(b, rate, at, gain * 0.5, 0.0005, 0.006, minf(6000.0, rate * 0.4), 2200.0, 500.0, rng)


## Far through the trees: a clock striking. Something's wrong with it: it's slow, and the last one's flat.
static func wail(rate: int, rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var n: int = [3, 4, 3][v % 3]
	var f: float = [196.0, 174.6, 207.7][v % 3]
	var b := S.make(n * 1.7 + 4.2, rate)
	for i in n:
		var at := 0.1 + i * 1.7 + (0.22 if i == n - 1 else 0.0)
		var k := f * (0.93 if i == n - 1 else 1.0)
		b = _bell(b, rate, at, 1.0, k, 1.5, rng)
		b = S.thump(b, rate, at, 0.7, k * 0.6, k * 0.25, 0.05, 0.003, 0.5)
	b = S.lowpass(b, rate, 2400.0, 1)
	b = S.echo(b, rate, 0.41, 0.4, 1100.0)
	return S.finish(b, rate, 0.89, 1.5, 50.0)


## He's found you: the hammer goes mad between the bells, and there's a roar behind it.
static func blast(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.94, 1.08)
	var b := S.make(3.6, rate)
	var at := 0.05
	var i := 0
	while at < 2.6:                                      # faster and faster, then it runs down
		b = _bell(b, rate, at, rng.randf_range(0.7, 1.0), (640.0 if i % 2 == 0 else 742.0) * j, 0.32, rng)
		at += lerpf(0.075, 0.042, clampf(at / 1.0, 0.0, 1.0)) if at < 2.2 else 0.1
		i += 1
	var c := S.make(3.6, rate)
	c = M.voice(c, rate, 0.0, 2.9, 1.0, pf([0.0, 90.0 * j, 0.25, 210.0 * j, 1.2, 180.0 * j, 2.0, 230.0 * j, 2.9, 70.0]), [560.0, 760.0, 3.0, 1.0],
		[1500.0, 1200.0, 5.0, 0.9], 41.0, 0.8, 0.5, 0.09, 7.0, 0.05, pf([0.0, 0.0, 0.1, 1.0, 1.6, 0.9, 2.4, 0.7, 2.9, 0.0]), rng)
	b = S.mix(S.normalize(b), S.normalize(c), rate, 0.05, 0.85)
	b = S.echo(b, rate, 0.21, 0.28, 1800.0)
	return S.finish(b, rate, 0.92, 2.8, 60.0)


## He's heard something: the ticking stops with a clunk, and a spring lets go inside him.
static func chirp(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.5, rate)
	b = _click(b, rate, 0.0, 1.0, 0.8, rng)
	var f := rng.randf_range(150.0, 190.0)
	for i in 9:                                          # boi-oi-oing
		b = S.ring(b, rate, 0.1 + i * 0.075, 0.55 * pow(0.78, i), pf([f * (1.0 + 0.07 * (i % 2)), 1.0, 0.07, f * 3.1, 0.5, 0.05, f * 5.7, 0.35, 0.04]))
	b = S.crackle(b, rate, 0.1, 0.9, 0.35, 26, 0.004, 3200.0, rng, 0.6)          # (rust)
	return S.finish(b, rate, 0.86, 1.5, 60.0)


## One tick: a tooth of a big old gear dropping on a pawl. low: a tock.
static func _click(b: PackedFloat32Array, rate: int, at: float, gain: float, low: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	b = S.burst(b, rate, at, gain, 0.0004, 0.007, 7000.0, 2500.0, 700.0, rng)
	b = S.ring(b, rate, at, gain * 0.8, pf([1720.0 * low, 0.8, 0.035, 2650.0 * low, 0.6, 0.022, 640.0 * low, 0.9, 0.05, 4100.0 * low, 0.3, 0.012]))
	b = S.thump(b, rate, at, gain * 0.9, 190.0 * low, 95.0 * low, 0.02, 0.001, 0.05)
	b = S.burst(b, rate, at + 0.034, gain * 0.35, 0.0004, 0.005, 5200.0, 2000.0, 700.0, rng)
	return b


## Tick. Tock. A loop, one second long. When it stops, he's heard you.
static func tick(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := rate
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 420.0, 1)
	for i in n:
		b[i] *= 0.02
	for k in 2:
		var c := S.make(0.45, rate)
		c = _click(c, rate, 0.0, 1.0, 1.0 if k == 0 else 0.78, rng)
		c = S.ring(c, rate, 0.004, 0.16, pf([311.0 if k == 0 else 262.0, 1.0, 0.16, 640.0, 0.5, 0.1]))          # (the bells hum along)
		b = S.add_wrapped(b, c, int(k * 0.5 * rate) + 40, 0.9)
	return S.finish_loop(b, 0.9)


## "WAKE UP": a voice made of a clock's works. Two mouths at once, the second one lower and a little behind.
static func wake(rate: int, rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var pitch: float = [92.0, 84.0, 100.0][v % 3]
	var slow: float = [1.0, 1.15, 0.94][v % 3]
	var b := _say_wake_up(rate, pitch, slow, 1.0, rng)
	var c := _say_wake_up(rate, pitch * 0.505, slow * 1.02, 0.93, rng)
	b = S.mix(S.normalize(b), S.normalize(c), rate, 0.012, 0.5)
	var long := b.size()
	b.resize(long + int(1.1 * rate))
	b = S.ring(b, rate, 0.02, 0.09, pf([196.0, 1.0, 1.4, 405.0, 0.5, 0.8, 541.0, 0.4, 0.6]))
	b = S.echo(b, rate, 0.19, 0.22, 1700.0)
	return S.finish(b, rate, 0.92, 1.9, 70.0)


## The words, the way a mouth makes them: [time, throat 0..1, breath 0..1, how open the first, second, third (Hz)].
const WAKE_UP := [
	[0.00, 0.0, 0.0, 290.0, 610.0, 2200.0], [0.07, 0.7, 0.0, 300.0, 640.0, 2200.0], [0.15, 0.85, 0.0, 330.0, 780.0, 2250.0],          # w
	[0.27, 1.0, 0.0, 530.0, 1780.0, 2480.0], [0.42, 1.0, 0.0, 470.0, 1980.0, 2560.0], [0.60, 0.95, 0.0, 330.0, 2220.0, 2800.0],          # ay
	[0.67, 0.55, 0.0, 280.0, 2200.0, 2450.0], [0.70, 0.0, 0.0, 250.0, 2150.0, 2350.0], [0.785, 0.0, 0.0, 300.0, 2000.0, 2500.0],          # k: shut
	[0.79, 0.0, 1.0, 350.0, 1900.0, 2500.0], [0.82, 0.0, 0.55, 450.0, 1700.0, 2450.0], [0.87, 0.0, 0.1, 600.0, 1300.0, 2400.0], [0.96, 0.0, 0.0, 640.0, 1200.0, 2400.0],          # and lets go
	[0.985, 1.0, 0.0, 660.0, 1200.0, 2400.0], [1.18, 1.0, 0.0, 690.0, 1190.0, 2400.0], [1.30, 0.9, 0.0, 600.0, 1080.0, 2300.0],          # u
	[1.345, 0.4, 0.0, 380.0, 850.0, 2150.0], [1.36, 0.0, 0.0, 300.0, 800.0, 2100.0], [1.465, 0.0, 0.0, 300.0, 800.0, 2100.0],          # p: shut
	[1.47, 0.0, 0.8, 420.0, 900.0, 2100.0], [1.50, 0.0, 0.3, 450.0, 950.0, 2100.0], [1.58, 0.0, 0.0, 450.0, 950.0, 2100.0]]

static func _say_wake_up(rate: int, pitch: float, slow: float, mouth: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(1.62 * slow * rate)
	var b := S.make(1.62 * slow, rate)
	var ph := 0.0
	var seg := 0
	var y := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var wide := [75.0, 100.0, 150.0, 260.0]
	var k1 := PackedFloat32Array([0, 0, 0, 0])
	var k2 := PackedFloat32Array([0, 0, 0, 0])
	var throat := 0.0
	var breath := 0.0
	var last := 0.0
	var f0 := pitch
	for i in n:
		var t := i / float(rate) / slow
		while seg < WAKE_UP.size() - 2 and t >= float(WAKE_UP[seg + 1][0]):
			seg += 1
		if i % 24 == 0:
			var a: Array = WAKE_UP[seg]
			var c: Array = WAKE_UP[seg + 1]
			var k := clampf((t - float(a[0])) / maxf(float(c[0]) - float(a[0]), 0.001), 0.0, 1.0)
			throat = lerpf(a[1], c[1], k)
			breath = lerpf(a[2], c[2], k)
			for f in 4:
				var hz := (lerpf(a[3 + f], c[3 + f], k) if f < 3 else 3450.0) * mouth
				var rr := exp(-PI * float(wide[f]) / rate)
				k1[f] = 2.0 * rr * cos(TAU * minf(hz, rate * 0.45) / rate)
				k2[f] = -rr * rr
			f0 = pitch * (1.12 - 0.1 * t if t < 0.9 else 1.26 - 0.32 * (t - 0.95)) * (1.0 + rng.randf_range(-0.012, 0.012))          # ("up" is higher, and falls)
		ph += f0 / rate
		if ph >= 1.0:
			ph -= 1.0
		var g := 0.0                                      # the folds: open, shut with a snap
		if ph < 0.42:
			g = 0.5 - 0.5 * cos(PI * ph / 0.42)
		elif ph < 0.56:
			g = cos(PI * 0.5 * (ph - 0.42) / 0.14)
		var noise := rng.randf_range(-1.0, 1.0)
		var x := (g - last) * 9.0 * throat + noise * (0.03 * throat + 0.5 * breath)
		last = g
		for f in 4:                                       # the mouth, one hollow after another
			var o := x * (1.0 - k1[f] - k2[f]) + k1[f] * y[f * 2] + k2[f] * y[f * 2 + 1]
			y[f * 2 + 1] = y[f * 2]
			y[f * 2] = o
			x = o
		b[i] = x
	return b


## Broken voices out of the clock: slowed down, with a bell humming under them.
static func voice(rate: int, rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var r: RefCounted = RADIO.new()
	r.keep_samples = true
	r.plan([0, 6, 11, 4, 0, 10][v % 6], WORDS[v % WORDS.size()], 0.15, 31 + v)
	r.render()
	var src: PackedFloat32Array = r.samples
	var slow := 0.72                          # (its own rate is 22050)
	var n := int(src.size() / slow * rate / 22050.0)
	var b := S.make(float(n) / rate + 1.4, rate)
	var drag := rng.randf_range(0.02, 0.05)
	var at := 0.0
	for i in n:
		var k := int(at)
		if k + 1 >= src.size():
			break
		b[i] = lerpf(src[k], src[k + 1], at - k) * (0.75 + 0.25 * sin(i * TAU * 27.0 / rate))
		at += slow * 22050.0 / rate * (1.0 + drag * sin(i * 5.0 / rate))
	var hum := S.make(float(b.size()) / rate, rate)
	hum = _bell(hum, rate, 0.0, 1.0, 147.0, 1.6, rng)
	hum = S.lowpass(hum, rate, 700.0, 2)
	hum = S.env(hum, rate, pf([0.0, 0.0, 0.3, 1.0, float(n) / rate, 0.8, float(n) / rate + 0.6, 0.0]))
	b = S.mix(S.normalize(b), S.normalize(hum), rate, 0.0, 0.32)
	b = S.echo(b, rate, 0.27, 0.42, 1500.0)
	return S.finish(b, rate, 0.9, 2.0, 80.0)


## After you: his alarm, a loop, with his breath rattling under it. (It's played faster the closer he is.)
static func hunt(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(2.0 * rate)
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 1500.0, 1)
	b = S.highpass_loop(b, rate, 200.0)
	b = S.resonate_loop(b, rate, 520.0, 5.0, 2.5)
	b = S.am_loop(b, rate, 7.0, 0.8)
	b = S.am_loop(b, rate, 1.0, 0.7)
	b = S.finish_loop(b, 0.34)
	for i in 30:                                         # 15 blows a second, first one bell and then the other
		var c := S.make(0.9, rate)
		c = _bell(c, rate, 0.0, 1.0, 640.0 if i % 2 == 0 else 742.0, 0.11, rng)
		b = S.add_wrapped(b, c, int(i * n / 30.0), 0.3 * rng.randf_range(0.8, 1.0))
	b = S.drive_loop(b, 1.6)
	return S.finish_loop(b, 0.8)


## The Searchlight has seen you: the arc in its lamp strikes, and it chirrs like a cricket as big as a house.
static func shriek(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(3.6 * rate)
	var b := S.make(3.6, rate)
	b = W.clack(b, rate, 0.0, 0.9, 900.0, rng)                 # a big switch, and the arc catches
	b = S.crackle(b, rate, 0.02, 0.5, 0.8, 60, 0.004, 3600.0, rng, 1.0)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := i / float(rate)
		if t < 0.22 or t > 2.9:
			continue
		var k := (t - 0.22) / 2.68
		var f := lerpf(1180.0, 1560.0, minf(1.0, k * 4.0)) * (1.0 - 0.22 * k * k)
		p1 += f / rate
		p2 += f * 1.507 / rate
		var beat := fmod(t * lerpf(31.0, 19.0, k), 1.0)        # so many scrapes a second, slower and slower
		var env := pow(maxf(0.0, 1.0 - beat * 1.35), 1.6) * smoothstep(0.0, 0.06, beat) * smoothstep(0.0, 0.1, k) * (1.0 - smoothstep(0.75, 1.0, k))
		var saw := (fmod(p1, 1.0) * 2.0 - 1.0) * 0.6 + (fmod(p2, 1.0) * 2.0 - 1.0) * 0.4
		b[i] += tanh(saw * 2.2) * env * 0.75 + rng.randf_range(-0.22, 0.22) * env
	b = S.tone(b, rate, 0.1, 2.8, 0.5, 100.0, 92.0, 0.05, 0.5, 0.9, 0.8)          # the hum under it
	b = S.lowpass(b, rate, 5200.0, 1)
	b = S.echo(b, rate, 0.43, 0.38, 1700.0)
	return S.finish(b, rate, 0.92, 2.2, 60.0)


static func giant_step(rate: int, rng: RandomNumberGenerator, k: float) -> PackedFloat32Array:
	var b := S.make(1.5, rate)
	b = S.thump(b, rate, 0.0, 1.0, 74.0 / sqrt(k), 26.0 / sqrt(k), 0.05, 0.004, 0.3 * k)
	b = S.thump(b, rate, 0.02, 0.5, 130.0, 50.0, 0.03, 0.002, 0.1)
	b = S.band(b, rate, 0.0, 0.5, 0.5, 420.0, 160.0, 0.7, 0.004, 0.3, rng)
	b = S.crackle(b, rate, 0.03, 0.8, 0.4, 34, 0.006, 1900.0, rng, 1.0)          # twigs and earth
	return S.finish(b, rate, 0.92, 1.8, 24.0)


static func chop(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.88, 1.12)
	var b := S.make(0.7, rate)
	b = S.band(b, rate, 0.0, 0.05, 1.0, 2600.0 * j, 1200.0 * j, 0.9, 0.0006, 0.035, rng)
	b = S.thump(b, rate, 0.0, 0.9, 260.0 * j, 120.0 * j, 0.02, 0.001, 0.06)
	b = S.ring(b, rate, 0.002, 0.5, pf([410.0 * j, 0.5, 0.05, 930.0 * j, 0.3, 0.03]))
	b = S.crackle(b, rate, 0.02, 0.28, 0.35, 12, 0.005, 3200.0, rng, 1.0)
	b = S.echo(b, rate, 0.17, 0.18, 1400.0)
	return S.finish(b, rate, 0.9, 1.4, 60.0)


static func harpoon(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.8, rate)
	b = S.thump(b, rate, 0.0, 0.9, 190.0, 70.0, 0.03, 0.001, 0.07)
	b = S.band(b, rate, 0.0, 0.34, 0.9, 3400.0, 900.0, 0.7, 0.001, 0.26, rng)
	b = S.band(b, rate, 0.05, 0.6, 0.35, 5200.0, 3000.0, 2.0, 0.02, 0.4, rng)
	b = W.clack(b, rate, 0.01, 0.4, 2100.0, rng)
	return S.finish(b, rate, 0.9, 1.5, 50.0)


static func hook_hit(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := chop(rate, rng)
	b = S.ring(b, rate, 0.0, 0.35, pf([1900.0, 0.5, 0.12, 2870.0, 0.4, 0.09, 4100.0, 0.2, 0.06]))
	return S.finish(b, rate, 0.88, 1.2, 60.0)


static func reel(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(1.0 * rate)
	var b := S.noise_loop(n, rng)
	b = S.highpass_loop(b, rate, 1500.0)
	b = S.am_loop(b, rate, 46.0, 1.0)
	b = S.sine_loop(b, rate, 340.0, 0.12, 0.6, 0.4)
	return S.finish_loop(b, 0.7)


## The zip line's little engine, and the wire singing under its wheels.
static func zip(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(1.0 * rate)
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 2600.0, 1)
	b = S.am_loop(b, rate, 74.0, 0.9)
	for i in 5:
		b = S.sine_loop(b, rate, 74.0 * (i + 1), 0.42 / (i + 1), 0.7, 0.3)
	b = S.sine_loop(b, rate, 1130.0, 0.07, 0.6, 0.5)
	b = S.sine_loop(b, rate, 1697.0, 0.04, 0.6, 0.5)
	return S.finish_loop(b, 0.75)


static func lift(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(2.0 * rate)
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 420.0, 2)
	b = S.am_loop(b, rate, 7.0, 0.5)
	b = S.sine_loop(b, rate, 50.0, 0.4, 0.7, 0.4)
	b = S.sine_loop(b, rate, 100.0, 0.2, 0.5, 0.3)
	b = S.resonate_loop(b, rate, 310.0, 9.0, 1.6)
	return S.finish_loop(b, 0.8)


static func button(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.9, rate)
	b = W.clack(b, rate, 0.0, 1.0, 900.0, rng)
	b = S.thump(b, rate, 0.0, 0.8, 150.0, 70.0, 0.02, 0.001, 0.05)
	b = S.tone(b, rate, 0.12, 0.5, 0.45, 440.0, 440.0, 0.005, 0.1, 0.5, 0.5)
	return S.finish(b, rate, 0.85, 1.4, 60.0)


## Wood groaning: something very big leaning on a tree (or a tree that isn't one).
static func creak(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.75, 1.25)
	var b := S.make(1.7, rate)
	var t := 0.0
	var gap := 0.03
	while t < 1.35:
		b = S.ring(b, rate, t, rng.randf_range(0.3, 1.0) * sin(t / 1.35 * PI), pf([210.0 * j, 1.0, 0.03, 480.0 * j, 0.6, 0.02, 890.0 * j, 0.35, 0.012]))
		gap = clampf(gap * rng.randf_range(0.8, 1.28), 0.008, 0.07)
		t += gap
	return S.finish(b, rate, 0.85, 1.8, 60.0)


## A fake tree waking up: splitting wood, and a throat in it.
static func faker(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.85, 1.15)
	var b := S.make(1.7, rate)
	b = M.voice(b, rate, 0.0, 1.5, 1.0, pf([0.0, 58.0 * j, 0.25, 148.0 * j, 0.8, 110.0 * j, 1.5, 48.0 * j]), [420.0, 330.0, 3.5, 1.0],
		[1250.0, 900.0, 5.0, 0.7], 27.0, 0.9, 0.5, 0.12, 6.0, 0.05, pf([0.0, 0.0, 0.1, 1.0, 0.9, 0.8, 1.5, 0.0]), rng)
	b = S.mix(S.normalize(b), creak(rate, rng), rate, 0.0, 0.7)
	b = S.crackle(b, rate, 0.0, 0.6, 0.6, 30, 0.004, 3000.0, rng, 0.8)
	return S.finish(b, rate, 0.9, 2.2, 45.0)


static func birds(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(9.0 * rate)
	var out := S.noise_loop(n, rng)
	out = S.lowpass_loop(out, rate, 700.0, 1)
	for i in n:
		out[i] *= 0.05
	for i in 13:
		var c := S.make(0.9, rate)
		var f := rng.randf_range(2300.0, 5200.0)
		var kind := rng.randi() % 3
		for k in rng.randi_range(2, 6):
			var g := f * rng.randf_range(0.86, 1.16)
			c = S.tone(c, rate, k * [0.1, 0.14, 0.075][kind], [0.07, 0.11, 0.05][kind], 0.5, g, g * [1.22, 0.8, 1.05][kind], 0.008, 0.03, 0.1)
		out = S.add_wrapped(out, c, rng.randi() % n, rng.randf_range(0.12, 0.7))
	return S.finish_loop(out, 0.7)


static func crickets(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(4.0 * rate)
	var out := S.make(4.0, rate)
	for who in 5:
		var f := rng.randf_range(3700.0, 4900.0)
		var every: float = [0.5, 0.8, 0.4, 1.0, 0.5714][who]
		var from := rng.randf()
		var loud := rng.randf_range(0.2, 0.8)
		var c := S.make(0.2, rate)
		for k in 4:
			c = S.tone(c, rate, k * 0.034, 0.026, 0.8, f, f * 1.01, 0.006, 0.01)
		for i in int(round(4.0 / every)):
			out = S.add_wrapped(out, c, int((from + i * every) * rate) % n, loud)
	return S.finish_loop(out, 0.7)


static func owl(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var f := rng.randf_range(330.0, 400.0)
	var b := S.make(3.4, rate)
	b = S.tone(b, rate, 0.0, 0.45, 0.8, f, f * 0.97, 0.08, 0.15, 0.12)
	for i in 3:
		b = S.tone(b, rate, 1.05 + i * 0.24, 0.16, 0.5, f, f, 0.04, 0.07, 0.12)
	b = S.tone(b, rate, 1.8, 0.75, 1.0, f * 1.03, f * 0.92, 0.09, 0.35, 0.12, 0.0, 7.0, 0.012)
	b = S.echo(b, rate, 0.31, 0.3, 800.0)
	return S.finish(b, rate, 0.8, 0.0, 100.0)


static func crow(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(2.0, rate)
	for i in rng.randi_range(2, 3):
		var j := rng.randf_range(0.92, 1.08)
		b = M.voice(b, rate, i * 0.46, 0.34, 1.0, pf([0.0, 520.0 * j, 0.08, 640.0 * j, 0.34, 470.0 * j]), [1250.0, 1050.0, 4.0, 1.0], [2300.0, 1900.0, 5.0, 0.7],
			74.0, 0.75, 0.4, 0.08, 5.0, 0.02, pf([0.0, 0.0, 0.04, 1.0, 0.22, 0.8, 0.34, 0.0]), rng)
	b = S.echo(b, rate, 0.29, 0.25, 1500.0)
	return S.finish(b, rate, 0.8, 1.4, 200.0)


static func twig(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.35, rate)
	for i in rng.randi_range(2, 4):
		b = S.ring(b, rate, i * rng.randf_range(0.02, 0.05), rng.randf_range(0.4, 1.0), pf([rng.randf_range(900.0, 1900.0), 1.0, 0.012, rng.randf_range(2400.0, 3900.0), 0.6, 0.008]))
	b = S.crackle(b, rate, 0.0, 0.2, 0.3, 12, 0.003, 3800.0, rng, 0.6)
	return S.finish(b, rate, 0.8, 1.2, 200.0)


## An old radio at full volume: a silly tune through a broken speaker, and static.
static func noise_box(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(3.2 * rate)
	var out := S.noise_loop(n, rng)
	out = S.highpass_loop(out, rate, 900.0)
	for i in n:
		out[i] *= 0.16
	var tune := [0, 4, 7, 4, 9, 7, 4, 2, 0, 4, 7, 12, 11, 7, 4, 7]
	for i in 16:
		var c := S.make(0.22, rate)
		var f := 392.0 * pow(2.0, tune[i] / 12.0)
		c = S.tone(c, rate, 0.0, 0.19, 0.8, f, f, 0.004, 0.05, 0.6, 0.5)
		c = S.tone(c, rate, 0.0, 0.19, 0.35, f * 0.5, f * 0.5, 0.004, 0.05, 0.5, 0.4)
		out = S.add_wrapped(out, c, int(i * 0.2 * rate), 0.8)
	out = S.drive_loop(out, 2.6)
	return S.finish_loop(out, 0.85)


## The Copycat: nearly a person's voice, through the trees.
static func cry(rate: int, rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var r: RefCounted = RADIO.new()
	r.keep_samples = true
	r.plan([4, 5, 9, 3][v % 4], ["Help! Help me!", "Over here! Come here!", "Hello? Is that you?", "Quick! I found something!"][v % 4], 0.75, 60 + v)
	r.render()
	var src: PackedFloat32Array = r.samples
	var n := int(src.size() * rate / 22050.0)
	var b := S.make(float(n) / rate + 1.2, rate)
	var at := 0.0
	for i in n:
		var k := int(at)
		if k + 1 >= src.size():
			break
		b[i] = lerpf(src[k], src[k + 1], at - k)
		at += 22050.0 / rate * (1.0 + 0.035 * sin(i * 7.0 / rate) + 0.02 * sin(i * 41.0 / rate))          # (it can't quite hold the note)
	b = S.lowpass(b, rate, 2300.0, 1)
	b = S.echo(b, rate, 0.23, 0.35, 1300.0)
	return S.finish(b, rate, 0.88, 1.2, 120.0)


## The Searchlight's lamp: a mains hum you can feel.
static func hum_big(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(2.0 * rate)
	var b := S.noise_loop(n, rng)
	b = S.highpass_loop(b, rate, 1800.0)
	for i in n:
		b[i] *= 0.1
	b = S.sine_loop(b, rate, 100.0, 0.5, 0.7, 0.6)
	b = S.sine_loop(b, rate, 151.0, 0.2, 0.5, 0.4)
	b = S.am_loop(b, rate, 9.0, 0.35)
	b = S.drive_loop(b, 2.0)
	return S.finish_loop(b, 0.8)


## The Swallower: so low you feel it, out of a throat as wide as a road.
static func boss_roar(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.92, 1.08)
	var b := S.make(4.4, rate)
	b = M.voice(b, rate, 0.0, 3.7, 1.0, pf([0.0, 52.0 * j, 0.5, 118.0 * j, 1.7, 96.0 * j, 2.7, 74.0 * j, 3.7, 38.0]), [380.0, 640.0, 3.0, 1.0],
		[1050.0, 820.0, 4.0, 0.7], 23.0, 0.9, 0.7, 0.1, 5.0, 0.06, pf([0.0, 0.0, 0.25, 1.0, 1.8, 0.9, 2.8, 0.6, 3.7, 0.0]), rng)
	var c := S.make(4.4, rate)
	c = S.band(c, rate, 0.1, 3.2, 0.7, 300.0, 120.0, 0.7, 0.3, 1.6, rng)
	c = S.thump(c, rate, 0.05, 0.9, 60.0, 30.0, 0.3, 0.05, 1.2)
	b = S.mix(S.normalize(b), S.normalize(c), rate, 0.0, 0.5)
	b = S.echo(b, rate, 0.33, 0.36, 900.0)
	return S.finish(b, rate, 0.92, 2.4, 28.0)


## The ground grinding as something swims through it: a loop.
static func quake(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(2.4 * rate)
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 210.0, 2)
	b = S.am_loop(b, rate, 5.0, 0.6)
	b = S.sine_loop(b, rate, 38.0, 0.4, 0.4, 0.2)
	b = S.drive_loop(b, 2.6)
	return S.finish_loop(b, 0.85)


static func gulp(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.1, rate)
	b = S.tone(b, rate, 0.0, 0.3, 0.8, 210.0, 70.0, 0.01, 0.12, 0.5, 0.3)
	b = S.band(b, rate, 0.05, 0.4, 0.7, 900.0, 180.0, 2.0, 0.01, 0.2, rng)
	b = S.tone(b, rate, 0.34, 0.35, 0.9, 90.0, 190.0, 0.02, 0.15, 0.5, 0.3)
	b = S.thump(b, rate, 0.4, 0.9, 110.0, 40.0, 0.05, 0.004, 0.2)
	return S.finish(b, rate, 0.9, 1.8, 40.0)


## Bigfoot, pleased: a deep, soft rumble that goes up at the end.
static func happy(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.92, 1.1)
	var b := S.make(1.5, rate)
	b = M.voice(b, rate, 0.0, 1.2, 1.0, pf([0.0, 88.0 * j, 0.4, 104.0 * j, 0.8, 92.0 * j, 1.2, 138.0 * j]), [420.0, 520.0, 3.0, 1.0],
		[900.0, 1100.0, 4.0, 0.5], 17.0, 0.35, 0.2, 0.05, 5.0, 0.04, pf([0.0, 0.0, 0.12, 1.0, 0.5, 0.6, 0.85, 0.9, 1.2, 0.0]), rng)
	return S.finish(b, rate, 0.85, 1.2, 50.0)
