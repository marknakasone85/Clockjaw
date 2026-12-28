extends RefCounted
## Every number in the game: days, noise, Clockjaw, fake trees, guns, prices, buildings. Change the balance here.

const GAME_VERSION := "0.13.0"
const NET_VERSION := "clockjaw-13"
const MAX_PLAYERS := 4
const TEAM_COLORS := [Color(0.25, 0.5, 0.95), Color(0.95, 0.55, 0.15), Color(0.35, 0.8, 0.35), Color(0.8, 0.35, 0.85)]

# ---------------------------------------------------------------- time (seconds of real time)
const DAY_LEN := 420.0            # sunrise (06:00) to dark (20:00)
const NIGHT_LEN := 200.0          # dark to sunrise
const START_HOUR := 8.0
const DAWN := 6.0
const DUSK := 20.0
const SHUT_WARN := 19.0           # the man in the mask says he's closing
const SHUT_FROM := 20.0           # ... and shuts: up you go, until DAWN
const BED_FROM := 19.0            # you can go to bed from this hour
const SLEEP_SECS := 7.0           # a whole night in bed takes this long

# ---------------------------------------------------------------- the forest
const HALF := 240.0               # half the width of the world
const EDGE := 218.0               # you can't walk further out than this
const TREE_GAP := 6.2             # about this far between trees
const START := Vector3(0, 0.1, 8.0)

# ---------------------------------------------------------------- people
const HP := 100.0
const WALK := 3.3
const SPRINT := 6.3
const CROUCH := 1.6
const MEDIKIT_HEAL := 60.0
const REVIVE_HP := 50.0
const REVIVE_TIME := 2.5
## How much you can carry of each thing.
const PACK := {"wood": 40, "scrap": 150, "medikit": 3, "box": 3, "flare": 6, "battery": 2, "fuel": 3}
const PACK_START := {"wood": 0, "scrap": 0, "medikit": 1, "box": 1, "flare": 2, "battery": 0, "fuel": 0}
const ITEM_NAMES := {"wood": "wood", "scrap": "scrap", "medikit": "medikit", "box": "noise box", "flare": "flare", "battery": "battery", "fuel": "fuel can"}
const BOX_TIME := 18.0            # how long a noise box keeps on
const FLARE_TIME := 45.0
const FLARE_LIGHT := 13.0         # how far a flare's light keeps things away (m)

# ---------------------------------------------------------------- noise: how far away (m) Clockjaw can hear it
const NOISE := {"walk": 9.0, "run": 34.0, "zip": 55.0, "land": 14.0, "chop": 46.0, "fall": 70.0, "hammer": 30.0, "gun": 150.0, "harpoon": 34.0, "car": 62.0, "horn": 130.0, "lift": 30.0, "box": 140.0, "plane": 190.0, "boom": 220.0, "flame": 24.0, "bow": 5.0, "mine": 40.0, "cart": 50.0}
const LEAK := 0.4                 # so much of a noise in a cave comes out of its mouth, for Clockjaw to hear

# ---------------------------------------------------------------- Clockjaw
const CLOCKJAW := {"height": 13.0, "walk": 3.5, "seek": 4.6, "crawl": 7.2, "turn": 1.5, "hit": 40.0, "reach": 3.6, "every": 2.4,
	"bored": 70.0,                # after this many seconds away from everybody it comes looking
	"near": 32.0,                 # hears you run this close: it drops down and comes for you
	"lost": 3.5,                  # it gives up on a noise it can't get to after four times this long
	"search": 9.0,                # how long it feels around for you
	"reach_in": 0.65,             # chance it puts its hand into a low tree house you ran into
	"reach_far": 0.7,             # ... and how far past the middle of it the hand gets (m)
	"touch": 2.4,                 # it finds you anyway if you're this close to its hands
	"crush": 0.5,                 # the part of your health a crushed hut takes
	"crush_hunt": 0.5,            # chance it steps on the hut you ran into
	"crush_pass": 0.12}           # chance it steps on a hut it just happens to walk over
const CLOCKJAW_EVERY := 3            # another Clockjaw joins every this many days
const CLOCKJAW_MAX := 6
const SLEEP_VISIT := 0.22         # chance of a visit while you sleep in a hut or house


