extends CharacterBody3D
## A person. "mine" is the one this computer plays: controls, camera, axe, guns, harpoon, building, what E does. The
## others are shown as War Front soldiers moved by the network.

const GD := preload("res://scripts/data/game_data.gd")
const V := preload("res://scripts/data/vehicles.gd")
const Kit := preload("res://scripts/game/kit.gd")
const Bunker := preload("res://scripts/game/bunker.gd")
const Guns := preload("res://scripts/game/guns.gd")
const Builds := preload("res://scripts/game/builds.gd")
const Roofs := preload("res://scripts/game/roofs.gd")
const City := preload("res://scripts/game/city.gd")
const Caves := preload("res://scripts/game/caves.gd")
const Rides := preload("res://scripts/game/rides.gd")
const People := preload("res://scripts/game/people.gd")
const Props := preload("res://scripts/game/props.gd")
const Car := preload("res://scripts/game/car.gd")
const OldPlane := preload("res://scripts/game/plane.gd")
const Swallower := preload("res://scripts/game/swallower_model.gd")
const NET_SIZE := 9
const REACH := 2.9
const FAR := 420.0
const EYE := 1.62

var game: Node
var id := 1
var mine := false
var moving := Vector3.ZERO      # how fast they're really going
var model: Node3D
var riding := 0                 # the vehicle they're in (0 = on foot), and which seat
var seat := 0
# mine
var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var held := "pistol"            # what's in your hands (one of owned())
var mags := {}
var chase := true               # in a vehicle: the camera behind it, or through your own eyes
var light_on := false
var target := {}                # what E would do now
var hold := 0.0                 # 0..1 of a long press
var hurt_v := 0.0
var blood := 0.0
var aiming := false
var crouched := false
var busy := false               # a menu is open
var hit_mark := 0.0
var loud := 0.0                 # how much noise you're making: 0 silent, 1 as loud as it gets
var building := ""              # the thing you're about to build ("" = not building)
var build_why := ""             # why it can't go there ("" = it can)
var climbing := 0               # the ladder you're on
var hook := {}                  # the harpoon's rope: {at, tree, hang, t}
var grip := {}                  # holding on to The Swallower: {uid, u, ang, t, slip}
var zip := {}                   # riding a zip line: {id, s (metres along it), dir, v, from, t}
var high := GD.TREE_FLOOR       # how high the tree house you're about to build will be (W and S)
var picking := false            # W and S move it now
var on_pal := false             # up on Bigfoot's shoulders
var holding := false            # tight, with both hands (Space)
var _idle := 0.0
var _body: Node3D
var _hand: Node3D
var _gun_node: Node3D
var _muzzle := Vector3.ZERO
var _wait := 0.0
var _reload := 0.0
var _swing := 0.0
var _swung := false
var _kick := Vector2.ZERO
var _back := 0.0
var _bob := 0.0
var _step := 0.0
var _use_t := 0.0
var _use_on := {}
var _use_done := false
var _shake := 0.0
var _ghost: Node3D
var _ghost_kind := ""
var _ghost_ok := true
var _spot := {}                 # where the ghost is: {pos, yaw, tree}
var _turn := 0.0
var _jaws := 0.0                # how long something's had you in its mouth
var _pick_tree := -1            # the tree you're choosing a height on
var _ghost_high := 0.0          # how high it was when the ghost was made (it slides up and down from there)
var _ghost_t := 0.0
var _trolley: Node3D
var _eye := EYE
var _heart := 0.0
var _shape: CollisionShape3D
var _aim_f := 0.0
var _fired := 0.0
var _land := 0.0
var _fall := 0.0
var _hoist := []                # [from, to, time]: stepping off the top of a ladder
var _off_ladder := 0.0
var _from_top := false          # you walked onto the ladder from above: W takes you down until you let go of it
var _slow_t := 0.0
var _time_wet := 0.0
var _held_t := 0.0                # pushing a key and not moving for this long
var _held_at := Vector3.ZERO
var _tried := {}                  # which ways you've pushed without getting anywhere (eighths of a circle)
# the others (and the torch and rope, for everybody)
var _torch: SpotLight3D
var _fill: OmniLight3D          # what bounces back off the walls of a cave
var rides: Rides                  # the mine cart and the boat
var _net := PackedFloat32Array()
var _aim_pitch := 0.0
var _flags := 0
var _in_hand := 1
var _shot_t := 0.0
var _rope_at: Variant = null
var _rope: MeshInstance3D
var _hook_node: Node3D


func start(g: Node, peer: int, is_mine: bool, n: int) -> void:
	game = g
	id = peer
	mine = is_mine
	name = "P%d" % peer
	collision_layer = 2
	collision_mask = 1 | 16             # the world, and vehicles
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	_shape = CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.3
	sh.height = 1.75
	_shape.shape = sh
	_shape.position.y = 0.875
	add_child(_shape)
	_torch = SpotLight3D.new()
	_torch.light_color = Color(1.0, 0.95, 0.84)
	_torch.light_energy = 6.5
	_torch.spot_range = 42.0
	_torch.spot_angle = 25.0
	_torch.spot_attenuation = 1.0
	_torch.light_volumetric_fog_energy = 1.7
	_torch.shadow_enabled = is_mine
	_torch.light_cull_mask = 0xFFFFF & ~2
	_torch.visible = false
	_fill = OmniLight3D.new()
	_fill.light_color = Color(1.0, 0.93, 0.8)
	_fill.light_energy = 0.55
	_fill.omni_range = 11.0
	_fill.omni_attenuation = 1.4
	_fill.light_specular = 0.0
	_fill.visible = false
	_torch.add_child(_fill)
	rides = Rides.new()
	rides.p = self
	rides.game = g
	add_child(rides)
	if mine:
		cam = Camera3D.new()
		cam.fov = Settings.fov
		cam.near = 0.04
		cam.far = FAR
		cam.position.y = _eye
		add_child(cam)
		cam.current = true
		cam.add_child(_torch)
		_torch.position = Vector3(0.22, -0.16, -0.1)
		_hand = Node3D.new()
		cam.add_child(_hand)
		mags = {"pistol": GD.GUNS["pistol"]["mag"]}
	else:
		model = People.build("scout" if n % 2 == 1 else "assault", n % 4, "woodland")
		add_child(model)
		People.set_mask(model, true)          # (nobody can take it off)
		add_child(_torch)
		_torch.position = Vector3(0.15, 1.35, -0.3)


func inside() -> bool:
	return Bunker.inside(global_position)


## In a cave?
func deep() -> bool:
	return Caves.here(global_position)


## "cart", "boat" or "" (rides.gd).
func ride_kind() -> String:
	if mine:
		return rides.on
	return "cart" if _flags & 512 != 0 else ("boat" if _flags & 1024 != 0 else "")


## In the lake, with nothing under your feet?
func swimming() -> bool:
	return deep() and rides.on == "" and global_position.y < Caves.WATER - 0.9 and game.world.caves.wet(Caves.local(global_position))


## Everything you've got to hold: the axe, the pistol, and what you've bought.
func owned() -> Array:
	var out: Array = ["axe"]
	for g: String in GD.HANDS:
		if g != "axe" and g in game.vit.get(id, {}).get("guns", ["pistol"]):
			out.append(g)
	return out


func gun() -> String:
	return held if GD.GUNS.has(held) else ""


func reserve(g: String) -> int:
	return int(game.my()["ammo"].get(g, 0))


## What your feet sound like to something with very good ears ("" = nothing). The host asks this about everybody.
func feet() -> String:
	var quiet := crouched or climbing != 0 or not hook.is_empty() or not grip.is_empty() or not zip.is_empty() or on_pal or rides.on != "" or not is_on_floor() if mine else _flags & (1 | 16 | 32 | 64 | 128 | 256 | 512 | 1024) != 0
	var v := moving.length()
	if quiet or v < GD.CROUCH + 0.4:
		return ""
	return "run" if v > GD.WALK + 0.9 else "walk"


## On a zip line? (The motor's noisy.)
func zipping() -> bool:
	return not zip.is_empty() if mine else _flags & 256 != 0


## Up on The Swallower?
func clinging() -> bool:
	return not grip.is_empty() if mine else _flags & 64 != 0


## The Stranger that's got you in its mouth (or null).
func held_by() -> Node3D:
	return game.foes.get(int(game.vit.get(id, {}).get("held", 0)))


## The tree they're hanging from by the harpoon (-1 = none).
func hooked_tree() -> int:
	if mine:
		return int(hook.get("tree", -1))
	return game.world.nearest_tree(_rope_at, 1.0) if _rope_at != null else -1


# ---------------------------------------------------------------- the mouse
func _unhandled_input(e: InputEvent) -> void:
	if not mine or busy:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := Settings.mouse_sensitivity * (cam.fov / Settings.fov)
		_idle = 0.0
		yaw = wrapf(yaw - e.relative.x * s, -PI, PI)
		pitch = clampf(pitch - e.relative.y * s * (-1.0 if Settings.invert_y else 1.0), -1.5, 1.5)


