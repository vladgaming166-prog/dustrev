class_name NavGraph
extends RefCounted

var points := PackedVector3Array()
var links: Array = []


static func build_from_space(space: PhysicsDirectSpaceState3D, min_corner: Vector3, max_corner: Vector3, step: float = 4.0) -> NavGraph:
	var graph := NavGraph.new()
	var found: Array[Vector3] = []
	var x := min_corner.x
	while x <= max_corner.x:
		var z := min_corner.z
		while z <= max_corner.z:
			var origin := Vector3(x, max_corner.y, z)
			var query := PhysicsRayQueryParameters3D.create(origin, Vector3(x, min_corner.y, z))
			query.collision_mask = 1
			var hit := space.intersect_ray(query)
			if not hit.is_empty() and hit.normal.y > 0.45:
				var stand: Vector3 = hit.position + Vector3(0, 0.08, 0)
				if not _solid(space, stand):
					found.append(stand)
			z += step
		x += step
	graph.points = PackedVector3Array(found)
	graph.rebuild_links(space)
	return graph


static func _solid(space: PhysicsDirectSpaceState3D, stand: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.5
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis(), stand + Vector3(0, 1.0, 0))
	params.collision_mask = 1
	return not space.intersect_shape(params, 1).is_empty()


func rebuild_links(space: PhysicsDirectSpaceState3D) -> void:
	links.clear()
	for i in points.size():
		var row: Array[int] = []
		for j in points.size():
			if i == j:
				continue
			var a := points[i]
			var b := points[j]
			if a.distance_to(b) > 6.6:
				continue
			if absf(a.y - b.y) > 2.6:
				continue
			var from := a + Vector3(0, 0.9, 0)
			var to := b + Vector3(0, 0.9, 0)
			var query := PhysicsRayQueryParameters3D.create(from, to)
			query.collision_mask = 1
			if space.intersect_ray(query).is_empty():
				row.append(j)
		links.append(row)


func nearest(point: Vector3) -> int:
	var best := 0
	var best_d := 1.0e12
	for i in points.size():
		var d := points[i].distance_squared_to(point)
		if d < best_d:
			best_d = d
			best = i
	return best


func find_path(start: Vector3, goal: Vector3) -> PackedVector3Array:
	if points.is_empty():
		return PackedVector3Array([goal])
	var source := nearest(start)
	var target := nearest(goal)
	if source == target:
		return PackedVector3Array([points[target]])
	var open: Array[int] = [source]
	var came := {}
	var gscore := {source: 0.0}
	var fscore := {source: points[source].distance_to(points[target])}
	var guard := 0
	while not open.is_empty() and guard < 800:
		guard += 1
		var current: int = open[0]
		var best_f: float = float(fscore.get(current, 1.0e12))
		for candidate in open:
			var score: float = float(fscore.get(candidate, 1.0e12))
			if score < best_f:
				best_f = score
				current = candidate
		if current == target:
			return _rebuild(came, current)
		open.erase(current)
		var neighbors: Array = links[current]
		for next in neighbors:
			var step: float = points[current].distance_to(points[next])
			var tentative: float = float(gscore.get(current, 1.0e12)) + step
			if tentative < float(gscore.get(next, 1.0e12)):
				came[next] = current
				gscore[next] = tentative
				fscore[next] = tentative + points[next].distance_to(points[target])
				if not open.has(next):
					open.append(next)
	return PackedVector3Array([points[target]])


func _rebuild(came: Dictionary, current: int) -> PackedVector3Array:
	var chain: Array[int] = [current]
	while came.has(current):
		current = int(came[current])
		chain.push_front(current)
	var path := PackedVector3Array()
	for index in chain:
		path.append(points[index])
	return path
