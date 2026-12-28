extends RefCounted
## Building in the dead city: huts and houses on the roofs, bridges and zip lines from one roof to the next. (In the forest
## they hang on trees: builds.gd and game.plan_bridge.) kinds "rbridge" and "rzip"; builds[id]["to"] is [from, to], two points.

const GD := preload("res://scripts/data/game_data.gd")
const City := preload("res://scripts/game/city.gd")
const Builds := preload("res://scripts/game/builds.gd")


## The roof you're standing on ({} = you aren't on one).
static func mine(g: Node, p: Vector3) -> Dictionary:
	var h: Dictionary = g.world.city.on_roof(p)
	return h if not h.is_empty() and h["kind"] == "roof" else {}


## Why a hut or a house can't stand here ("" = it can).
static func cant(g: Node, kind: String, at: Vector3, yaw: float) -> String:
	var city: City = g.world.city
	var h: Dictionary = city.house_at(at)
	if h.is_empty() or h["kind"] != "roof":
		return "Not down here: they'd get in. Climb up (yellow ladders) and build on a roof"
	if absf(at.y - float(h["h"])) > 2.0:
		return "Climb up on the roof first"
	var half: Vector2 = GD.BUILD[kind]["half"]
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.35]:
			var q := City.local(at + Vector3(x * half.x, 0, z * half.y).rotated(Vector3.UP, yaw))
			if q.x < h["lo"].x + 0.15 or q.x > h["hi"].x - 0.15 or q.y < h["lo"].y + 0.15 or q.y > h["hi"].y - 0.15:
				return "It would hang over the edge"
	var c := City.local(at)
	for b: Array in h["busy"]:
		if c.distance_to(b[0]) < half.length() + float(b[1]) - 0.4:
			return "Something's in the way"
	for l: Dictionary in city.ladders:
		if l["pos"].distance_to(Vector3(at.x, l["pos"].y, at.z)) < half.length() + 1.0:
			return "That would block the ladder"
	for j in city.junk.size():
		if not j in g.st["city"]["broke"] and (city.junk[j]["pos"] as Vector3).distance_to(at) < half.length() + 0.7:
			return "Break up the old furniture first (E)"
	for id: int in g.near_builds(at, 9.0):
		var e: Dictionary = g.builds[id]
		if e["kind"] in ["hut", "house"] and Vector2(e["pos"].x - at.x, e["pos"].z - at.z).length() < half.length() + (GD.BUILD[e["kind"]]["half"] as Vector2).length() + 0.3:
			return "Too close to another one"
		if e["kind"] in ["rbridge", "rzip"]:
			for q: Vector3 in e["to"]:
				if Vector2(q.x - at.x, q.z - at.z).length() < half.length() + 0.8:
					return "Too close to the %s" % str(GD.BUILD[e["kind"]]["name"]).to_lower()
	for id: int in g.people_nodes:
		var l: Vector3 = ((g.people_nodes[id] as Node3D).global_position - at).rotated(Vector3.UP, -yaw)
		if absf(l.x) < half.x + 0.6 and absf(l.z) < half.y + 0.6 and absf(l.y) < 6.0:
			return "%s in the way" % ("You're" if id == g.me.id else Net.player_name(id) + " is")
	return ""


static func top(g: Node, at: Vector3) -> float:
	var h: Dictionary = g.world.city.house_at(at)
	return float(h["h"]) if not h.is_empty() and h["kind"] == "roof" else 0.0


## Is there no room for somebody to stand here, because of a hut, old furniture or something on the roof?
static func taken(g: Node, p: Vector3) -> bool:
	var city: City = g.world.city
	for j in city.junk.size():
		if not j in g.st["city"]["broke"] and (city.junk[j]["pos"] as Vector3).distance_to(p) < 1.35:
			return true
	for b: Array in city.house_at(p).get("busy", []):
		if City.local(p).distance_to(b[0]) < float(b[1]) + 0.35:
			return true
	for id: int in g.builds:
		var e: Dictionary = g.builds[id]
		if e["kind"] in ["hut", "house"] and absf(e["pos"].y - p.y) < 2.0:
			var l := Builds.local(e, p)
			var half: Vector2 = GD.BUILD[e["kind"]]["half"]
			if absf(l.x) < half.x + 0.5 and l.z > -half.y - 0.5 and l.z < half.y * 1.35 + 0.5:
				return true
	return false