# ---------------------------------------------------------------- moving
func _physics_process(delta: float) -> void:
	if not mine:
		return
	if riding == OldPlane.RIDE:
		moving = Vector3.ZERO
		velocity = Vector3.ZERO
		return
	if riding != 0:
		moving = game.cars[riding].vel if game.cars[riding].mine() else game.cars[riding].fwd() * game.cars[riding].speed
		velocity = Vector3.ZERO
		return
	var v: Dictionary = game.my()
	var dead: bool = v["dead"]
	if v["bed"] != 0:
		velocity = Vector3.ZERO
		moving = Vector3.ZERO
		return
	if not _hoist.is_empty():
		_hoist[2] += delta / 0.3
		global_position = (_hoist[0] as Vector3).lerp(_hoist[1], minf(_hoist[2], 1.0)) + Vector3(0, 0.25 * sin(minf(_hoist[2], 1.0) * PI), 0)
		velocity = Vector3.ZERO
		if _hoist[2] >= 1.0:
			_hoist = []
		return
	var i := Vector2.ZERO
	var can: bool = not busy and not dead and not game.st["over"]
	if can:
		i = Input.get_vector("left", "right", "forward", "back")
		crouched = Input.is_action_pressed("crouch") or (crouched and _roof_low())
		if picking:                               # W and S are for the height now (A and D still walk)
			if absf(i.y) > 0.3:
				high = clampf(high - signf(i.y) * GD.LIFT * delta, GD.TREE_LOW, game.world.highest(_pick_tree) if _pick_tree >= 0 else GD.TREE_HIGH)
			i.y = 0.0
	if on_pal:                                    # he goes where you'd walk (see pal.gd); _sit_on_pal moves you
		velocity = Vector3.ZERO
		var fast_ := can and not crouched and Input.is_action_pressed("sprint")
		moving = Vector3(i.x, 0, i.y).rotated(Vector3.UP, yaw) * (float(GD.PAL["run"]) if fast_ else 3.8) if can else Vector3.ZERO
		return
	if not grip.is_empty():                       # (_cling moves you, every frame)
		velocity = Vector3.ZERO
		moving = Vector3.ZERO
		return
	if not zip.is_empty():
		_ride_zip(delta, can)
		return
	if rides.move(delta, can):
		return
	if not hook.is_empty():
		_swing_on_rope(delta, can)
		moving = Vector3.ZERO
		return
	_off_ladder -= delta
	if can and _off_ladder <= 0.0 and _climb(delta, i):
		moving = Vector3.ZERO
		return
	climbing = 0
	var dir := Vector3(i.x, 0, i.y).rotated(Vector3.UP, yaw)
	var fast := can and not crouched and Input.is_action_pressed("sprint") and dir.length() > 0.2 and not aiming and _reload <= 0.0
	var jaws: Node3D = held_by()
	if jaws != null:                              # half way down something's throat: you can hardly move, but you can hit it
		dir *= 0.12
		fast = false
	var swim := swimming()
	var speed: float = 2.3 if swim else GD.CROUCH if crouched else (GD.SPRINT if fast else GD.WALK * (0.7 if aiming else 1.0))
	var want := dir * speed
	var grip := 13.0 if is_on_floor() else (5.0 if swim else 2.2)
	velocity.x = lerpf(velocity.x, want.x, clampf(delta * grip, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, want.z, clampf(delta * grip, 0.0, 1.0))
	if swim:                                      # (you float, with your head out; Space pulls you up onto something)
		velocity.y = lerpf(velocity.y, clampf((Caves.WATER - 1.06 - global_position.y) * 3.5 + 0.12 * sin(_time_wet * 2.0), -1.5, 2.4), clampf(delta * 5.0, 0.0, 1.0))
		_time_wet += delta
		if can and Input.is_action_just_pressed("jump"):
			velocity.y = 6.7
		if want.length() > 1.0 and fmod(_time_wet, 0.9) < delta:
			Sfx.play3d("oar", global_position + Vector3.UP, -6.0, 1.2)
	elif is_on_floor():
		velocity.y = 4.8 if can and Input.is_action_just_pressed("jump") and not crouched and jaws == null else 0.0
	else:
		velocity.y -= 14.0 * delta
	var was := is_on_floor()
	_fall = minf(_fall, velocity.y) if not was else 0.0
	move_and_slide()
	if not was and is_on_floor() and _fall < -3.0:
		_land = clampf(-_fall / 9.0, 0.4, 1.6)
		if _fall < -4.4 and not crouched:
			_make_noise(0.4)
			game.do("land")
	_notice_stuck(delta, i.length() > 0.3 and jaws == null)
	var g: float = game.world.ground(global_position.x, global_position.z)
	if deep() and game.world.caves.inside(Caves.local(global_position)) < -0.9:          # (squeezed out through the rock: back in)
		global_position = game.free_spot(global_position, 0.42, 0.0, 9.0) + Vector3(0, 0.08, 0)
		velocity = Vector3.ZERO
	elif global_position.y < g - 1.0 and not inside() and (absf(global_position.x) > 2.2 or absf(global_position.z) > 2.2):
		global_position.y = g + 0.2                  # (fell through the ground: put back)
	elif Engine.get_physics_frames() % 30 == 0 and game.world.caves.in_rock(global_position):
		unstick()                                    # (inside the hollow rocks round a cave's mouth: no way out by yourself)
	elif global_position.y < -40.0:
		global_position = GD.START
	moving = Vector3(get_real_velocity().x, 0, get_real_velocity().z)
	if is_on_floor() and moving.length() > 0.8:      # footsteps
		_step += moving.length() * delta
		_bob += moving.length() * delta
		if _step > (2.2 if fast else 1.5):
			_step = 0.0
			Sfx.play3d("footstep", global_position, 2.0 if fast else (-12.0 if crouched else -4.0), 0.8 if inside() or deep() else 1.0)
			if fast and randf() < 0.12 and not deep():
				Sfx.play3d("twig", global_position)
	var f := feet()
	if f != "":
		var soft: int = game.up(id, "boots")
		_make_noise(0.72 * float(GD.UP_RUN[soft]) if f == "run" else 0.26 * float(GD.UP_WALK[soft]))
	var sh := _shape.shape as CapsuleShape3D
	var tall := 1.1 if crouched else 1.75
	if absf(sh.height - tall) > 0.01:
		sh.height = tall
		_shape.position.y = tall * 0.5


# ---------------------------------------------------------------- never stuck
## You're pushing a key and going nowhere. If every way is blocked, even jumping, the game pulls you out by itself.
## (Walking against a wall isn't being stuck: there's a way to go behind you.)
func _notice_stuck(delta: float, pushing: bool) -> void:
	if global_position.distance_to(_held_at) > 0.4:          # (you've got somewhere: all's well)
		_held_t = 0.0
		_held_at = global_position
		_tried = {}
		return
	if not pushing:
		return
	_held_t += delta
	_tried[int(roundf(wrapf(yaw + Input.get_vector("left", "right", "forward", "back").angle(), 0.0, TAU) / (PI / 4.0))) % 8] = true
	if _held_t > 3.5 and _tried.size() >= 4:      # you've tried every way you can think of
		unstick()
		return
	if _held_t < 1.6 or fmod(_held_t, 1.0) > delta:
		return
	for up: float in [0.05, 0.75]:
		var from := global_transform.translated(Vector3(0, up, 0))
		if up > 0.1 and test_move(global_transform, Vector3(0, up, 0)):          # (no room to jump)
			continue
		for i in 8:
			if not test_move(from, Vector3.FORWARD.rotated(Vector3.UP, i * PI / 4.0) * 0.45):
				return
	unstick()


## Out of wherever this is, to the nearest open spot (the vehicle too, if you're driving one).
func unstick() -> void:
	drop_rope()
	grip = {}
	zip = {}
	on_pal = false
	rides.leave()
	_hoist = []
	climbing = 0
	_held_t = 0.0
	_tried = {}
	if riding == OldPlane.RIDE:
		game.do("out")
		return
	if riding != 0:
		var c: Car = game.cars[riding]
		if seat == 0:
			c.global_position = game.free_spot(c.global_position, 2.6, 1.5, 24.0) + Vector3(0, 0.4, 0)
			c.speed = 0.0
			c.vel = Vector3.ZERO
		return
	global_position = game.free_spot(global_position, 0.42, 2.4, 18.0) + Vector3(0, 0.08, 0)
	velocity = Vector3.ZERO
	_fall = 0.0
	Sfx.play3d("swipe", global_position + Vector3.UP, -2.0, 0.8)
	game.hud.note("There you go: free again.", true)


func _make_noise(x: float) -> void:
	if game.jobs.has("feather") and x < 0.73 and riding == 0 and rides.on == "" and zip.is_empty() and _swing <= 0.0 and hook.is_empty():          # (feather boots)
		return
	loud = maxf(loud, x)


func _roof_low() -> bool:
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, 1.8, 0), 1)).is_empty()


## On a ladder: W goes up (or down, if you're looking down), S goes down, Space jumps off. True while you're on one.
func _climb(delta: float, i: Vector2) -> bool:
	var on := 0
	var l := Vector3.ZERO
	for b: int in game.builds:
		if game.builds[b]["kind"] == "ladder" and Vector2(game.builds[b]["pos"].x - global_position.x, game.builds[b]["pos"].z - global_position.z).length() < 1.8:
			l = Builds.local(game.builds[b], global_position)
			if absf(l.x) < 0.5 and l.z > Builds.LADDER_Z and l.z < 1.3 and l.y > -0.6 and l.y < Builds.high(game.builds[b]) + 0.04:
				on = b
				break
	if on == 0 and game.life and City.here(global_position):          # up the side of a house in the city
		for n in game.world.city.ladders.size():
			var e: Dictionary = game.world.city.ladders[n]
			if Vector2(e["pos"].x - global_position.x, e["pos"].z - global_position.z).length() < 1.8:
				l = Builds.local(e, global_position)
				if absf(l.x) < 0.5 and l.z > Builds.LADDER_Z and l.z < 1.3 and l.y > -0.6 and l.y < float(e["high"]) + 0.04:
					on = -n - 1
					break
	if on == 0:
		return false
	var b: Dictionary = game.builds[on] if on > 0 else game.world.city.ladders[-on - 1]
	var top := Builds.high(b)
	var out := Vector3(0, 0, 1).rotated(Vector3.UP, b["yaw"])
	var dir := Vector3(i.x, 0, i.y).rotated(Vector3.UP, yaw)
	if climbing == 0 and is_on_floor() and dir.dot(-out) < 0.35:          # just walking past
		return false
	if climbing == 0:
		_from_top = l.y > top - 1.0
	climbing = on
	_from_top = _from_top and i.y < -0.1
	var up := -i.y * (1.0 if pitch > -0.75 and not _from_top else -1.0)
	if is_on_floor() and up <= 0.0 and l.y < 0.6:
		climbing = 0
		return false
	if Input.is_action_just_pressed("jump"):
		climbing = 0
		_off_ladder = 0.5
		velocity = out * 3.2 + Vector3(0, 2.5, 0)
		return false
	if up > 0.0 and l.y > top - 0.12:
		if on < 0:                                    # over the top, and onto the roof
			_hoist = [global_position, Builds.world(b, Vector3(0, top + 0.05, b["in"])), 0.0]
			climbing = 0
			_off_ladder = 0.4
			return true
		if game.house_on(b["tree"]) != 0:          # up through the hole, and onto the floor
			_hoist = [global_position, Builds.world(b, Vector3(0, top + 0.03, 1.66)), 0.0]
			climbing = 0
			_off_ladder = 0.4
			return true
		up = 0.0
	var to := Builds.world(b, Vector3(0, l.y, Builds.LADDER_Z + 0.4)) - global_position
	velocity = Vector3(to.x * 8.0, up * 3.0, to.z * 8.0)
	move_and_slide()
	if absf(up) > 0.1:
		_step += delta * 3.0
		if _step > 1.0:
			_step = 0.0
			Sfx.play3d("footstep", global_position + Vector3.UP, -4.0, 1.5)
	return true


# ---------------------------------------------------------------- zip lines
## Hang on to the bar at this end (0 or 1) and off you go.
func start_zip(id_: int, end: int) -> void:
	var b: Dictionary = game.builds.get(id_, {})
	if not b.has("wire") or not zip.is_empty():
		return
	stop_building()
	drop_rope()
	climbing = 0
	var long := Builds.wire_long(b["wire"])
	zip = {"id": id_, "s": 0.55 if end == 0 else long - 0.55, "dir": 1.0 if end == 0 else -1.0, "v": 1.5, "from": global_position, "t": 0.0, "long": long}
	Sfx.play3d("hook_hit", global_position + Vector3(0, 2, 0), -2.0, 0.8)
	game.hud.tried("zip")


