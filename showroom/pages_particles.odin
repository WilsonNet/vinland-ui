package showroom

import "core:math"
import ui "../vui"

// A pool, its emitter and the time of its last step. Lives in the showroom state.
Particle_Demo :: struct {
	pool:    ui.Particles,
	emitter: ui.Particle_Emitter,
	last:    f64,
}

page_particles :: proc() {
	para("Sparks, embers, rain, snow and confetti for canvases. A pool of particles has a fixed size and never allocates after it is made. Your app owns the pool, steps it once per frame and draws it inside a `ui.canvas`; every particle is one GPU instance.")
	h2("The parts")
	ref_table({
		{"ui.particles_make(capacity, seed)", "a pool; free it with ui.particles_destroy"},
		{"ui.Particle_Emitter", "how new particles look and move: area, angle, speed, life, size, colors, shape"},
		{"ui.particles_flow(&pool, &emitter, rate, dt)", "a steady stream of rate particles per second at any frame rate"},
		{"ui.particles_burst(&pool, emitter, n)", "n particles at once; returns how many fitted"},
		{"ui.particles_update(&pool, dt, forces)", "moves them: gravity, wind, drag, turbulence"},
		{"ui.particles_draw(ctx, &pool, opacity)", "draws them; follows the clip and opacity of the canvas"},
		{"ui.particles_reset(&pool, seed)", "empties the pool and restarts the random sequence"},
	})
	para("Shapes are `.Dot`, `.Glow` (soft disc), `.Streak` (a line along the velocity) and `.Square` (turns with `spin`). Ranges such as `speed` and `life` are `{least, most}`, picked per particle. A zero `color_end` fades out, a zero `size_end` shrinks away.")

	h2("Embers")
	para("A stream of glows rises against gravity. Turbulence makes the paths curl, so they never look like straight lines.")
	if example("p-0", false) {
		ui.canvas("h-56 w-full bg-gray-950", embers_canvas, &s.demo.embers)
	}

	h2("Rain")
	para("Streaks are drawn along the velocity. With `drag`, particles take on the speed of the `wind`.")
	if example("p-0", false) {
		ui.canvas("h-56 w-full bg-slate-900", rain_canvas, &s.demo.rain)
	}

	h2("Burst")
	para("Fire a burst from an event. The canvas asks for another frame only while particles are alive, so the app goes back to sleep.")
	if example("p-0", false) {
		if ui.div("relative flex h-56 w-full items-center justify-center") {
			ui.canvas("pointer-events-none absolute inset-0", confetti_canvas, &s.demo.confetti)
			if ui.button("Celebrate", "relative rounded-full bg-violet-600 px-5 py-2 text-sm font-semibold text-white hover:bg-violet-500") {
				confetti_burst(&s.demo.confetti)
			}
		}
	}

	h2("Soft light")
	para("The canvas also has two soft primitives, useful with or without particles.")
	ref_table({
		{"ui.draw_glow(ctx, center, radius, color)", "disc that is full in the middle and gone at radius"},
		{"ui.draw_soft_rect(ctx, rect, color, radius, blur)", "rounded rectangle whose edge fades over blur pixels"},
	})
	if example("p-0", false) {
		ui.canvas("h-40 w-full bg-gray-950", glow_canvas)
	}
	note("The same seed and the same steps give the same picture. In a test, step the pool with a fixed `dt` and compare screenshots.")
}

// Seconds since this demo was last stepped
@(private = "file")
demo_step :: proc(ctx: ^ui.Context, d: ^Particle_Demo, capacity: int) -> f32 {
	if d.pool.items == nil {
		d.pool = ui.particles_make(capacity)
		d.last = ctx.time
	}
	dt := f32(ctx.time - d.last)
	d.last = ctx.time
	return clamp(dt, 0, 0.1)
}

embers_canvas :: proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
	d := (^Particle_Demo)(data)
	dt := demo_step(ctx, d, 256)
	d.emitter = {
		area = {r.x, r.y + r.h, r.w, 4},
		angle = -math.PI / 2, spread = 0.8,
		speed = {20, 60}, life = {2, 5}, size = {3, 9}, size_end = 0.3,
		color = ui.oklch(0.78, 0.16, 65), color_end = ui.with_alpha(ui.oklch(0.5, 0.2, 30), 0),
		fade_in = 0.1, shape = .Glow, carry = d.emitter.carry,
	}
	ui.particles_flow(&d.pool, &d.emitter, 45, dt)
	ui.particles_update(&d.pool, dt, {gravity = {0, -12}, drag = 0.3, turbulence = 40})
	ui.particles_draw(ctx, &d.pool)
	ctx.animating = true
}

rain_canvas :: proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
	d := (^Particle_Demo)(data)
	dt := demo_step(ctx, d, 256)
	d.emitter = {
		area = {r.x, r.y - 20, r.w * 1.2, 10},
		angle = math.PI / 2, speed = {260, 380}, life = {0.6, 1}, size = {1, 1.5}, size_end = 1,
		color = ui.with_alpha(ui.oklch(0.8, 0.05, 250), 0.5), shape = .Streak, stretch = 0.03,
		carry = d.emitter.carry,
	}
	ui.particles_flow(&d.pool, &d.emitter, 160, dt)
	ui.particles_update(&d.pool, dt, {wind = {-90, 340}, drag = 1.5})
	ui.particles_draw(ctx, &d.pool)
	ctx.animating = true
}

confetti_burst :: proc(d: ^Particle_Demo) {
	if d.pool.items == nil {
		return
	}
	for hue in ([4]f32{25, 95, 200, 300}) {
		ui.particles_burst(&d.pool, {
			area = d.emitter.area, angle = -math.PI / 2, spread = 2.2,
			speed = {120, 380}, life = {0.9, 1.8}, size = {2.5, 5}, size_end = 0.6,
			color = ui.oklch(0.72, 0.18, hue), color_end = ui.oklch(0.72, 0.18, hue),
			shape = .Square, spin = {-9, 9},
		}, 24)
	}
}

confetti_canvas :: proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
	d := (^Particle_Demo)(data)
	dt := demo_step(ctx, d, 256)
	d.emitter.area = {r.x + r.w * 0.5 - 40, r.y + r.h * 0.5 - 8, 80, 16} // behind the button
	ui.particles_update(&d.pool, dt, {gravity = {0, 420}, drag = 1.2})
	ui.particles_draw(ctx, &d.pool)
	if d.pool.count > 0 {
		ctx.animating = true
	}
}

glow_canvas :: proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
	mid := r.y + r.h * 0.5
	ui.draw_soft_rect(ctx, {r.x + r.w * 0.55, mid - 26, r.w * 0.32, 52}, ui.oklch(0.55, 0.18, 285), 26, 40)
	for i in 0 ..< 4 {
		f := f32(i)
		ui.draw_glow(ctx, {r.x + r.w * (0.10 + 0.11 * f), mid}, 16 + 10 * f, ui.oklch(0.75, 0.16, 40 + 25 * f))
	}
}
