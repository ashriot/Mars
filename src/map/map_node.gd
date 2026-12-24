class_name MapNode
extends Area2D

signal node_clicked(node: MapNode)
signal node_hovered(node: MapNode)

enum NodeType { ENTRANCE, COMBAT, ELITE, BOSS, REWARD, REWARD_2, REWARD_3, REWARD_4, EVENT, TERMINAL, EXIT, UNKNOWN }
enum NodeState { HIDDEN, REVEALED, COMPLETED }

@onready var hex_sprite = $HexSprite
@onready var icon_sprite = $HexSprite/IconSprite
@onready var outline = $Outline
@onready var unaware_highlight = $Unaware

@export_group("Event Icons")
@export var icon_entrance: Texture2D
@export var icon_combat: Texture2D
@export var icon_elite: Texture2D
@export var icon_boss: Texture2D
@export var icon_reward: Texture2D
@export var icon_reward_2: Texture2D
@export var icon_reward_3: Texture2D
@export var icon_reward_4: Texture2D
@export var icon_event: Texture2D
@export var icon_terminal: Texture2D
@export var icon_exit: Texture2D

const FOG_ALPHA := 0.9
## Empty floor is a see-through cell so only tiles worth visiting are solid.
const EMPTY_FILL := Color(0.02, 0.04, 0.08, 0.3)
const EMPTY_OUTLINE := Color(0.62, 0.78, 0.95, 0.5)
const VISITED_FILL := Color(0.02, 0.04, 0.08, 0.6)
const VISITED_OUTLINE := Color(0.62, 0.78, 0.95, 0.2)

# --- State ---
var type: NodeType = NodeType.UNKNOWN
var state: NodeState = NodeState.HIDDEN
var grid_coords: Vector2i
var is_aware: bool = false
## Set by navigation adapters while building a candidate set. Pure selectors also
## honor it so callers can exclude nodes without duplicating scoring logic.
var navigation_eligible: bool = true
var has_been_visited: bool = false:
	set(value):
		has_been_visited = value
		_refresh_surface()

func _ready():
	if not hex_sprite:
		push_error("hex_sprite missing!")
	_refresh_surface()
	unaware_highlight.hide()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func setup(coords: Vector2i, assigned_type: NodeType):
	grid_coords = coords
	type = assigned_type

	var tex = _get_my_texture()
	icon_sprite.texture = tex
	icon_sprite.visible = false
	icon_sprite.modulate = Color(0.196, 0.196, 0.196, 1.0)

	# 3. Label (Optional)
	if has_node("Label"):
		$Label.text = "%d,%d" % [coords.x, coords.y]

	# 4. Initial State
	set_state(NodeState.HIDDEN)

func _input_event(_viewport, event, _shape_idx):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		node_clicked.emit(self)

func set_state(new_state: NodeState):
	state = new_state
	icon_sprite.visible = state != NodeState.HIDDEN
	match state:
		NodeState.REVEALED:
			unaware_highlight.visible = not is_aware
		NodeState.COMPLETED:
			icon_sprite.modulate.a = 0.25
	_refresh_surface()


func _refresh_surface() -> void:
	outline.hide()
	hex_sprite.modulate = Color.WHITE
	if state == NodeState.HIDDEN:
		hex_sprite.self_modulate = Color(Color.BLACK, FOG_ALPHA)
	elif type == NodeType.UNKNOWN:
		hex_sprite.self_modulate = VISITED_FILL if has_been_visited else EMPTY_FILL
		outline.self_modulate = VISITED_OUTLINE if has_been_visited else EMPTY_OUTLINE
		outline.show()
	else:
		_set_type_color()
		if has_been_visited:
			hex_sprite.modulate = Color.DIM_GRAY

func _set_type_color():
	match type:
		NodeType.ENTRANCE: hex_sprite.self_modulate = Color.WEB_GRAY
		NodeType.COMBAT: hex_sprite.self_modulate = Color.INDIAN_RED
		NodeType.ELITE: hex_sprite.self_modulate = Color.ORANGE_RED
		NodeType.BOSS: hex_sprite.self_modulate = Color.RED
		NodeType.REWARD: hex_sprite.self_modulate = Color.LIGHT_SLATE_GRAY
		NodeType.REWARD_2: hex_sprite.self_modulate = Color.YELLOW_GREEN
		NodeType.REWARD_3: hex_sprite.self_modulate = Color.CADET_BLUE
		NodeType.REWARD_4: hex_sprite.self_modulate = Color.MEDIUM_PURPLE
		NodeType.EVENT: hex_sprite.self_modulate = Color.GOLDENROD
		NodeType.TERMINAL: hex_sprite.self_modulate = Color("e06d2b")
		NodeType.EXIT: hex_sprite.self_modulate = Color.MAGENTA

func _get_my_texture() -> Texture2D:
	match type:
		NodeType.ENTRANCE: return icon_entrance
		NodeType.COMBAT: return icon_combat
		NodeType.ELITE: return icon_elite
		NodeType.BOSS: return icon_boss
		NodeType.REWARD: return icon_reward
		NodeType.REWARD_2: return icon_reward_2
		NodeType.REWARD_3: return icon_reward_3
		NodeType.REWARD_4: return icon_reward_4
		NodeType.EVENT: return icon_event
		NodeType.EXIT: return icon_exit
		NodeType.TERMINAL: return icon_terminal
	return null

func _on_mouse_entered():
	node_hovered.emit(self)

func _on_mouse_exited():
	pass
