extends RefCounted
## Binds script entity lifetimes to nodes in the scene tree.

var _runtime: RefCounted
var _entities: Dictionary = {}

func _init(runtime: RefCounted) -> void:
	_runtime = runtime

func register(node: Node) -> int:
	if not node.is_inside_tree():
		return 0
	var instance := node.get_instance_id()
	if _entities.has(instance):
		return _entities[instance]
	var entity_id: int = _runtime.call("create_entity")
	if entity_id:
		_entities[instance] = entity_id
		node.tree_exiting.connect(_remove.bind(instance), CONNECT_ONE_SHOT)
	return entity_id

func get_entity(node: Node) -> int:
	return _entities.get(node.get_instance_id(), 0)

func _remove(instance: int) -> void:
	_runtime.call("destroy_entity", _entities[instance])
	_entities.erase(instance)
