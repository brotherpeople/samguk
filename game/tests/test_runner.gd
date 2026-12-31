extends "res://tests/t.gd"
# The runner itself. The two tests run in the order written.

const LEFT := "LeftBehind"

func test_a_leaves_a_node_behind():
	var node := Node.new()
	node.name = LEFT
	Engine.get_main_loop().root.add_child(node)
	ok(Engine.get_main_loop().root.has_node(LEFT))

func test_b_starts_without_it():
	var root: Window = Engine.get_main_loop().root
	ok(not root.has_node(LEFT), "the last test's node is still under the root")
	ok(root.has_node("Game") and root.has_node("Cursors"), "autoloads stay")