## The motor pulls you along, fast, and slows down before the end. Space or C lets go.
func _ride_zip(delta: float, can: bool) -> void:
	var b: Dictionary = game.builds.get(zip["id"], {})
	if not b.has("wire") or not can and (game.my()["dead"] or game.st["over"]):
		zip = {}
		return
	var wire: PackedVector3Array = b["wire"]
	var before := global_position
	var left: float = float(zip["long"]) - 0.55 - float(zip["s"]) if float(zip["dir"]) > 0.0 else float(zip["s"]) - 0.55
	zip["v"] = move_toward(zip["v"], clampf(left * 2.2, 2.0, GD.ZIP["speed"]), float(GD.ZIP["pull"]) * delta * (1.0 if left > 6.0 else 4.0))
	zip["s"] = float(zip["s"]) + float(zip["dir"]) * float(zip["v"]) * delta
	zip["t"] = float(zip["t"]) + delta
	var at := Builds.along(wire, zip["s"])
	var to := at - Vector3(0, GD.ZIP["hang"], 0)
	to.y = maxf(to.y, game.world.ground(to.x, to.z) + 0.1)
	global_position = (zip["from"] as Vector3).lerp(to, smoothstep(0.0, 0.3, zip["t"]))
	velocity = Vector3.ZERO
	moving = Vector3((global_position - before).x, 0, (global_position - before).z) / delta
	_make_noise(0.8)
	Sfx.loop3d("zip", "zip", at, 0.0, 0.7 + 0.5 * float(zip["v"]) / float(GD.ZIP["speed"]))
	if left <= 0.05:
		_leave_zip(b)
	elif can and float(zip["t"]) > 0.35 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("crouch")):
		var way := (Builds.along(wire, float(zip["s"]) + float(zip["dir"])) - at).normalized()
		velocity = way * float(zip["v"]) * 0.6 * Vector3(1, 0, 1)
		zip = {}


## You're there: a step in through the gap in the wall, or down on the ground.
func _leave_zip(b: Dictionary) -> void:
	var i := 1 if float(zip["dir"]) > 0.0 else 0
	zip = {}
	Sfx.play3d("hook_hit", global_position + Vector3(0, 2, 0), -4.0, 0.7)
	var in_: Vector3 = b["ends"][i][1]
	if b["kind"] == "zip" and b["to"][1 + i] != "":
		_hoist = [global_position, in_ + Vector3(0, 0.03, 0), 0.0]
		return
	global_position = Vector3(in_.x, maxf(in_.y, game.world.ground(in_.x, in_.z)) + 0.08, in_.z)
	if test_move(global_transform, Vector3(0, 0.05, 0)):          # (somebody's parked on it)
		global_position = game.free_spot(global_position, 0.42, 1.0, 14.0) + Vector3(0, 0.08, 0)


## The motor and the bar over anybody who's riding one.
func _show_zip() -> void:
	if not zipping():
		if _trolley:
			_trolley.visible = false
		return
	if _trolley == null:
		_trolley = Builds.trolley_node()
		_trolley.top_level = true
		add_child(_trolley)
	var at := global_position + Vector3(0, GD.ZIP["hang"], 0)
	if mine:
		at = Builds.along(game.builds[zip["id"]]["wire"], zip["s"]) if game.builds.has(zip["id"]) else at
	else:
		Sfx.loop3d("zip%d" % id, "zip", at, 0.0, 1.1)
	_trolley.visible = true
	_trolley.global_position = at
	if moving.length() > 0.5:
		_trolley.rotation = Vector3(0, atan2(moving.x, moving.z), 0)


# ---------------------------------------------------------------- the harpoon
func _fire_harpoon() -> void:
	if _wait > 0.0:
		return
	_wait = GD.HARPOON["every"]
	_fired = 0.3
	_back = 0.1
	_shake = maxf(_shake, 0.3)
	_make_noise(0.72)
	Sfx.play3d("harpoon", cam.global_position)
	var from := cam.global_position
	var to := from - cam.global_basis.z * float(GD.UP_ROPE[game.up(id, "rope")][0])
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	var f: Node3D = game.boss()
	var on: Dictionary = f.ray(from, to, 1.5) if f else {}
	if not on.is_empty():                         # into its hide (never mind the branches in between)
		hook = {"at": on["at"], "tree": -1, "hang": false, "t": -float(on["far"]) / 90.0, "foe": f.uid, "u": maxf(on["u"], Swallower.SPOT + 1.0), "ang": on["ang"]}
		_rope_at = on["at"]
		climbing = 0
		Sfx.play3d("hook_hit", on["at"])
		game.do("rope", on["at"])
		return
	if r.is_empty():
		drop_rope()
		game.hud.note("Nothing to hook. It reaches %d metres." % int(GD.UP_ROPE[game.up(id, "rope")][0]), false)
		return
	var at: Vector3 = r["position"]
	var o: Object = r["collider"]
	if o and "uid" in o:
		game.do("axe", o.uid)
		return
	hook = {"at": at, "tree": game.world.nearest_tree(at, 1.0) if at.y > game.world.ground(at.x, at.z) + 0.6 else -1, "hang": false, "t": -from.distance_to(at) / 90.0}
	_rope_at = at
	_slow_t = 0.0
	climbing = 0
	Sfx.play3d("hook_hit", at)
	game.fx.impact(at, r["normal"], "dust")
	game.do("rope", at)


func drop_rope() -> void:
	if not hook.is_empty():
		hook = {}
		_rope_at = null
		game.do("rope", null)


func _swing_on_rope(delta: float, can: bool) -> void:
	hook["t"] += delta
	var chest := global_position + Vector3(0, 1.2, 0)
	var to: Vector3 = (hook["at"] as Vector3) - chest
	if can and Input.is_action_just_pressed("jump"):          # let go with a leap
		drop_rope()
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		velocity = f * 5.5 + Vector3(0, 5.5, 0)
		move_and_slide()
		return
	if not can or Input.is_action_just_pressed("crouch"):
		drop_rope()
		velocity *= 0.4
		return
	if hook.has("foe"):
		_reel_to_beast(delta)
		return
	if hook["hang"]:
		velocity = Vector3.ZERO
		return
	if hook["t"] < 0.0:                       # (the hook's still on its way)
		velocity.y -= 14.0 * delta if not is_on_floor() else 0.0
		move_and_slide()
		return
	velocity = velocity.lerp(to.normalized() * float(GD.UP_ROPE[game.up(id, "rope")][1]), clampf(delta * 9.0, 0.0, 1.0))
	Sfx.loop3d("reel", "reel", global_position + Vector3.UP)
	move_and_slide()
	_slow_t = _slow_t + delta if get_real_velocity().length() < 3.0 else 0.0
	if to.length() < 1.15 or (_slow_t > 0.2 and to.length() < 3.2):
		var g: float = game.world.ground(global_position.x, global_position.z)
		if global_position.y < g + 1.2 and int(hook["tree"]) < 0:          # pulled along the ground: just let go
			drop_rope()
		else:
			hook["hang"] = true
			velocity = Vector3.ZERO
			game.hud.tried("fly")
	elif _slow_t > 0.35:
		drop_rope()


## Reeled in to something that's moving: through the branches, never mind what's in the way.
func _reel_to_beast(delta: float) -> void:
	var f: Node3D = game.foes.get(hook["foe"])
	if f == null or not f.can_hold(hook["u"]):
		drop_rope()
		return
	var at: Vector3 = f.model.hold(hook["u"], hook["ang"])[0]
	hook["at"] = at
	_rope_at = at
	velocity = Vector3.ZERO
	if hook["t"] < 0.0:
		return
	Sfx.loop3d("reel", "reel", global_position + Vector3.UP)
	global_position = global_position.move_toward(at - Vector3(0, 1.0, 0), maxf(26.0, float(GD.UP_ROPE[game.up(id, "rope")][1])) * delta)
	if global_position.distance_to(at - Vector3(0, 1.0, 0)) < 1.2:
		grip = {"uid": f.uid, "u": hook["u"], "ang": hook["ang"], "t": 0.0, "slip": 0.0}
		drop_rope()
		take("axe")
		_idle = 9.0
		Sfx.play3d("hook_hit", at, 0.0, 0.8)


## On its back: W climbs towards its head, Space holds on tight while it shakes, C lets go.
func _cling(delta: float) -> void:
	var f: Node3D = game.foes.get(grip["uid"])
	if f == null or game.my()["dead"] or riding != 0:
		grip = {}
		return
	var can: bool = not busy and not game.st["over"]
	grip["t"] += delta
	_idle += delta
	holding = can and Input.is_action_pressed("jump")
	if not f.can_hold(grip["u"]) or (can and Input.is_action_just_pressed("crouch")):
		let_go(4.0 if f.can_hold(grip["u"]) else 9.0)
		return
	grip["slip"] = float(grip["slip"]) + delta if f.shake == 2 and not holding else 0.0
	if grip["slip"] > 0.6:
		let_go(10.0)
		game.hud.note("It shook you off! Hold Space when it shakes.", false)
		return
	if can and not holding:
		var i := Input.get_vector("left", "right", "forward", "back")
		grip["u"] = clampf(float(grip["u"]) + i.y * float(GD.SWALLOWER["climb"]) * delta, Swallower.SPOT + 1.0, 29.0)
		grip["ang"] = wrapf(float(grip["ang"]) + i.x * 1.1 * delta, -PI, PI)
		if i.y < 0.0:                             # (climbing brings you round onto its back by itself)
			grip["ang"] = move_toward(grip["ang"], 0.0, 2.0 * delta)
			_step += delta * 2.6
			if _step > 1.0:
				_step = 0.0
				Sfx.play3d("impact_dirt", global_position + Vector3.UP, -6.0, 0.8)
	var h: Array = f.model.hold(grip["u"], grip["ang"])
	global_position = (h[0] as Vector3) + (h[1] as Vector3) * 0.95 - Vector3(0, _eye, 0)
	if _idle > 0.8:                               # leave the mouse alone and you look towards its head
		var d := ((h[2] as Vector3) - (h[1] as Vector3) * 0.42).normalized()
		if Vector2(d.x, d.z).length() > 0.12:
			yaw = lerp_angle(yaw, atan2(-d.x, -d.z), clampf(delta * 5.0, 0.0, 1.0))
		pitch = lerpf(pitch, clampf(asin(d.y), -1.3, 1.3), clampf(delta * 5.0, 0.0, 1.0))


## Up on Bigfoot's shoulders. E, Space or C gets you down.
func _sit_on_pal() -> void:
	var p: Node3D = game.foes.get(int(game.my()["pal_uid"]))
	var can: bool = not busy and not game.st["over"]
	if p == null or game.my()["dead"] or riding != 0 or not hook.is_empty() or not grip.is_empty() or p.mode == 2 or p.global_position.distance_to(global_position) > 12.0:
		_get_down()
		return
	global_position = p.shoulders()
	if can and (Input.is_action_just_pressed("use") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("crouch")):
		_get_down()


func _get_down() -> void:
	on_pal = false
	_use_on = {}
	_use_t = 0.0
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	velocity = f * 2.4 + Vector3(0, 1.5, 0)


## Close enough to the glowing spot to chop it?
func at_spot() -> bool:
	return not grip.is_empty() and float(grip["u"]) < Swallower.SPOT + 2.3 and absf(float(grip["ang"])) < 0.7          # (on its back, not round the side)


func let_go(push: float) -> void:
	var f: Node3D = game.foes.get(grip["uid"])
	if f:
		var h: Array = f.model.hold(grip["u"], grip["ang"])
		velocity = ((h[1] as Vector3) * Vector3(1, 0, 1)).normalized() * push + Vector3(0, 4.0, 0)
	grip = {}
	holding = false
	global_position.y = maxf(global_position.y, game.world.ground(global_position.x, global_position.z) + 0.3)
	Sfx.play3d("swipe", global_position + Vector3.UP, 0.0, 0.7)


