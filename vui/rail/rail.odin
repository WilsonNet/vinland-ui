// Railway HUD kit: enamel panels, cab gauges, controller ladders, a line strip, station boards and
// a stopping-distance tape for train games and simulators. Everything is ordinary vui elements and
// canvas primitives, so it runs on every vinland-ui backend and embeds through vui/sdlgpu, vui/gl
// or vui/raylib.
//
//     rail.register(&ctx)                                  // once, after ui.init
//     if rail.panel("flex gap-4 p-4") {
//         rail.gauge("size-48", {value = kmh, max = 60, limit = 45, unit = "km/h"})
//         rail.controller("h-48 w-28", {power = 3, power_max = 5, brake_max = 8})
//     }
//
// Tokens (override them with ui.theme_set_color to match another railway): rail-enamel,
// rail-enamel-deep, rail-cream, rail-brass, rail-ink, rail-go, rail-caution, rail-stop, rail-board.
package vui_rail

import "core:fmt"
import "core:math"
import ui ".."

PANEL :: "rounded-xl bg-linear-to-b from-rail-enamel to-rail-enamel-deep ring-1 ring-rail-cream/70 ring-inset shadow-xl shadow-black/40"

register :: proc(ctx: ^ui.Context) {
	t := &ctx.theme
	both :: proc(t: ^ui.Theme, name: string, hex: u32) {
		if name not_in t.colors do ui.theme_set_color(t, name, ui.rgb(hex), ui.rgb(hex))
	}
	both(t, "rail-enamel", 0x1d5a41)
	both(t, "rail-enamel-deep", 0x103527)
	both(t, "rail-cream", 0xf3e4b8)
	both(t, "rail-brass", 0xd9b25a)
	both(t, "rail-ink", 0x14201a)
	both(t, "rail-go", 0x6fdc8c)
	both(t, "rail-caution", 0xffc53d)
	both(t, "rail-stop", 0xff5a45)
	both(t, "rail-board", 0xfaf8f0)
	ui.theme_changed()
}

color :: proc(name: string) -> ui.Color {
	c := ui.theme().colors[name]
	return ui.is_dark() ? c.dark : c.light
}
fade :: proc(c: ui.Color, a: f32) -> ui.Color { r := c; r.a *= a; return r }

// Enamel plate container; use with `if` like ui.div.
@(deferred_out = panel_end)
panel :: proc(class: string = "", loc := #caller_location) -> bool {
	ui.open(ui.cx(PANEL, class), {}, loc)
	return true
}
@(private)
panel_end :: proc(open: bool) { if open do ui.close() }

// ---------------------------------------------------------------- round gauge
Gauge :: struct {
	value, max:  f32,
	limit:       f32, // red mark and sector start; 0 = none
	next:        f32, // upcoming limit, shown as a hollow mark; 0 = none
	major:       f32, // labelled step, 0 = max / 6
	minor:       int, // ticks per labelled step, 0 = 5
	unit, label: string,
	digital:     bool, // large figure in the middle
	alarm:       bool,
}
SWEEP0 :: 0.75 * math.PI
SWEEP :: 1.5 * math.PI

