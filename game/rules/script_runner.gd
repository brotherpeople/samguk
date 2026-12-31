class_name ScriptRunner
extends RefCounted

var _commands: Array
var _index := 0
var _flags: Array

# A command with "if_flag" runs only while that flag is set, one with "unless_flag" only while not.
func _init(commands: Array, flags: Array = []) -> void:
	_commands = commands
	_flags = flags

# The command being carried out, or {} after the last one.
func current() -> Dictionary:
	return {} if finished() else _commands[_index]

func done() -> void:
	_index += 1

func finished() -> bool:
	while _index < _commands.size() and _skipped(_commands[_index]):
		_index += 1
	return _index >= _commands.size()

func _skipped(c: Dictionary) -> bool:
	return (c.has("if_flag") and c.if_flag not in _flags) or (c.has("unless_flag") and c.unless_flag in _flags)
