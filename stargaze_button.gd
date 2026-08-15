extends TextureButton

const HIT_RADIUS := 0.92

func _has_point(point: Vector2) -> bool:
	var centre: Vector2 = size * 0.5
	return point.distance_to(centre) <= size.x * 0.5 * HIT_RADIUS
