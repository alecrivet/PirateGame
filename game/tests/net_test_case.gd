class_name NetTestCase
extends TestCase
## Runs several copies of the networking code in one process, each on its own branch of the tree.

var port: int = 28000
var _branches: Array[Node] = []
var _count: int = 0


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
	_connect_branch(branch)
	net.name = "Net"
	branch.add_child(net)
	return branch


## Adds a whole game as a branch of its own.
func add_game_branch(game: Game) -> void:
	_connect_branch(game)


func _connect_branch(branch: Node) -> void:
	# The network connection must exist before the branch's nodes wake up and look for it.
	branch.name = "Branch%d" % _count
	_count += 1
	_branches.append(branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(), NodePath("%s/%s" % [get_path(), branch.name]))
	add_child(branch)