gauge :: proc(class: string, g: Gauge, loc := #caller_location) {
	d := new(Gauge, context.temp_allocator)
	d^ = g
	ui.canvas(class, draw_gauge, d, {}, loc)
}
@(private)
draw_gauge :: proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
	g := (^Gauge)(data)
	R := min(r.w, r.h) / 2
	c := [2]f32{r.x + r.w / 2, r.y + r.h / 2}
	brass, cream, ink, stop := color("rail-brass"), color("rail-cream"), color("rail-ink"), color("rail-stop")
	ui.draw_circle(ctx, c + {0, R * .03}, R, fade(ink, .5))
	ui.draw_circle(ctx, c, R * .985, brass)
	ui.draw_arc(ctx, c, R * .955, math.PI * .9, math.PI * 1.0, {1, 1, .92, .55}, R * .035)
	ui.draw_circle(ctx, c, R * .915, ink)
	ui.draw_circle(ctx, c, R * .895, {.965, .945, .87, 1})
	at :: proc(v, m: f32) -> f32 { return f32(SWEEP0) + f32(SWEEP) * clamp(v / m, 0, 1) }
	dir :: proc(a: f32) -> [2]f32 { return {math.cos(a), math.sin(a)} }
	if g.limit > 0 && g.limit < g.max { a := at(g.limit, g.max); ui.draw_arc(ctx, c, R * .84, a, f32(SWEEP0 + SWEEP) - a, fade(stop, .85), R * .07) }
	major := g.major > 0 ? g.major : g.max / 6
	minor := g.minor > 0 ? g.minor : 5
	steps := int(math.round(g.max / major)) * minor
	for i in 0 ..= steps {
		v := g.max * f32(i) / f32(steps)
		q := dir(at(v, g.max))
		big := i % minor == 0
		ui.draw_line(ctx, c + q * R * (big ? .70 : .77), c + q * R * .845, ink, big ? R * .028 : R * .013)
		if big && R > 34 do ui.draw_text(ctx, c + q * R * .565 + {0, R * .055}, fmt.tprintf("%d", int(math.round(v))), R * .155, ink, "", 700)
	}
	if g.next > 0 { q := dir(at(g.next, g.max)); n := [2]f32{-q.y, q.x}; ui.draw_triangle(ctx, c + q * R * .80, c + q * R * .90 + n * R * .06, c + q * R * .90 - n * R * .06, color("rail-caution")) }
	if g.digital {
		ui.draw_text(ctx, c + {0, R * .47}, fmt.tprintf("%d", int(math.round(g.value))), R * .34, g.alarm ? {.78, .10, .06, 1} : ink, "", 800)
		ui.draw_text(ctx, c + {0, R * .64}, g.unit, R * .125, fade(ink, .75), "", 600)
	} else do ui.draw_text(ctx, c + {0, R * .52}, g.unit, R * .16, fade(ink, .8), "", 600)
	if g.label != "" do ui.draw_text(ctx, c + {0, -R * .26}, g.label, R * .13, fade(ink, .7), "", 700)
	q := dir(at(g.value, g.max))
	n := [2]f32{-q.y, q.x}
	ui.draw_line(ctx, c - q * R * .16 + {0, R * .03}, c + q * R * .72 + {0, R * .03}, fade(ink, .25), R * .05)
	ui.draw_quad(ctx, {c - q * R * .18 + n * R * .035, c - q * R * .18 - n * R * .035, c + q * R * .76 - n * R * .010, c + q * R * .76 + n * R * .010}, {.72, .12, .07, 1})
	ui.draw_circle(ctx, c, R * .085, ink)
	ui.draw_circle(ctx, c, R * .05, brass)
	ui.draw_arc(ctx, c, R * .80, math.PI * 1.15, math.PI * .35, {1, 1, 1, .20}, R * .10) // glass highlight
	if g.alarm do ui.draw_arc(ctx, c, R * .95, 0, math.TAU, stop, R * .06)
}

// ---------------------------------------------------------------- power / brake ladder
Controller :: struct {
	power, power_max: int,
	brake, brake_max: int, // brake == brake_max is the emergency position
	power_label, brake_label, emergency: string, // defaults P / B / EB
}
controller :: proc(class: string, n: Controller, loc := #caller_location) {
	d := new(Controller, context.temp_allocator)
	d^ = n
	ui.canvas(class, draw_controller, d, {}, loc)
}
@(private)
draw_controller :: proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
	n := (^Controller)(data)
	cream, go, amber, stop, ink := color("rail-cream"), color("rail-go"), color("rail-caution"), color("rail-stop"), color("rail-ink")
	rows := n.power_max + n.brake_max + 1
	h := r.h / f32(rows)
	for i in 0 ..< rows { // power at the top, neutral, brake below, emergency at the bottom
		p := n.power_max - i
		y := r.y + f32(i) * h
		on, cur := false, false
		c := cream
		lab: string
		if p > 0 { on = n.power >= p; cur = n.power == p; c = go; lab = fmt.tprintf("%s%d", n.power_label == "" ? "P" : n.power_label, p) } else if p == 0 { on = n.power == 0 && n.brake == 0; cur = on; lab = "N" } else { b := -p; on = n.brake >= b; cur = n.brake == b; c = b == n.brake_max ? stop : amber; lab = b == n.brake_max ? (n.emergency == "" ? "EB" : n.emergency) : fmt.tprintf("%s%d", n.brake_label == "" ? "B" : n.brake_label, b) }
		w := r.w * (p == 0 ? .62 : .50 + .12 * f32(abs(p)) / f32(max(n.power_max, n.brake_max)))
		x := r.x + r.w - w
		ui.draw_rect(ctx, {x, y + h * .14, w, h * .72}, on ? c : fade(ink, .55), h * .2)
		if on do ui.draw_rect(ctx, {x + 2, y + h * .20, w - 4, h * .2}, {1, 1, 1, .28}, h * .1)
		if cur { ui.draw_glow(ctx, {x + w * .5, y + h * .5}, w * .8, fade(c, .30)); ui.draw_triangle(ctx, {x - h * .18, y + h * .5}, {x - h * .62, y + h * .18}, {x - h * .62, y + h * .82}, cream) }
		ui.draw_text(ctx, {x + w / 2, y + h * .5 + min(h * .22, 5)}, lab, min(h * .62, 14), on ? ink : fade(cream, .65), "", 700)
	}
}

