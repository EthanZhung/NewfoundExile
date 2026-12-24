extends RefCounted
## Time budgets that mean the same on every computer (DEC-373). The budgets in ms were set for the
## reference computer. A fixed piece of GDScript work is timed on this computer right before and after
## each timed run, and the run is converted to what it would take on the reference computer. A slow or
## busy computer slows both alike, so only slower game code fails.

## The fixed work on the reference computer. Not measured there: derived from verify_combat_math, which
## logged 48 ms on it and takes about 9.7 times this work.
const REFERENCE_MS := 5.0
## Two timings still vary by some % against each other. 15 % is above that and still catches combat code
## that gets 25 % slower.
const TOLERANCE := 1.15
const LOOPS := 8000

## Times the fixed work once on this computer.
static func reference_work_ms() -> float:
	var start := Time.get_ticks_usec()
	var acc := 0.0
	for i in LOOPS:
		var d := {"a": float(i % 7), "b": 2.0, "c": 3, "name": "x"}
		var x: float = float(d.get("a", 0.0)) + 1.0
		d["b"] = clampf(x * 0.5, 0.0, 9.0)
		acc += maxf(float(d["b"]), 1.0) + float(int(d.get("c", 0)))
	return float(Time.get_ticks_usec() - start) / 1000.0

## Median time of `work` over `runs` runs, converted to ms on the reference computer. Runs of about
## 10 ms compare best, because they are as long as the fixed work.
static func measure(runs: int, work: Callable) -> float:
	var converted: Array[float] = []
	var before := reference_work_ms()
	for i in runs:
		var start := Time.get_ticks_usec()
		work.call()
		var took := float(Time.get_ticks_usec() - start) / 1000.0
		var after := reference_work_ms()
		converted.append(took / ((before + after) * 0.5) * REFERENCE_MS)
		before = after
	converted.sort()
	return converted[converted.size() / 2]

static func within(converted_ms: float, budget_ms: float) -> bool:
	return converted_ms <= budget_ms * TOLERANCE

static func describe(converted_ms: float, budget_ms: float) -> String:
	return "%.2f ms on the reference computer, budget %.0f ms + 15 %%" % [converted_ms, budget_ms]