static func clockjaws(day: int) -> int:
	return mini(CLOCKJAW_MAX, 1 + (day - 1) / CLOCKJAW_EVERY)

# ---------------------------------------------------------------- fake trees
const FAKER := {"hp": 170.0, "speed": 5.0, "hit": 16.0, "every": 1.3, "reach": 1.9, "wake": 6.0, "lose": 26.0, "radius": 0.45, "height": 3.4}
const FAKERS := 5                 # how many are standing about (a dead one is replaced the next morning)

# ---------------------------------------------------------------- how hard
const DIFFICULTY := {
	"easy": {"name": "Easy", "hear": 0.75, "hit": 0.7, "crawl": 0.88, "chop": 1.25},
	"normal": {"name": "Normal", "hear": 1.0, "hit": 1.0, "crawl": 1.0, "chop": 1.0},
	"hard": {"name": "Hard", "hear": 1.25, "hit": 1.3, "crawl": 1.1, "chop": 0.7},
}

# ---------------------------------------------------------------- what's in your hands
## model: the gun's looks; rpm, dmg, pellets, spread (degrees), range (m), kick, zoom, reload (s)
const GUNS := {
	"pistol": {"name": "Pistol", "model": "pistol", "rpm": 330.0, "dmg": 24.0, "pellets": 1, "spread": 0.8, "range": 90.0, "mag": 12, "kick": 1.3, "zoom": 1.25, "reload": 1.4, "auto": false, "sound": "pistol", "start": 36, "box": 24},
	"shotgun": {"name": "Shotgun", "model": "shotgun", "rpm": 75.0, "dmg": 16.0, "pellets": 8, "spread": 4.2, "range": 40.0, "mag": 6, "kick": 5.0, "zoom": 1.15, "reload": 2.4, "auto": false, "sound": "shotgun", "start": 12, "box": 12},
	"smg": {"name": "Machine Pistol", "model": "smg", "rpm": 720.0, "dmg": 17.0, "pellets": 1, "spread": 1.7, "range": 80.0, "mag": 30, "kick": 0.8, "zoom": 1.25, "reload": 1.9, "auto": true, "sound": "smg", "start": 60, "box": 60},
	"rifle": {"name": "Rifle", "model": "rifle", "rpm": 480.0, "dmg": 34.0, "pellets": 1, "spread": 0.7, "range": 180.0, "mag": 24, "kick": 1.5, "zoom": 1.6, "reload": 2.2, "auto": true, "sound": "rifle", "start": 48, "box": 48},
	"crossbow": {"name": "Crossbow", "model": "crossbow", "rpm": 60.0, "dmg": 80.0, "pellets": 1, "spread": 0.3, "range": 80.0, "mag": 1, "kick": 0.8, "zoom": 1.5, "reload": 1.3, "auto": false, "sound": "bow", "noise": "bow", "start": 24, "box": 12},
	"flamer": {"name": "Flamethrower", "model": "flamer", "rpm": 600.0, "dmg": 6.0, "pellets": 5, "spread": 0.0, "range": 9.5, "mag": 120, "kick": 0.05, "zoom": 1.05, "reload": 2.6, "auto": true, "sound": "", "noise": "flame", "start": 240, "box": 120},
}
## Everything you can hold, in order (the place in this list is what goes over the network: new ones at the END).
const HANDS := ["axe", "pistol", "harpoon", "shotgun", "smg", "rifle", "crossbow", "flamer", "pick", "camera"]
const HAND_NAMES := {"axe": "Axe", "pistol": "Pistol", "harpoon": "Harpoon", "shotgun": "Shotgun", "smg": "M. Pistol", "rifle": "Rifle", "crossbow": "Crossbow", "flamer": "Flames", "pick": "Pickaxe", "camera": "Camera"}
const AXE := {"every": 0.62, "reach": 2.9, "dmg": 34.0, "hits": 5}
const WOOD_PER_TREE := 5
const HARPOON := {"range": 48.0, "speed": 19.0, "every": 0.8}

