class_name NetTestCase
extends TestCase
## Runs several copies of the networking code in one process, each on its own branch of the tree.

var port: int = 28000
var _branches: Array[Node] = []


func before_each() -> void:
	port += 1


func after_each() -> void:
	for branch: Node in _branches:
		branch.get_node("Net").leave()
		get_tree().set_multiplayer(null, branch.get_path())
		branch.queue_free()
	_branches.clear()
	await get_tree().process_frame


## Adds a branch holding a node called Net, which must be a Session.
func add_branch(net: Session) -> Node:
	var branch: Node = Node.new()
	add_child(branch)
	_branches.append(branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	net.name = "Net"
	branch.add_child(net)
	return branch
