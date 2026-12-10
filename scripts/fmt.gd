class_name Fmt
extends RefCounted

const SUFFIXES: Array[String] = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]


static func num(v: float) -> String:
	if is_nan(v) or is_inf(v):
		return "∞"
	if v < 0.0:
		return "-" + num(-v)
	if v < 1000.0:
		if v < 10.0 and not is_equal_approx(v, floorf(v)):
			return "%.1f" % v
		return str(int(floorf(v)))
	var tier := int(floorf(log(v) / log(1000.0) + 1e-9))
	if tier >= SUFFIXES.size():
		var e := int(floorf(log(v) / log(10.0) + 1e-9))
		return "%.2fe%d" % [v / pow(10.0, e), e]
	var scaled := v / pow(1000.0, tier)
	if scaled >= 100.0:
		return "%.1f%s" % [scaled, SUFFIXES[tier]]
	return "%.2f%s" % [scaled, SUFFIXES[tier]]


static func duration(sec: float) -> String:
	var s := int(sec)
	var h := s / 3600
	var m := (s % 3600) / 60
	if h > 0:
		return "%dh %02dm" % [h, m]
	return "%dm %02ds" % [m, s % 60]