## What the man in the bunker sells: [what, how many, price in scrap, what he says about it]
const SHOP := [
	["harpoon", 1, 14, "Harpoon gun. Shoots a hook and pulls you to it. Hang from a tree with it."],
	["shotgun", 1, 18, "Shotgun. Turns fake trees into firewood."],
	["smg", 1, 22, "Machine pistol. Lots of small bullets."],
	["rifle", 1, 32, "Rifle. The best thing I've got."],
	["medikit", 1, 7, "Medikit. Brings a friend back, or patches you up."],
	["ammo", 1, 4, "A box of ammo for every gun you've got."],
	["box", 1, 5, "Noise box. Throw it (G) and Clockjaw goes to it instead of you."],
	["flare", 2, 3, "Two flares. Throw one (N). Some things out there hate the light."],
	["wood", 10, 5, "Ten pieces of wood, already chopped. Nice and quiet."],
	["battery", 1, 10, "A big battery. The old plane at the airstrip takes two."],
	["pick", 1, 12, "Pickaxe. There are caves out there with ore in them. Bring it to me, I'll buy it."],
	["night", 1, 18, "Night vision goggles (Z). See in the dark, without anybody seeing your light."],
	["thermal", 1, 30, "Thermal goggles (Z). Everything warm glows, right through the trees. Him too."],
	["minemap", 1, 6, "A map of the old mine. The last man who bought it didn't come back."],
]

# ---------------------------------------------------------------- the caves (caves.gd, cave_life.gd)
const PICK := {"every": 0.68, "reach": 3.0, "dmg": 44.0, "rock": 4.0}          # rock: so many times harder on a stone man
## pay: scrap for one piece; hits: how many it takes; gives: how many pieces come out
const ORES := {
	"copper": {"name": "copper", "pay": 3, "hits": 2, "gives": 2},
	"silver": {"name": "silver", "pay": 6, "hits": 3, "gives": 2},
	"gold": {"name": "gold", "pay": 11, "hits": 4, "gives": 1},
	"crystal": {"name": "crystal", "pay": 18, "hits": 3, "gives": 1},
}
const ORE_ORDER := ["copper", "silver", "gold", "crystal"]
const ORE_MAX := [16, 26, 40]     # how many pieces you can carry, with the backpack you've got
const ORE_BACK := 0.4             # the chance that there's new ore in an empty spot, each morning
const GOGGLES := {"lasts": 70.0, "fills": 40.0}          # seconds until they're empty, and until they're full again (switched off)
const CART := {"top": 17.0, "push": 8.5, "brake": 11.0, "grip": 10.5, "hurt": 12.0}          # grip: how hard it can take a curve
const BOAT := {"quiet": 1.3, "calm": 1.6, "row": 2.5, "fast": 3.8}          # row slower than calm, and nothing notices
## The Iron Digger. hits: how much each hit on a crystal wakes it (1 = awake). stuck: how long it's stuck in a crystal (s).
## armour: the part of a bullet that gets through anywhere but its heart. stop: how long you've got to switch it off (s).
const BORER := {"wake": 0.17, "gun": 0.35, "stuck": 6.0, "armour": 0.12, "stop": 16.0, "back": 0.3, "root": 17.0}
const DARK_EVERY := 42.0          # after dark another ceiling crawler comes out every so many seconds

# ---------------------------------------------------------------- the dead city (city.gd, city_life.gd)
const BARREL := 4                 # scrap for one barrel of the ring (and a fuel can)
## The survivors, and what they sell: [what, how many, scrap, what they say about it]
const TRADERS := [
	{"name": "Olga", "goods": [["medikit", 1, 6, "Medikit. I made it myself, but it works."], ["ammo", 1, 4, "Something for every gun you've got. Fuel and bolts too."], ["flare", 2, 3, "Two flares. They're scared of fire, all of them."], ["wood", 10, 5, "Ten planks. Build yourself something on a roof."]]},
	{"name": "Old Ben", "goods": [["fuel", 1, 9, "A full fuel can. You're not going to do anything silly with it, are you?"], ["ammo", 1, 4, "Ammo for all your guns. Fuel and bolts too."], ["box", 1, 5, "Throw it (G) and they all walk to the noise."], ["shotgun", 1, 18, "Shotgun. It clears a doorway."]]},
	{"name": "Kim", "goods": [["fuel", 1, 9, "Fuel can. Six barrels round him, that's the plan, right?"], ["medikit", 1, 7, "Medikit. My last ones."], ["flare", 2, 3, "Two flares. If he falls over, throw them at him!"], ["rifle", 1, 30, "Rifle. I found it on the army truck."]]},
]

