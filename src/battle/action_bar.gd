extends Control
class_name ActionBar

signal slide_finished
signal action_selected(button, target)
signal action_cancelled
signal shift_button_pressed(direction)
signal availability_changed

const AUXILIARY_CONTROL_HEIGHT := 70.0
const HEADER_FONT_SIZE_DESKTOP := 20
const HEADER_FONT_SIZE_COMPACT := 24

@export var ActionButtonScene : PackedScene
@export var battle_manager : BattleManager

@onready var top_row: HBoxContainer = $TopRow
@onready var bottom_row: HBoxContainer = $BottomRow
@onready var actions_ui: Control = $BottomRow/Actions
@onready var left_shift_ui: Control = $BottomRow/LeftShift
@onready var right_shift_ui: Control = $BottomRow/RightShift
@onready var left_shift_button: Button = $BottomRow/LeftShift/Button
@onready var right_shift_button: Button = $BottomRow/RightShift/Button
@onready var passive_panel: Panel = $TopRow/Passive
@onready var shift_action_panel: Panel = $TopRow/ShiftAction

var sliding: bool
var top_row_on_screen_pos: Vector2
var bottom_row_on_screen_pos: Vector2
var passive_flash_tween: Tween
var flashing_tween: Tween
var active_hero: HeroCombatant
var buttons_disabled: bool


func _ready():
	DisplayProfile.bind(apply_display_profile)
	battle_manager.battle_state_changed.connect(_on_state_changed)
	left_shift_button.pressed.connect(_on_shift_button_pressed.bind("left"))
	right_shift_button.pressed.connect(_on_shift_button_pressed.bind("right"))

	top_row_on_screen_pos = top_row.position
	bottom_row_on_screen_pos = bottom_row.position
	top_row.modulate.a = 0.0
	bottom_row.modulate.a = 0.0
	buttons_disabled = false

	slide_out(0.0)


func apply_display_profile(profile: int, _window_size: Vector2i, _logical_size: Vector2) -> void:
	var compact := profile == DisplayProfileService.Profile.COMPACT
	var header_size := HEADER_FONT_SIZE_COMPACT if compact else HEADER_FONT_SIZE_DESKTOP
	for control in [passive_panel, shift_action_panel, left_shift_ui, right_shift_ui]:
		if is_instance_valid(control):
			control.custom_minimum_size.y = AUXILIARY_CONTROL_HEIGHT
	for path in [
		"TopRow/Passive/Header",
		"TopRow/ShiftAction/Header",
		"BottomRow/LeftShift/Header",
		"BottomRow/RightShift/Header",
	]:
		var header := get_node_or_null(path) as Label
		if header:
			header.add_theme_font_size_override(&"font_size", header_size)
	if actions_ui:
		for child in actions_ui.get_children():
			if child is ActionButton:
				(child as ActionButton).apply_display_profile(profile)

func load_actions(hero: HeroCombatant, shifted: bool = false):
	if active_hero != null and active_hero != hero:
		clear_active_hero()
	active_hero = hero
	if not active_hero.presentation_event.is_connected(_on_hero_presentation_event):
		active_hero.presentation_event.connect(_on_hero_presentation_event)
	update_action_bar(active_hero, shifted)
	_synchronize_availability()
	await slide_in()


func clear_active_hero(hero: HeroCombatant = null) -> void:
	if active_hero == null or (hero != null and active_hero != hero):
		return
	var previous := active_hero
	if is_instance_valid(previous):
		if previous.focus_changed.is_connected(_on_hero_focus_updated):
			previous.focus_changed.disconnect(_on_hero_focus_updated)
		if previous.presentation_event.is_connected(_on_hero_presentation_event):
			previous.presentation_event.disconnect(_on_hero_presentation_event)
	active_hero = null
	if flashing_tween and flashing_tween.is_running():
		flashing_tween.kill()
	flashing_tween = null
	_synchronize_availability()


func hide_bar():
	for i in range(4):
		var button = actions_ui.get_child(i) as ActionButton
		if button is not ActionButton: continue
		button.hide()
		if button.pressed.is_connected(_on_action_button_pressed):
			button.pressed.disconnect(_on_action_button_pressed)
	if is_instance_valid(active_hero) \
		and active_hero.focus_changed.is_connected(_on_hero_focus_updated):
		active_hero.focus_changed.disconnect(_on_hero_focus_updated)

	await slide_out()

