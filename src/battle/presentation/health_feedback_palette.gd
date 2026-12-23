extends RefCounted
class_name HealthFeedbackPalette

const PALETTE: UIPalette = preload("res://data/theme/ui_palette.tres")
const WARN_BELOW := 0.5
const CRITICAL_BELOW := 0.25

enum Direction { DAMAGE, HEALING }

const DAMAGE_YELLOW := Color(0.98, 0.76766664, 0.0, 1.0)
const HEALING_GREEN := Color(0.20, 0.90, 0.45, 1.0)


static func apply(bar: ProgressBar, direction: Direction) -> void:
	var source := bar.get_theme_stylebox(&"fill") as StyleBoxFlat
	assert(source != null, "Health feedback requires a StyleBoxFlat fill.")
	var style := source.duplicate() as StyleBoxFlat
	var color := DAMAGE_YELLOW if direction == Direction.DAMAGE else HEALING_GREEN
	style.bg_color = color
	style.border_color = color
	bar.add_theme_stylebox_override(&"fill", style)


static func alarm_color(ratio: float) -> Color:
	if ratio < CRITICAL_BELOW:
		return PALETTE.hp_crit
	return PALETTE.hp_warn if ratio < WARN_BELOW else PALETTE.hp_ok


## Healthy bars stay neutral so amber and red always mean "in trouble".
static func bind_alarm(bar: ProgressBar) -> void:
	var style := bar.get_theme_stylebox(&"fill").duplicate() as StyleBoxFlat
	assert(style != null, "Health alarm requires a StyleBoxFlat fill.")
	bar.add_theme_stylebox_override(&"fill", style)
	var refresh := func() -> void:
		var color := alarm_color(bar.ratio)
		style.bg_color = color
		style.border_color = color
	bar.value_changed.connect(func(_value: float) -> void: refresh.call())
	bar.changed.connect(refresh)
	refresh.call()
