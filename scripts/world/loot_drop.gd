extends Node2D

const TEX_SHADOW: Texture2D = preload("res://assets/pixel16/vfx/shadow_blob.png")
const TEX_GLOW: Texture2D = preload("res://assets/pixel16/vfx/glow_radial.png")

var item_id: String = ""
var amount: int = 1

var _vel: Vector2 = Vector2.ZERO
var _gravity: float = 620.0
var _landed: bool = false
var _bounced: bool = false
var _floor_y: float = 99999.0
var _magnet: bool = false
var _picked: bool = false
var _time: float = 0.0
var _bob: float = 0.0
var _player: Node2D = null
var _icon_sprite: Sprite2D = null
var _shadow: Sprite2D = null
var _glow: Sprite2D = null
var _base_y: float = 0.0

@onready var ray: RayCast2D = $FloorRay


func _ready() -> void:
	z_index = 18
	_icon_sprite = $Icon
	_shadow = $Shadow
	_glow = $Glow
	if _glow != null:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glow.material = m
	if _shadow != null:
		_shadow.texture = TEX_SHADOW
	if ray != null:
		ray.enabled = true
		ray.force_raycast_update()
	_setup_visuals()


func setup(p_item_id: String, p_amount: int = 1) -> void:
	item_id = p_item_id
	amount = maxi(1, p_amount)
	if is_node_ready():
		_setup_visuals()


func _setup_visuals() -> void:
	if _icon_sprite == null:
		return
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_method("get_icon"):
		var tex = inv.call("get_icon", item_id)
		if tex != null:
			_icon_sprite.texture = tex
	# Scale icon down to fit world (sheet cells are big)
	if _icon_sprite.texture != null:
		var tw: float = float(_icon_sprite.texture.get_width())
		var th: float = float(_icon_sprite.texture.get_height())
		var target: float = 18.0
		var s: float = target / maxf(tw, th)
		_icon_sprite.scale = Vector2(s, s)
	_icon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# Glow theo độ hiếm
	var rarity: String = "common"
	if inv != null and inv.has_method("get_item_def"):
		var def: Dictionary = inv.call("get_item_def", item_id)
		rarity = str(def.get("rarity", "common"))
	var col := Color(0.9, 0.9, 0.8, 0.28)
	match rarity:
		"rare":
			col = Color(0.35, 0.85, 1.0, 0.42)
		"epic":
			col = Color(1.0, 0.45, 1.0, 0.48)
	if _glow != null:
		_glow.modulate = col
		_glow.scale = Vector2(0.28, 0.20)


func launch(velocity: Vector2) -> void:
	_vel = velocity
	_landed = false
	_bounced = false


func _physics_process(delta: float) -> void:
	if _picked:
		return
	_time += delta

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	if not _landed:
		_vel.y += _gravity * delta
		global_position += _vel * delta
		_update_floor_ray()
		if ray != null:
			ray.force_raycast_update()
		if ray != null and ray.is_colliding():
			var hit_y: float = ray.get_collision_point().y
			# icon origin at center; want feet near hit
			var want_y: float = hit_y - 8.0
			if global_position.y >= want_y and _vel.y > 0.0:
				global_position.y = want_y
				if not _bounced:
					_bounced = true
					_vel.y = -_vel.y * 0.32
					_vel.x *= 0.55
					if absf(_vel.y) < 35.0:
						_vel.y = 0.0
						_landed = true
						_vel = Vector2.ZERO
				else:
					_vel = Vector2.ZERO
					_landed = true
		# fallback: if too low, stop
		if global_position.y > 400.0:
			queue_free()
			return
	else:
		# bob nhẹ khi đã nằm trên đất
		_bob += delta * 5.0
		if _icon_sprite != null:
			_icon_sprite.position.y = -8.0 + sin(_bob) * 1.5
		# nhấp nháy glow
		if _glow != null:
			var rarity: String = "common"
			var inv := get_node_or_null("/root/InventoryManager")
			if inv != null and inv.has_method("get_item_def"):
				rarity = str((inv.call("get_item_def", item_id) as Dictionary).get("rarity", "common"))
			var base_a: float = 0.26
			var amp: float = 0.12
			var spd: float = 4.0
			if rarity == "rare":
				base_a = 0.38
				amp = 0.18
				spd = 5.5
			elif rarity == "epic":
				base_a = 0.45
				amp = 0.24
				spd = 7.0
			_glow.modulate.a = base_a + sin(_time * spd) * amp

		# tự hút về người chơi
		if _player != null and is_instance_valid(_player):
			var dist: float = global_position.distance_to(_player.global_position + Vector2(0, -14.0))
			if dist <= 42.0:
				_magnet = true
			if _magnet:
				var target: Vector2 = _player.global_position + Vector2(0, -14.0)
				global_position = global_position.lerp(target, minf(1.0, delta * 8.5))
				if global_position.distance_to(target) <= 8.0:
					_do_pickup()

	# shadow scale by height
	_update_shadow()


func _update_floor_ray() -> void:
	if ray == null:
		return
	ray.enabled = true


func _update_shadow() -> void:
	if _shadow == null:
		return
	_shadow.visible = true
	var ground_y: float = global_position.y + 8.0
	if ray != null and ray.is_colliding():
		ground_y = ray.get_collision_point().y
	_shadow.global_position = Vector2(global_position.x, ground_y)
	_shadow.scale = Vector2(0.35, 0.18)
	_shadow.modulate = Color(0.0, 0.0, 0.0, 0.28)


func _do_pickup() -> void:
	if _picked:
		return
	_picked = true
	var inv := get_node_or_null("/root/InventoryManager")
	var ok_added: int = 0
	if inv != null and inv.has_method("add_item"):
		ok_added = int(inv.call("add_item", item_id, amount))
	if ok_added > 0 or item_id == "coin_pouch":
		var label: String = "+1 %s" % _get_item_name()
		if item_id == "coin_pouch":
			label = "+Túi Xu Moli"
		GameState.spawn_floating_text(get_parent(), global_position + Vector2(0, -18), label, _get_rarity_color(), _is_rare())
	# ting is played by InventoryManager.add_item
	queue_free()


func _get_item_name() -> String:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_method("get_item_name"):
		return str(inv.call("get_item_name", item_id))
	return item_id


func _get_rarity_color() -> Color:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_method("get_rarity_color"):
		return inv.call("get_rarity_color", item_id)
	return Color(1, 1, 1, 1)


func _is_rare() -> bool:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_method("get_item_def"):
		var d: Dictionary = inv.call("get_item_def", item_id)
		return str(d.get("rarity", "common")) != "common"
	return false
