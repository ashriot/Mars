extends Control
class_name StorySilhouette

## Placeholder bust: a near-black figure with a rim light in the character's
## colour. Drawn on a 600x800 canvas and scaled to the control.

const CANVAS := Vector2(600.0, 800.0)
const RIM_OFFSET := 9.0
const SPEAKING := Color.WHITE
const LISTENING := Color(0.42, 0.42, 0.5)

var member_id := ""
var facing := 1.0
var _shapes: Array[PackedVector2Array] = []
var _portrait: Texture2D
var _tween: Tween


func setup(id: String, face_left: bool) -> void:
	member_id = id
	facing = -1.0 if face_left else 1.0
	var data := StoryCast.member(id)
	_portrait = load(data.portrait) if not str(data.portrait).is_empty() else null
	_shapes = _build_shapes(data.hair)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func set_speaking(value: bool) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "self_modulate", SPEAKING if value else LISTENING, 0.18)


func _draw() -> void:
	if member_id.is_empty():
		return
	var ratio := minf(size.x / CANVAS.x, size.y / CANVAS.y)
	# Anchor to the bottom centre, mirrored for characters who face left.
	var origin := Vector2(size.x * 0.5 - CANVAS.x * 0.5 * ratio * facing, size.y - CANVAS.y * ratio)
	draw_set_transform(origin, 0.0, Vector2(ratio * facing, ratio))
	if _portrait != null:
		draw_texture_rect(_portrait, Rect2(Vector2.ZERO, CANVAS), false)
		return
	var color: Color = StoryCast.member(member_id).color
	# Light falls from in front of the face, so the rim sits on that side.
	for shape: PackedVector2Array in _shapes:
		draw_colored_polygon(_offset(shape, Vector2(RIM_OFFSET, -RIM_OFFSET * 0.6)), color)
	var body := color.lerp(Color.BLACK, 0.93)
	for shape: PackedVector2Array in _shapes:
		draw_colored_polygon(shape, body)


func _offset(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * points


## Profile-leaning busts that look towards +x.
func _build_shapes(hair: StoryCast.Hair) -> Array[PackedVector2Array]:
	var broad := hair == StoryCast.Hair.SHORT
	var shoulder := 235.0 if broad else 190.0
	var shapes: Array[PackedVector2Array] = [
		# Face, with brow, nose, lips and chin.
		_smooth([
			Vector2(225, 170), Vector2(300, 118), Vector2(372, 150), Vector2(388, 205),
			Vector2(392, 240), Vector2(414, 276), Vector2(394, 290), Vector2(398, 312),
			Vector2(388, 326), Vector2(390, 350), Vector2(362, 374), Vector2(300, 356),
			Vector2(240, 300),
		]),
		# Neck.
		PackedVector2Array([
			Vector2(248, 280), Vector2(346, 340), Vector2(352, 470), Vector2(232, 470),
		]),
		# Shoulders and jacket.
		_smooth([
			Vector2(300 - shoulder, 960), Vector2(300 - shoulder + 14, 580),
			Vector2(300 - shoulder * 0.62, 482), Vector2(238, 432), Vector2(300, 452),
			Vector2(350, 436), Vector2(300 + shoulder * 0.62, 486),
			Vector2(300 + shoulder - 14, 590), Vector2(300 + shoulder, 960),
		]),
	]
	if broad:
		shapes.append(_smooth([
			Vector2(222, 312), Vector2(196, 232), Vector2(210, 146), Vector2(268, 92),
			Vector2(336, 78), Vector2(398, 112), Vector2(404, 160), Vector2(352, 156),
			Vector2(306, 184), Vector2(284, 250), Vector2(262, 316),
		]))
		# Collar.
		shapes.append(PackedVector2Array([
			Vector2(206, 402), Vector2(262, 430), Vector2(276, 500), Vector2(196, 500),
		]))
	else:
		shapes.append(_smooth([
			Vector2(206, 408), Vector2(166, 330), Vector2(172, 206), Vector2(224, 112),
			Vector2(306, 76), Vector2(382, 108), Vector2(404, 176), Vector2(394, 226),
			Vector2(352, 196), Vector2(334, 262), Vector2(330, 352), Vector2(306, 424),
			Vector2(252, 436),
		]))
	return shapes


## Closed Catmull-Rom loop, so a few points read as a natural contour.
func _smooth(points: Array[Vector2]) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := points.size()
	for index: int in count:
		for step: int in 6:
			result.append(points[index].cubic_interpolate(
				points[(index + 1) % count], points[(index - 1 + count) % count],
				points[(index + 2) % count], step / 6.0,
			))
	return result
