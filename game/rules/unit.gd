class_name Unit
extends RefCounted

var id: String
var name: String
var side: int  # 0 Baekje (player), 1 Goguryeo
var nation: String
var cls: String
var might: int
var lead: int
var level: int
var troops: int
var max_troops: int
var morale: int
var cell: Vector2i
var facing := 1  # 1 right, -1 left
var acted := false
var is_leader := false
var is_flag := false
var hit_and_run := false
var buff_turn := -1
var hidden := false  # waiting in ambush
var appear_turn := -1  # turn whose enemy phase reveals a hidden unit
var officer := ""  # GameState's officer id; "" for the nameless and for enemies
var equip := ""  # equipment id
var exp := 0

func alive() -> bool:
	return troops > 0