func update_action_bar(hero: HeroCombatant, shifted: bool = false):
	if not hero:
		return

	var current_role: RoleData = hero.get_current_role()
	if not current_role:
		push_error("Hero has no role!")
		return
	if hero.focus_changed.is_connected(_on_hero_focus_updated):
		hero.focus_changed.disconnect(_on_hero_focus_updated)
	hero.focus_changed.connect(_on_hero_focus_updated)

	for i in range(4):
		var button = actions_ui.get_child(i) as ActionButton
		button.hide()
		if i >= current_role.actions.size(): continue
		var action_data = current_role.actions[i]
		if not action_data: continue
		if button.pressed.is_connected(_on_action_button_pressed):
			button.pressed.disconnect(_on_action_button_pressed)
		button.pressed.connect(_on_action_button_pressed.bind(button))
		button.setup(action_data, hero, hero.get_scaled_focus_cost(action_data.focus_cost),current_role.color)
		button.show()

	if current_role.passive:
		$TopRow/Passive/Title.text = current_role.passive.action_name
		$TopRow/Passive/Mask/Icon.texture = current_role.passive.icon
		$TopRow/Passive/Mask/Icon.modulate = current_role.color
		passive_panel.modulate = Color.WHITE
		$TopRow/Passive/RichTooltip.bbcode_text = current_role.passive.get_rich_description(hero)
		passive_panel.show()
	else:
		passive_panel.hide()

	if current_role.shift_action:
		$TopRow/ShiftAction/Title.text = current_role.shift_action.action_name
		$TopRow/ShiftAction/Mask/Icon.texture = current_role.shift_action.icon
		$TopRow/ShiftAction/Mask/Icon.modulate = current_role.color
		shift_action_panel.modulate = Color.WHITE
		$TopRow/ShiftAction/RichTooltip.bbcode_text = current_role.shift_action.get_rich_description(hero)
		shift_action_panel.show()
		var pending = ! hero.get_current_role().shift_action.auto_target
		if shifted:
			if pending:
				start_flashing_panel(shift_action_panel)
			else:
				flash_panel(shift_action_panel)
	else:
		shift_action_panel.hide()

	var prev_role: RoleData = hero.get_previous_role()
	var next_role: RoleData = hero.get_next_role()

	left_shift_ui.visible = prev_role != null
	right_shift_ui.visible = next_role != null

	if prev_role:
		$BottomRow/LeftShift/Title.text = prev_role.role_name
		left_shift_button.disabled = prev_role == current_role or next_role == prev_role or left_shift_button.disabled
		$BottomRow/LeftShift/RichTooltip.bbcode_text = prev_role.description
		$BottomRow/LeftShift/Mask/Icon.modulate = prev_role.color
		$BottomRow/LeftShift/Mask/Icon.texture = prev_role.icon
		left_shift_button.disabled = active_hero.shifted_this_turn

	if next_role:
		$BottomRow/RightShift/Title.text = next_role.role_name
		right_shift_button.disabled = next_role == current_role or next_role == prev_role or right_shift_button.disabled
		$BottomRow/RightShift/RichTooltip.bbcode_text = next_role.description
		$BottomRow/RightShift/Mask/Icon.modulate = next_role.color
		$BottomRow/RightShift/Mask/Icon.texture = next_role.icon
		right_shift_button.disabled = active_hero.shifted_this_turn
	availability_changed.emit()

func _on_hero_focus_updated(_hero: HeroCombatant):
	if not active_hero: return
	for i in range(4):
		var button = actions_ui.get_child(i) as ActionButton
		button.update_cost(active_hero.current_focus)
	availability_changed.emit()

func _on_shift_button_pressed(direction: String):
	shift_button_pressed.emit(direction)

func _on_action_button_pressed(button: ActionButton):
	action_selected.emit(button)


func activate_slot(index: int) -> bool:
	if index < 0 or index >= 4 or not actions_ui or index >= actions_ui.get_child_count():
		return false
	var action_button := actions_ui.get_child(index) as ActionButton
	if action_button == null or not action_button.visible or action_button.disabled:
		return false
	_on_action_button_pressed(action_button)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if buttons_disabled or sliding or not visible or (battle_manager and battle_manager.current_state != BattleManager.State.PLAYER_ACTION) or _modal_is_open():
		return
	for index in 4:
		if event.is_action_pressed(StringName("action_%d" % (index + 1))):
			var action_button := actions_ui.get_child(index) as ActionButton if actions_ui and index < actions_ui.get_child_count() else null
			if battle_manager and battle_manager.current_action != null:
				if event.is_action_pressed(&"confirm") or event.is_action_pressed(&"cancel"):
					return
				if action_button == battle_manager.focused_button:
					action_cancelled.emit()
					if is_inside_tree():
						get_viewport().set_input_as_handled()
					return
			if activate_slot(index) and is_inside_tree():
				get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"shift_left"):
		if activate_shift("left") and is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"shift_right"):
		if activate_shift("right") and is_inside_tree():
			get_viewport().set_input_as_handled()
		return


