extends RefCounted
## The caves' own sounds, all made in code (like sounds_forest.gd, which asks here for what it doesn't know). Loops: drill,
## drill_far, cart_roll, cave_air, ufo_hum. machine_say0 to 8 are the mine's loudspeaker: SAY has the words, in borer.gd's order.

const S := preload("res://scripts/audio/synth.gd")
const M := preload("res://scripts/audio/sounds_monster.gd")
const W := preload("res://scripts/audio/sounds_weapons.gd")
const RADIO := preload("res://scripts/audio/radio_voice.gd")
const SAY := ["Back. To work.", "The shift. Is not. Over.", "Nobody. Goes home.", "One more. Minute.", "Dig. Deeper.", "Who. Stopped. Digging?", "Lights out. Dig.", "The roots. Want you.", "Break time. Is over."]


static func pf(a: Array) -> PackedFloat32Array:
	return PackedFloat32Array(a)


static func make(name: String, v: int, rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	if name.begins_with("machine_say"):
		return say(rate, rng, int(name.substr(11)))
	match name:
		"drip": return drip(rate, rng)
		"clicks": return clicks(rate, rng)
		"bat_squeak": return bat_squeak(rate, rng)
		"bat_swarm": return bat_swarm(rate, rng)
		"mine_hit": return mine_hit(rate, rng)
		"ore_break": return ore_break(rate, rng)
		"stone_step": return stone_step(rate, rng)
		"rockfall": return rockfall(rate, rng)
		"drill": return drill(rate, rng)
		"drill_far": return drill_far(rate, rng)
		"machine_wake": return machine_wake(rate, rng)
		"cart_roll": return cart_roll(rate, rng)
		"cart_hit": return cart_hit(rate, rng)
		"oar": return oar(rate, rng)
		"splash": return splash(rate, rng)
		"lake_moan": return lake_moan(rate, rng)
		"cave_air": return cave_air(rate, rng)
		"snap": return snap(rate, rng)
		"shift_bell": return shift_bell(rate, rng)
		"spring": return spring(rate, rng)
		"ufo_hum": return ufo_hum(rate, rng)
		"tiny_bell": return tiny_bell(rate, rng, v)
		"tock": return tock(rate, rng)
	return PackedFloat32Array()


## A drop into a pool: a short note that goes up, and the cave answering.
static func drip(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.4, rate)
	var f := rng.randf_range(620.0, 1150.0)
	b = S.tone(b, rate, 0.0, 0.05, 1.0, f, f * 1.9, 0.002, 0.03, 0.2)
	b = S.burst(b, rate, 0.0, 0.35, 0.0005, 0.006, 6000.0, 2500.0, 500.0, rng)
	if rng.randf() < 0.5:
		b = S.tone(b, rate, 0.09, 0.04, 0.4, f * 1.3, f * 2.2, 0.002, 0.03)
	b = S.echo(b, rate, 0.13, 0.46, 2600.0)
	return S.finish(b, rate, 0.7, 0.0, 200.0)


## Something with too many fingers, tapping on the roof, and a wet rattle in its throat.
static func clicks(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.5, rate)
	var at := 0.0
	var gap := rng.randf_range(0.05, 0.09)
	for i in rng.randi_range(9, 15):
		b = S.ring(b, rate, at, rng.randf_range(0.5, 1.0), pf([rng.randf_range(900.0, 1500.0), 1.0, 0.012, rng.randf_range(2300.0, 3300.0), 0.7, 0.007]))
		b = S.burst(b, rate, at, 0.5, 0.0004, 0.004, 5000.0, 2200.0, 700.0, rng)
		at += gap * rng.randf_range(0.6, 1.5)
		gap *= 0.96
	b = S.band(b, rate, 0.1, 1.0, 0.35, 420.0, 260.0, 4.0, 0.2, 0.5, rng)
	b = S.echo(b, rate, 0.09, 0.35, 2400.0)
	return S.finish(b, rate, 0.8, 1.2, 150.0)


static func bat_squeak(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.7, rate)
	for i in rng.randi_range(2, 5):
		var f := rng.randf_range(3600.0, 5600.0)
		b = S.tone(b, rate, i * rng.randf_range(0.06, 0.12), 0.05, 0.8, f, f * rng.randf_range(0.7, 1.25), 0.004, 0.02, 0.3, 0.0, 60.0, 0.03)
	b = S.echo(b, rate, 0.07, 0.3, 4000.0)
	return S.finish(b, rate, 0.6, 0.0, 600.0)


## Forty of them at once: wings, and squeaking.
static func bat_swarm(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(2.2, rate)
	for i in 95:                                       # wings
		b = S.burst(b, rate, rng.randf_range(0.0, 1.8), rng.randf_range(0.2, 0.7), 0.006, 0.018, 1900.0, 700.0, 160.0, rng)
	for i in 26:
		var f := rng.randf_range(3000.0, 5800.0)
		b = S.tone(b, rate, rng.randf_range(0.0, 1.8), 0.06, rng.randf_range(0.15, 0.5), f, f * rng.randf_range(0.7, 1.2), 0.004, 0.03, 0.3)
	b = S.env(b, rate, pf([0.0, 0.0, 0.25, 1.0, 1.5, 0.9, 2.2, 0.0]))
	return S.finish(b, rate, 0.85, 1.4, 120.0)


## Iron on rock.
static func mine_hit(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.92, 1.08)
	var b := S.make(1.1, rate)
	b = S.burst(b, rate, 0.0, 1.0, 0.0004, 0.008, 7500.0, 3000.0, 600.0, rng)
	b = S.ring(b, rate, 0.0, 0.9, pf([1870.0 * j, 1.0, 0.09, 2930.0 * j, 0.7, 0.06, 4210.0 * j, 0.5, 0.035, 870.0 * j, 0.6, 0.05]))
	b = S.thump(b, rate, 0.0, 0.8, 170.0, 80.0, 0.02, 0.001, 0.06)
	b = S.crackle(b, rate, 0.04, 0.5, 0.35, 16, 0.003, 3000.0, rng, 0.8)
	b = S.echo(b, rate, 0.11, 0.38, 2400.0)
	return S.finish(b, rate, 0.88, 1.6, 90.0)


static func ore_break(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.7, rate)
	b = S.mix(b, mine_hit(rate, rng), rate, 0.0, 0.8)
	b = S.thump(b, rate, 0.02, 1.0, 120.0, 45.0, 0.05, 0.002, 0.16)
	b = S.crackle(b, rate, 0.05, 0.9, 0.8, 70, 0.006, 2200.0, rng, 0.7)
	for i in 5:                                        # what was in it, jingling out
		var f := rng.randf_range(2600.0, 4800.0)
		b = S.ring(b, rate, 0.18 + i * 0.07, 0.3, pf([f, 1.0, 0.12, f * 1.51, 0.5, 0.08]))
	return S.finish(b, rate, 0.9, 1.6, 60.0)


static func stone_step(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.4, rate)
	b = S.thump(b, rate, 0.0, 1.0, 90.0, 34.0, 0.05, 0.002, 0.2)
	b = S.band(b, rate, 0.0, 0.45, 0.8, 380.0, 170.0, 1.5, 0.01, 0.4, rng)
	b = S.crackle(b, rate, 0.03, 0.8, 0.6, 40, 0.007, 1500.0, rng, 0.8)
	return S.finish(b, rate, 0.9, 1.8, 30.0)


static func rockfall(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(2.8, rate)
	for i in 11:
		b = S.thump(b, rate, pow(rng.randf(), 1.7) * 1.5, rng.randf_range(0.4, 1.0), rng.randf_range(80.0, 150.0), 36.0, 0.05, 0.002, 0.14)
	b = S.band(b, rate, 0.0, 1.9, 0.9, 500.0, 160.0, 0.8, 0.02, 1.6, rng)
	b = S.crackle(b, rate, 0.0, 2.2, 0.8, 130, 0.008, 1900.0, rng, 0.9)
	b = S.echo(b, rate, 0.17, 0.3, 1200.0)
	return S.finish(b, rate, 0.92, 2.0, 30.0)


## The big drill: a motor that's had enough, and teeth on rock.
static func drill(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(2.0 * rate)
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 1700.0, 1)
	b = S.resonate_loop(b, rate, 640.0, 7.0, 1.6)
	b = S.am_loop(b, rate, 23.0, 0.75)
	b = S.sine_loop(b, rate, 58.0, 0.7, 0.8, 0.6)
	b = S.sine_loop(b, rate, 87.0, 0.4, 0.8, 0.5)
	b = S.am_loop(b, rate, 5.5, 0.25)
	b = S.drive_loop(b, 2.6)
	return S.finish_loop(b, 0.85)


## The same, a long way inside the rock.
static func drill_far(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(2.0 * rate)
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 260.0, 2)
	b = S.am_loop(b, rate, 11.0, 0.8)
	b = S.sine_loop(b, rate, 43.0, 0.8, 0.5, 0.3)
	b = S.am_loop(b, rate, 2.5, 0.4)
	return S.finish_loop(b, 0.85)


## It starts up: a relay, an engine that catches, and something behind it that roars.
static func machine_wake(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(3.8, rate)
	b = W.clack(b, rate, 0.0, 1.0, 500.0, rng)
	var at := 0.25
	var gap := 0.24
	while at < 2.6:                                    # faster and faster
		b = S.thump(b, rate, at, 0.8, 110.0, 45.0, 0.03, 0.002, 0.07)
		b = S.burst(b, rate, at, 0.35, 0.001, 0.02, 1400.0, 500.0, 120.0, rng)
		at += gap
		gap = maxf(0.045, gap * 0.86)
	var c := S.make(3.8, rate)
	c = M.voice(c, rate, 0.7, 2.6, 1.0, pf([0.0, 48.0, 0.5, 92.0, 1.4, 74.0, 2.6, 40.0]), [430.0, 520.0, 3.0, 1.0], [980.0, 820.0, 5.0, 0.8], 33.0, 0.9, 0.55, 0.1, 6.0, 0.06, pf([0.0, 0.0, 0.3, 1.0, 1.7, 0.9, 2.6, 0.0]), rng)
	b = S.mix(S.normalize(b), S.normalize(c), rate, 0.0, 1.0)
	b = S.tone(b, rate, 0.5, 2.6, 0.12, 180.0, 640.0, 0.8, 0.9, 0.7, 0.5, 9.0, 0.02)
	b = S.echo(b, rate, 0.23, 0.34, 1500.0)
	return S.finish(b, rate, 0.93, 2.6, 35.0)


## The loudspeaker: a worn-out recording of somebody who's been gone for a long time.
static func say(rate: int, rng: RandomNumberGenerator, i: int) -> PackedFloat32Array:
	var r: RefCounted = RADIO.new()
	r.keep_samples = true
	r.plan([4, 10, 0][i % 3], SAY[clampi(i, 0, SAY.size() - 1)], 0.15, 57 + i)
	r.render()
	var src: PackedFloat32Array = r.samples
	var slow := 0.66
	var n := int(src.size() / slow * rate / 22050.0)
	var b := S.make(float(n) / rate + 1.8, rate)
	var at := 0.0
	for k in n:
		var q := int(at)
		if q + 1 >= src.size():
			break
		b[k + int(0.35 * rate)] = lerpf(src[q], src[q + 1], at - q) * (0.7 + 0.3 * sin(k * TAU * 50.0 / rate))
		at += slow * 22050.0 / rate * (1.0 + 0.045 * sin(k * 3.1 / rate) + 0.02 * sin(k * 17.0 / rate))
	b = S.highpass(b, rate, 420.0)
	b = S.normalize(b)
	b = S.burst(b, rate, 0.0, 0.5, 0.001, 0.05, 2600.0, 1200.0, 400.0, rng)          # it's switched on, and whistles
	b = S.tone(b, rate, 0.04, 0.4, 0.16, 1450.0, 1720.0, 0.05, 0.2, 0.3)
	b = S.crackle(b, rate, 0.0, float(n) / rate + 0.4, 0.3, 60, 0.003, 3200.0, rng, 0.0)
	b = S.echo(b, rate, 0.31, 0.45, 1500.0)
	return S.finish(b, rate, 0.9, 3.0, 220.0)


static func cart_roll(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(1.6 * rate)
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 900.0, 1)
	b = S.resonate_loop(b, rate, 220.0, 5.0, 1.4)
	b = S.resonate_loop(b, rate, 1250.0, 12.0, 0.5)
	b = S.am_loop(b, rate, 10.0, 0.3)
	for i in 8:                                        # over the joints: clack-clack
		var c := S.make(0.12, rate)
		c = S.burst(c, rate, 0.0, 1.0, 0.0005, 0.007, 4200.0, 1500.0, 260.0, rng)
		c = S.ring(c, rate, 0.0, 0.7, pf([540.0, 1.0, 0.03, 1330.0, 0.6, 0.02]))
		b = S.add_wrapped(b, c, int((i / 2 * 0.4 + (i % 2) * 0.085) * rate), 0.5)
	return S.finish_loop(b, 0.8)


static func cart_hit(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.9, 1.1)
	var b := S.make(1.6, rate)
	b = S.thump(b, rate, 0.0, 1.0, 140.0, 50.0, 0.03, 0.001, 0.1)
	b = S.ring(b, rate, 0.0, 1.0, pf([312.0 * j, 1.0, 0.3, 547.0 * j, 0.8, 0.2, 891.0 * j, 0.6, 0.14, 1530.0 * j, 0.4, 0.09, 2410.0 * j, 0.3, 0.05]))
	b = S.burst(b, rate, 0.0, 0.8, 0.0005, 0.012, 6000.0, 2400.0, 400.0, rng)
	b = S.echo(b, rate, 0.14, 0.36, 1900.0)
	return S.finish(b, rate, 0.9, 1.8, 50.0)


static func oar(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.0, rate)
	b = S.band(b, rate, 0.0, 0.5, 0.7, 700.0, 1500.0, 1.2, 0.12, 0.3, rng)
	for i in 7:
		var f := rng.randf_range(400.0, 900.0)
		b = S.tone(b, rate, 0.1 + rng.randf() * 0.5, 0.05, 0.3, f, f * 1.7, 0.004, 0.03)
	return S.finish(b, rate, 0.7, 0.0, 120.0)


static func splash(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(2.2, rate)
	b = S.thump(b, rate, 0.0, 1.0, 90.0, 36.0, 0.05, 0.003, 0.16)
	b = S.band(b, rate, 0.0, 0.9, 1.0, 1700.0, 500.0, 0.7, 0.01, 0.8, rng)
	b = S.band(b, rate, 0.25, 1.4, 0.45, 2600.0, 1200.0, 0.8, 0.15, 1.1, rng)
	for i in 22:
		var f := rng.randf_range(350.0, 1100.0)
		b = S.tone(b, rate, 0.35 + rng.randf() * 1.3, 0.05, rng.randf_range(0.1, 0.35), f, f * 1.8, 0.004, 0.03)
	return S.finish(b, rate, 0.88, 1.2, 40.0)


## From very deep down: long, low, and it bends.
static func lake_moan(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var j := rng.randf_range(0.88, 1.12)
	var b := S.make(4.2, rate)
	b = S.tone(b, rate, 0.0, 2.6, 1.0, 74.0 * j, 118.0 * j, 0.7, 1.2, 0.6, 0.35, 4.5, 0.03)
	b = S.tone(b, rate, 0.5, 2.4, 0.5, 222.0 * j, 164.0 * j, 0.6, 1.4, 0.4, 0.2, 5.2, 0.04)
	b = S.band(b, rate, 0.2, 2.6, 0.3, 320.0, 180.0, 3.0, 0.7, 1.4, rng)
	b = S.echo(b, rate, 0.37, 0.5, 900.0)
	return S.finish(b, rate, 0.88, 1.0, 30.0)


static func cave_air(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(6.0 * rate)
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 340.0, 2)
	b = S.resonate_loop(b, rate, 96.0, 9.0, 2.2)
	b = S.resonate_loop(b, rate, 231.0, 16.0, 1.2)
	b = S.am_loop(b, rate, 1.0 / 3.0, 0.45)
	b = S.sine_loop(b, rate, 41.0, 0.12)
	return S.finish_loop(b, 0.7)


## An old camera: a mirror, a shutter, and the film winding on.
static func snap(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(1.1, rate)
	b = W.clack(b, rate, 0.0, 1.0, 1500.0, rng)
	b = W.clack(b, rate, 0.075, 0.8, 1100.0, rng)
	b = S.band(b, rate, 0.0, 0.09, 0.5, 3000.0, 1800.0, 1.0, 0.002, 0.08, rng)
	for i in 14:
		b = S.burst(b, rate, 0.3 + i * 0.032, 0.35, 0.0004, 0.004, 4200.0, 1900.0, 700.0, rng)
	b = S.tone(b, rate, 0.02, 0.9, 0.06, 5200.0, 9400.0, 0.1, 0.4)          # (the flash charging again)
	return S.finish(b, rate, 0.8, 1.0, 200.0)


## The bell that never rang: six o'clock. Everybody can go home.
static func shift_bell(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(9.5, rate)
	for i in 6:
		var at := 0.1 + i * 1.15
		b = S.ring(b, rate, at, 1.0, pf([262.0, 0.8, 1.9, 523.0, 1.0, 1.5, 659.0, 0.6, 1.1, 1048.0, 0.5, 0.7, 1570.0, 0.35, 0.4, 2410.0, 0.2, 0.2]))
		b = S.burst(b, rate, at, 0.35, 0.0005, 0.006, 6000.0, 2500.0, 500.0, rng)
	b = S.echo(b, rate, 0.43, 0.35, 2200.0)
	return S.finish(b, rate, 0.88, 0.8, 80.0)


## A key turning, and all of his clockwork running down.
static func spring(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(2.6, rate)
	for i in 6:
		b = W.clack(b, rate, i * 0.09, 0.6, 1700.0, rng)
	var at := 0.7
	var gap := 0.05
	while at < 2.3:                                    # slower and slower
		b = S.ring(b, rate, at, 0.8, pf([1720.0, 0.8, 0.03, 2650.0, 0.5, 0.02, 640.0, 0.8, 0.05]))
		at += gap
		gap *= 1.17
	b = S.tone(b, rate, 0.65, 1.7, 0.2, 420.0, 90.0, 0.05, 0.6, 0.5, 0.3)
	return S.finish(b, rate, 0.85, 1.2, 90.0)


static func ufo_hum(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(4.0 * rate)
	var b := S.noise_loop(n, rng)
	b = S.lowpass_loop(b, rate, 200.0, 2)
	for i in n:
		b[i] *= 0.15
	b = S.sine_loop(b, rate, S.fit(83.0, n, rate), 0.6, 0.5, 0.2)
	b = S.sine_loop(b, rate, S.fit(84.0, n, rate), 0.6, 0.3, 0.2)
	b = S.sine_loop(b, rate, S.fit(498.0, n, rate), 0.13)
	b = S.sine_loop(b, rate, S.fit(501.5, n, rate), 0.13)
	b = S.am_loop(b, rate, 0.5, 0.4)
	return S.finish_loop(b, 0.75)


static func tiny_bell(rate: int, rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := S.make(2.4, rate)
	for i in 5:
		var f: float = [1568.0, 1760.0, 2093.0, 2349.0, 2637.0][(i * 2 + v) % 5]
		b = S.ring(b, rate, i * 0.17 + rng.randf() * 0.02, 0.7, pf([f, 1.0, 0.5, f * 2.76, 0.4, 0.2, f * 5.4, 0.2, 0.08]))
	b = S.echo(b, rate, 0.21, 0.4, 5000.0)
	return S.finish(b, rate, 0.7, 0.0, 300.0)


static func tock(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := S.make(0.5, rate)
	b = S.ring(b, rate, 0.0, 1.0, pf([820.0, 1.0, 0.03, 1560.0, 0.6, 0.02, 2900.0, 0.3, 0.012]))
	b = S.burst(b, rate, 0.0, 0.5, 0.0004, 0.004, 5000.0, 2200.0, 600.0, rng)
	return S.finish(b, rate, 0.7, 0.8, 120.0)
