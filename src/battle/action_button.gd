extends Control
class_name ActionButton

signal pressed(action_button: ActionButton)

const CONTROL_HEIGHT_DESKTOP := 100.0
const CONTROL_HEIGHT_COMPACT := 100.0
const PRIMARY_FONT_SIZE_DESKTOP := 24
const PRIMARY_FONT_SIZE_COMPACT := 24

@onready var tooltip: RichTooltip = $RichTooltip
@onready var label = $Title
@onready var icon: TextureRect = $Mask/Icon
@onready var button : Button = $Button
@onready var focus_pips = $FocusPips
@onready var highlight_panel: Panel = $Highlight
@onready var dynamic_glyph: DynamicGlyph = $DynamicGlyph

var glyph_backing: Panel

@export var glyph_action: StringName = &"action_1"

var action : Action
var user_focus: int
var focus_cost: int
var _intrinsic_disabled := false
var override_disabled: bool :
	set(value):
		override_disabled = value
		_apply_disabled_state()
var disabled: bool:
	set(value):
		_intrinsic_disabled = value
		_apply_disabled_state()
	get:
		return _intrinsic_disabled or override_disabled


func _ready() -> void:
	_ensure_glyph_backing()
	dynamic_glyph.set_action(glyph_action)
	apply_display_profile(DisplayProfile.current_profile)
	_apply_disabled_state()


func apply_display_profile(profile: int) -> void:
	var compact := profile == DisplayProfileService.Profile.COMPACT
	custom_minimum_size.y = CONTROL_HEIGHT_COMPACT if compact else CONTROL_HEIGHT_DESKTOP
	if label:
		label.add_theme_font_size_override(
			&"font_size",
			PRIMARY_FONT_SIZE_COMPACT if compact else PRIMARY_FONT_SIZE_DESKTOP,
		)


func _ensure_glyph_backing() -> void:
	glyph_backing = get_node_or_null("GlyphBacking") as Panel
	if glyph_backing or not dynamic_glyph:
		return
	glyph_backing = Panel.new()
	glyph_backing.name = "GlyphBacking"
	glyph_backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph_backing.anchor_left = dynamic_glyph.anchor_left
	glyph_backing.anchor_top = dynamic_glyph.anchor_top
	glyph_backing.anchor_right = dynamic_glyph.anchor_right
	glyph_backing.anchor_bottom = dynamic_glyph.anchor_bottom
	glyph_backing.offset_left = dynamic_glyph.offset_left + 8.0
	glyph_backing.offset_top = dynamic_glyph.offset_top + 8.0
	glyph_backing.offset_right = dynamic_glyph.offset_right - 8.0
	glyph_backing.offset_bottom = dynamic_glyph.offset_bottom - 8.0
	glyph_backing.grow_horizontal = dynamic_glyph.grow_horizontal
	glyph_backing.grow_vertical = dynamic_glyph.grow_vertical
	var backing_style := StyleBoxFlat.new()
	backing_style.bg_color = Color(0.025, 0.035, 0.08, 1.0)
	backing_style.corner_radius_top_left = 8
	backing_style.corner_radius_top_right = 8
	backing_style.corner_radius_bottom_right = 8
	backing_style.corner_radius_bottom_left = 8
	glyph_backing.add_theme_stylebox_override("panel", backing_style)
	add_child(glyph_backing)
	move_child(glyph_backing, dynamic_glyph.get_index())


func setup(
	_action: Action,
	actor: HeroCombatant,
	scaled_focus: int,
	color: Color,
	target: BattleCombatant = null,
):
	action = _action
	tooltip.bbcode_text = action.get_rich_description(actor, target)
	user_focus = actor.current_focus
	focus_cost = scaled_focus
	label.text = action.action_name
	icon.texture = action.icon
	update_cost(user_focus)
	# Role colour identifies the icon only; names and costs stay neutral.
	icon.modulate = color
	_refresh_disabled_presentation()
	highlight_panel.hide()

func update_cost(current_focus: int):
	user_focus = current_focus
	var pips = focus_pips.get_children()
	var unfilled_pips = max(0, focus_cost - user_focus)
	for i in pips.size():
		var pip_node = pips[i]
		if i < focus_cost:
			pip_node.visible = true
			if i < unfilled_pips:
				pip_node.modulate.a = 0.33
			else:
				pip_node.modulate.a = 1.0
		else:
			pip_node.visible = false
	self.disabled = user_focus < focus_cost

func _on_button_pressed():
	pressed.emit()

func focused(value: bool):
	highlight_panel.visible = value


func _apply_disabled_state() -> void:
	if button:
		button.disabled = disabled
	_refresh_disabled_presentation()


func _refresh_disabled_presentation() -> void:
	if dynamic_glyph:
		dynamic_glyph.modulate.a = 0.33 if disabled else 1.0
	if label:
		label.modulate.a = 0.45 if disabled else 1.0
	if icon:
		icon.modulate.a = 0.45 if disabled else 1.0
