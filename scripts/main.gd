extends Control
## Builds the whole UI in code: stage (target + actors + HUD) on the left, shop panel on the right.

const TargetScript := preload("res://scripts/target.gd")
const ActorScript := preload("res://scripts/actor.gd")
const FloatTextScript := preload("res://scripts/float_text.gd")

const PANEL_WIDTH := 400.0
const MAX_VISUAL_PER_GEN := 6
const RING_BASE := 168.0
const RING_STEP := 40.0
const MAX_FLOATS := 40
const BUY_AMOUNTS: Array[int] = [1, 10, 100, -1]   ## -1 = max

var _stage: Control
var _target: TargetScript
var _actors_root: Node2D
var _floats_root: Control
var _lbl_points: Label
var _lbl_rate: Label
var _lbl_combo: Label
var _gen_rows: Dictionary = {}    ## gen id -> {button, title, detail}
var _upg_list: VBoxContainer
var _upg_signature := -1
var _buy_amount := 1
var _lbl_prestige: Label
var _btn_prestige: Button
var _lbl_stats: Label
var _actors: Dictionary = {}      ## gen id -> Array of actor nodes
var _last_actor_hit_ms := 0
var _tick := 0


func _ready() -> void:
	_build()
	Game.changed.connect(_on_game_changed)
	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	add_child(timer)
	timer.timeout.connect(_refresh)
	_on_game_changed()
	if Game.offline_gain > 0.0:
		_show_info("Welcome back", "While you were away you earned %s." % Fmt.num(Game.offline_gain))
		Game.offline_gain = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_F11:
			var w := get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		elif k == KEY_SPACE:
			_on_target_clicked(_target.size / 2.0)


# ---------------------------------------------------------------- build

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("16141a")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var bg_art := Art.texture("background")
	if bg_art != null:
		var tr := TextureRect.new()
		tr.texture = bg_art
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(tr)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(row)

	# Stage
	_stage = Control.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_stage)

	_target = TargetScript.new()
	_target.clicked.connect(_on_target_clicked)
	_stage.add_child(_target)

	_actors_root = Node2D.new()
	_stage.add_child(_actors_root)

	_floats_root = Control.new()
	_floats_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floats_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_floats_root)

	var hud := VBoxContainer.new()
	hud.position = Vector2(24, 16)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(hud)
	_lbl_points = _make_label(hud, 44)
	_lbl_rate = _make_label(hud, 18)
	_lbl_combo = _make_label(hud, 18)
	_lbl_combo.add_theme_color_override("font_color", Color("f2c14e"))

	_stage.resized.connect(_layout_stage)

	# Side panel
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	row.add_child(panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	panel.add_child(pv)

	var buy_row := HBoxContainer.new()
	pv.add_child(buy_row)
	var group := ButtonGroup.new()
	for amt in BUY_AMOUNTS:
		var b := Button.new()
		b.text = "Max" if amt == -1 else "x%d" % amt
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = amt == _buy_amount
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: _buy_amount = amt)
		buy_row.add_child(b)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(tabs)

	var shop := _make_scroll_tab(tabs, "Shop")
	for g in Defs.GENERATORS:
		_gen_rows[g.id] = _make_gen_row(shop, g)

	_upg_list = _make_scroll_tab(tabs, "Upgrades")

	var pt := VBoxContainer.new()
	pt.name = "Prestige"
	pt.add_theme_constant_override("separation", 12)
	tabs.add_child(pt)
	_lbl_prestige = Label.new()
	_lbl_prestige.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pt.add_child(_lbl_prestige)
	_btn_prestige = Button.new()
	_btn_prestige.text = "Prestige"
	_btn_prestige.custom_minimum_size = Vector2(0, 48)
	_btn_prestige.pressed.connect(_confirm_prestige)
	pt.add_child(_btn_prestige)

	var st := VBoxContainer.new()
	st.name = "Stats"
	st.add_theme_constant_override("separation", 12)
	tabs.add_child(st)
	_lbl_stats = Label.new()
	st.add_child(_lbl_stats)
	var reset := Button.new()
	reset.text = "Reset save"
	reset.pressed.connect(_confirm_reset)
	st.add_child(reset)


func _make_label(parent: Node, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _make_scroll_tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	return v


func _make_gen_row(parent: Node, g: Dictionary) -> Dictionary:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 64)
	b.pressed.connect(_on_buy_gen.bind(g.id))
	parent.add_child(b)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	b.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 18)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(title)
	var detail := Label.new()
	detail.add_theme_font_size_override("font_size", 13)
	detail.modulate = Color(1, 1, 1, 0.75)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(detail)
	return {"button": b, "title": title, "detail": detail}


func _layout_stage() -> void:
	var c := _stage.size / 2.0 + Vector2(0, 30)
	_target.position = c - _target.size / 2.0
	_actors_root.position = c


# ---------------------------------------------------------------- events

func _on_target_clicked(local_pos: Vector2) -> void:
	var v := Game.do_click()
	_target.play_hit(1.0)
	_spawn_float("+" + Fmt.num(v), _target.position + local_pos)


func _on_actor_struck() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_actor_hit_ms > 60:
		_last_actor_hit_ms = now
		_target.play_hit(0.35)


func _on_buy_gen(id: String) -> void:
	Game.buy_gen(id, _resolve_amount(Defs.gen(id)))


func _on_buy_upgrade(id: String) -> void:
	Game.buy_upgrade(id)


func _on_game_changed() -> void:
	_sync_actors()
	_rebuild_upgrades()
	_refresh()


func _resolve_amount(g: Dictionary) -> int:
	return Game.max_buy(g) if _buy_amount == -1 else _buy_amount