## What are they looking at: another roof, or a bit of street? {house} or {at}
static func looked_at(g: Node, from: Vector3, fwd: Vector3, far: float) -> Dictionary:
	var city: City = g.world.city
	var here := mine(g, g.me.global_position)
	var s := 1.0
	while s < far:
		var p := from + fwd * s
		s += 0.5
		var h: Dictionary = city.house_at(p)
		if not h.is_empty() and h != here and h["kind"] == "roof" and p.y < float(h["h"]) + 1.0:
			return {"house": h}
		if not h.is_empty() and h != here and p.y < float(h["h"]) and h["kind"] != "roof":
			return {"wall": true}
		if p.y < 0.05:
			return {"at": Vector3(p.x, 0, p.z)}
	var best := 0.93                              # looking over the top of it: near enough
	var out := {}
	for h: Dictionary in city.houses:
		if h["kind"] == "roof" and h != here:
			var m := City.world((h["lo"] + h["hi"]) * 0.5, h["h"])
			var d := Vector2(m.x - from.x, m.z - from.z)
			var look := d.normalized().dot(Vector2(fwd.x, fwd.z).normalized())
			if d.length() < far + 12.0 and look > best:
				best = look
				out = {"house": h}
	return out


static func _into(h: Dictionary, p: Vector2, by: float) -> Vector2:
	return Vector2(clampf(p.x, h["lo"].x + by, h["hi"].x - by), clampf(p.y, h["lo"].y + by, h["hi"].y - by))


## A bridge from the roof you're on to the one you're looking at: {why, from, to, line}
static func plan_bridge(g: Node, from: Vector3, fwd: Vector3) -> Dictionary:
	var a := mine(g, g.me.global_position)
	if a.is_empty():
		return {"why": "Climb up on a roof first (yellow ladders)"}
	var l := looked_at(g, from, fwd, 45.0)
	if not l.has("house"):
		return {"why": "Look at another roof"}
	var b: Dictionary = l["house"]
	var p := _into(a, City.local(g.me.global_position), 0.8)
	var q := _into(b, p, 0.8)
	p = _into(a, q, 0.8)
	return check_bridge(g, City.world(p, a["h"]), City.world(q, b["h"]))


static func check_bridge(g: Node, p: Vector3, q: Vector3) -> Dictionary:
	var a := mine(g, p)
	var b := mine(g, q)
	if a.is_empty() or b.is_empty() or a == b:
		return {"why": "Look at another roof"}
	var way := (q - p) * Vector3(1, 0, 1)
	var far := way.length()
	var f := way.normalized()
	var out := {"why": "", "from": p, "to": q}
	var p1 := p + f * 0.75
	var q1 := q - f * 0.75
	var pts := PackedVector3Array([p, p1])
	var n := maxi(2, ceili(p1.distance_to(q1) / 0.85))
	for i in range(1, n):
		var k := i / float(n)
		pts.append(p1.lerp(q1, k) - Vector3(0, 4.0 * k * (1.0 - k) * minf(0.6, far * 0.03), 0))
	pts.append_array(PackedVector3Array([q1, q]))
	for i in pts.size():
		pts[i] += Vector3(0, 0.03, 0)
	out["line"] = pts
	if far > GD.BRIDGE_MAX:
		out["why"] = "That's too far: %d metres. The longest bridge is %d." % [int(far), int(GD.BRIDGE_MAX)]
	elif absf(p.y - q.y) > far * 0.75:
		out["why"] = "Too steep: that roof's %d metres %s" % [int(absf(p.y - q.y)), "higher" if q.y > p.y else "lower"]
	elif _avenue(p, q):
		out["why"] = "Not over the avenue: the plane needs it"
	elif taken(g, p + f * 0.3) or taken(g, q - f * 0.3):
		out["why"] = "Something's standing at the end of it: try a bit further along"
	else:
		for v: Vector3 in pts:
			var h: Dictionary = g.world.city.house_at(v)
			if not h.is_empty() and h != a and h != b and float(h["h"]) > v.y - 0.4:
				out["why"] = "There's a building in the way"
		for id: int in g.builds:
			if g.builds[id]["kind"] == "rbridge" and minf((g.builds[id]["to"][0] as Vector3).distance_to(p), (g.builds[id]["to"][1] as Vector3).distance_to(p)) < 1.6 and minf((g.builds[id]["to"][0] as Vector3).distance_to(q), (g.builds[id]["to"][1] as Vector3).distance_to(q)) < 1.6:
				out["why"] = "There's a bridge there already"
	return out


