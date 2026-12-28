extends RefCounted
## Every number about the vehicles: small ones, and all of them are loud.

## speed (m/s), pull (m/s2), turn, grip, half (half width, half length), tall, rough (speed off the road),
## seats: [kind, where, open]. Forward is -z.
const ALL := {
	"buggy": {"name": "Buggy", "speed": 17.0, "pull": 8.0, "turn": 1.45, "grip": 6.5, "half": Vector2(0.8, 1.35), "tall": 1.55, "rough": 0.8, "engine": "jeep", "pitch": 1.1,
		"seats": [["drive", Vector3(-0.33, 0.52, 0.12), true], ["ride", Vector3(0.33, 0.52, 0.12), true]], "wheel": 0.34},
	"bike": {"name": "Bike", "speed": 20.0, "pull": 10.0, "turn": 1.75, "grip": 8.0, "half": Vector2(0.3, 0.95), "tall": 1.15, "rough": 0.92, "engine": "jeep", "pitch": 1.55,
		"seats": [["drive", Vector3(0, 0.86, 0.1), true], ["ride", Vector3(0, 0.9, 0.55), true]], "wheel": 0.32},
}
## How many of each are left in the forest.
const FOUND := ["buggy", "bike", "bike", "buggy"]


static func stat(kind: String) -> Dictionary:
	return ALL[kind]
