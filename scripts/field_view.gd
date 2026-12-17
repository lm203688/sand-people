extends Control
## All in-game illustration is drawn procedurally here: dunes, fog, sandmen,
## hollow heat-vision, lamp cone, salt clouds and the player silhouette.

const Data = preload("res://scripts/sand_data.gd")

var field = null
var menu_mode := true
var anim_time := 0.0
var reduce_motion := false
var high_contrast := false
var joystick_active := false
var joystick_origin := Vector2.ZERO
var joystick_vec := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func field_rect() -> Rect2:
	var vs: Vector2 = get_viewport_rect().size
	var top := 88.0
	var bottom := vs.y - 74.0
	var left := 8.0
	var right := vs.x - 8.0
	var avail_w: float = max(100.0, right - left)
	var avail_h: float = max(140.0, bottom - top)
	var s: float = min(avail_w / float(Data.WORLD_W), avail_h / float(Data.WORLD_H))
	var w: float = float(Data.WORLD_W) * s
	var h: float = float(Data.WORLD_H) * s
	return Rect2(left + (avail_w - w) * 0.5, top + (avail_h - h) * 0.5, w, h)


func world_to_screen(p: Vector2) -> Vector2:
	var r := field_rect()
	var s := r.size.x / Data.WORLD_W
	return r.position + p * s


func _palette() -> Dictionary:
	if field != null and field.visor_on:
		return Data.HEAT_PALETTE
	return Data.PALETTE


