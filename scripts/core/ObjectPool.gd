class_name ObjectPool
extends RefCounted
## Zero-allocation node recycling. Every obstacle / coin / item box uses a pool so a
## long run never triggers a garbage-collection spike (target: locked 60 FPS).
##
## Contract:
##  - acquire() returns a node that is visible, enabled and initialised via on_acquire().
##  - release() calls on_release() (state/tween/timer reset), hides and disables the node.
##  - release() is idempotent: a double release is ignored, a foreign node is rejected.
##  - live_count() == acquired but not released. free_count() == ready in the pool.

var _free: Array[Node] = []
var _live_count: int = 0
var _created_count: int = 0
var _acquire_count: int = 0
var _release_count: int = 0
var _factory: Callable
var _parent: Node
var _name: String
var _owner_id: int = 0


func _init(parent: Node, factory: Callable, pool_name: String = "pool") -> void:
	_parent = parent
	_factory = factory
	_name = pool_name
	_owner_id = get_instance_id()


func acquire() -> Node:
	var n: Node = null
	while not _free.is_empty():
		var candidate: Node = _free.pop_back()
		if is_instance_valid(candidate):
			n = candidate
			break
	if n == null:
		n = _factory.call()
		n.name = "%s_%d" % [_name, _created_count]
		_created_count += 1
		n.set_meta("pool_id", _owner_id)
		n.set_meta("pooled", false)
		_parent.add_child(n)
	elif n.get_parent() != _parent:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		_parent.add_child(n)
	n.visible = true
	n.process_mode = Node.PROCESS_MODE_INHERIT
	n.set_meta("pool_id", _owner_id)
	n.set_meta("pooled", false)
	_live_count += 1
	_acquire_count += 1
	if n.has_method("on_acquire"):
		n.on_acquire()
	return n


func release(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	if int(n.get_meta("pool_id", 0)) != _owner_id:
		return
	if bool(n.get_meta("pooled", false)):
		return                      # already released: ignore the double release
	n.set_meta("pooled", true)
	if n.has_method("on_release"):
		n.on_release()
	n.visible = false
	n.process_mode = Node.PROCESS_MODE_DISABLED
	_live_count = maxi(0, _live_count - 1)
	_release_count += 1
	if not _free.has(n):
		_free.append(n)


func live_count() -> int:
	return _live_count


func free_count() -> int:
	return _free.size()


func created_count() -> int:
	return _created_count


func acquire_count() -> int:
	return _acquire_count


func release_count() -> int:
	return _release_count


## Snapshot used by the headless test to assert acquire/release balance.
func stats() -> Dictionary:
	return {
		"live": _live_count,
		"free": _free.size(),
		"created": _created_count,
		"acquired": _acquire_count,
		"released": _release_count,
		"balanced": _live_count == 0 and _acquire_count == _release_count,
	}