func _spawn_float(text: String, pos: Vector2) -> void:
	if _floats_root.get_child_count() >= MAX_FLOATS:
		return
	var l: Label = FloatTextScript.new()
	l.text = text
	l.position = pos - Vector2(40, 24)
	_floats_root.add_child(l)


# ---------------------------------------------------------------- actors

func _sync_actors() -> void:
	var n_gens := Defs.GENERATORS.size()
	for i in n_gens:
		var g: Dictionary = Defs.GENERATORS[i]
		var want := mini(Game.count(g.id), MAX_VISUAL_PER_GEN)
		var list: Array = _actors.get(g.id, [])
		while list.size() > want:
			var old: Node = list.pop_back()
			old.queue_free()
		while list.size() < want:
			var k := list.size()
			var radius := RING_BASE + RING_STEP * (i % 4)
			var angle := TAU * float(k) / MAX_VISUAL_PER_GEN + float(i) * 0.5
			var a := ActorScript.new()
			a.setup(g.id, Color.from_hsv(float(i) / n_gens, 0.55, 0.95), g.interval, Vector2.RIGHT.rotated(angle) * radius)
			a.struck.connect(_on_actor_struck)
			_actors_root.add_child(a)
			list.append(a)
		_actors[g.id] = list


# ---------------------------------------------------------------- upgrades

func _available_upgrades() -> Array:
	var out: Array = []
	for u in Defs.upgrades():
		if not Game.is_bought(u.id) and Game.upgrade_unlocked(u):
			out.append(u)
	return out


func _rebuild_upgrades() -> void:
	for c in _upg_list.get_children():
		_upg_list.remove_child(c)
		c.queue_free()
	var avail := _available_upgrades()
	_upg_signature = avail.size()
	if avail.is_empty():
		var l := Label.new()
		l.text = "Nothing yet. Keep going."
		l.modulate = Color(1, 1, 1, 0.6)
		_upg_list.add_child(l)
		return
	for u in avail.slice(0, 20):
		var b := Button.new()
		b.text = "%s   %s   (%s)" % [u.name, u.desc, Fmt.num(u.cost)]
		b.tooltip_text = u.desc
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size = Vector2(0, 40)
		b.set_meta("cost", u.cost)
		b.pressed.connect(_on_buy_upgrade.bind(u.id))
		_upg_list.add_child(b)


# ---------------------------------------------------------------- refresh (10x per second)

func _refresh() -> void:
	_tick += 1
	if _tick % 5 == 0 and _available_upgrades().size() != _upg_signature:
		_rebuild_upgrades()

	_lbl_points.text = Fmt.num(Game.points)
	_lbl_rate.text = "%s / sec    %s / click" % [Fmt.num(Game.per_second()), Fmt.num(Game.click_value())]
	_lbl_combo.visible = Game.combo > 1.01
	_lbl_combo.text = "Combo x%.2f" % Game.combo

	var prev_owned := true
	for g in Defs.GENERATORS:
		var row: Dictionary = _gen_rows[g.id]
		var b: Button = row.button
		var c := Game.count(g.id)
		b.visible = prev_owned or c > 0 or Game.run_earned >= g.base_cost * 0.5
		prev_owned = c > 0
		var n := _resolve_amount(g)
		var cost := Game.gen_cost(g, maxi(n, 1))
		b.disabled = n <= 0 or cost > Game.points
		row.title.text = "%s   [%d]" % [g.name, c]
		row.detail.text = "Buy %d: %s     +%s/s each" % [maxi(n, 1), Fmt.num(cost), Fmt.num(Game.gen_unit_rate(g))]

	for b in _upg_list.get_children():
		if b is Button:
			(b as Button).disabled = Game.points < float(b.get_meta("cost"))

	var gain := Game.prestige_gain()
	_lbl_prestige.text = "Prestige points: %d  (+%d%% to everything)\n\nReset your points, generators and upgrades for +%d prestige points.\nFirst point at %s earned this run (now %s)." % [
		Game.prestige_points, int(Game.PRESTIGE_BONUS * 100.0 * Game.prestige_points), gain,
		Fmt.num(Game.PRESTIGE_BASE), Fmt.num(Game.run_earned)]
	_btn_prestige.disabled = gain < 1

	_lbl_stats.text = "Clicks: %d\nEarned this run: %s\nEarned lifetime: %s\nPer second: %s\nPer click: %s\nMax combo: x%.1f\nPlaytime: %s" % [
		Game.total_clicks, Fmt.num(Game.run_earned), Fmt.num(Game.lifetime_earned),
		Fmt.num(Game.per_second()), Fmt.num(Game.click_value()), Game.combo_max(), Fmt.duration(Game.playtime)]


# ---------------------------------------------------------------- dialogs

func _confirm_prestige() -> void:
	_confirm("Prestige?", "Reset this run for +%d prestige points?" % Game.prestige_gain(), Game.do_prestige)


func _confirm_reset() -> void:
	_confirm("Reset save?", "This deletes ALL progress, including prestige. No undo.", Game.reset_all)


func _confirm(title: String, text: String, on_ok: Callable) -> void:
	var d := ConfirmationDialog.new()
	d.title = title
	d.dialog_text = text
	d.confirmed.connect(func() -> void: on_ok.call())
	d.visibility_changed.connect(func() -> void:
		if not d.visible:
			d.queue_free())
	add_child(d)
	d.popup_centered()


func _show_info(title: String, text: String) -> void:
	var d := AcceptDialog.new()
	d.title = title
	d.dialog_text = text
	d.visibility_changed.connect(func() -> void:
		if not d.visible:
			d.queue_free())
	add_child(d)
	d.popup_centered.call_deferred()