## Everybody's rope: from their hands to the hook.
func _show_rope() -> void:
	if _rope_at == null:
		if _rope:
			_rope.visible = false
			_hook_node.visible = false
		return
	if _rope == null:
		_rope = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.014
		c.bottom_radius = 0.014
		c.height = 1.0
		c.radial_segments = 5
		c.rings = 0
		_rope.mesh = c
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.42, 0.36, 0.24)
		m.roughness = 1.0
		_rope.material_override = m
		_rope.top_level = true
		add_child(_rope)
		_hook_node = Props.hook()
		_hook_node.top_level = true
		add_child(_hook_node)
	var a: Vector3 = _hand.global_transform * _muzzle if mine and held == "harpoon" else global_position + Vector3(0, 1.3, 0)
	var e: Vector3 = _rope_at
	if mine and not hook.is_empty() and float(hook["t"]) < 0.0:
		var d := a.distance_to(e)
		e = a.lerp(e, clampf(1.0 + float(hook["t"]) * 90.0 / maxf(d, 1.0), 0.02, 1.0))
	_rope.visible = true
	_hook_node.visible = true
	var y := e - a
	var l := maxf(y.length(), 0.01)
	var b: Basis = Kit.MM.MB.basis_y(y)
	_rope.global_transform = Transform3D(Basis(b.x, b.y * l, b.z), (a + e) * 0.5)
	_hook_node.global_transform = Transform3D(Basis(b.x, b.z, -b.y).orthonormalized(), e)


func show_rope(at: Variant) -> void:
	if mine:
		if at == null and not hook.is_empty():          # (you've just been knocked down)
			hook = {}
			_rope_at = null
		return
	if at != null:
		Sfx.play3d("harpoon", global_position + Vector3.UP)
		Sfx.play3d("hook_hit", at)
	_rope_at = at


# ---------------------------------------------------------------- in a vehicle
## The game says where we're sitting (in_car 0 = on foot). Called every frame, after the vehicles have moved.
func ride(in_car: int, at: int, _delta: float) -> void:
	var c: Node3D = game.plane if in_car == OldPlane.RIDE else game.cars.get(in_car)
	if in_car != riding:
		if in_car == 0 and riding == OldPlane.RIDE:
			_leave_plane()
		elif in_car == 0:
			_step_out(game.cars.get(riding))
		elif mine:
			yaw = c.yaw
			pitch = -0.1
			stop_building()
			drop_rope()
			grip = {}
			zip = {}
		riding = in_car
		_shape.set_deferred("disabled", in_car != 0)
		if _body:
			_body.queue_free()
			_body = null
	if in_car == 0:
		return
	if at != seat and mine and at == 0:
		yaw = c.yaw
	seat = at
	yaw = wrapf(yaw + c.turned, -PI, PI)
	global_position = c.seat_point(at) - Vector3(0, 0.62, 0)
	if mine and _body == null:
		_body = People.build("assault", Net.players.keys().find(id) % 4, "woodland")
		game.add_child(_body)


## Out of the plane (or it's just landed): you're standing by its door.
func _leave_plane() -> void:
	if not mine:
		return
	cam.far = FAR
	global_position = game.plane.beside(seat) + Vector3(0, 0.12, 0)
	velocity = Vector3.ZERO
	var sh := PhysicsShapeQueryParameters3D.new()
	sh.shape = _shape.shape
	sh.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 1.0, 0))
	sh.collision_mask = 1 | 16
	if not get_world_3d().direct_space_state.intersect_shape(sh, 1).is_empty():          # (something's parked there)
		global_position = game.free_spot(global_position, 0.42, 1.0, 18.0) + Vector3(0, 0.08, 0)
	var to: Vector3 = game.plane.global_position - global_position
	yaw = atan2(-to.x, -to.z)
	pitch = 0.05


func _step_out(c: Node3D) -> void:
	if c == null or not mine:
		return
	var h: Vector2 = c.d["half"]
	for o: Vector3 in [Vector3(-h.x - 0.6, 0.1, 0), Vector3(h.x + 0.6, 0.1, 0), Vector3(0, 0.1, h.y + 0.7), Vector3(0, 0.1, -h.y - 0.7)]:
		var p: Vector3 = c.global_transform * o
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c.global_position + Vector3(0, 1.2, 0), p + Vector3(0, 1.0, 0), 1)).is_empty():
			global_position = Vector3(p.x, maxf(game.world.ground(p.x, p.z), c.global_position.y - 1.0) + 0.15, p.z)
			break
	pitch = clampf(pitch, -0.4, 0.4)


## Sitting somewhere you can use your own gun?
func hands_free() -> bool:
	return riding == 0 or (seat != 0 and riding != OldPlane.RIDE)


func _ride_buttons() -> void:
	if riding == OldPlane.RIDE:
		if Input.is_action_just_pressed("use"):
			game.do("out")
		if Input.is_action_just_pressed("jump"):
			game.do("engines")
		return
	var c: Car = game.cars[riding]
	if Input.is_action_just_pressed("use"):
		game.do("leave")
	if Input.is_action_just_pressed("crouch"):
		chase = not chase
	if Input.is_action_just_pressed("seat"):             # X: the other seat
		var seats: Array = c.info()["seats"]
		for k in range(1, seats.size()):
			if seats[(seat + k) % seats.size()] == 0:
				game.do("seat", (seat + k) % seats.size())
				break
	if seat == 0:
		if Input.is_action_just_pressed("light"):
			game.do("carlights")
		if Input.is_action_just_pressed("fire"):
			game.do("horn")
		_make_noise(0.85 if absf(c.speed) > 2.0 else 0.4)


func _ride_camera(delta: float) -> void:
	_idle += delta
	if riding == OldPlane.RIDE:
		var out: bool = game.plane.scene() and not game.plane.eyes()          # (looking at the plane from outside)
		if game.plane.scene():
			cam.far = 2200.0
			cam.global_transform = game.plane.camera()
			cam.rotation += _shaking() * 0.6
		else:
			cam.global_position = game.plane.seat_point(seat) + Vector3(0, 0.84, 0)
			cam.global_rotation = Vector3(pitch, yaw, 0) + _shaking()
		if _body:
			_body.visible = out
			_body.global_position = global_position
			_body.rotation.y = game.plane.yaw
			People.set_mask(_body, true)
			People.animate(_body, {"speed": 0.0, "air": true, "aim_pitch": -0.2, "weapon": "rifle"}, delta)
		return
	var c: Car = game.cars[riding]
	var look := Vector3(pitch + _kick.y, yaw + _kick.x, 0)
	if chase and seat == 0:
		if _idle > 1.1 and absf(c.speed) > 2.5:          # leave the mouse alone and it swings round behind
			yaw = lerp_angle(yaw, c.yaw if c.speed > -1.0 else c.yaw + PI, clampf(delta * 2.6, 0.0, 1.0))
			pitch = lerpf(pitch, -0.16, clampf(delta * 1.5, 0.0, 1.0))
		look = Vector3(pitch, yaw, 0)
		var top := c.global_position + Vector3(0, float(c.d["tall"]) + 0.55, 0)
		var back := Basis.from_euler(Vector3(minf(pitch, 0.25), yaw, 0)) * Vector3(0, 0.3, 2.5 + (c.d["half"] as Vector2).y * 1.7)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + back, 1))
		cam.global_position = top + back if hit.is_empty() else (hit["position"] as Vector3).lerp(top, 0.08)
		cam.global_position.y = maxf(cam.global_position.y, game.world.ground(cam.global_position.x, cam.global_position.z) + 0.4)
	else:
		cam.global_position = c.seat_point(seat) + Vector3(0, 0.8, 0)
	cam.global_rotation = look + _shaking()
	if _body:
		_body.visible = chase and seat == 0
		_body.global_position = global_position
		_body.rotation.y = c.yaw
		People.set_mask(_body, true)
		People.animate(_body, {"speed": 0.0, "air": true, "aim_pitch": -0.2, "weapon": "rifle"}, delta)


func _shaking() -> Vector3:
	var ms := Time.get_ticks_msec()
	return Vector3(sin(ms * 0.05), cos(ms * 0.043), 0.6 * sin(ms * 0.037)) * _shake * 0.022


# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	_show_rope()
	_show_zip()
	if ride_kind() != "" or rides._kind != "":
		rides.show_it(delta, ride_kind())
	if mine and not grip.is_empty():
		_cling(delta)
	if mine and on_pal:
		_sit_on_pal()
	var tl: Array = GD.UP_TORCH[game.up(id, "torch")]
	_torch.spot_range = tl[0]
	_torch.light_energy = tl[1]
	_torch.spot_angle = tl[2]
	if not mine:
		_show_other(delta)
		return
	var v: Dictionary = game.my()
	var dead: bool = v["dead"]
	hurt_v = maxf(0.0, hurt_v - delta * 0.9)
	hit_mark = maxf(0.0, hit_mark - delta * 4.0)
	_shake = maxf(0.0, _shake - delta * 2.2)
	_land = maxf(0.0, _land - delta * 4.0)
	blood = maxf(0.0, blood - delta * 0.05)
	_fired = maxf(0.0, _fired - delta)
	loud = maxf(0.0, loud - delta * 0.9)
	if not busy and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:         # controller look
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.12:
			yaw -= rx * delta * 2.8
		if absf(ry) > 0.12:
			pitch = clampf(pitch - ry * delta * 2.2, -1.5, 1.5)
	if not held in owned():
		held = "pistol"
	if _gun_node == null or _gun_node.get_meta("id") != _hand_id():
		_make_hands()
	_buttons(delta, v, dead)
	# the camera
	_kick = _kick.lerp(Vector2.ZERO, clampf(delta * 9.0, 0.0, 1.0))
	_eye = lerpf(_eye, 0.3 if dead else (0.95 if crouched else EYE), clampf(delta * 9.0, 0.0, 1.0))
	var b := sin(_bob * 4.2) * 0.024 * clampf(moving.length() / 4.0, 0.0, 1.4)
	rotation.y = yaw
	cam.position = Vector3(cos(_bob * 2.1) * 0.015, _eye + b - _land * 0.09, 0)
	cam.rotation = Vector3(pitch + _kick.y, _kick.x, 0.9 if dead else 0.0) + _shaking()
	if riding != 0:
		_ride_camera(delta)
	elif v["bed"] != 0 and game.builds.has(v["bed"]):
		_lie_down(game.builds[v["bed"]])
	if game.life and game.life.scene():          # (the giant's burning: see city_life.gd)
		cam.global_transform = game.life.camera()
		cam.far = 900.0
	elif cam.far == 900.0:
		cam.far = FAR
	var g := gun()
	aiming = not dead and not busy and building == "" and hands_free() and (g != "" or held == "camera") and Input.is_action_pressed("aim") and _reload <= 0.0 and v["bed"] == 0
	_aim_f = move_toward(_aim_f, 1.0 if aiming else 0.0, delta * 6.0)
	var zoom: float = GD.GUNS[g]["zoom"] if g != "" else (2.2 if held == "camera" else 1.0)
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.fov) * 0.5) / lerpf(1.0, zoom, _aim_f)))
	_torch.visible = light_on and not dead
	var helmet: bool = game.jobs.has("helmet")          # (light all round you)
	_fill.visible = deep() or helmet
	_fill.light_energy = 1.25 if helmet else 0.55
	_fill.omni_range = 17.0 if helmet else 11.0
	_show_hands(delta, dead or v["bed"] != 0)
	_find_target(v, dead)
	var jaws: Node3D = held_by()
	if jaws and not dead:                         # it turns you round to face it (that's a mistake)
		if _jaws < 0.45:
			var o: Vector3 = jaws.global_position - global_position
			yaw = lerp_angle(yaw, atan2(-o.x, -o.z), clampf(delta * 12.0, 0.0, 1.0))
			pitch = lerpf(pitch, -0.06, clampf(delta * 12.0, 0.0, 1.0))
		_jaws += delta
		_shake = maxf(_shake, 0.35)
	else:
		_jaws = 0.0
	_heart -= delta
	if not dead and v["hp"] < 35.0 and _heart <= 0.0:
		_heart = lerpf(0.65, 1.1, v["hp"] / 35.0)
		Sfx.play2d("heart")


