class_name Defs
extends RefCounted
## All tunable game data lives here. Rename, rebalance, add tiers freely.
## "interval" is only visual: how often that tier's actors play their strike animation.

const GENERATORS: Array = [
	{"id": "g1", "name": "Helper",      "base_cost": 15.0,    "growth": 1.15, "rate": 0.1,     "interval": 1.4},
	{"id": "g2", "name": "Worker",      "base_cost": 100.0,   "growth": 1.15, "rate": 1.0,     "interval": 1.2},
	{"id": "g3", "name": "Crew",        "base_cost": 1100.0,  "growth": 1.15, "rate": 8.0,     "interval": 1.0},
	{"id": "g4", "name": "Machine",     "base_cost": 12000.0, "growth": 1.15, "rate": 47.0,    "interval": 0.9},
	{"id": "g5", "name": "Factory",     "base_cost": 1.3e5,   "growth": 1.15, "rate": 260.0,   "interval": 0.8},
	{"id": "g6", "name": "Lab",         "base_cost": 1.4e6,   "growth": 1.15, "rate": 1400.0,  "interval": 0.7},
	{"id": "g7", "name": "Portal",      "base_cost": 2.0e7,   "growth": 1.15, "rate": 7800.0,  "interval": 0.6},
	{"id": "g8", "name": "Singularity", "base_cost": 3.3e8,   "growth": 1.15, "rate": 44000.0, "interval": 0.5},
]

## Per-generator boost tiers: [owned required, multiplier, cost as multiple of base_cost]
const GEN_BOOST_TIERS: Array = [
	[10, 2.0, 10.0],
	[25, 2.0, 50.0],
	[50, 3.0, 500.0],
	[100, 4.0, 5000.0],
]

## kind: click (click x value), click_pct (click adds value * per-second),
##       combo (max combo + value), global (everything x value), gen (one generator x value)
const BASE_UPGRADES: Array = [
	{"id": "click_1",   "name": "Click Power I",   "desc": "Clicks x2",                "cost": 100.0,  "kind": "click",     "value": 2.0},
	{"id": "combo_1",   "name": "Combo I",         "desc": "Max combo +1x",            "cost": 2000.0, "kind": "combo",     "value": 1.0},
	{"id": "click_2",   "name": "Click Power II",  "desc": "Clicks x2",                "cost": 5000.0, "kind": "click",     "value": 2.0},
	{"id": "synergy_1", "name": "Synergy I",       "desc": "Clicks add 1% of your /s", "cost": 5.0e4,  "kind": "click_pct", "value": 0.01},
	{"id": "combo_2",   "name": "Combo II",        "desc": "Max combo +1x",            "cost": 2.0e5,  "kind": "combo",     "value": 1.0},
	{"id": "click_3",   "name": "Click Power III", "desc": "Clicks x3",                "cost": 2.5e5,  "kind": "click",     "value": 3.0},
	{"id": "global_1",  "name": "Overdrive I",     "desc": "Everything x1.5",          "cost": 1.0e6,  "kind": "global",    "value": 1.5},
	{"id": "synergy_2", "name": "Synergy II",      "desc": "Clicks add 2% of your /s", "cost": 5.0e6,  "kind": "click_pct", "value": 0.02},
	{"id": "click_4",   "name": "Click Power IV",  "desc": "Clicks x5",                "cost": 2.5e7,  "kind": "click",     "value": 5.0},
	{"id": "global_2",  "name": "Overdrive II",    "desc": "Everything x2",            "cost": 1.0e9,  "kind": "global",    "value": 2.0},
]

static var _upgrades: Array = []


static func gen(id: String) -> Dictionary:
	for g in GENERATORS:
		if g.id == id:
			return g
	return {}


static func upgrades() -> Array:
	if _upgrades.is_empty():
		_upgrades = _build_upgrades()
	return _upgrades


static func upgrade(id: String) -> Dictionary:
	for u in upgrades():
		if u.id == id:
			return u
	return {}


static func _build_upgrades() -> Array:
	var list: Array = BASE_UPGRADES.duplicate(true)
	for g in GENERATORS:
		for t in GEN_BOOST_TIERS:
			list.append({
				"id": "%s_%d" % [g.id, t[0]],
				"name": "%s Boost %d" % [g.name, t[0]],
				"desc": "%s x%d" % [g.name, int(t[1])],
				"cost": g.base_cost * t[2],
				"kind": "gen",
				"gen": g.id,
				"value": t[1],
				"req_gen": g.id,
				"req_count": t[0],
			})
	list.sort_custom(func(a, b): return a.cost < b.cost)
	return list