func _draw() -> void:
	var vs: Vector2 = get_viewport_rect().size
	var t := 0.0 if reduce_motion else anim_time
	if menu_mode or field == null:
		_draw_menu(vs, t)
		return
	var pal := _palette()
	if high_contrast:
		pal = pal.duplicate()
		for k in ["sand", "sand_lo"]:
			pal[k] = Color(0.015, 0.012, 0.01, 1.0)
		pal["sand_hi"] = Color(0.55, 0.44, 0.28, 1.0)
		pal["player"] = Color(1, 1, 1, 1)
	# Full-screen storm backdrop.
	draw_rect(Rect2(0, 0, vs.x, vs.y), pal["bg"])
	for i in range(8):
		var yy := vs.y * float(i) / 8.0
		var col: Color = pal["bg2"]
		col.a = 0.28 * (1.0 - float(i) / 8.0)
		draw_rect(Rect2(0, yy, vs.x, vs.y / 8.0 + 1.0), col)
	# Storm moon behind the field.
	draw_circle(Vector2(vs.x * 0.76, 42.0), 34.0, Color(pal["fog"], 0.10))
	draw_circle(Vector2(vs.x * 0.76, 42.0), 20.0, Color(pal["fog"], 0.16))
	var rect := field_rect()
	var s := rect.size.x / Data.WORLD_W
	# Field ground.
	draw_rect(rect, pal["sand"])
	draw_rect(rect.grow(1.0), Color(pal["fog"], 0.35), false, 1.0)
	# Dune contours, deterministic per zone seed.
	var phase := float(field.layout_seed % 17)
	for i in range(4):
		var y0 := 78.0 + i * 88.0
		var pts := PackedVector2Array()
		for k in range(17):
			var wx := -8.0 + k * 21.0
			var wy := y0 + sin(wx * 0.021 + phase + i * 1.7) * 12.0 + sin(wx * 0.047 + i) * 4.0
			pts.append(world_to_screen(Vector2(wx, wy)))
		draw_polyline(pts, Color(pal["sand_hi"], 0.55 if i % 2 == 0 else 0.28), 2.0 * s, true)
	# Scattered ruins / salt-bleached pillars.
	var rng := RandomNumberGenerator.new()
	rng.seed = field.layout_seed * 7 + 13
	for i in range(7):
		var wp := Vector2(rng.randf_range(26.0, 294.0), rng.randf_range(66.0, 366.0))
		var pw := rng.randf_range(7.0, 13.0)
		var ph := rng.randf_range(20.0, 46.0)
		var sp := world_to_screen(wp)
		draw_set_transform(sp + Vector2(0, 2.0 * s), 0.0, Vector2.ONE)
		draw_rect(Rect2(-pw * s * 0.5, 0, pw * s, 4.0 * s), Color(0, 0, 0, 0.28))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var body := Rect2(sp.x - pw * s * 0.5, sp.y - ph * s, pw * s, ph * s)
		draw_rect(body, Color(pal["sand_lo"], 0.98))
		draw_line(Vector2(body.position.x, body.position.y), Vector2(body.position.x, body.end.y), Color(pal["sand_hi"], 0.7), 1.5 * s)
		draw_line(Vector2(body.position.x, body.position.y), Vector2(body.end.x, body.position.y), Color(pal["fog"], 0.35), 1.5 * s)
	# Beacon.
	var bp := world_to_screen(field.beacon)
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	draw_circle(bp, (13.0 + 9.0 * pulse) * s, Color(pal["beacon"], 0.10))
	draw_arc(bp, (15.0 + 10.0 * pulse) * s, 0.0, TAU, 28, Color(pal["beacon"], 0.65), 1.5, true)
	draw_colored_polygon(PackedVector2Array([bp + Vector2(0, -8.0 * s), bp + Vector2(7.0 * s, 0), bp + Vector2(0, 8.0 * s), bp + Vector2(-7.0 * s, 0)]), Color(pal["beacon"], 0.95))
	draw_circle(bp, 2.0 * s, pal["bg"])
	# Salt clouds.
	for c in field.clouds:
		var cp := world_to_screen(c["pos"])
		var cr: float = float(c["r"]) * s
		var life: float = 1.0 - float(c["t"]) / float(c["ttl"])
		var a: float = clampf(0.10 + 0.22 * life, 0.0, 0.36)
		draw_circle(cp, cr, Color(pal["salt"], a * 0.55))
		draw_arc(cp, cr, 0.0, TAU, 36, Color(pal["salt"], 0.45 + 0.3 * life), 1.4, true)
		draw_arc(cp, cr * 0.62, 0.0, TAU, 28, Color(pal["salt"], 0.25 * life), 1.0, true)
		for i in range(8):
			var ang := float(i) * 0.785 + float(field.layout_seed % 5)
			var rr := cr * (0.28 + 0.52 * fposmod(sin(ang * 3.7) * 0.5 + 0.5, 1.0))
			draw_circle(cp + Vector2(cos(ang), sin(ang)) * rr, 1.4 * s, Color(pal["salt"], 0.75 * life))
	# Pickups.
	for pk in field.pickups:
		if bool(pk["taken"]):
			continue
		var pp := world_to_screen(pk["pos"])
		var typ := str(pk["type"])
		if typ == "water":
			draw_rect(Rect2(pp.x - 4.0 * s, pp.y - 6.0 * s, 8.0 * s, 12.0 * s), Color(0.14, 0.32, 0.46, 1.0))
			draw_rect(Rect2(pp.x - 2.5 * s, pp.y - 8.0 * s, 5.0 * s, 2.5 * s), Color(pal["water"], 1.0))
			draw_rect(Rect2(pp.x - 3.0 * s, pp.y - 4.0 * s, 2.0 * s, 7.0 * s), Color(pal["water"], 0.9))
		elif typ == "battery":
			draw_rect(Rect2(pp.x - 4.5 * s, pp.y - 6.0 * s, 9.0 * s, 12.0 * s), Color(0.25, 0.20, 0.10, 1.0))
			draw_rect(Rect2(pp.x - 3.5 * s, pp.y - 4.5 * s, 7.0 * s, 8.0 * s), Color(pal["lamp"], 0.95))
			draw_rect(Rect2(pp.x - 2.0 * s, pp.y - 8.0 * s, 4.0 * s, 2.0 * s), Color(pal["lamp"], 0.95))
		else:
			draw_colored_polygon(PackedVector2Array([pp + Vector2(0, -8.0 * s), pp + Vector2(8.0 * s, 6.0 * s), pp + Vector2(-8.0 * s, 6.0 * s)]), Color(pal["salt"], 0.92))
			draw_line(pp + Vector2(-4.0 * s, 2.0 * s), pp + Vector2(4.0 * s, 2.0 * s), Color(0.45, 0.55, 0.62, 1.0), 1.0 * s)
	# Cores.
	for sm in field.samples:
		if bool(sm["taken"]):
			continue
		var sp := world_to_screen(sm["pos"])
		var bounce := 0.0 if reduce_motion else sin(t * 3.0 + sp.x * 0.05) * 2.0 * s
		var cp := sp + Vector2(0, bounce)
		draw_circle(cp, 17.0 * s, Color(pal["core"], 0.10))
		var pts := PackedVector2Array([cp + Vector2(0, -8.5 * s), cp + Vector2(7.0 * s, 0), cp + Vector2(0, 8.5 * s), cp + Vector2(-7.0 * s, 0)])
		draw_colored_polygon(pts, Color(pal["core"], 0.95))
		pts.append(pts[0])
		draw_polyline(pts, Color(1, 0.94, 0.82, 0.9), 1.2 * s, true)
		draw_circle(cp, 2.2 * s, Color(1, 0.96, 0.88, 1.0))
	# Lamp cone.
	var pp := world_to_screen(field.player)
	if field.lamp_on and not field.visor_on:
		var ang: float = field.facing.angle()
		var fan := PackedVector2Array([pp])
		for k in range(7):
			var a: float = ang - 0.40 + 0.80 * float(k) / 6.0
			var dist: float = 96.0 if k == 3 else 88.0
			fan.append(world_to_screen(field.player + Vector2.from_angle(a) * dist))
		draw_colored_polygon(fan, Color(pal["lamp"], 0.085))
		draw_line(pp, fan[1], Color(pal["lamp"], 0.24), 1.0, true)
		draw_line(pp, fan[7], Color(pal["lamp"], 0.24), 1.0, true)
		draw_circle(pp, 22.0 * s, Color(pal["lamp"], 0.08))
	elif field.lamp_on and field.visor_on:
		draw_arc(pp, 24.0 * s, 0.0, TAU, 28, Color(pal["lamp"], 0.45), 1.4, true)
	# Sandmen.
	for e in field.enemies:
		_draw_sandman(e, s, pal, t)
	# Player.
	_draw_player(pp, s, pal, t)
	# Noise rings.
	if field.noise > 4.0 and not field.visor_on:
		var nr: float = (10.0 + field.noise * 0.42) * s
		var na: float = clampf(0.16 + field.noise / 260.0, 0.0, 0.62)
		draw_arc(pp, nr, 0.0, TAU, 30, Color(pal["fog"], na), 1.2, true)
		var nr2: float = fposmod(nr + t * 18.0 * s, 56.0 * s) + 4.0
		draw_arc(pp, nr2, 0.0, TAU, 26, Color(pal["fog"], na * 0.45), 1.0, true)
	# Wind streaks.
	var wrng := RandomNumberGenerator.new()
	wrng.seed = field.layout_seed * 3 + 5
	var wind_speed := Data.night_wind(field.night)
	for i in range(18):
		var wy := wrng.randf_range(18.0, 402.0)
		var base_x := wrng.randf_range(0.0, 320.0)
		var ln := wrng.randf_range(14.0, 34.0)
		var wx := fposmod(base_x + t * (52.0 + wind_speed * 22.0 + i * 3.0), 340.0) - 20.0
		if wx < 0.0 or wx + ln > 320.0:
			continue
		var p1 := world_to_screen(Vector2(wx, wy))
		var p2 := world_to_screen(Vector2(wx + ln, wy - 2.0))
		draw_line(p1, p2, Color(pal["fog"], 0.12 + 0.03 * wind_speed), 1.0 * s, true)
	# Heat vision scanlines and frame.
	if field.visor_on:
		var y := rect.position.y
		while y < rect.end.y:
			draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(pal["fog"], 0.055), 1.0)
			y += 4.0
		draw_rect(rect.grow(1.0), Color(pal["fog"], 0.7), false, 1.5)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(rect.position.x + 6.0, rect.position.y + 14.0), "HEAT VISION · HOLLOW RETURNS", HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 12.0, 9, Color(pal["fog"], 0.85))
	# Vignette.
	var vg := Color(0, 0, 0, 0.32)
	for i in range(5):
		var a := 0.24 * (1.0 - float(i) / 5.0)
		var tcol := Color(0, 0, 0, a)
		draw_rect(Rect2(0, float(i) * 5.0, vs.x, 5.0), tcol)
		draw_rect(Rect2(0, vs.y - float(i + 1) * 5.0, vs.x, 5.0), tcol)
		draw_rect(Rect2(float(i) * 4.0, 0, 4.0, vs.y), tcol)
		draw_rect(Rect2(vs.x - float(i + 1) * 4.0, 0, 4.0, vs.y), tcol)
	# Virtual joystick.
	if joystick_active:
		draw_arc(joystick_origin, 34.0, 0.0, TAU, 30, Color(1, 0.93, 0.8, 0.45), 1.5, true)
		draw_circle(joystick_origin, 32.0, Color(1, 0.93, 0.8, 0.07))
		var knob := joystick_origin + joystick_vec * 34.0
		draw_circle(knob, 13.0, Color(1, 0.93, 0.8, 0.48))
		draw_arc(knob, 13.0, 0.0, TAU, 22, Color(1, 1, 1, 0.7), 1.5, true)