func _lie_down(b: Dictionary) -> void:
	var n := 0
	var beds: Array = Builds.INSIDE[b["kind"]]["beds"]
	for who: int in game.vit:          # the second one in takes the second bed
		if who == id:
			break
		if game.vit[who]["bed"] == b["id"]:
			n += 1
	var e: Array = beds[n % beds.size()]
	cam.global_position = Builds.place(b, (e[0] as Vector3) + Vector3(0, 0.72, -0.62))
	cam.global_rotation = Vector3(clampf(pitch, -0.5, 1.3), yaw, 0)


func _buttons(delta: float, v: Dictionary, dead: bool) -> void:
	_wait -= delta
	if _reload > 0.0:
		_reload -= delta
		if _reload <= 0.0:
			_finish_reload()
	_axe(delta)
	if busy or game.st["over"]:
		_use_t = 0.0
		hold = 0.0
		return
	if dead:
		if Input.is_action_just_pressed("use"):
			game.do("selfrevive")
		stop_building()
		_use_t = 0.0
		hold = 0.0
		return
	if riding == OldPlane.RIDE and game.plane.scene():
		if Input.is_action_just_pressed("jump"):
			game.do("skip")
		return
	if game.life and game.life.scene():
		if Input.is_action_just_pressed("jump"):
			game.life.skip()
		return
	if v["bed"] != 0:
		if Input.is_action_just_pressed("use") or Input.is_action_just_pressed("jump"):
			game.do("getup")
		stop_building()
		return
	if riding != 0:
		_ride_buttons()
	if (riding == 0 or seat != 0) and Input.is_action_just_pressed("light"):
		light_on = not light_on
		Sfx.play2d("dry", -4.0, 1.6)
	if Input.is_action_just_pressed("heal"):
		game.do("heal")
	if Input.is_action_just_pressed("goggles"):
		game.goggles.turn()
	if Input.is_action_just_pressed("wind") and game.jobs.has("key"):
		game.do("wind")
	if Input.is_action_just_pressed("ping"):
		var to := cam.global_position - cam.global_basis.z * 120.0
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, to, 1 | 4))
		game.do("ping", r["position"] if not r.is_empty() else to)
	for t: String in ["box", "flare"]:
		if Input.is_action_just_pressed(t) and _wait <= 0.0:
			if v["pack"][t] > 0:
				_wait = 0.5
			game.do("throw", [t, cam.global_position - cam.global_basis.z * 0.4, -cam.global_basis.z])
	if not hands_free():
		return
	if Input.is_action_just_pressed("whistle") and int(v["pal"]) >= 0:
		game.do("fetch")
	if deep() and Input.is_action_just_pressed("build"):
		game.hud.note("You can't build down in a cave", false)
	elif riding == 0 and not on_pal and zip.is_empty() and rides.on == "" and Input.is_action_just_pressed("build"):
		if building == "":
			start_building("hut" if game.wood_of(id) >= GD.BUILD["hut"]["cost"] or City.here(global_position) else "ladder")
		else:
			stop_building()
	if building != "":
		_build_buttons(delta)
	else:
		var have := owned()
		for i in mini(10, have.size()):
			if Input.is_action_just_pressed("slot%d" % (i + 1)):
				take(have[i])
		if Input.is_action_just_pressed("next"):
			take(have[posmod(have.find(held) + 1, have.size())])
		elif Input.is_action_just_pressed("prev"):
			take(have[posmod(have.find(held) - 1, have.size())])
		if Input.is_action_just_pressed("reload"):
			_start_reload()
		if held == "axe" or held == "pick":
			if Input.is_action_pressed("fire") and _swing <= 0.0 and riding == 0 and not (holding and not grip.is_empty()):
				_swing = 0.001
				_swung = false
				Sfx.play2d("swipe", -6.0, 0.8)
		elif held == "camera":
			if Input.is_action_just_pressed("fire") and _wait <= 0.0:
				_wait = 1.0
				game.photos.take()
		elif held == "harpoon":
			if Input.is_action_just_pressed("fire") and riding == 0:
				_fire_harpoon()
		elif gun() != "":
			if mags[held] <= 0 and reserve(held) > 0 and _wait <= 0.0 and _reload <= 0.0:
				_start_reload()                  # empty: it reloads by itself
			if Input.is_action_just_pressed("fire") or (GD.GUNS[held]["auto"] and Input.is_action_pressed("fire")):
				_fire(Input.is_action_just_pressed("fire"))
	if riding == 0:
		_use_button(delta)
	else:
		hold = 0.0


## Hold something else (bought just now, or picked with the keys).
func take(g: String) -> void:
	if not mags.has(g) and GD.GUNS.has(g):
		mags[g] = game.mag_size(id, g)
	if g != held:
		if held == "harpoon":
			drop_rope()
		held = g
		_reload = 0.0
		_wait = 0.25
		_swing = 0.0
		Sfx.play2d("reload", -12.0, 1.4)


# ---------------------------------------------------------------- the axe
func _axe(delta: float) -> void:
	if _swing <= 0.0:
		return
	_swing += delta / float(GD.AXE["every"] if held == "axe" else GD.PICK["every"])
	if _swing >= 0.42 and not _swung and not grip.is_empty():          # up on The Swallower
		_swung = true
		var f: Node3D = game.foes.get(grip["uid"])
		if f and at_spot():
			_shake = maxf(_shake, 0.5)
			hit_mark = 1.0
			Sfx.play3d("chop", f.spot(), 2.0, 0.8)
			game.fx.impact(f.spot(), Vector3.UP, "spark")
			game.do("axe", grip["uid"])
		else:
			game.hud.note("Climb up to the glowing spot first (W)", false)
	if _swing >= 0.42 and not _swung:
		_swung = true
		var from := cam.global_position
		var aq := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * float(GD.AXE["reach"] if held == "axe" else GD.PICK["reach"]), 1 | 4)
		aq.collide_with_areas = true
		var r := get_world_3d().direct_space_state.intersect_ray(aq)
		if not r.is_empty():
			var at: Vector3 = r["position"]
			var o: Object = r["collider"]
			if o is Area3D:
				o = (o as Area3D).get_parent()
			_shake = maxf(_shake, 0.35)
			_make_noise(0.8)
			var pick := held == "pick"
			if o and o.has_meta("borer") and game.deep.boss():          # (its hull: that's him)
				o = game.deep.boss()
			Sfx.play3d("chop" if not pick else "mine_hit", at)
			game.fx.impact(at, r["normal"], "wood" if not pick else "spark")
			if o and "uid" in o:
				hit_mark = 1.0
				game.do("axe" if not pick else "pick", o.uid)
			elif o and o.has_meta("ore"):
				if pick:
					game.do("mine", o.get_meta("ore"))
				else:
					game.hud.note("The axe only makes sparks. You need a pickaxe: the man in the mask sells one." if not "pick" in game.my()["guns"] else "Use the pickaxe for that (%d)" % (owned().find("pick") + 1), false)
			elif pick:
				pass
			elif o and o.has_meta("junk"):          # old furniture: that's wood
				game.do("junk", o.get_meta("junk"))
			else:
				var tree: int = game.world.nearest_tree(at, 1.0)
				if tree >= 0:
					game.do("chop", tree)
	if _swing >= 1.0:
		_swing = 0.0


# ---------------------------------------------------------------- guns
func _start_reload() -> void:
	var g := gun()
	if g == "" or _reload > 0.0 or mags[g] >= game.mag_size(id, g):
		return
	if reserve(g) <= 0:
		game.hud.note("No ammo left. %s" % ("There might be some in the miners' lockers." if deep() else "The man in the bunker sells it." if not City.here(global_position) else "The survivors sell it."), false)
		return
	_reload = GD.GUNS[g]["reload"]
	Sfx.play2d("reload", -3.0)


func _finish_reload() -> void:
	var g := gun()
	if g != "":
		var n := mini(game.mag_size(id, g) - int(mags[g]), reserve(g))
		mags[g] += n
		game.do("reload", [g, n])


func reloading() -> float:
	return 0.0 if _reload <= 0.0 or gun() == "" else 1.0 - _reload / float(GD.GUNS[gun()]["reload"])


func _fire(pressed: bool) -> void:
	var g := gun()
	if _wait > 0.0 or _reload > 0.0:
		return
	if mags[g] <= 0:
		if pressed:
			Sfx.play2d("dry")
			_start_reload()
		return
	var d: Dictionary = GD.GUNS[g]
	if g == "flamer":
		_flame(d)
		return
	mags[g] -= 1
	_wait = 60.0 / float(d["rpm"])
	_fired = 0.3
	_make_noise(1.0 if game.up(id, "silencer") == 0 else 0.5)
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var spread := deg_to_rad(d["spread"]) * lerpf(1.0, 0.4 if d["pellets"] == 1 else 0.75, _aim_f) * (1.0 + clampf(moving.length() / 6.0, 0.0, 1.0))
	var hits: Array = []
	var space := get_world_3d().direct_space_state
	var mz := _hand.global_transform * _muzzle
	for i in int(d["pellets"]):
		var dir := (fwd + cam.global_basis.x * randfn(0.0, spread * 0.6) + cam.global_basis.y * randfn(0.0, spread * 0.6)).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * float(d["range"]), 1 | 4)
		q.collide_with_areas = true
		var r := space.intersect_ray(q)
		var end: Vector3 = r["position"] if not r.is_empty() else from + dir * float(d["range"])
		var big: Dictionary = game.boss().ray(from, end) if game.boss() else {}
		if not big.is_empty():                    # it just bounces off
			end = big["at"]
			hits.append([game.boss().uid, false])
			game.fx.impact(end, -dir, "spark")
			Sfx.play3d("ricochet", end)
			r = {}
		if not r.is_empty():
			var c: Object = r["collider"]
			if c is Area3D:
				c = (c as Area3D).get_parent()
			if c and "uid" in c:
				hits.append([c.uid, c.is_head(end)])
				if c.kind in ["clockjaw", "searchlight"]:
					game.fx.impact(end, r["normal"], "spark")
					Sfx.play3d("ricochet", end)
				else:
					hit_mark = 1.0
					game.fx.impact(end, r["normal"], "wood")
					Sfx.play2d("hit_marker")
			elif c and c.has_meta("barrel"):
				game.do("boom")
			elif i < 4:
				game.fx.impact(end, r["normal"], "dust")
				Sfx.play3d("impact_dirt", end, -4.0)
		if i < 5:
			game.fx.shot(mz, end, Color(1.0, 0.8, 0.45), i == 0)
	Sfx.play3d(d["sound"] if game.up(id, "silencer") == 0 or g == "crossbow" else "hushed", mz, -3.0 if g != "crossbow" else 4.0)
	var k := deg_to_rad(d["kick"]) * lerpf(1.0, 0.65, _aim_f)
	_kick += Vector2(randf_range(-0.4, 0.4) * k, k)
	pitch = clampf(pitch + k * 0.28, -1.5, 1.5)
	_back = minf(_back + 0.035 + float(d["kick"]) * 0.012, 0.13)
	game.do("shot", [g, from, fwd, hits])