// ---------------------------------------------------------------- line strip
Stop :: struct { name: string, km: f32, passing: bool }
Marker :: struct { km: f32, dir: f32 }
Line_Strip :: struct { stops: []Stop, km, dir: f32, next: int, trains: []Marker, length: f32 }
line_strip :: proc(class: string, l: Line_Strip, loc := #caller_location) {
	d := new(Line_Strip, context.temp_allocator)
	d^ = l
	ui.canvas(class, draw_line_strip, d, {}, loc)
}
@(private)
draw_line_strip :: proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
	l := (^Line_Strip)(data)
	cream, brass, ink, go := color("rail-cream"), color("rail-brass"), color("rail-ink"), color("rail-go")
	y := r.y + r.h * .60
	x0, w := r.x + 16, r.w - 32
	X :: proc(x0, w, km, len: f32) -> f32 { return x0 + w * clamp(km / len, 0, 1) }
	here := X(x0, w, l.km, l.length)
	ui.draw_line(ctx, {x0, y}, {x0 + w, y}, fade(ink, .7), 9)
	ui.draw_line(ctx, {x0, y}, {x0 + w, y}, fade(cream, .85), 5)
	if l.dir > 0 do ui.draw_line(ctx, {x0, y}, {here, y}, brass, 5); else do ui.draw_line(ctx, {here, y}, {x0 + w, y}, brass, 5)
	for s, i in l.stops {
		x := X(x0, w, s.km, l.length)
		if s.passing do ui.draw_line(ctx, {x - 7, y - 5}, {x + 7, y - 5}, fade(cream, .85), 2.5)
		cur := i == l.next
		ui.draw_circle(ctx, {x, y}, cur ? 8 : 5.5, ink)
		ui.draw_circle(ctx, {x, y}, cur ? 6.5 : 4, cur ? color("rail-caution") : color("rail-board"))
		size: f32 = cur ? 14 : 11
		up := i % 2 == 0
		ui.draw_text(ctx, {x, up ? y - 14 : y + 24}, s.name, size, cur ? color("rail-caution") : fade(cream, .9), "", cur ? 800 : 600)
	}
	for t in l.trains { // other trains
		x := X(x0, w, t.km, l.length)
		s := t.dir * 4.5
		ui.draw_triangle(ctx, {x + s, y}, {x - s, y - 4.5}, {x - s, y + 4.5}, fade(ink, .9))
	}
	ui.draw_glow(ctx, {here, y}, 18, fade(go, .5))
	ui.draw_rect(ctx, {here - 11, y - 6.5, 22, 13}, ink, 4)
	ui.draw_rect(ctx, {here - 9.5, y - 5, 19, 10}, go, 3)
	s := l.dir * 5
	ui.draw_triangle(ctx, {here + s, y}, {here - s * .6, y - 3.5}, {here - s * .6, y + 3.5}, ink)
}

// ---------------------------------------------------------------- stopping tape
// Shows the last `span` metres to the stop marker; `distance` < 0 is an overrun.
Stop_Tape :: struct { distance, span, tolerance: f32, brake_distance: f32 }
stop_tape :: proc(class: string, s: Stop_Tape, loc := #caller_location) {
	d := new(Stop_Tape, context.temp_allocator)
	d^ = s
	ui.canvas(class, draw_stop_tape, d, {}, loc)
}
@(private)
draw_stop_tape :: proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
	s := (^Stop_Tape)(data)
	cream, ink := color("rail-cream"), color("rail-ink")
	k := s.span > 0 ? s.span : 60
	ok := abs(s.distance) <= s.tolerance
	c := ok ? color("rail-go") : s.distance < 0 ? color("rail-stop") : color("rail-caution")
	ty := r.y + 12
	hh := r.h - 34
	Y :: proc(ty, hh, d, k: f32) -> f32 { u := clamp(d / k, -.12, 1); return ty + hh * (.12 + .88 * math.sqrt(max(u, 0))) + (u < 0 ? u * hh : 0) }
	cx := r.x + r.w * .62
	ui.draw_rect(ctx, {cx - 9, ty, 18, hh}, fade(ink, .6), 9)
	for m in ([]f32{0, 1, 5, 10, 25, 50, 100}) { if m > k do break; y := Y(ty, hh, m, k); ui.draw_line(ctx, {cx - 9, y}, {cx + 9, y}, fade(cream, m == 0 ? 1 : .55), m == 0 ? 3 : 1.5); ui.draw_text(ctx, {cx - 26, y + 4}, fmt.tprintf("%d", int(m)), 11, fade(cream, .8), "", 600) }
	if s.brake_distance > 0 { y := Y(ty, hh, clamp(s.distance - s.brake_distance, 0, k), k); ui.draw_line(ctx, {cx - 13, y}, {cx + 13, y}, color("rail-go"), 2.5) }
	y := Y(ty, hh, clamp(s.distance, -k * .12, k), k)
	ui.draw_glow(ctx, {cx, y}, 20, fade(c, .5))
	ui.draw_triangle(ctx, {cx + 5, y}, {cx + 20, y - 8}, {cx + 20, y + 8}, c)
	ui.draw_circle(ctx, {cx, y}, 5, c)
	ui.draw_text(ctx, {r.x + r.w / 2, r.y + r.h - 5}, fmt.tprintf("%.1f m", s.distance), 15, c, "", 800)
}

