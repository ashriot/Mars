extends ActorCard
class_name HeroCard

# --- UNIQUE Signals ---
signal hero_clicked(hero_card)

# --- NEW: Animation Vars ---
@export var slide_offset_y: int = -30
@export var duration: float = 0.2

# --- UNIQUE UI Node References ---
@onready var focus_bar: HBoxContainer = $Panel/FocusBar
@onready var focus_value: Label = $Panel/FocusValue
@onready var role_label: Label = $Panel/Role
@onready var role_icon: TextureRect = $Panel/RoleIcon


const PALETTE: UIPalette = preload("res://data/theme/ui_palette.tres")
const ROLE_EDGE_WIDTH := 6
const PIP_PITCH := 38.0
const PIP_SCALE := 0.65
## Card width shared by both pip rows, between their two numerals.
const PIP_ROW_WIDTH := 300.0

var _panel_style: StyleBoxFlat


func _ready() -> void:
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = PALETTE.panel
	_panel_style.border_width_left = ROLE_EDGE_WIDTH
	_panel_style.border_color = PALETTE.stroke_hi
	_panel_style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override(&"panel", _panel_style)
	HealthFeedbackPalette.bind_alarm(hp_bar_actual)


func setup_from_combatant(model: HeroCombatant) -> void:
	_ensure_battle_manager()
	if not bind_combatant(model):
		return
	model.focus_changed.connect(_on_focus_changed)
	model.presentation_event.connect(_on_hero_presentation_event)
	await _setup_card_visuals()
	_render_hero_state()


func _render_hero_state() -> void:
	var model := combatant as HeroCombatant
	if model.hero_data.portrait:
		portrait_rect.texture = model.hero_data.portrait
	if is_instance_valid(battle_manager):
		duration /= battle_manager.battle_speed
	name_label.text = model.hero_data.stats.actor_name
	update_focus_bar(false)
	update_current_role()
	panel.self_modulate.a = 1.0


func _on_focus_changed(_hero: HeroCombatant) -> void:
	update_focus_bar()


func _on_hero_presentation_event(
	_hero: BattleCombatant,
	event: StringName,
	_payload: Dictionary,
) -> void:
	if event == &"role_changed":
		update_current_role()

func _show_defeated_visual(_immediate: bool = false) -> void:
	self_modulate.a = 0.25


func _show_revived_visual() -> void:
	print(_require_combatant().actor_name, " is revived!")
	self_modulate = Color.WHITE

func update_current_role():
	var role := (combatant as HeroCombatant).get_current_role()
	if role == null:
		role_label.text = ""
		role_icon.texture = null
		return
	role_label.text = role.role_name
	role_icon.texture = role.icon
	recolor()

func update_focus_bar(animate: bool = true):
	var pips = focus_bar.get_children()
	var current_focus := (combatant as HeroCombatant).current_focus
	focus_value.text = str(current_focus)
	focus_value.visible = current_focus > 0
	_layout_pips()

	for i in pips.size():
		var pip_node = pips[i]

		if i < current_focus:
			if not pip_node.visible or pip_tweens.has(pip_node):
				_animate_pip_gain(pip_node, animate)
		elif pip_node.visible or pip_tweens.has(pip_node):
			_animate_pip_loss(pip_node, animate)

func highlight(value: bool):
	highlight_panel.visible = value

func _slide_up() -> Tween:
	var tween = create_tween().set_parallel()
	tween.tween_property(
		panel,
		"position",
		panel_home_position + Vector2(0, slide_offset_y),
		duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "self_modulate:a", 1.0, duration)
	return tween

func _slide_down() -> Tween:
	var tween = create_tween().set_parallel()
	tween.tween_property(
		panel,
		"position",
		panel_home_position,
		duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(panel, "self_modulate:a", 1.0, duration)
	return tween

func _on_gui_input(event: InputEvent):
	if event.is_action_pressed("ui_accept"):
		print("Clicked on: ", _require_combatant().actor_name)
		hero_clicked.emit(self)
		get_viewport().set_input_as_handled()

func recolor():
	var color = (combatant as HeroCombatant).get_current_role().color
	# Role lives in the icon and a thin edge; the card itself stays neutral.
	panel.self_modulate = Color.WHITE
	if _panel_style != null:
		_panel_style.border_color = color
	role_icon.self_modulate = color
	focus_bar.modulate = PALETTE.ink
	guard_bar.modulate = PALETTE.guard
	highlight_panel.modulate = Color.WHITE


func _layout_guard(_guard: int) -> void:
	guard_value.position.x = 0.0
	_layout_pips()


## Guard and focus share one row, so both shrink together only when it is full.
func _layout_pips() -> void:
	var hero := combatant as HeroCombatant
	var count := maxi(hero.current_guard + hero.current_focus, 1)
	var pip_scale := minf(PIP_SCALE, PIP_ROW_WIDTH / (count * PIP_PITCH))
	guard_bar.scale = Vector2.ONE * pip_scale
	focus_bar.scale = Vector2.ONE * pip_scale