## The flamethrower: a cone of fire. Zombies catch light at once.
func _flame(d: Dictionary) -> void:
	mags["flamer"] -= 1
	_wait = 60.0 / float(d["rpm"])
	_fired = 0.2
	_make_noise(0.45)
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var mz := _hand.global_transform * _muzzle
	var far: float = d["range"]
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + fwd * far, 1))
	if not r.is_empty():
		far = maxf(1.0, from.distance_to(r["position"]))
		if (r["collider"] as Object).has_meta("barrel"):
			game.do("boom")
	game.fx.spray(mz, from + fwd * far)
	Sfx.loop3d("flamer%d" % id, "fire", mz, 8.0, 1.5)
	var hits: Array = []
	for f: Node3D in game.foes.values():
		var o := f.global_position + Vector3(0, minf(float(f.height) * 0.5, 2.5), 0) - from
		var along := o.dot(fwd)
		if hits.size() < int(d["pellets"]) and along > 0.0 and along < far + 1.0 + float(f.radius) and (o - fwd * along).length() < 0.7 + along * 0.16 + float(f.radius):
			hits.append([f.uid, false])
	if not hits.is_empty():
		hit_mark = 1.0
	game.do("shot", ["flamer", from, fwd, hits])


# ---------------------------------------------------------------- what you see in your hands
func _hand_id() -> String:
	return "%s%d%s" % [held, game.up(id, "gold"), game.jobs.has("goldgun")]


func _make_hands() -> void:
	if _gun_node:
		_gun_node.queue_free()
	_gun_node = Bunker.gun_mesh(held)
	_gun_node.set_meta("id", _hand_id())
	if held == "pistol" and game.jobs.has("goldgun"):
		(_gun_node.get_node("Gun") as MeshInstance3D).material_override = gold()
	if held == "axe" and game.up(id, "gold") > 0:
		(_gun_node.get_node("Gun") as MeshInstance3D).material_override = gold()
	_muzzle = _gun_node.get_meta("muzzle")
	_gun_node.add_child(Guns.hands(held))          # and two gloved hands
	for c in _gun_node.get_children():
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(c as MeshInstance3D).layers = 2             # (your own torch doesn't light your own hands)
	_hand.add_child(_gun_node)


static var _gold: StandardMaterial3D

## The golden axe from the secret page.
static func gold() -> StandardMaterial3D:
	if _gold == null:
		_gold = StandardMaterial3D.new()
		_gold.albedo_color = Color(1.0, 0.72, 0.2)
		_gold.metallic = 0.85
		_gold.roughness = 0.24
		_gold.emission_enabled = true
		_gold.emission = Color(0.35, 0.2, 0.03)
	return _gold


func _show_hands(delta: float, dead: bool) -> void:
	_back = lerpf(_back, 0.0, clampf(delta * 12.0, 0.0, 1.0))
	_hand.visible = not dead and hands_free() and building == "" and not (game.life and game.life.scene())
	var fast := moving.length() > GD.WALK + 0.8
	var down := 0.14 if _reload > 0.0 else (0.22 if (_wait > 0.12 and _fired <= 0.0) or climbing != 0 else 0.0)
	var sway := Vector3(cos(_bob * 2.1) * 0.012, absf(sin(_bob * 2.1)) * 0.012, 0) * clampf(moving.length() / 3.0, 0.0, 1.5) * (1.0 - 0.8 * _aim_f)
	var at := Vector3(0.19, -0.2 - down, -0.46)
	var rot := Vector3(_back * 0.8, 0.0, 0.0)
	if held == "camera":
		at = Vector3(0.05, -0.24 - down, -0.4).lerp(Vector3(0.0, -0.42, -0.3), _aim_f)
	elif held == "axe" or held == "pick":
		at = Vector3(0.24, -0.3 - down, -0.4)
		rot = Vector3(0.95, 0.28, 0.12)
		if _swing > 0.0:                          # back over the shoulder, and down
			var k := _swing
			var e := smoothstep(0.0, 0.26, k) * 0.7 - smoothstep(0.26, 0.44, k) * 2.3 + smoothstep(0.5, 1.0, k) * 1.6
			rot = Vector3(0.95 + e, 0.28 + 0.35 * sin(k * PI), 0.12 + 0.5 * sin(k * PI))
			at += Vector3(-0.12, 0.1, -0.12) * sin(k * PI)
	else:
		var line: float = {"shotgun": 0.1, "pistol": 0.101, "harpoon": 0.11}.get(held, 0.126)
		var sight := Vector3(0.0, -line, -0.24 if held != "pistol" else -0.42)
		at = at.lerp(sight, _aim_f * _aim_f * (3.0 - 2.0 * _aim_f)) + Vector3(0, 0, _back)
		if fast and _aim_f < 0.1:
			rot += Vector3(-0.35, 0.5, 0.1)
			at += Vector3(-0.02, -0.03, 0.04)
		if _reload > 0.0:
			rot += Vector3(0.35, 0.25, -0.5)
	var quick := 30.0 if _swing > 0.0 else 14.0
	_hand.position = _hand.position.lerp(at + sway, clampf(delta * quick, 0.0, 1.0))
	_hand.rotation = _hand.rotation.lerp(rot, clampf(delta * quick, 0.0, 1.0))


# ---------------------------------------------------------------- building
func start_building(kind: String) -> void:
	building = kind
	_turn = 0.0
	picking = false
	high = GD.TREE_FLOOR
	Sfx.play2d("ui_click")


func stop_building() -> void:
	building = ""
	picking = false
	_pick_tree = -1
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_ghost_kind = ""


## How tall a ladder on the tree you're looking at would be.
func _tall() -> float:
	var up: int = game.house_on(_spot.get("tree", -1)) if not _spot.is_empty() else 0
	return Builds.high(game.builds[up]) if up != 0 else GD.TREE_FLOOR


## What the thing you're about to build costs (a tree house: the higher, the more).
func build_cost() -> int:
	return GD.build_cost(building, snappedf(high, 0.1))


func _build_buttons(delta: float) -> void:
	var order: Array = game.build_order()
	if not building in order:
		start_building(order[0])
	for i in order.size():
		if Input.is_action_just_pressed("slot%d" % (i + 1)):
			start_building(order[i])
	if Input.is_action_just_pressed("next"):
		start_building(order[posmod(order.find(building) + 1, order.size())])
	elif Input.is_action_just_pressed("prev"):
		start_building(order[posmod(order.find(building) - 1, order.size())])
	if Input.is_action_just_pressed("reload"):
		_turn += PI * 0.25
	if Input.is_action_just_pressed("aim"):
		stop_building()
		return
	_find_spot()
	var want := building
	if building == "bridge":
		want = "bridge %d %d" % [_spot.get("tree", -1), _spot.get("to", -1)]
	elif building == "zip":
		want = "zip %d %d %s" % [_spot.get("tree", -1), _spot.get("to", -1), _spot.get("end", Vector3.ZERO)]
	elif building in ["rbridge", "rzip"]:
		want = "%s %s %s" % [building, _spot.get("from", Vector3.ZERO), _spot.get("end", Vector3.ZERO)]
	elif building == "ladder":                    # (as tall as the house that's up there, if there is one)
		want = "ladder %.1f" % _tall()
	_ghost_t -= delta
	if _ghost == null or (_ghost_kind != want and (not building in ["zip", "rzip", "rbridge"] or _ghost_t <= 0.0)):          # (a zip line follows where you look: a few times a second is enough)
		if _ghost:
			_ghost.queue_free()
		_ghost_t = 0.09
		_ghost_high = high
		if not building in ["bridge", "zip", "rbridge", "rzip"]:
			_ghost = Builds.make(building, false, [], high if GD.is_treehouse(building) else _tall())
		elif _spot.is_empty():
			_ghost = Node3D.new()
		else:
			_ghost = Builds.bridge(_spot["line"], _spot["pos"], false) if building.ends_with("bridge") else Builds.zip(_spot["way"], _spot["pos"], false)
		_ghost_kind = want
		game.add_child(_ghost)
		_ghost_ok = true
		_tint(_ghost, true)
	var ok := build_why == ""
	_ghost.visible = not _spot.is_empty()
	if not _spot.is_empty() and _ghost_kind == want:
		_ghost.global_position = _spot["pos"] + Vector3(0, high - _ghost_high if GD.is_treehouse(building) else 0.0, 0)
		_ghost.rotation.y = _spot["yaw"]
		if ok != _ghost_ok:
			_ghost_ok = ok
			_tint(_ghost, ok)
	if Input.is_action_just_pressed("fire") and _wait <= 0.0:
		if ok and not _spot.is_empty():
			_wait = 0.5
			_make_noise(0.6)
			if building == "bridge":
				game.do("bridge", [_spot["tree"], _spot["to"]])
			elif building == "zip":
				game.do("zip", [_spot["tree"], _spot["to"], _spot["end"]])
			elif building in ["rbridge", "rzip"]:
				game.do(building, [_spot["from"], _spot["end"]])
			else:
				game.do("build", [building, _spot["pos"], _spot["yaw"], _spot["tree"], snappedf(high, 0.1)])
			if building == "ladder":
				start_building("treehouse")
			else:
				stop_building()
		else:
			game.hud.note(build_why, false)


## Where the thing you're about to build would go, and whether it can.
func _find_spot() -> void:
	_spot = {}
	build_why = ""
	picking = false
	_look_for_spot()
	if build_why == "" and game.wood_of(id) < build_cost():
		build_why = "You need %d wood. You've got %d." % [build_cost(), game.wood_of(id)]