## Would it hang in the way of the plane?
static func _avenue(p: Vector3, q: Vector3) -> bool:
	var a := City.local(p)
	var b := City.local(q)
	return (a.x < 0.0) != (b.x < 0.0) and minf(a.y, b.y) < 112.0 and maxf(a.y, b.y) > -84.0


## A zip line from the roof you're on to another one, or down to the street.
static func plan_zip(g: Node, from: Vector3, fwd: Vector3) -> Dictionary:
	var a := mine(g, g.me.global_position)
	if a.is_empty():
		return {"why": "Climb up on a roof first (yellow ladders)"}
	var l := looked_at(g, from, fwd, 85.0)
	var q := Vector2.ZERO
	var y := 0.0
	if l.has("house"):
		var b: Dictionary = l["house"]
		q = _into(b, _into(a, City.local(g.me.global_position), 1.2), 1.2)
		y = b["h"]
	elif l.has("at"):
		q = City.local(l["at"])
		if not g.world.city.open_at(q):
			return {"why": "Not there. Look at an open bit of street."}
	else:
		return {"why": "Look at another roof, or down at the street"}
	return check_zip(g, City.world(_into(a, q, 1.2), a["h"]), City.world(q, y))


static func check_zip(g: Node, p: Vector3, q: Vector3) -> Dictionary:
	var a := mine(g, p)
	if a.is_empty():
		return {"why": "Climb up on a roof first (yellow ladders)"}
	var out := {"why": "", "from": p, "to": q}
	var far := Vector2(p.x - q.x, p.z - q.z).length()
	var p1 := p + Vector3(0, Builds.POST, 0)
	var q1 := q + Vector3(0, Builds.POST, 0)
	if far < 3.0:
		out["why"] = "That's too close. Aim further away."
		return out
	var f := ((q - p) * Vector3(1, 0, 1)).normalized()
	var pts := PackedVector3Array()
	var n := maxi(4, ceili(p1.distance_to(q1) / 2.2))
	for i in n + 1:
		var k := i / float(n)
		pts.append(p1.lerp(q1, k) - Vector3(0, 4.0 * k * (1.0 - k) * minf(1.1, far * 0.016), 0))
	out.merge({"sides": ["", ""], "wire": pts, "ends": [[p - f * 1.1, p - f * 1.1], [q + f * 1.1, q + f * 1.1]]})
	if taken(g, p - f * 1.1) or taken(g, p) or (q.y > 0.1 and (taken(g, q + f * 1.1) or taken(g, q))):
		out["why"] = "Something's standing at the end of it: try a bit further along"
		return out
	if q.y < 0.1:
		out["ends"][1] = [q - f * 1.1, q - f * 1.1]
	if p1.distance_to(q1) > GD.ZIP["max"]:
		out["why"] = "That's too far: %d metres. The longest zip line is %d." % [int(p1.distance_to(q1)), int(GD.ZIP["max"])]
	elif absf(p.y - q.y) > far * 1.1:
		out["why"] = "Too steep. Aim further away."
	elif _avenue(p, q):
		out["why"] = "Not over the avenue: the plane needs it"
	else:
		for i in range(1, pts.size() - 1):
			for k: float in [0.0, 0.5]:
				var v := pts[i].lerp(pts[i + 1], k)
				var h: Dictionary = g.world.city.house_at(v, 0.4)
				if not h.is_empty() and float(h["h"]) > v.y - 2.05 and not (h == a and i < 3) and not (Vector2(v.x - q.x, v.z - q.z).length() < 3.0 and q.y > 0.1):
					out["why"] = "There's a building in the way"
	return out


## What it looks like, once it's built (every computer).
static func show(g: Node, b: Dictionary) -> void:
	var p: Vector3 = b["to"][0]
	var q: Vector3 = b["to"][1]
	var at: Vector3 = b["pos"]
	if b["kind"] == "rbridge":
		var plan := check_bridge(g, p, q)
		if not plan.has("line"):
			return
		b["line"] = plan["line"]
		b["node"] = Builds.bridge(plan["line"], at)
	else:
		var plan := check_zip(g, p, q)
		if not plan.has("wire"):
			return
		b["wire"] = plan["wire"]
		b["ends"] = plan["ends"]
		b["node"] = Builds.zip(plan, at)
	(b["node"] as Node3D).position = at
	g.add_child(b["node"])