# ---------------------------------------------------------------- the old plane (plane.gd) and its airstrip (airfield.gd)
## patch, engine: scrap for one hole, or one engine. warm: how long the engines run before it goes (s). from, until: the hours
## you can see the runway. fix: how long you hold E (s).
const PLANE := {"patch": 3, "engine": 8, "holes": 5, "warm": 14.0, "from": 6.0, "until": 18.5, "fix": 1.8}
const PLANE_NAME := "Muddy Goose"          # painted on its nose
const STRIP := {"long": 150.0, "half": 11.0, "apron": 24.0, "over": 30.0}          # over: how far past each end the trees are gone

## Upgrades: each level costs more. Paid with scrap, kept by the one who buys them.
const UPGRADES := {
	"axe": {"name": "Sharper axe", "prices": [8, 18], "info": ["A tree comes down in 3 chops instead of 5.", "2 chops, and it hurts creatures twice as much."]},
	"torch": {"name": "Brighter flashlight", "prices": [6, 14], "info": ["Shines half as far again.", "Shines twice as far, and wider."]},
	"boots": {"name": "Soft boots", "prices": [12, 24], "info": ["Your feet make less noise.", "Walking is nearly silent, and running half as loud."]},
	"vest": {"name": "Padded vest", "prices": [12, 26], "info": ["Hits hurt a fifth less.", "Hits hurt well over a third less."]},
	"pack": {"name": "Bigger backpack", "prices": [8, 18], "info": ["Carry 60 wood and 4 medikits.", "Carry 90 wood and 6 medikits."]},
	"mag": {"name": "Bigger magazines", "prices": [10, 20], "info": ["Almost half as many bullets again before you reload.", "Nearly twice the bullets."]},
	"silencer": {"name": "Silencers", "prices": [18], "info": ["Your guns are three times quieter."]},
	"rope": {"name": "Better harpoon", "prices": [10, 22], "needs": "harpoon", "info": ["Longer rope, and it pulls you faster.", "Reaches 84 metres. You fly."]},
}
const UP_AXE_HITS := [5, 3, 2]
const UP_AXE_DMG := [1.0, 1.4, 2.0]
const UP_TORCH := [[42.0, 6.5, 25.0], [62.0, 9.5, 28.0], [86.0, 13.0, 33.0]]          # how far, how bright, how wide
const UP_RUN := [1.0, 0.75, 0.5]
const UP_WALK := [1.0, 0.55, 0.2]
const UP_VEST := [1.0, 0.8, 0.62]
const UP_PACK := [{}, {"wood": 60, "medikit": 4, "box": 4, "flare": 8}, {"wood": 90, "medikit": 6, "box": 6, "flare": 12}]
const UP_MAG := [1.0, 1.4, 1.8]
const UP_QUIET := 0.33
const UP_ROPE := [[48.0, 19.0], [66.0, 25.0], [84.0, 32.0]]