func _draw_sandman(e: Dictionary, s: float, pal: Dictionary, t: float) -> void:
	var p := world_to_screen(e["pos"])
	var hunting: bool = e["state"] == "hunt"
	var alerted: bool = bool(e["alerted"])
	var sway := 0.0 if reduce_motion else sin(t * 1.4 + float(e["phase"])) * 1.2 * s
	var h := 25.0 * s
	var w := 9.0 * s
	if field.visor_on:
		# Hollow silhouette: cyan hollow outline, void core, hearing ring.
		var ring_col: Color = pal["danger"] if hunting else pal["fog"]
		var ring_a := 0.42 if hunting else 0.16
		draw_arc(p, 13.0 * s, 0.0, TAU, 24, Color(ring_col, ring_a), 1.2, true)
		# hearing circle approximates what the sandman can hear.
		var prof := Data.sandman_profile(field.night)
		var hm := Data.SALT_HEAR_MULT if field.in_salt(field.player) else 1.0
		var hr: float = (Data.HEAR_BASE + field.noise * Data.HEAR_PER_NOISE) * hm * float(prof["hear_mult"])
		if field.in_salt(e["pos"]):
			hr *= 0.5
		if hr > 14.0:
			draw_arc(p, hr * s, 0.0, TAU, 44, Color(pal["fog"], 0.13), 1.0, true)
		if hunting:
			var lp := world_to_screen(e["last"])
			draw_line(p, lp, Color(pal["danger"], 0.45), 1.2, true)
		var body := PackedVector2Array([
			Vector2(p.x - w * 0.85, p.y + 2.0 * s),
			Vector2(p.x - w * 0.55, p.y - h * 0.62),
			Vector2(p.x - w * 0.40, p.y - h * 0.98),
			Vector2(p.x + w * 0.40, p.y - h * 0.98),
			Vector2(p.x + w * 0.55, p.y - h * 0.62),
			Vector2(p.x + w * 0.85, p.y + 2.0 * s),
		])
		body[2].x += sway
		body[0].y += 3.0 * s
		body[5].y += 3.0 * s
		draw_colored_polygon(body, Color(pal["bg"], 0.94))
		var closed := body.duplicate()
		closed.append(body[0])
		draw_polyline(closed, Color(pal["sandman"], 0.95), 2.0, true)
		# head
		draw_arc(Vector2(p.x + sway, p.y - h * 1.18), 5.2 * s, 0.0, TAU, 16, Color(pal["sandman"], 0.95), 2.0, true)
		# void in the chest
		draw_circle(Vector2(p.x + sway, p.y - h * 0.56), 3.6 * s, Color(0, 0, 0, 0.92))
		draw_arc(Vector2(p.x + sway, p.y - h * 0.56), 3.6 * s, 0.0, TAU, 16, Color(pal["fog"], 0.5), 1.0, true)
	else:
		# Normal view: dark silhouette, barely readable against the dunes.
		var body2 := PackedVector2Array([
			Vector2(p.x - w, p.y + 3.0 * s), Vector2(p.x - w * 0.55, p.y - h * 0.62),
			Vector2(p.x - w * 0.38, p.y - h), Vector2(p.x + w * 0.38, p.y - h),
			Vector2(p.x + w * 0.55, p.y - h * 0.62), Vector2(p.x + w, p.y + 3.0 * s),
		])
		draw_colored_polygon(body2, Color(pal["sandman"], 0.9))
		draw_circle(Vector2(p.x + sway, p.y - h * 1.16), 4.8 * s, Color(pal["sandman"], 0.95))
		if alerted:
			draw_circle(Vector2(p.x + sway - 1.7 * s, p.y - h * 1.18), 1.0 * s, Color(pal["lamp"], 0.8))
			draw_circle(Vector2(p.x + sway + 1.7 * s, p.y - h * 1.18), 1.0 * s, Color(pal["lamp"], 0.8))
		if hunting:
			var pr := (15.0 + (0.0 if reduce_motion else sin(t * 8.0) * 2.0)) * s
			draw_arc(p, pr, 0.0, TAU, 24, Color(pal["danger"], 0.8), 1.6, true)
	if hunting:
		var font := ThemeDB.fallback_font
		draw_string(font, p + Vector2(-4.0, -h * 1.55), "!", HORIZONTAL_ALIGNMENT_CENTER, 8.0, 16, Color(pal["danger"], 1.0))
	elif alerted:
		var font2 := ThemeDB.fallback_font
		draw_string(font2, p + Vector2(-4.0, -h * 1.55), "?", HORIZONTAL_ALIGNMENT_CENTER, 8.0, 14, Color(pal["lamp"], 0.95))


