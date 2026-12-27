extends RefCounted

var failures: Array[String] = []

func eq(actual, expected, msg := "") -> void:
	if actual != expected:
		failures.append("expected %s, got %s %s" % [var_to_str(expected), var_to_str(actual), msg])

func ok(cond: bool, msg := "") -> void:
	if not cond:
		failures.append("condition is false " + msg)

func near(a: float, b: float, eps := 0.001, msg := "") -> void:
	if absf(a - b) > eps:
		failures.append("expected %f within %f of %f %s" % [a, eps, b, msg])
