extends GutTest

const STORY_SCENE := preload("res://src/story/story_scene.tscn")
const SCENES_PATH := "res://data/story/scenes"


class OpeningMain extends Main:
	var hub_loads := 0

	func load_hub() -> void:
		hub_loads += 1


func _story(text: String) -> StoryScript:
	var story := StoryScript.new()
	story.text = text
	return story


func _scene(text: String) -> StoryScene:
	var scene := STORY_SCENE.instantiate() as StoryScene
	add_child_autofree(scene)
	scene.play(_story(text))
	return scene


func test_every_authored_scene_parses_cleanly() -> void:
	var count := 0
	for file: String in ResourceLoader.list_directory(SCENES_PATH):
		var story := load(SCENES_PATH.path_join(file)) as StoryScript
		var errors := PackedStringArray()
		assert_false(story.parse(errors).is_empty(), file)
		assert_eq(errors, PackedStringArray(), file)
		count += 1
	assert_gt(count, 0)


func test_mistakes_are_reported_with_their_line() -> void:
	var errors := PackedStringArray()
	_story("ASHER: Fine.\nNOBODY: Hi.\n@show asher up\n@dance\n@wake nowhere").parse(errors)
	assert_eq(errors.size(), 4)
	for index: int in errors.size():
		assert_string_starts_with(errors[index], "Line %d:" % (index + 2))


func test_first_press_completes_the_line_and_second_advances() -> void:
	var scene := _scene("ASHER: One.\n(Two.)")
	watch_signals(scene)
	assert_true(scene.is_typing())
	scene.advance()
	assert_eq(scene.current_beat().text, "One.")
	assert_eq(scene.body.visible_ratio, 1.0)
	scene.advance()
	assert_eq(scene.current_beat().text, "Two.")
	assert_eq(scene.name_label.text, "")
	scene.advance()
	scene.advance()
	scene.advance()
	assert_signal_emit_count(scene, "finished", 1)


func test_a_hidden_name_stays_hidden_until_the_script_reveals_it() -> void:
	var scene := _scene("@name echo ???\n@show echo right\nECHO: Hey.\n@name echo Echo\nECHO: Echo.")
	assert_eq(scene.name_label.text, "???")
	assert_eq(scene.name_label.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
	scene.advance()
	scene.advance()
	assert_eq(scene.name_label.text, "Echo")


func test_opening_leads_to_the_hub_once() -> void:
	# Kept out of the tree so Main does not boot the title screen.
	var main := autofree(OpeningMain.new()) as OpeningMain
	var scene := STORY_SCENE.instantiate() as StoryScene
	add_child_autofree(scene)
	main.current_instance = scene
	main.opening_story = _story("ASHER: Hi.")
	main._setup_opening()
	scene.advance()
	scene.advance()
	scene.advance()
	assert_eq(main.hub_loads, 1)