func _look_for_spot() -> void:
	var d: Dictionary = GD.BUILD[building]
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	if building == "bridge":
		_find_far_house(fwd)
		return
	if building == "zip":
		_find_far_end(from, fwd)
		return
	if building in ["rbridge", "rzip"]:           # from roof to roof
		var plan: Dictionary = Roofs.plan_bridge(game, from, fwd) if building == "rbridge" else Roofs.plan_zip(game, from, fwd)
		build_why = plan["why"]
		if plan.has("line") or plan.has("wire"):
			_spot = {"pos": ((plan["from"] + plan["to"]) * 0.5), "yaw": 0.0, "tree": -1, "from": plan["from"], "end": plan["to"], "line": plan.get("line"), "way": plan, "long": (plan["from"] as Vector3).distance_to(plan["to"])}
		return
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + fwd * 9.0, 1))
	if d["tree"]:
		var tree := int(hook.get("tree", -1))
		if tree < 0 and climbing > 0:
			tree = game.builds[climbing]["tree"]
		if tree < 0 and not r.is_empty():
			tree = game.world.nearest_tree(r["position"], 1.0)
		if GD.is_treehouse(building) and _pick_tree >= 0 and tree != _pick_tree and hook.is_empty() and climbing == 0:
			# you're looking up at the house you're placing: stay on its tree, unless you look at another one with a ladder
			if (tree < 0 or not game.on_tree(tree).has("ladder")) and not game.world.cut.has(_pick_tree) and Vector2(game.world.tree_pos[_pick_tree].x - from.x, game.world.tree_pos[_pick_tree].z - from.z).length() < 7.0:
				tree = _pick_tree
		if tree < 0 or Vector2(game.world.tree_pos[tree].x - from.x, game.world.tree_pos[tree].z - from.z).length() > 7.0:
			build_why = "Look at a tree, close up"
			return
		var at: Vector3 = game.world.tree_pos[tree]
		var y: float = game.tree_yaw(tree, atan2(from.x - at.x, from.z - at.z))
		var on: Dictionary = game.on_tree(tree)
		_spot = {"pos": at, "yaw": y, "tree": tree}
		if GD.is_treehouse(building):
			if not on.has("ladder") and int(hook.get("tree", -1)) != tree:
				build_why = "Put a ladder on this tree first (or hang from it with the harpoon)"
				return
			if game.house_on(tree) == 0 and game.world.holds(tree):
				picking = true
				if _pick_tree != tree:
					_pick_tree = tree
					high = GD.TREE_FLOOR
				high = clampf(high, GD.TREE_LOW, game.world.highest(tree))
		build_why = game.cant_build(building, at, y, tree, snappedf(high, 0.1))
	else:
		var flat := Vector3(fwd.x, 0, fwd.z).normalized()
		var far: float = (d["half"] as Vector2).length() + 2.2
		var at := global_position + flat * far
		var y := yaw + _turn
		at.y = game.hut_height(building, at, y)
		_spot = {"pos": at, "yaw": y, "tree": -1}
		build_why = game.cant_build(building, at, y, -1)


## A bridge goes from the tree house you're in to the one you're looking at.
func _find_far_house(fwd: Vector3) -> void:
	var a: int = game.shelter_at(global_position)
	if a == 0 or not GD.is_treehouse(game.builds[a]["kind"]):
		build_why = "Climb up into a tree house first"
		return
	var best := 0.8
	var to := 0
	for b: int in game.builds:
		if b == a or not GD.is_treehouse(game.builds[b]["kind"]):
			continue
		var o: Vector3 = game.builds[b]["pos"] - global_position
		var look := Vector2(o.x, o.z).normalized().dot(Vector2(fwd.x, fwd.z).normalized())
		if Vector2(o.x, o.z).length() < GD.BRIDGE_MAX + 14.0 and look > best:
			best = look
			to = b
	if to == 0:
		build_why = "Look at another tree house" if game.builds.values().filter(func(b: Dictionary) -> bool: return GD.is_treehouse(b["kind"])).size() > 1 else "You need two tree houses. Build another one near this one."
		return
	var plan: Dictionary = game.plan_bridge(a, to)
	build_why = plan["why"]
	if plan.has("line"):
		var l: PackedVector3Array = plan["line"]
		_spot = {"pos": (l[0] + l[l.size() - 1]) * 0.5, "yaw": 0.0, "tree": game.builds[a]["tree"], "to": game.builds[to]["tree"], "line": l}


## A zip line goes from the tree house you're in to another one, or down to the spot on the ground you're looking at.
func _find_far_end(from: Vector3, fwd: Vector3) -> void:
	var a: int = game.shelter_at(global_position)
	if a == 0 or not GD.is_treehouse(game.builds[a]["kind"]):
		build_why = "Climb up into a tree house first"
		return
	var end := Vector3.INF
	var s := 4.0
	while s < float(GD.ZIP["max"]) + 25.0:        # where your eyes meet the ground (never mind the trees)
		var p := from + fwd * s
		if p.y < game.world.ground(p.x, p.z):
			end = game.world.on_ground(p.snapped(Vector3.ONE * 0.5))
			var t: int = game.world.nearest_tree(end, 1.4)
			if t >= 0:                            # (not in a tree: next to it)
				var off: Vector3 = (end - game.world.tree_pos[t]) * Vector3(1, 0, 1)
				end = game.world.on_ground(game.world.tree_pos[t] + (off.normalized() if off.length() > 0.05 else -fwd * Vector3(1, 0, 1)).normalized() * 1.5)
			break
		s += 0.5
	var to := 0
	var best := 0.965 if end != Vector3.INF else 0.8
	for b: int in game.builds:
		if b == a or not GD.is_treehouse(game.builds[b]["kind"]):
			continue
		var o := Builds.place(game.builds[b], Vector3(0, 1.2, 0)) - from
		var look := o.normalized().dot(fwd) if end != Vector3.INF else Vector2(o.x, o.z).normalized().dot(Vector2(fwd.x, fwd.z).normalized())
		if Vector2(o.x, o.z).length() < float(GD.ZIP["max"]) + 20.0 and look > best:
			best = look
			to = b
	if to == 0 and end == Vector3.INF:
		build_why = "Look at another tree house, or down at the ground"
		return
	var plan: Dictionary = game.plan_zip(a, to, end)
	build_why = plan["why"]
	if plan.has("wire"):
		var w: PackedVector3Array = plan["wire"]
		_spot = {"pos": (w[0] + w[w.size() - 1]) * 0.5, "yaw": 0.0, "tree": game.builds[a]["tree"], "to": game.builds[to]["tree"] if to != 0 else -1, "end": end if to == 0 else Vector3.ZERO, "way": plan, "long": w[0].distance_to(w[w.size() - 1])}


static var _ghost_mats := {}

func _tint(n: Node, ok: bool) -> void:
	if not _ghost_mats.has(ok):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.4, 1.0, 0.5, 0.17) if ok else Color(1.0, 0.25, 0.18, 0.17)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		_ghost_mats[ok] = m
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = _ghost_mats[ok]
	for c in n.get_children():
		_tint(c, ok)


## The elevator's leaving: somebody with a foot still on the doorstep comes along. (A robot pressed the button from there, and it went down without it.)
func step_in() -> void:
	var l: Vector3 = game.world.bunker.lift.global_position
	var o := global_position - l
	if riding == 0 and absf(o.x) < 1.9 and absf(o.z) < 2.3 and absf(o.y) < 0.7:
		global_position = l + Vector3(clampf(o.x, -1.3, 1.3), maxf(o.y, 0.05), clampf(o.z, -1.3, 1.25))


# ---------------------------------------------------------------- what E does
func _find_target(v: Dictionary, dead: bool) -> void:
	target = {}
	if dead or busy or riding != 0 or building != "" or v["bed"] != 0 or not grip.is_empty() or not zip.is_empty() or on_pal or rides.on != "":
		return
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var best := 0.0
	var list: Array = [["lift", null, game.world.bunker.button_pos()], ["call", 0, Bunker.CALL_TOP], ["call", 1, Bunker.CALL_BOTTOM], ["shop", null, Bunker.SHOP]]
	for i: int in game._heaps:
		list.append(["scrap", i, game.world.scrap_spots[i] + Vector3(0, 0.15, 0)])
	for b: int in game.bags:
		list.append(["bag", b, game.bags[b]["pos"] + Vector3(0, 0.25, 0)])
	for c: int in game.cars:
		if from.distance_to(game.cars[c].global_position) < 7.0:
			list.append(["car", c, game.cars[c].side_of(from)])
	for b: int in game.builds:
		var e: Dictionary = game.builds[b]
		if int(game.st["heads"]) > 0 and e["kind"] in ["hut", "house"] and not e.get("head", false) and from.distance_to(e["pos"]) < 12.0:
			list.append(["trophy", b, Builds.world(e, Vector3(0.0 if e["kind"] == "house" else 0.45, 1.75, (GD.BUILD[e["kind"]]["half"] as Vector2).y + 0.35))])
		if Builds.INSIDE.has(e["kind"]) and from.distance_to(e["pos"]) < 20.0:
			list.append(["chest", b, Builds.place(e, (Builds.INSIDE[e["kind"]]["chest"] as Vector3) + Vector3(0, 0.45, 0))])
			for bed: Array in Builds.INSIDE[e["kind"]]["beds"]:
				list.append(["bed", b, Builds.place(e, (bed[0] as Vector3) + Vector3(0, 0.5, 0.2))])
		if e.has("wire"):
			var w: PackedVector3Array = e["wire"]
			list.append(["zip", [b, 0], w[0] - Vector3(0, 0.45, 0)])
			list.append(["zip", [b, 1], w[w.size() - 1] - Vector3(0, 0.45, 0)])
	for i: int in game.prints.trucks:
		var e: Dictionary = game.world.trucks[i]
		if not game.prints.waiting(i):
			continue
		if e["what"] == "load" and from.distance_to(e["pos"]) < 8.0:
			var back := (e["pos"] as Vector3) + (Vector3(0, 1.0, 1.5).rotated(Vector3.UP, e["yaw"]) if e["kind"] == "truck" else Vector3(0, 0.3, 0))
			list.append(["load", i, back + (from - back).normalized() * (1.1 if e["kind"] == "truck" else 0.3)])
		elif e["what"] == "crash":
			list.append(["driver", i, (e["driver"] as Vector3) + Vector3(0, 0.55, 0) + Vector3(-sin(e["dyaw"]), 0, -cos(e["dyaw"])) * 0.25])
	if game.plane and from.distance_to(game.plane.global_position) < 12.0 and int(game.st["plane"]["mode"]) != 2:
		var seen_bat := false
		for e: Array in game.plane.left():
			if e[0] != "battery" or not seen_bat:
				list.append([e[0], e[1], game.plane.spot(e[0], e[1])])
			seen_bat = seen_bat or e[0] == "battery"
		list.append(["board", null, game.plane.spot("door", 0)])
	if game.life and City.here(from):
		list.append_array(game.life.targets(from))
	list.append_array(game.deep.targets(from))
	list.append_array(game.jobs.targets(from))
	if from.distance_to(game.world.hidden) < 6.0:
		list.append(["treasure", null, game.world.hidden + Vector3(0, 0.75, 0)])
	var pal: Node3D = game.foes.get(int(v["pal_uid"]))
	if pal:
		list.append(["pal", pal.uid, pal.global_position + Vector3(0, 1.5, 0)])
	for p: int in game.people_nodes:
		if p != id and game.vit.has(p) and game.vit[p]["dead"]:
			list.append(["revive", p, game.people_nodes[p].global_position + Vector3(0, 0.3, 0)])
	for e: Array in list:
		var to: Vector3 = (e[2] as Vector3) - from
		var d := to.length()
		if d > (3.8 if e[0] == "shop" else 3.3 if e[0] == "lift" else REACH):          # (the red button: from anywhere in the cage)
			continue
		var look := to.dot(fwd) / maxf(d, 0.01)
		if d < 0.9:
			look += 0.15
		var score := look * 1.4 - d * 0.14 + (0.5 if e[0] in ["revive", "driver"] else 0.0)
		if look > 0.74 and score > best:
			var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, e[2], 1))          # not through a wall
			if r.is_empty() or (r["position"] as Vector3).distance_to(e[2]) < 0.8:
				best = score
				target = {"kind": e[0], "arg": e[1], "pos": e[2], "text": "", "long": ""}
	if not target.is_empty():
		_describe(v)