# ---------------------------------------------------------------- the other creatures (beast.gd, searchlight.gd)
## from: the first day they turn up; night: only after dark (else by day too); pay: scrap you get for beating one.
## title and tip: what the screen says when one's after you. new: what it says the first time you meet one.
const BEASTS := {
	"crawler": {"name": "Crawler", "by": "a crawler", "hp": 45.0, "walk": 1.8, "run": 5.9, "hit": 9.0, "every": 1.1, "reach": 1.6, "radius": 0.45, "height": 0.95, "from": 2, "night": true, "pay": 2, "title": "CRAWLERS!", "tip": "Noise brings them. Shoot them, or get indoors.", "new": "CRAWLERS come to loud noises"},
	"copycat": {"name": "Copycat", "by": "the Copycat", "hp": 120.0, "walk": 2.0, "run": 6.0, "hit": 18.0, "every": 1.3, "reach": 1.8, "radius": 0.42, "height": 1.85, "from": 2, "night": true, "pay": 6, "title": "IT WASN'T A FRIEND!", "tip": "Shoot it, or run indoors.", "new": "THE COPYCAT calls for help in somebody's voice. Don't go."},
	"watcher": {"name": "Pale Watcher", "by": "the Pale Watcher", "hp": 170.0, "walk": 3.0, "run": 7.2, "hit": 26.0, "every": 2.0, "reach": 1.8, "radius": 0.4, "height": 2.4, "from": 3, "night": true, "pay": 8, "title": "DON'T LOOK AWAY!", "tip": "It only moves when nobody's looking at it. Back away slowly.", "new": "THE PALE WATCHER only moves when nobody's looking"},
	"digger": {"name": "Digger", "by": "the Digger", "hp": 190.0, "walk": 1.6, "run": 5.4, "hit": 24.0, "every": 1.6, "reach": 2.2, "radius": 0.7, "height": 2.2, "from": 3, "night": false, "pay": 8, "title": "SOMETHING'S UNDER THE GROUND", "tip": "It feels your footsteps. Stand still, or crouch (C).", "new": "THE DIGGER feels your footsteps. Stand still!"},
	"bonehowl": {"name": "Bonehowl", "by": "the Bonehowl", "hp": 360.0, "walk": 3.0, "run": 6.9, "hit": 28.0, "every": 1.6, "reach": 2.2, "radius": 0.5, "height": 2.9, "from": 5, "night": true, "pay": 14, "title": "THE BONEHOWL!", "tip": "It hates light. Throw a flare (N).", "new": "THE BONEHOWL hunts at night. It hates bright light."},
	"bigfoot": {"name": "Bigfoot", "by": "Bigfoot", "hp": 520.0, "walk": 2.0, "run": 6.0, "hit": 24.0, "every": 1.7, "reach": 2.2, "radius": 0.7, "height": 2.6, "from": 2, "night": false, "pay": 10, "title": "BIGFOOT WANTS YOU TO GO AWAY", "tip": "Back off, and he'll leave you alone.", "new": "BIGFOOT is shy. Leave him alone, and he might be nice to you."},
	"grey": {"name": "Grey alien", "by": "a Grey", "hp": 65.0, "walk": 1.4, "run": 3.4, "hit": 11.0, "every": 2.0, "reach": 1.5, "radius": 0.36, "height": 1.35, "from": 4, "night": true, "pay": 9, "title": "ALIENS!", "tip": "Keep moving, or get behind a tree. They carry a lot of scrap.", "new": "THE GREYS have landed. Look for the light in the sky."},
	"searchlight": {"name": "Searchlight", "by": "the Searchlight", "hp": 100.0, "from": 5, "night": true, "pay": 0, "title": "GET OUT OF ITS LIGHT!", "tip": "Hide behind a tree, or shoot the lamp. It can't hear you.", "new": "THE SEARCHLIGHT is deaf, but it sees whatever its lamp shines on"},
	"longlegs": {"name": "Long Legs", "by": "Long Legs", "hp": 700.0, "walk": 3.0, "run": 4.6, "hit": 17.0, "every": 2.4, "reach": 5.0, "radius": 1.4, "height": 3.2, "from": 6, "night": true, "pay": 24, "title": "LONG LEGS!", "tip": "It can reach into tree houses (not the really high ones), but not into a hut. Shoot it until it runs.", "new": "LONG LEGS can reach into tree houses"},
	"stranger": {"name": "Stranger", "by": "the Stranger", "hp": 60.0, "walk": 1.3, "run": 4.6, "hit": 14.0, "bite": 6.0, "hold": 4.5, "every": 1.2, "reach": 1.35, "radius": 0.4, "height": 1.8, "from": 1, "night": false, "pay": 4, "title": "IT HAS NO FACE!", "tip": "It wants to swallow you. Shoot it or chop it: it isn't strong.", "new": "THE STRANGER looks like a person, until you see its face"},
	"stag": {"name": "Stag", "by": "the Stag", "hp": 520.0, "walk": 1.8, "run": 14.5, "hit": 34.0, "every": 1.0, "reach": 2.0, "radius": 0.9, "height": 3.4, "from": 4, "night": false, "pay": 16, "title": "THE STAG!", "tip": "It charges in a straight line. Jump to one side!", "new": "THE STAG charges straight at you, right through trees"},
	"zombie": {"name": "Zombie", "by": "a zombie", "hp": 62.0, "walk": 0.75, "run": 1.55, "hit": 10.0, "every": 1.2, "reach": 1.3, "radius": 0.36, "height": 1.8, "from": 999, "night": false, "city": true, "pay": 0, "title": "ZOMBIES!", "tip": "They can't climb: get up a ladder. Aim for the head, or burn them.", "new": "ZOMBIES are slow by day and fast at night. They can't climb!"},
	"giant": {"name": "The Giant", "by": "the giant zombie", "hp": 3500.0, "more": 0.55, "blast": 0.2, "slime": 12.0, "spits": 36.0, "walk": 2.2, "run": 3.7, "hit": 34.0, "every": 2.6, "reach": 4.6, "radius": 1.6, "height": 8.2, "from": 999, "night": false, "city": true, "pay": 80, "title": "THE GIANT!", "tip": "Run: he's slow. Or get up on a high roof.", "new": "THE GIANT sleeps in the square. Don't wake him before the ring's ready."},
	"hanger": {"name": "Ceiling Crawler", "by": "a ceiling crawler", "hp": 110.0, "walk": 1.5, "run": 3.5, "hit": 22.0, "every": 4.5, "reach": 1.5, "radius": 0.5, "height": 1.0, "from": 999, "night": false, "cave": true, "pay": 6, "title": "IT'S ON THE CEILING!", "tip": "It can't stand light. Shine your flashlight UP at it (F).", "new": "CEILING CRAWLERS hang over your head. Shine your light at them!"},
	"miner": {"name": "Lost Miner", "by": "the lost miner", "hp": 240.0, "walk": 1.3, "run": 5.3, "hit": 25.0, "every": 1.3, "reach": 1.9, "radius": 0.42, "height": 1.95, "from": 999, "night": false, "cave": true, "pay": 14, "title": "THE LOST MINER HAS SEEN YOU!", "tip": "Get out of his light, round a corner. Or shoot him.", "new": "THE LOST MINER has a lamp where his face was. Stay out of its light."},
	"stoneman": {"name": "Stone Man", "by": "a stone man", "hp": 420.0, "walk": 1.6, "run": 2.7, "hit": 34.0, "every": 2.0, "reach": 2.3, "radius": 0.7, "height": 2.3, "from": 999, "night": false, "cave": true, "pay": 5, "title": "THAT ROCK'S ALIVE!", "tip": "He's slow. Bullets hardly hurt him: use the pickaxe.", "new": "STONE MEN look just like rocks with gold in them"},
	"bats": {"name": "Bats", "by": "bats", "hp": 60.0, "walk": 3.0, "run": 7.5, "hit": 3.0, "every": 0.9, "reach": 2.2, "radius": 1.2, "height": 1.0, "from": 999, "night": false, "cave": true, "pay": 0, "title": "BATS!", "tip": "Throw a flare (N), or keep still until they're tired.", "new": "BATS sleep on the ceiling. Too much noise wakes them."},
	"lurker": {"name": "Lake Monster", "by": "the lake monster", "hp": 460.0, "walk": 2.0, "run": 6.5, "hit": 24.0, "every": 9.0, "reach": 2.6, "radius": 0.9, "height": 1.0, "from": 999, "night": false, "cave": true, "pay": 25, "title": "SOMETHING'S UNDER YOU!", "tip": "It feels the water move. STOP rowing until it's gone.", "new": "THE LAKE MONSTER feels it when you row. Keep still."},
	"borer": {"name": "Iron Digger", "by": "the Iron Digger", "hp": 2700.0, "more": 0.55, "walk": 1.7, "run": 13.5, "hit": 34.0, "every": 2.0, "reach": 3.4, "radius": 1.7, "height": 3.6, "from": 999, "night": false, "cave": true, "pay": 90, "title": "THE IRON DIGGER!", "tip": "Make it drive into a crystal. Then shoot the glowing heart at its back.", "new": "THE IRON DIGGER thinks the shift isn't over"},
	"worm": {"name": "Fake Tunnel", "by": "the Fake Tunnel", "hp": 900.0, "walk": 0.0, "run": 0.0, "hit": 42.0, "every": 3.0, "reach": 3.0, "radius": 2.6, "height": 5.2, "from": 4, "night": false, "pay": 18, "title": "THAT'S NOT A TUNNEL!", "tip": "Keep away from its mouth. Shoot it and it digs itself in.", "new": "THE FAKE TUNNEL lies on the track. There are no real tunnels here!"},
}
# ---------------------------------------------------------------- the boss (swallower.gd)
## day: it comes then, and again every this many days after it's beaten. from, until: the hours it's about.
## chop: what one chop at the glowing spot does (more with a better axe). friends: so much harder for each extra person.
## near: how close to where it bursts out gets you swallowed. rear: how long it stays up to be climbed (s).
const SWALLOWER := {"name": "The Swallower", "day": 10, "from": 8.3, "until": 19.3, "hp": 100.0, "chop": 5.6, "friends": 0.5, "speed": 19.0, "leap": 46.0, "high": 23.0,
	"warn": 2.4, "under": 3.2, "swallow": 30.0, "land": 22.0, "slam": 25.0, "near": 3.7, "rear": 27.0, "reach": 17.0, "climb": 3.4, "scrap": 60}
