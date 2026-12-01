class_name WaveTimeline
extends Resource
## What spawns when. Times are seconds into the run.

## Sorted by t. The last phase with t <= now is active.
## {"t": 0.0, "rate": 1.0, "weights": {"shade": 1.0}}  rate multiplies GameData.spawn_rate(t)
@export var phases: Array = []
## One-shot events, sorted by t.
## {"t": 60.0, "type": "ring" | "swarm" | "elite" | "boss", "kind": "shade", "count": 24}
@export var events: Array = []


func phase_at(t: float) -> Dictionary:
	var cur: Dictionary = phases[0]
	for p in phases:
		if float(p["t"]) <= t:
			cur = p
	return cur


## Pick an enemy id from the active phase's weights. `roll` is in [0, 1).
static func pick_kind(weights: Dictionary, roll: float) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var x := roll * total
	for k in weights:
		x -= float(weights[k])
		if x < 0.0:
			return k
	return weights.keys()[-1]
