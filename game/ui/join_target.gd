class_name JoinTarget
extends RefCounted
## Where to join, read from what a player typed. Made by JoinForm.parse_target.

## "steam" fills in steam_id, "direct" fills in address and port, "invalid" fills in error.
var kind: StringName = &"invalid"
var steam_id: int = 0
var address: String = ""
var port: int = 0
## What to tell the player.
var error: String = ""