func _draw_player(p: Vector2, s: float, pal: Dictionary, t: float) -> void:
	draw_circle(p + Vector2(0, 3.0 * s), 7.5 * s, Color(0, 0, 0, 0.35))
	var ocol := Color(0.05, 0.035, 0.025, 1.0)
	var body := PackedVector2Array([
		Vector2(p.x - 5.5 * s, p.y + 3.0 * s),
		Vector2(p.x - 3.8 * s, p.y - 9.0 * s),
		Vector2(p.x - 2.2 * s, p.y - 14.5 * s),
		Vector2(p.x + 2.2 * s, p.y - 14.5 * s),
		Vector2(p.x + 3.8 * s, p.y - 9.0 * s),
		Vector2(p.x + 5.5 * s, p.y + 3.0 * s),
	])
	draw_colored_polygon(body, pal["player"])
	body.append(body[0])
	draw_polyline(body, ocol, 1.6, true)
	draw_circle(Vector2(p.x, p.y - 17.0 * s), 4.2 * s, pal["player"])
	draw_arc(Vector2(p.x, p.y - 17.0 * s), 4.2 * s, 0.0, TAU, 14, ocol, 1.4, true)
	# Scarf / visor line and direction tick.
	draw_line(Vector2(p.x - 3.2 * s, p.y - 17.0 * s), Vector2(p.x + 3.2 * s, p.y - 17.0 * s), ocol, 1.6 * s)
	var fp: Vector2 = p + field.facing.normalized() * 8.0 * s + Vector2(0, -4.0 * s)
	draw_circle(fp, 1.7 * s, Color(pal["lamp"], 0.95 if field.lamp_on else 0.55))
	if field.visor_on:
		draw_arc(p, 19.0 * s, 0.0, TAU, 24, Color(pal["fog"], 0.4), 1.2, true)
	# Lamp held at the hand.
	var hand: Vector2 = p + field.facing.normalized() * 6.0 * s + Vector2(4.0 * s, -6.0 * s)
	draw_rect(Rect2(hand.x - 2.0 * s, hand.y - 3.0 * s, 4.0 * s, 5.0 * s), Color(0.25, 0.2, 0.14, 1.0))
	if field.lamp_on:
		draw_circle(hand + Vector2(0, -3.0 * s), 2.4 * s, Color(pal["lamp"], 0.95))


