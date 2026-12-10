extends Node
## Optional Steam integration (autoload "SteamBridge").
## Active only when the GodotSteam GDExtension is installed (addons/godotsteam). Otherwise a no-op,
## so the game runs fine in the editor and on non-Steam builds.

const APP_ID := 480   ## 480 = Valve's "Spacewar" test app. Replace with your own App ID.

var enabled := false
var _steam: Object = null
var _unlocked: Dictionary = {}
var _dirty := false


func _ready() -> void:
	if not Engine.has_singleton("Steam"):
		return
	OS.set_environment("SteamAppId", str(APP_ID))
	OS.set_environment("SteamGameId", str(APP_ID))
	_steam = Engine.get_singleton("Steam")
	var res: Variant = _steam.call("steamInitEx")
	enabled = typeof(res) == TYPE_DICTIONARY and int(res.get("status", -1)) == 0
	if not enabled:
		push_warning("Steam init failed: %s" % str(res))
		return
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	add_child(t)
	t.timeout.connect(_check_achievements)


func _process(_delta: float) -> void:
	if enabled:
		_steam.call("run_callbacks")


## Achievement API names must match what you create in Steamworks.
func _check_achievements() -> void:
	_try("ACH_FIRST_CLICK", Game.total_clicks >= 1)
	_try("ACH_CLICKS_1000", Game.total_clicks >= 1000)
	_try("ACH_CLICKS_10000", Game.total_clicks >= 10000)
	_try("ACH_EARN_1M", Game.lifetime_earned >= 1.0e6)
	_try("ACH_EARN_1B", Game.lifetime_earned >= 1.0e9)
	_try("ACH_FIRST_PRESTIGE", Game.prestige_points >= 1)
	_try("ACH_G1_100", Game.count("g1") >= 100)
	if _dirty:
		_dirty = false
		_steam.call("storeStats")


func _try(api_name: String, condition: bool) -> void:
	if condition and not _unlocked.has(api_name):
		_unlocked[api_name] = true
		_steam.call("setAchievement", api_name)
		_dirty = true