## Bigfoot, when he's your friend (the prize for all 13 secrets). energy: he sits down for a rest when it's gone.
const PAL := {"wood": 60, "walk": 3.1, "run": 6.9, "hit": 38.0, "every": 1.2, "reach": 2.3, "sees": 17.0, "energy": 100.0, "tires": 7.0, "rest": 35.0,
	"rock": 26.0, "rock_every": 3.2, "rock_far": 24.0, "smells": 75.0, "fetch": [3, 6]}          # he throws rocks from this far, smells scrap from this far, and brings this much
const TREASURE := {"scrap": 100, "medikit": 3, "flare": 6}          # with the golden axe, in the chest on page 14
const SCARED := 30.0              # its head on a hut keeps creatures this far away (m)
const LIGHT := {"sees": 58.0, "wide": 0.3, "notice": 0.7, "blind": 16.0}
const GIFT := 8                   # wood Bigfoot leaves by your hut if nobody's hurt him


## How many different kinds turn up on this day, by day and after dark (Clockjaw and the fake trees come on top).
static func kinds_out(day: int, night: bool) -> int:
	return mini(7, 1 + day / 2) if night else mini(4, 1 + day / 3)


static func how_many(kind: String, day: int) -> int:
	match kind:
		"crawler": return mini(6, 3 + (day - 2) / 3)
		"grey": return mini(4, 2 + (day - 4) / 4)
	return 1 if day < 9 else 2


