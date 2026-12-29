class_name ScriptRunner
extends RefCounted

var _commands: Array
var _index := 0

func _init(commands: Array) -> void:
	_commands = commands

# The command being carried out, or {} after the last one.
func current() -> Dictionary:
	return {} if finished() else _commands[_index]

func done() -> void:
	_index += 1

func finished() -> bool:
	return _index >= _commands.size()
