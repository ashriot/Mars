extends Node
class_name Main

const SaveCodec = preload("res://src/map/dungeon_save_codec.gd")

@export var hub_scene: PackedScene
@export var game_scene: PackedScene
@export var title_scene: PackedScene
@export var story_scene: PackedScene
@export var opening_story: StoryScript

# --- REFERENCES ---
@onready var world_layer = $WorldLayer
@onready var menu_layer = $MenuLayer
@onready var fader = $TransitionLayer/Fader

var current_instance: Node = null

func _ready() -> void:
	DisplayProfile.bind(_on_display_profile_changed)
	load_title_screen()


func _on_display_profile_changed(_profile: int, _window_size: Vector2i, viewport_size: Vector2) -> void:
	apply_display_layout(viewport_size)


func apply_display_layout(viewport_size: Vector2) -> void:
	if world_layer == null:
		return
	var safe_rect := DisplayProfileService.safe_rect_for(viewport_size)
	var scale_factor := safe_rect.size.x / DisplayProfileService.REFERENCE_SIZE.x
	world_layer.scale = Vector2.ONE * scale_factor
	world_layer.position = safe_rect.position

func load_title_screen():
	await _fade_out()
	_change_content(title_scene, menu_layer) # Load into UI Layer

	# Connect signals
	if current_instance.has_signal("new_game_requested"):
		current_instance.new_game_requested.connect(play_opening)
	if current_instance.has_signal("continue_requested"):
		current_instance.continue_requested.connect(_on_continue_requested)

	_fade_in()

func play_opening() -> void:
	await _switch_scene(story_scene, _setup_opening)


func _setup_opening() -> void:
	var story := current_instance as StoryScene
	story.finished.connect(load_hub, CONNECT_ONE_SHOT)
	story.play(opening_story)


func load_hub():
	await _switch_scene(hub_scene, _setup_hub)

func start_dungeon_run():
	RunManager.prepare_fresh_run()
	RunManager.is_run_active = false
	await _switch_scene(game_scene, _setup_dungeon)

func _switch_scene(packed_scene: PackedScene, setup_func: Callable = Callable()):
	# 1. Fade Out (Idempotent check logic lives here)
	fader.show()
	if fader.modulate.a < 0.99:
		var tween = create_tween()
		tween.tween_property(fader, "modulate:a", 1.0, 0.5)
		await tween.finished

	# 2. Swap Data
	if current_instance:
		current_instance.queue_free()
		current_instance = null

	current_instance = packed_scene.instantiate()

	# 3. Decide Layer
	if current_instance is GameManager:
		world_layer.add_child(current_instance)
	else:
		menu_layer.add_child(current_instance)

	# 4. Run specific setup logic (Optional)
	if setup_func.is_valid():
		setup_func.call()

	# 5. Fade In
	var tween_in = create_tween()
	tween_in.tween_property(fader, "modulate:a", 0.0, 0.5)
	await tween_in.finished
	fader.hide()

func _setup_hub():
	current_instance.head_out.connect(start_dungeon_run)
	AudioManager.play_music("hub")

func _setup_dungeon():
	current_instance.dungeon_exited.connect(return_to_hub_with_rewards)
	current_instance.restore_failed.connect(_on_restore_failed)

func _on_restore_failed() -> void:
	await _reject_active_run_and_load_hub()

func _reject_active_run_and_load_hub() -> void:
	SaveSystem.data["active_run"] = null
	RunManager.is_run_active = false
	SaveSystem.save_current_slot()
	await load_hub()

func _on_continue_requested():
	var active_run = SaveSystem.data.get("active_run")
	if active_run != null and not SaveCodec.is_valid_active_run(active_run):
		await _reject_active_run_and_load_hub()
		return
	if active_run != null:
		# Resume Dungeon
		await _fade_out()

		RunManager.is_run_active = true

		_change_content(game_scene, world_layer) # Load into Node2D Layer

		current_instance.dungeon_exited.connect(return_to_hub_with_rewards)
		current_instance.restore_failed.connect(_on_restore_failed)
		_fade_in()
	else:
		load_hub()

func _change_content(scene_packed: PackedScene, target_parent: Node):
	# 1. Cleanup old scene
	if current_instance:
		current_instance.queue_free()
		current_instance = null

	# 2. Instantiate new one
	current_instance = scene_packed.instantiate()

	# 3. Add to the correct layer
	target_parent.add_child(current_instance)

func _fade_out():
	fader.show()
	if fader.modulate.a > 99.0: return
	var tween = create_tween()
	tween.tween_property(fader, "modulate:a", 1.0, 0.5)
	await tween.finished

func _fade_in():
	var tween = create_tween()
	tween.tween_property(fader, "modulate:a", 0.0, 0.5)
	await tween.finished
	fader.hide()

func return_to_hub_with_rewards(_success: bool):
	for hero in SaveSystem.party_roster:
		hero.injuries = 0
	RunManager.is_run_active = false
	SaveSystem.save_current_slot()
	load_hub()

func _clear_current_scene():
	if current_instance:
		current_instance.queue_free()
		current_instance = null
