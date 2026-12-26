extends RefCounted
class_name StoryCast

## Everyone who can speak. Until portraits exist, `hair` picks the silhouette.
## Setting `portrait` to an image path replaces the silhouette with that art.

enum Hair { SHORT, BOB }

const MEMBERS := {
	"asher": {name = "Asher", color = Color("ffe14a"), hair = Hair.SHORT, portrait = ""},
	"echo": {name = "Echo", color = Color("6f95ff"), hair = Hair.BOB, portrait = ""},
}


static func has_member(id: String) -> bool:
	return MEMBERS.has(id)


static func member(id: String) -> Dictionary:
	return MEMBERS[id]
