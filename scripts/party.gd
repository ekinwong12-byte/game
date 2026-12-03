class_name Party
extends RefCounted
## A group of 1-4 guests who arrive, queue, share a table and leave together.

var members: Array = []
var table: Dictionary = {}
var vip := false
var tag := ""             # "critic" for the food critic event
var state := "arriving"   # arriving, queue, seated, leaving
var paid := 0
var order_claimed := false   # a waiter is on the way to take the order
var paying := false          # eaten, waiting for the bill


func leader() -> Node3D:
	return members[0] if not members.is_empty() else null


func size() -> int:
	return members.size()


func all_done() -> bool:
	for m in members:
		if is_instance_valid(m) and m.state != "done":
			return false
	return true