// ---------------------------------------------------------------- signal lamp group
Aspect :: enum { Stop, Caution, Clear }
signal :: proc(class: string, a: Aspect, loc := #caller_location) {
	d := new(Aspect, context.temp_allocator)
	d^ = a
	ui.canvas(class, proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
		a := (^Aspect)(data)^
		ink := color("rail-ink")
		ui.draw_rect(ctx, r, ink, r.w / 2)
		cs := [3]ui.Color{color("rail-go"), color("rail-caution"), color("rail-stop")}
		for c, i in cs {
			on := (i == 0 && a == .Clear) || (i == 1 && a == .Caution) || (i == 2 && a == .Stop)
			p := [2]f32{r.x + r.w / 2, r.y + r.h * (f32(i) * 2 + 1) / 6}
			if on do ui.draw_glow(ctx, p, r.w * 1.1, fade(c, .6))
			ui.draw_circle(ctx, p, r.w * .33, on ? c : fade(c, .16))
		}
	}, d, {}, loc)
}

// ---------------------------------------------------------------- station board
Board :: struct { code, name, kana, roman, prev, next: string }
station_board :: proc(b: Board, class: string = "") {
	if ui.div(ui.cx("flex flex-col overflow-hidden rounded-md bg-rail-board shadow-lg ring-1 ring-black/20", class)) {
		if ui.div("flex items-center gap-3 px-3 pt-2 pb-1") {
			if ui.div("flex size-10 flex-col items-center justify-center rounded-full border-3 border-rail-enamel") { ui.text(b.code, "text-xs font-extrabold text-rail-enamel") }
			if ui.div("flex flex-col") {
				ui.text(b.name, "text-2xl/7 font-bold text-rail-ink")
				ui.text(b.kana, "text-[11px]/4 text-rail-ink/70")
			}
		}
		if ui.div("flex justify-center bg-rail-enamel px-3 py-0.5") { ui.text(b.roman, "text-xs font-semibold text-rail-board") }
		if ui.div("flex justify-between gap-6 px-3 py-1") { ui.text(b.prev, "text-[11px] font-semibold text-rail-ink/80"); ui.text(b.next, "text-[11px] font-semibold text-rail-ink/80") }
	}
}

// Split-flap characters for clocks and departure boards.
flaps :: proc(str: string, class: string = "text-xl") {
	if ui.div("flex gap-0.5") {
		for r, i in str {
			ui.key(i)
			if r == ':' || r == ' ' { if ui.div("flex w-2 items-center justify-center") { ui.text(r == ':' ? ":" : " ", ui.cx("font-bold text-rail-cream", class)) }; continue }
			if ui.div("relative flex min-w-[1.15em] items-center justify-center rounded-sm bg-linear-to-b from-neutral-800 from-49% via-neutral-950 via-50% to-neutral-900 px-1 ring-1 ring-black/60") {
				ui.text(fmt.tprintf("%r", r), ui.cx("font-bold text-rail-board", class))
				ui.el("pointer-events-none absolute inset-x-0 top-1/2 h-px bg-black/70")
			}
		}
	}
}

// Labelled push button in the panel's style; `on` lights its lamp.
push :: proc(label: string, on := false, class: string = "", loc := #caller_location) -> bool {
	return ui.button(label, ui.cx("rounded-md px-3 py-1.5 text-sm font-semibold ring-1 ring-inset transition-colors focus-visible:outline-2 focus-visible:outline-rail-caution", on ? "bg-rail-brass text-rail-ink ring-rail-cream" : "bg-rail-ink/60 text-rail-cream ring-rail-cream/30 hover:bg-rail-ink/90", class), {}, loc)
}
