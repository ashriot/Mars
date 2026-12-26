extends Control
class_name StoryScene

signal finished

const CHARACTERS_PER_SECOND := 48.0
const SKIP_HOLD_SECONDS := 0.8
const WAKE_SECONDS := 2.4
const WAKE_BLUR := 9.0
const PORTRAIT_SLIDE := 60.0
const NARRATION_COLOR := Color("a9b8c9")

@export var script_resource: StoryScript

@onready var background: TextureRect = %Background
@onready var portraits: Control = %Portraits
@onready var blackout: ColorRect = %Blackout
@onready var name_label: Label = %SpeakerName
@onready var body: RichTextLabel = %Body
@onready var text_panel: PanelContainer = %TextPanel
@onready var advance_glyph: DynamicGlyph = %AdvanceGlyph
@onready var skip_bar: ProgressBar = %SkipBar

var _beats: Array[Dictionary] = []
var _index := -1
var _names: Dictionary = {}
var _shown: Dictionary = {}
var _type_tween: Tween
var _wake_tween: Tween
var _shake_tween: Tween
var _skip_held := 0.0
var _finished := false


func _ready() -> void:
	var navigation := get_tree().root.find_child(
		"NavigationUXLayer", true, false,
	) as NavigationUXLayer
	if navigation != null:
		navigation.publish_hints([])
	if script_resource != null:
		play(script_resource)


func play(story: StoryScript) -> void:
	var errors := PackedStringArray()
	_beats = story.parse(errors)
	for error: String in errors:
		push_error("Story scene: %s" % error)
	_index = -1
	if not story.music.is_empty():
		AudioManager.play_music(story.music)
	advance()


func is_typing() -> bool:
	return _type_tween != null and _type_tween.is_valid() and _type_tween.is_running()


## First press finishes the line, the next one moves on.
func advance() -> void:
	if _finished:
		return
	if is_typing():
		_type_tween.kill()
		body.visible_ratio = 1.0
		advance_glyph.modulate.a = 1.0
		return
	_index += 1
	while _index < _beats.size() and _beats[_index].kind == StoryScript.Kind.COMMAND:
		_run_command(_beats[_index].command, _beats[_index].arguments)
		_index += 1
	if _index >= _beats.size():
		_finish()
		return
	_show_text(_beats[_index])


func current_beat() -> Dictionary:
	return _beats[_index] if _index >= 0 and _index < _beats.size() else {}


func _finish() -> void:
	if _finished:
		return
	_finished = true
	set_process(false)
	finished.emit()


func _process(delta: float) -> void:
	_skip_held = _skip_held + delta if Input.is_action_pressed(&"cancel") else 0.0
	skip_bar.value = _skip_held / SKIP_HOLD_SECONDS
	if _skip_held >= SKIP_HOLD_SECONDS:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"confirm") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		advance()


func _show_text(beat: Dictionary) -> void:
	text_panel.show()
	var speaker := str(beat.get("speaker", ""))
	if speaker.is_empty():
		name_label.text = ""
		body.text = "[i]%s[/i]" % beat.text
		body.add_theme_color_override(&"default_color", NARRATION_COLOR)
	else:
		var data := StoryCast.member(speaker)
		name_label.text = str(_names.get(speaker, data.name))
		name_label.add_theme_color_override(&"font_color", data.color)
		var figure := _shown.get(speaker) as StorySilhouette
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT \
			if figure != null and figure.facing < 0.0 else HORIZONTAL_ALIGNMENT_LEFT
		body.text = beat.text
		body.remove_theme_color_override(&"default_color")
	for id: String in _shown:
		(_shown[id] as StorySilhouette).set_speaking(id == speaker)
	advance_glyph.modulate.a = 0.0
	body.visible_ratio = 0.0
	_type_tween = create_tween()
	_type_tween.tween_property(
		body, "visible_ratio", 1.0,
		maxf(body.get_total_character_count(), 1) / CHARACTERS_PER_SECOND,
	)
	_type_tween.tween_property(advance_glyph, "modulate:a", 1.0, 0.15)


func _run_command(command: StringName, arguments: Array) -> void:
	match command:
		&"black":
			blackout.modulate.a = 1.0
		&"background":
			_set_background(arguments[0])
			blackout.modulate.a = 0.0
		&"wake":
			_wake(arguments[0])
		&"show":
			_show_member(arguments[0], arguments[1])
		&"hide":
			_hide_member(arguments[0])
		&"name":
			_names[arguments[0]] = arguments[1]
		&"sfx":
			AudioManager.play_sfx(arguments[0])
		&"shake":
			_shake()


func _set_background(id: String) -> void:
	background.texture = load(StoryScript.background_path(id))


## Eyes opening: the background swims out of a blur as the black lifts.
func _wake(id: String) -> void:
	_set_background(id)
	blackout.modulate.a = 1.0
	if _wake_tween != null and _wake_tween.is_valid():
		_wake_tween.kill()
	_wake_tween = create_tween().set_parallel()
	_wake_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_wake_tween.tween_property(blackout, "modulate:a", 0.0, WAKE_SECONDS)
	_wake_tween.tween_method(_set_blur, WAKE_BLUR, 0.0, WAKE_SECONDS)


func _set_blur(amount: float) -> void:
	(background.material as ShaderMaterial).set_shader_parameter(&"blur_amount", amount)


func _show_member(id: String, side: String) -> void:
	_hide_member(id)
	var figure := StorySilhouette.new()
	figure.name = id.capitalize()
	var on_right := side == "right"
	figure.anchor_left = 0.5 if on_right else 0.0
	figure.anchor_right = 1.0 if on_right else 0.5
	figure.anchor_bottom = 1.0
	portraits.add_child(figure)
	figure.setup(id, on_right)
	_shown[id] = figure
	var from := PORTRAIT_SLIDE if on_right else -PORTRAIT_SLIDE
	figure.offset_transform_enabled = true
	figure.offset_transform_position = Vector2(from, 0.0)
	figure.modulate.a = 0.0
	var tween := figure.create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(figure, "modulate:a", 1.0, 0.35)
	tween.tween_property(figure, "offset_transform_position", Vector2.ZERO, 0.35)


func _hide_member(id: String) -> void:
	if not _shown.has(id):
		return
	var figure: StorySilhouette = _shown[id]
	_shown.erase(id)
	var tween := figure.create_tween()
	tween.tween_property(figure, "modulate:a", 0.0, 0.25)
	tween.tween_callback(figure.queue_free)


func _shake() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	var strength := 18.0 * CombatPresentationSettings.shake_intensity
	_shake_tween = create_tween()
	for direction: float in [1.0, -0.8, 0.5, -0.3, 0.0]:
		_shake_tween.tween_property(
			portraits, "position", Vector2(direction * strength, 0.0), 0.05,
		)
