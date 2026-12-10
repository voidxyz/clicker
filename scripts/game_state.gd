extends Node
## Global game state. Autoload name: Game.

signal changed                    ## purchases, prestige, load, reset
signal clicked(amount: float)
signal prestiged(gain: int)

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
const AUTOSAVE_SEC := 30.0
const OFFLINE_MIN_SEC := 60.0
const OFFLINE_CAP_SEC := 8.0 * 3600.0
const OFFLINE_EFFICIENCY := 0.5
const COMBO_BASE_MAX := 2.0
const COMBO_STEP := 0.05          ## combo gained per click
const COMBO_DECAY := 1.5          ## combo lost per second once idle
const COMBO_GRACE_MS := 400       ## idle time before decay starts
const PRESTIGE_BASE := 1.0e6      ## run earnings needed for the first prestige point
const PRESTIGE_BONUS := 0.10      ## +10% everything per prestige point

var points: float = 0.0
var run_earned: float = 0.0
var lifetime_earned: float = 0.0
var total_clicks: int = 0
var playtime: float = 0.0
var prestige_points: int = 0
var owned: Dictionary = {}        ## gen id -> int
var bought: Dictionary = {}       ## upgrade id -> true
var combo: float = 1.0
var offline_gain: float = 0.0     ## set on load, UI shows it once and clears it

var _per_second: float = 0.0
var _global_mult: float = 1.0
var _last_click_ms: int = -100000
var _autosave_t: float = 0.0


func _ready() -> void:
	load_game()
	_recalc()


func _process(delta: float) -> void:
	playtime += delta
	if _per_second > 0.0:
		_add(_per_second * delta)
	if combo > 1.0 and Time.get_ticks_msec() - _last_click_ms > COMBO_GRACE_MS:
		combo = maxf(1.0, combo - COMBO_DECAY * delta)
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE_SEC:
		_autosave_t = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func _add(v: float) -> void:
	points += v
	run_earned += v
	lifetime_earned += v


# ---------------------------------------------------------------- derived values

func count(id: String) -> int:
	return int(owned.get(id, 0))


func is_bought(id: String) -> bool:
	return bought.has(id)


func per_second() -> float:
	return _per_second


func global_mult() -> float:
	return _global_mult


func click_mult() -> float:
	return _product_of("click")


func click_pct() -> float:
	return _sum_of("click_pct")


func combo_max() -> float:
	return COMBO_BASE_MAX + _sum_of("combo")


func gen_mult(id: String) -> float:
	var m := 1.0
	for u in Defs.upgrades():
		if u.kind == "gen" and u.gen == id and is_bought(u.id):
			m *= u.value
	return m


## Output of a single unit of generator g, per second.
func gen_unit_rate(g: Dictionary) -> float:
	return g.rate * gen_mult(g.id) * _global_mult


func click_value() -> float:
	return (click_mult() * _global_mult + _per_second * click_pct()) * combo


func gen_cost(g: Dictionary, n: int) -> float:
	var growth: float = g.growth
	var start: float = g.base_cost * pow(growth, count(g.id))
	return start * (pow(growth, n) - 1.0) / (growth - 1.0)


func max_buy(g: Dictionary) -> int:
	var growth: float = g.growth
	var start: float = g.base_cost * pow(growth, count(g.id))
	var n := int(floorf(log(points * (growth - 1.0) / start + 1.0) / log(growth)))
	n = maxi(n, 0)
	while n > 0 and gen_cost(g, n) > points:
		n -= 1
	return n


func upgrade_unlocked(u: Dictionary) -> bool:
	if u.has("req_gen"):
		return count(u.req_gen) >= int(u.req_count)
	return run_earned >= float(u.cost) * 0.3


func prestige_gain() -> int:
	return int(floorf(sqrt(run_earned / PRESTIGE_BASE)))


func _product_of(kind: String) -> float:
	var m := 1.0
	for u in Defs.upgrades():
		if u.kind == kind and is_bought(u.id):
			m *= u.value
	return m


func _sum_of(kind: String) -> float:
	var s := 0.0
	for u in Defs.upgrades():
		if u.kind == kind and is_bought(u.id):
			s += u.value
	return s


func _recalc() -> void:
	_global_mult = (1.0 + PRESTIGE_BONUS * prestige_points) * _product_of("global")
	var total := 0.0
	for g in Defs.GENERATORS:
		total += gen_unit_rate(g) * count(g.id)
	_per_second = total


# ---------------------------------------------------------------- actions

func do_click() -> float:
	_last_click_ms = Time.get_ticks_msec()
	var v := click_value()
	_add(v)
	total_clicks += 1
	combo = minf(combo_max(), combo + COMBO_STEP)
	clicked.emit(v)
	return v


func buy_gen(id: String, n: int) -> bool:
	var g := Defs.gen(id)
	if g.is_empty() or n <= 0:
		return false
	var c := gen_cost(g, n)
	if c > points:
		return false
	points -= c
	owned[id] = count(id) + n
	_recalc()
	changed.emit()
	return true


func buy_upgrade(id: String) -> bool:
	var u := Defs.upgrade(id)
	if u.is_empty() or is_bought(id) or not upgrade_unlocked(u) or points < u.cost:
		return false
	points -= u.cost
	bought[id] = true
	_recalc()
	changed.emit()
	return true


func do_prestige() -> bool:
	var gain := prestige_gain()
	if gain < 1:
		return false
	prestige_points += gain
	points = 0.0
	run_earned = 0.0
	owned.clear()
	bought.clear()
	combo = 1.0
	_recalc()
	prestiged.emit(gain)
	changed.emit()
	save_game()
	return true


func reset_all() -> void:
	points = 0.0
	run_earned = 0.0
	lifetime_earned = 0.0
	total_clicks = 0
	playtime = 0.0
	prestige_points = 0
	owned.clear()
	bought.clear()
	combo = 1.0
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_recalc()
	changed.emit()


# ---------------------------------------------------------------- persistence

func save_game() -> void:
	var data := {
		"v": SAVE_VERSION,
		"t": Time.get_unix_time_from_system(),
		"points": points,
		"run_earned": run_earned,
		"lifetime_earned": lifetime_earned,
		"total_clicks": total_clicks,
		"playtime": playtime,
		"prestige_points": prestige_points,
		"owned": owned,
		"bought": bought.keys(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Save file unreadable, starting fresh.")
		return
	var d: Dictionary = parsed
	points = float(d.get("points", 0.0))
	run_earned = float(d.get("run_earned", 0.0))
	lifetime_earned = float(d.get("lifetime_earned", 0.0))
	total_clicks = int(d.get("total_clicks", 0))
	playtime = float(d.get("playtime", 0.0))
	prestige_points = int(d.get("prestige_points", 0))
	owned.clear()
	var o: Dictionary = d.get("owned", {})
	for k in o:
		if not Defs.gen(str(k)).is_empty():
			owned[str(k)] = int(o[k])
	bought.clear()
	for id in d.get("bought", []):
		if not Defs.upgrade(str(id)).is_empty():
			bought[str(id)] = true
	_recalc()

	var now := Time.get_unix_time_from_system()
	var away := now - float(d.get("t", now))
	if away >= OFFLINE_MIN_SEC and _per_second > 0.0:
		offline_gain = _per_second * minf(away, OFFLINE_CAP_SEC) * OFFLINE_EFFICIENCY
		_add(offline_gain)