static func creature_name(kind: String) -> String:
	return {"clockjaw": "Clockjaw", "faker": "Fake tree", "swallower": "The Swallower", "pal": "Bigfoot", "secret": "Page 14"}.get(kind, BEASTS[kind]["name"] if BEASTS.has(kind) else kind.capitalize())


## "3 Crawlers and the Bonehowl", for a group like {"crawler": 3, "bonehowl": 1}.
static func names_of(group: Dictionary) -> String:
	var out: PackedStringArray = []
	for k: String in group:
		var n: String = creature_name(k)
		if int(group[k]) > 1:
			out.append("%d %s" % [group[k], {"clockjaw": "Clockjaws", "longlegs": "Long Legs", "bigfoot": "Bigfoots"}.get(k, n + "s")])
		else:
			out.append(n if k in ["clockjaw", "longlegs", "bigfoot", "swallower", "giant"] else ("a " if k in ["faker", "crawler", "grey"] else "the ") + n)
	if out.size() < 2:
		return "" if out.is_empty() else out[0]
	return ", ".join(out.slice(0, -1)) + " and " + out[-1]


const SCRAP_SPOTS := 86           # heaps of scrap in the forest
const SCRAP_BACK := 0.3           # this part of the empty ones fill up again each morning

# ---------------------------------------------------------------- what you can build (with wood)
## tree: it goes on a tree. safe: Clockjaw can't get at you inside. flat: how uneven the ground may be (m).
const BUILD := {
	"ladder": {"name": "Ladder", "cost": 3, "info": "Goes on a tree. Climb it with W.", "tree": true, "safe": false},
	"treehouse": {"name": "Tree House", "cost": 14, "info": "A bed and a chest, up in a tree with a ladder. You choose how high.", "tree": true, "safe": true, "beds": 1, "room": 2.0},
	"bigtree": {"name": "Big Tree House", "cost": 24, "info": "Two beds and a chest that holds twice as much. You choose how high.", "tree": true, "safe": true, "beds": 2, "room": 2.9},
	"bridge": {"name": "Bridge", "cost": 10, "info": "From one tree house to another. Stand in one and look at the other.", "tree": true, "safe": false},
	"zip": {"name": "Zip Line", "cost": 15, "info": "Stand in a tree house. Look at another one, or at the ground. The motor's noisy!", "tree": true, "safe": false},
	"rbridge": {"name": "Bridge", "cost": 10, "info": "From this roof to the next one. Stand on one and look at the other.", "tree": true, "safe": false},          # (in the city: roofs.gd)
	"rzip": {"name": "Zip Line", "cost": 15, "info": "From this roof to another one, or down to the street. The motor's noisy!", "tree": true, "safe": false},
	"hut": {"name": "Hut", "cost": 10, "info": "A bed and a chest. Clockjaw can't get in, but it might step on it.", "tree": false, "safe": true, "beds": 1, "half": Vector2(1.7, 1.7), "flat": 1.3},
	"house": {"name": "House", "cost": 22, "info": "Room for everybody. Clockjaw can't get in, but it might step on it.", "tree": false, "safe": true, "beds": 2, "half": Vector2(3.0, 2.3), "flat": 1.6},
}
const BUILD_ORDER := ["ladder", "treehouse", "hut", "house", "bridge", "bigtree", "zip"]
const CITY_ORDER := ["hut", "house", "rbridge", "rzip"]          # what you can build in the dead city
const BRIDGE_MAX := 22.0          # the longest bridge there is room for (m)
const THANKS := 15                # scrap from a driver you've helped (or it's a medikit: you never know)
const CRASH_EVERY := 2            # at least this many days between one crash and the next
const CHEST_MAX := {"bigtree": 400}          # how much of each thing a chest holds (the others: 200)
## How high a tree house is: you choose, between these (a small tree doesn't go all the way up: world.highest).
const TREE_FLOOR := 6.4           # ... to begin with
const TREE_LOW := 3.0
const TREE_HIGH := 14.0
const TREE_SAFE := 6.0            # lower than this, and Clockjaw can reach in
const TREE_LEGS := 9.0            # higher than this, and not even Long Legs can
const LIFT := 3.2                 # W and S move it this fast (m a second)
const ZIP := {"min": 8.0, "max": 70.0, "speed": 13.0, "pull": 9.0, "hang": 2.05, "trees": 3}          # trees: how many in the way come down for it


## Is it a tree house, small or big?
static func is_treehouse(kind: String) -> bool:
	return kind == "treehouse" or kind == "bigtree"


## What something costs (wood). A low tree house is cheap, a high one isn't.
static func build_cost(kind: String, high := TREE_FLOOR) -> int:
	var c: float = BUILD[kind]["cost"]
	if is_treehouse(kind):
		c *= lerpf(0.6, 1.0, clampf((high - TREE_LOW) / (TREE_SAFE - TREE_LOW), 0.0, 1.0)) if high < TREE_SAFE else lerpf(1.0, 1.6, clampf((high - TREE_FLOOR) / (TREE_HIGH - TREE_FLOOR), 0.0, 1.0))
	return roundi(c)


static func chest_max(kind: String) -> int:
	return CHEST_MAX.get(kind, 200)

## The soldier models used for other players (models_soldier.gd).
const PERSON := {
	"assault": {"weapons": ["rifle", "smg", "sniper", "lmg"]},
	"scout": {"weapons": ["rifle", "smg"]},
}