func _draw_menu(vs: Vector2, t: float) -> void:
	var pal: Dictionary = Data.PALETTE
	draw_rect(Rect2(0, 0, vs.x, vs.y), pal["bg"])
	for i in range(10):
		var yy := vs.y * float(i) / 10.0
		var col: Color = pal["bg2"]
		col.a = 0.45 * (1.0 - float(i) / 10.0)
		draw_rect(Rect2(0, yy, vs.x, vs.y / 10.0 + 1.0), col)
	var m := Vector2(vs.x * 0.5, vs.y * 0.23)
	draw_circle(m, min(vs.x, vs.y) * 0.20, Color(pal["fog"], 0.055))
	draw_circle(m, min(vs.x, vs.y) * 0.13, Color(pal["fog"], 0.14))
	draw_circle(m, min(vs.x, vs.y) * 0.075, Color(pal["fog"], 0.55))
	# Layered dunes.
	var horizon := vs.y * 0.66
	for layer in range(3):
		var base := horizon + layer * 34.0
		var pts := PackedVector2Array()
		pts.append(Vector2(0, vs.y))
		for k in range(25):
			var x := vs.x * float(k) / 24.0
			var y := base - sin(x * 0.014 + layer * 1.9) * (18.0 - layer * 4.0) - sin(x * 0.031 + layer) * 6.0
			pts.append(Vector2(x, y))
		pts.append(Vector2(vs.x, vs.y))
		var col: Color = pal["sand_lo"] if layer == 0 else (pal["sand"] if layer == 1 else (pal["sand_hi"] as Color).darkened(0.35))
		draw_colored_polygon(pts, col)
	# Two distant hollow figures on the horizon.
	var fh := 74.0
	var fw := 24.0
	for i in range(2):
		var base := Vector2(vs.x * (0.30 + 0.40 * i), horizon + 8.0 + i * 6.0)
		var body := PackedVector2Array([
			base + Vector2(-fw, 0), base + Vector2(-fw * 0.52, -fh * 0.62),
			base + Vector2(-fw * 0.34, -fh), base + Vector2(fw * 0.34, -fh),
			base + Vector2(fw * 0.52, -fh * 0.62), base + Vector2(fw, 0),
		])
		draw_colored_polygon(body, Color(0.025, 0.018, 0.014, 0.96))
		draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[4], body[5], body[0]]), Color(pal["fog"], 0.22), 1.4, true)
		draw_circle(base + Vector2(0, -fh * 1.16), 10.0, Color(0.025, 0.018, 0.014, 0.96))
		draw_arc(base + Vector2(0, -fh * 1.16), 10.0, 0.0, TAU, 18, Color(pal["fog"], 0.22), 1.2, true)
		draw_circle(base + Vector2(0, -fh * 0.56), 5.0, Color(0, 0, 0, 0.9))
	# Wind streaks and drifting sand.
	var rng := RandomNumberGenerator.new()
	rng.seed = 771
	for i in range(34):
		var wy := rng.randf_range(vs.y * 0.30, vs.y * 0.96)
		var base_x := rng.randf_range(0.0, vs.x)
		var ln := rng.randf_range(18.0, 56.0)
		var wx := fposmod(base_x + t * (30.0 + i * 2.4), vs.x + ln) - ln
		draw_line(Vector2(wx, wy), Vector2(wx + ln, wy - 3.0), Color(pal["fog"], 0.13), 1.4, true)
	# Fine foreground sand line.
	draw_line(Vector2(0, vs.y - 1.0), Vector2(vs.x, vs.y - 1.0), Color(pal["fog"], 0.15), 2.0)


func visors_on_or_false() -> bool:
	return false