class_name Hurtbox
extends Area3D

var owner_actor = null
var headshot := false


func setup(actor, head: bool) -> void:
	owner_actor = actor
	headshot = head
	monitoring = false
	monitorable = true
	collision_layer = 4
	collision_mask = 0
	var shape_node := CollisionShape3D.new()
	if head:
		var sphere := SphereShape3D.new()
		sphere.radius = 0.18
		shape_node.shape = sphere
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(0.5, 0.82, 0.32)
		shape_node.shape = box
	add_child(shape_node)
