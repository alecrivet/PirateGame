class_name BoardingProbe
extends RefCounted
## What is under a player's feet. Gaps are in meters; zero or less means the feet reached that surface.

var deck_gap: float = INF
var land_gap: float = INF
var water_gap: float = INF
var rising: bool = false
## How far outside the ship's outline the player is.
var outside_distance: float = 0.0
var took_ladder: bool = false
