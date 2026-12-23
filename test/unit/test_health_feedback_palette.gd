extends GutTest


func test_health_bar_is_neutral_until_the_unit_is_actually_hurt() -> void:
	var palette := HealthFeedbackPalette.PALETTE
	var bar := ProgressBar.new()
	bar.add_theme_stylebox_override(&"fill", StyleBoxFlat.new())
	add_child_autofree(bar)
	bar.max_value = 200.0
	bar.value = 200.0
	HealthFeedbackPalette.bind_alarm(bar)
	var expected := {200.0: palette.hp_ok, 99.0: palette.hp_warn, 49.0: palette.hp_crit}
	for value: float in expected:
		bar.value = value
		assert_eq((bar.get_theme_stylebox(&"fill") as StyleBoxFlat).bg_color, expected[value])

	bar.max_value = 60.0
	assert_eq(
		(bar.get_theme_stylebox(&"fill") as StyleBoxFlat).bg_color,
		palette.hp_ok,
		"a changed maximum must re-evaluate the alarm",
	)