func activate_shift(direction: String) -> bool:
	var shift_ui: Control = left_shift_ui if direction == "left" else right_shift_ui if direction == "right" else null
	var shift_button: Button = left_shift_button if direction == "left" else right_shift_button if direction == "right" else null
	if shift_ui == null or not shift_ui.visible or shift_button == null or shift_button.disabled:
		return false
	_on_shift_button_pressed(direction)
	return true


func _modal_is_open() -> bool:
	if not is_inside_tree() or get_tree() == null:
		return false
	var navigation := get_tree().root.find_child("NavigationUXLayer", true, false) as NavigationUXLayer
	return navigation != null and not navigation._modal_stack.is_empty()

func flash_panel(panel: Panel):
	var base_color = panel.modulate
	var flash_color = Color(3.0, 3.0, 3.0, 1.0)

	if passive_flash_tween and passive_flash_tween.is_running():
		passive_flash_tween.kill()

	passive_flash_tween = create_tween()
	panel.modulate = flash_color
	passive_flash_tween.tween_property(
		panel,
		"modulate",
		base_color,
		0.5
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _on_hero_passive_fired():
	flash_panel(passive_panel)


func _on_hero_presentation_event(
	_hero: BattleCombatant,
	event: StringName,
	_payload: Dictionary,
) -> void:
	if event == &"passive_fired":
		_on_hero_passive_fired()

func start_flashing_panel(panel: Panel):
	panel.modulate.a = 0.0

	if flashing_tween and flashing_tween.is_running():
		flashing_tween.kill()

	flashing_tween = create_tween().set_loops()

	flashing_tween.tween_property(
		panel,
		"modulate:a",
		1.0,
		0.2 / battle_manager.battle_speed
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	flashing_tween.tween_property(
		panel,
		"modulate:a",
		0.4,
		0.6 / battle_manager.battle_speed
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func stop_flashing_panel():
	if flashing_tween and flashing_tween.is_running():
		flashing_tween.kill()
		flashing_tween = null

	shift_action_panel.modulate.a = 1.0

func _on_state_changed(state: BattleManager.State):
	buttons_disabled = state in [BattleManager.State.FORCED_TARGET]
	_synchronize_availability()


func _synchronize_availability() -> void:
	var hero_available := is_instance_valid(active_hero)
	if is_instance_valid(actions_ui):
		for button in actions_ui.get_children():
			if button is ActionButton:
				button.override_disabled = buttons_disabled or not hero_available
	var shifted := active_hero.shifted_this_turn if hero_available else false
	if is_instance_valid(left_shift_button):
		left_shift_button.disabled = buttons_disabled or not hero_available or shifted
	if is_instance_valid(right_shift_button):
		right_shift_button.disabled = buttons_disabled or not hero_available or shifted
	var left_shift_glyph := get_node_or_null("BottomRow/LeftShift/DynamicGlyph") as Control
	var right_shift_glyph := get_node_or_null("BottomRow/RightShift/DynamicGlyph") as Control
	if left_shift_glyph:
		left_shift_glyph.modulate.a = 0.33 if left_shift_button.disabled else 1.0
	if right_shift_glyph:
		right_shift_glyph.modulate.a = 0.33 if right_shift_button.disabled else 1.0
	availability_changed.emit()

func slide_in(duration: float = 0.2):
	sliding = true
	AudioManager.play_sfx("press")
	duration = duration / battle_manager.battle_speed

	var tween = create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_SINE)
	var row_offset := Vector2(0, bottom_row.size.y)
	top_row.position = top_row_on_screen_pos + row_offset
	bottom_row.position = bottom_row_on_screen_pos + row_offset
	for row in [top_row, bottom_row]:
		row.modulate.a = 0.0
	tween.tween_property(top_row, "position", top_row_on_screen_pos, duration)
	tween.tween_property(top_row, "modulate:a", 1.0, duration)
	tween.tween_property(bottom_row, "position", bottom_row_on_screen_pos, duration)
	tween.tween_property(bottom_row, "modulate:a", 1.0, duration)

	await tween.finished
	slide_finished.emit()
	sliding = false

func slide_out(duration: float = 0.2):
	sliding = true
	duration = duration / battle_manager.battle_speed
	var tween = create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_SINE)
	var row_offset := Vector2(0, bottom_row.size.y)
	tween.tween_property(top_row, "position", top_row_on_screen_pos + row_offset, duration)
	tween.tween_property(top_row, "modulate:a", 0.0, duration)
	tween.tween_property(bottom_row, "position", bottom_row_on_screen_pos + row_offset, duration)
	tween.tween_property(bottom_row, "modulate:a", 0.0, duration)

	await tween.finished
	slide_finished.emit()
	sliding = false