func _describe(v: Dictionary) -> void:
	var text := ""
	match target["kind"]:
		"lift": text = "Closed until %02d:00" % int(GD.DAWN) if game.shut() else "Press the big red button" if game.lift < 0.02 or game.lift > 0.98 else "Going %s..." % ("down" if int(game.st["lift_to"]) == 1 else "up")
		"call": text = "Closed until %02d:00" % int(GD.DAWN) if game.shut() and int(target["arg"]) == 1 else "Call the elevator" if absf(game.lift - float(target["arg"])) > 0.02 else "The elevator's here"
		"shop": text = "Trade with the man in the mask"
		"scrap": text = "Pick up the scrap"
		"bag": text = "Pick up: " + game.list_items(game.bags[target["arg"]]["has"])
		"car": text = "Get on the bike" if game.cars[target["arg"]].kind == "bike" else "Get in the buggy"
		"chest": text = "Open the chest (%s)" % game.list_items(game.builds[target["arg"]]["store"])
		"trophy": text = "Hang up The Swallower's head"
		"zip": text = "Ride the zip line (it's noisy!)"
		"load": text = "Take the scrap (%d)" % game.world.trucks[target["arg"]]["scrap"]
		"driver":
			if v["pack"]["medikit"] > 0:
				target["long"] = "help the driver with a medikit"
			else:
				text = "You need a medikit to help them"
		"patch", "engine":
			var n: int = GD.PLANE[target["kind"]]
			var what := "patch the hole" if target["kind"] == "patch" else "fix the engine"
			if int(v["pack"]["scrap"]) >= n:
				target["long"] = "%s (%d scrap)" % [what, n]
			else:
				text = "To %s you need %d scrap. You've got %d." % [what, n, v["pack"]["scrap"]]
		"can", "junk", "arm", "trader", "rescue", "doctor", "barrel", "fuse":
			var say: Array = game.life.describe(target, v)
			text = say[0]
			target["long"] = say[1]
		"ore", "locker", "cage", "cart", "boat", "switch":
			var say: Array = game.deep.describe(target, v)
			text = say[0]
			target["long"] = say[1]
		"jobs", "clock", "core", "knock":
			var say: Array = game.jobs.describe(target)
			text = say[0]
			target["long"] = say[1]
		"battery": text = "Put a battery in" if int(v["pack"].get("battery", 0)) > 0 else "It needs %s. The man in the mask sells them." % ("two batteries" if int(game.st["plane"]["bat"]) == 0 else "one more battery")
		"board": text = "Get in the plane" if game.plane.ready_to_fly() else "It can't fly yet: " + game.plane.to_do()
		"treasure":
			var n: int = game.hud.book.secret_count()
			text = "The treasure chest. It's empty now." if game.up(id, "gold") > 0 else ("Open the treasure chest" if n >= 13 else "Locked. There are 13 little creatures on the lid. You know the secrets of %d." % n)
		"pal": text = "Take wood from Bigfoot (%d)" % int(v["pal"]) if int(v["pal"]) > 0 and v["pack"]["wood"] < game.pack_max(id, "wood") else ("Give Bigfoot your wood (%d)" % v["pack"]["wood"] if v["pack"]["wood"] > 0 and int(v["pal"]) < GD.PAL["wood"] else "Pat Bigfoot")
		"bed": text = "Go to sleep" if game.bedtime() else "A bed (you can sleep from %02d:00)" % int(GD.BED_FROM)
		"revive":
			if v["pack"]["medikit"] > 0:
				target["long"] = "revive %s" % Net.player_name(target["arg"])
			else:
				text = "You need a medikit to revive %s" % Net.player_name(target["arg"])
	if target["kind"] == "pal":
		target["long"] = "get up on his shoulders"
	target["text"] = text


func _use_button(delta: float) -> void:
	hold = 0.0
	if Input.is_action_just_pressed("use"):
		_use_on = target.duplicate()
		_use_t = 0.0001
		_use_done = false
		if not _use_on.is_empty() and _use_on["long"] == "":          # (Bigfoot has both: a tap when you let go, and a long press)
			_tap(_use_on)
			_use_done = true
	elif Input.is_action_pressed("use") and _use_t > 0.0 and not _use_done:
		_use_t += delta
		if target.is_empty() or _use_on.is_empty() or target["kind"] != _use_on["kind"] or target["arg"] != _use_on["arg"]:
			_use_t = 0.0
			return
		var secs: float = {"pal": 0.7, "patch": GD.PLANE["fix"], "engine": float(GD.PLANE["fix"]) * 1.7, "junk": 1.2, "barrel": 1.7, "rescue": 0.9, "fuse": 1.0, "switch": 1.5}.get(_use_on["kind"], GD.REVIVE_TIME)
		if _use_on["kind"] in ["patch", "engine", "junk", "barrel"] and fmod(_use_t, 0.42) < delta:
			Sfx.play3d("fix", _use_on["pos"], -4.0, randf_range(0.9, 1.25))
		hold = clampf(_use_t / secs, 0.0, 1.0)
		if hold >= 1.0:
			_use_done = true
			if _use_on["kind"] == "pal":
				climb_pal()
			else:
				game.do(_use_on["kind"], _use_on["arg"])
	elif Input.is_action_just_released("use"):
		if not _use_done and _use_t > 0.0 and not _use_on.is_empty() and _use_on["kind"] == "pal":
			_tap(_use_on)
			_use_done = true
		_use_t = 0.0


func climb_pal() -> void:
	var p: Node3D = game.foes.get(int(game.my()["pal_uid"]))
	if p == null or p.mode == 2:
		game.hud.note("He's too tired. Let him sit for a bit.", false)
		return
	stop_building()
	drop_rope()
	on_pal = true
	yaw = p.yaw
	Sfx.play3d("happy", p.global_position + Vector3(0, 2, 0))


func _tap(u: Dictionary) -> void:
	match u["kind"]:
		"shop": game.hud.open_shop()
		"jobs": game.hud.open_jobs()
		"chest": game.hud.open_chest(u["arg"])
		"call": game.do("lift", u["arg"])
		"zip": start_zip(u["arg"][0], u["arg"][1])
		"cart", "boat": rides.start(u["kind"], u["arg"])
		"ore":
			if "pick" in game.my()["guns"]:
				take("pick")
			game.hud.note(u["text"], "pick" in game.my()["guns"])
		"trader": game.hud.open_trader(u["arg"])
		"barrel": game.hud.note(u["text"], false)
		"car": game.do("ride", u["arg"])
		"revive", "driver", "patch", "engine": game.hud.note(u["text"], false)
		"treasure":
			if game.hud.book.secret_count() >= 13:
				game.do("treasure")
			else:
				game.hud.note("It won't open. Learn every secret in your creature book (J).", false)
		_: game.do(u["kind"], u["arg"])


# ---------------------------------------------------------------- how you feel
func on_hurt(dmg: float, _from: Vector3) -> void:
	hurt_v = minf(1.0, hurt_v + 0.3 + dmg * 0.02)
	_shake = minf(2.0, _shake + 0.4 + dmg * 0.03)
	blood = minf(1.0, blood + dmg * 0.018)
	Sfx.play2d("hurt", -2.0)


func shake(x: float) -> void:
	_shake = maxf(_shake, x)


## The way they're looking.
func aim_dir() -> Vector3:
	var y := yaw
	var x := pitch
	if not mine and _net.size() == NET_SIZE:
		y = _net[3]
		x = _net[4]
	return Vector3(-sin(y) * cos(x), sin(x), -cos(y) * cos(x))


func torch_on() -> bool:
	return light_on if mine else _flags & 4 != 0


# ---------------------------------------------------------------- over the network
func to_net() -> PackedFloat32Array:
	if not mine:
		return _net if _net.size() == NET_SIZE else PackedFloat32Array([global_position.x, global_position.y, global_position.z, 0, 0, 0, 0, 0, 1])
	var f := (512 if rides.on == "cart" else 0) | (1024 if rides.on == "boat" else 0) | (1 if crouched else 0) | (4 if light_on else 0) | (8 if _fired > 0.15 or _swing > 0.0 else 0) | (16 if not is_on_floor() or climbing != 0 else 0) | (32 if not hook.is_empty() else 0) | (64 if not grip.is_empty() else 0) | (128 | 16 if on_pal else 0) | (256 | 16 if not zip.is_empty() else 0)
	return PackedFloat32Array([global_position.x, global_position.y, global_position.z, yaw, pitch, moving.x, moving.z, f, GD.HANDS.find(held)])


func apply_net(a: PackedFloat32Array, at: int) -> void:
	_net = a.slice(at, at + NET_SIZE)
	if global_position.distance_to(Vector3(_net[0], _net[1], _net[2])) > 6.0:
		global_position = Vector3(_net[0], _net[1], _net[2])
	_flags = int(_net[7])
	on_pal = _flags & 128 != 0
	_in_hand = int(_net[8])
	moving = Vector3(_net[5], 0, _net[6])


func _show_other(delta: float) -> void:
	var v: Dictionary = game.vit.get(id, {})
	if _net.size() == NET_SIZE:
		if riding == 0:
			var want := Vector3(_net[0], _net[1], _net[2]) + moving * 0.06
			global_position = global_position.lerp(want, clampf(delta * 14.0, 0.0, 1.0))
		yaw = lerp_angle(yaw, _net[3], clampf(delta * 14.0, 0.0, 1.0))
		_aim_pitch = lerpf(_aim_pitch, _net[4], clampf(delta * 14.0, 0.0, 1.0))
	_shot_t -= delta
	rotation.y = yaw
	_torch.rotation.x = _aim_pitch
	_torch.visible = _flags & 4 != 0 and not v.get("dead", false)
	_fill.visible = false
	var lv := moving.rotated(Vector3.UP, -yaw)
	if riding != 0:
		lv = Vector3.ZERO
	var hand: String = GD.HANDS[clampi(_in_hand, 0, GD.HANDS.size() - 1)]
	People.animate(model, {"speed": moving.length() if riding == 0 else 0.0, "move": Vector2(lv.x, -lv.z), "aim_pitch": _aim_pitch, "sprint": moving.length() > GD.WALK + 1.0,
		"air": _flags & (16 | 512 | 1024) != 0 or riding != 0, "firing": _shot_t > 0.0, "dead": v.get("dead", false) or v.get("bed", 0) != 0, "weapon": "smg" if hand in ["pistol", "smg", "axe"] else "rifle"}, delta)
	model.position.y = -0.35 if _flags & 1 else 0.0


## Somebody else fired: their flash, streak and bang.
func show_shot(to: Vector3, g: String) -> void:
	if mine or not GD.GUNS.has(g):
		return
	_shot_t = 0.15
	var mz := People.muzzle(model)
	if g != "flamer":
		game.fx.shot(mz, to, Color(1.0, 0.8, 0.45))
	if g == "flamer":
		game.fx.spray(mz, mz + (to - mz).normalized() * 8.0)
		Sfx.loop3d("flamer%d" % id, "fire", mz, 6.0, 1.5)
		return
	Sfx.play3d(GD.GUNS[g]["sound"] if game.up(id, "silencer") == 0 else "hushed", mz)
