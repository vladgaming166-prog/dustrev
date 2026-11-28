class_name MatchRules
extends RefCounted

static func normalize(id: String) -> String:
	match id:
		"duo", "2v2":
			return "duo"
		"stack", "2v1":
			return "stack"
		"ffa", "free_for_all":
			return "ffa"
		_:
			return "duel"


static func label(id: String) -> String:
	match normalize(id):
		"duo":
			return "2v2"
		"stack":
			return "2v1"
		"ffa":
			return "FREE FOR ALL"
		_:
			return "1v1"


static func uses_teams(id: String) -> bool:
	return normalize(id) != "ffa"


static func minimum(id: String) -> int:
	match normalize(id):
		"duo":
			return 4
		"stack":
			return 3
		"ffa":
			return 2
		_:
			return 2


static func maximum(id: String) -> int:
	match normalize(id):
		"duo":
			return 4
		"stack":
			return 3
		"ffa":
			return 8
		_:
			return 2


static func assign_team(id: String, counts: Dictionary) -> String:
	var ruleset := normalize(id)
	if ruleset == "ffa":
		return "F"
	var a := int(counts.get("A", 0))
	var b := int(counts.get("B", 0))
	if ruleset == "duel":
		return "A" if a <= b else "B"
	if ruleset == "stack":
		return "A" if a < 2 else "B"
	return "A" if a <= b else "B"


static func same_team(left: String, right: String, id: String) -> bool:
	if not uses_teams(id):
		return false
	return left != "" and left == right


static func counts_from(rows: Array) -> Dictionary:
	var counts := {"A": 0, "B": 0, "F": 0}
	for row in rows:
		if row is Dictionary:
			var team := str(row.get("team", ""))
			if counts.has(team):
				counts[team] = int(counts[team]) + 1
	return counts
