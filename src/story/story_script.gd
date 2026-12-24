extends Resource
class_name StoryScript

## One cutscene written as plain text. The format is documented in
## docs/story-scenes.md so scenes can be written without touching code.

enum Kind { LINE, NARRATION, COMMAND }

const COMMANDS := {
	&"black": 0, &"wake": 1, &"background": 1, &"show": 2, &"hide": 1,
	&"name": 2, &"sfx": 1, &"shake": 0,
}

@export var music := ""
@export_multiline var text := ""


## Returns ordered beats. Problems are collected in `errors` with line numbers.
func parse(errors: PackedStringArray = PackedStringArray()) -> Array[Dictionary]:
	var beats: Array[Dictionary] = []
	var number := 0
	for raw: String in text.split("\n"):
		number += 1
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		if line.begins_with("@"):
			_parse_command(line.substr(1), number, beats, errors)
		elif line.begins_with("(") and line.ends_with(")"):
			beats.append({kind = Kind.NARRATION, text = line.substr(1, line.length() - 2)})
		else:
			_parse_dialogue(line, number, beats, errors)
	return beats


func _parse_command(
	source: String, number: int, beats: Array[Dictionary], errors: PackedStringArray,
) -> void:
	var parts := source.split(" ", false)
	var command := StringName(parts[0]) if not parts.is_empty() else &""
	if not COMMANDS.has(command):
		errors.append("Line %d: unknown command '@%s'" % [number, command])
		return
	# A name may contain spaces, so everything after the character is one value.
	var arguments := Array(parts.slice(1))
	if command == &"name" and arguments.size() > 2:
		arguments = [arguments[0], " ".join(arguments.slice(1))]
	if arguments.size() != COMMANDS[command]:
		errors.append("Line %d: '@%s' needs %d value(s)" % [
			number, command, COMMANDS[command],
		])
		return
	if command in [&"show", &"hide", &"name"] and not StoryCast.has_member(arguments[0]):
		errors.append("Line %d: unknown character '%s'" % [number, arguments[0]])
		return
	if command == &"show" and arguments[1] not in ["left", "right"]:
		errors.append("Line %d: '@show' side must be left or right" % number)
		return
	if command in [&"wake", &"background"] \
		and not ResourceLoader.exists(background_path(arguments[0])):
		errors.append("Line %d: unknown background '%s'" % [number, arguments[0]])
		return
	beats.append({kind = Kind.COMMAND, command = command, arguments = arguments})


func _parse_dialogue(
	line: String, number: int, beats: Array[Dictionary], errors: PackedStringArray,
) -> void:
	var split := line.find(":")
	var speaker := line.left(split).strip_edges().to_lower() if split > 0 else ""
	if not StoryCast.has_member(speaker):
		errors.append("Line %d: expected 'CHARACTER: words' or '(narration)'" % number)
		return
	beats.append({
		kind = Kind.LINE, speaker = speaker, text = line.substr(split + 1).strip_edges(),
	})


static func background_path(id: String) -> String:
	return "res://data/story/backgrounds/%s.tres" % id
