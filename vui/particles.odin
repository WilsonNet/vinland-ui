package vui

import "core:math"

// ---------------------------------------------------------------------------
// Particles for canvases: sparks, embers, rain, snow, confetti.
//
// A pool has a fixed capacity and never allocates after particles_make. The app owns the pool,
// steps it once per frame with particles_update and draws it inside a canvas callback. The same
// seed and the same steps always give the same picture, so screenshots stay testable.
//
//     pool := ui.particles_make(256)
//     ui.particles_flow(&pool, &embers, 40, dt)             // 40 per second
//     ui.particles_burst(&pool, sparks, 24)                 // 24 at once
//     ui.particles_update(&pool, dt, {gravity = {0, -30}})
//     ui.particles_draw(ctx, &pool)
// ---------------------------------------------------------------------------

Particle_Shape :: enum u8 {
	Dot,    // crisp disc
	Glow,   // soft disc that fades out at its radius
	Streak, // line along the velocity: rain, sparks
	Square, // turning square: confetti, chips
}

// How new particles look and move. Ranges are {least, most}, picked per particle.
Particle_Emitter :: struct {
	area:      Rect,   // spawn anywhere in here (zero size = a point)
	angle:     f32,    // direction in radians, clockwise from +x: -PI/2 is up
	spread:    f32,    // full width of the cone around `angle`
	speed:     [2]f32, // logical px per second
	life:      [2]f32, // seconds
	size:      [2]f32, // radius; line width for Streak
	size_end:  f32,    // size at the end of life, relative to the start (0 = shrinks away)
	color:     Color,
	color_end: Color,  // reached at the end of life; the zero value fades out
	fade_in:   f32,    // share of the life spent fading in (0..1)
	shape:     Particle_Shape,
	stretch:   f32,    // Streak: seconds of travel the line covers
	spin:      [2]f32, // Square: radians per second
	carry:     f32,    // fraction of a particle left over by particles_flow
}

Particle_Forces :: struct {
	gravity:         [2]f32, // logical px per second squared
	wind:            [2]f32, // speed of the air; needs drag to act
	drag:            f32,    // how fast particles take on the speed of the air, per second
	turbulence:      f32,    // strength of the swirling push, px per second squared
	turbulence_size: f32,    // size of the swirls in px (0 = 120)
}

Particle :: struct {
	pos, vel:   [2]f32,
	age, life:  f32,
	size:       [2]f32, // start, end
	color:      [2]Color,
	fade_in:    f32,
	stretch:    f32,
	rot, spin:  f32,
	shape:      Particle_Shape,
}

Particles :: struct {
	items: []Particle,
	count: int, // live particles are items[:count]
	rng:   u32,
	time:  f32,
}

particles_make :: proc(capacity: int, seed: u32 = 1, allocator := context.allocator) -> Particles {
	return {items = make([]Particle, max(capacity, 0), allocator), rng = seed == 0 ? 1 : seed}
}

particles_destroy :: proc(p: ^Particles, allocator := context.allocator) {
	delete(p.items, allocator)
	p^ = {}
}

// Removes every particle and starts the random sequence over.
particles_reset :: proc(p: ^Particles, seed: u32 = 1) {
	p.count = 0
	p.time = 0
	p.rng = seed == 0 ? 1 : seed
}

@(private = "file")
rand01 :: proc(p: ^Particles) -> f32 {
	x := p.rng
	x ~= x << 13
	x ~= x >> 17
	x ~= x << 5
	p.rng = x
	return f32(x >> 8) / f32(1 << 24)
}

@(private = "file")
pick :: proc(p: ^Particles, range: [2]f32) -> f32 {
	return range[0] + (range[1] - range[0]) * rand01(p)
}

// Adds up to `n` particles at once and returns how many fitted: a full pool drops the rest.
particles_burst :: proc(p: ^Particles, e: Particle_Emitter, n: int) -> int {
	if p.rng == 0 {
		p.rng = 1
	}
	added := clamp(n, 0, len(p.items) - p.count)
	for _ in 0 ..< added {
		it: Particle
		it.pos = {e.area.x + e.area.w * rand01(p), e.area.y + e.area.h * rand01(p)}
		a := e.angle + e.spread * (rand01(p) - 0.5)
		it.vel = [2]f32{math.cos(a), math.sin(a)} * pick(p, e.speed)
		it.life = max(pick(p, e.life), 1e-3)
		size := pick(p, e.size)
		it.size = {size, size * e.size_end}
		it.color = {e.color, e.color_end}
		if e.color_end == {} {
			it.color[1] = {e.color.r, e.color.g, e.color.b, 0}
		}
		it.fade_in = clamp(e.fade_in, 0, 1)
		it.stretch = e.stretch
		it.spin = pick(p, e.spin)
		it.rot = it.spin != 0 ? rand01(p) * math.TAU : 0
		it.shape = e.shape
		p.items[p.count] = it
		p.count += 1
	}
	return added
}

// Adds `rate` particles per second, whatever the frame rate is.
particles_flow :: proc(p: ^Particles, e: ^Particle_Emitter, rate, dt: f32) {
	e.carry += max(rate, 0) * clamp(dt, 0, 0.1)
	n := int(e.carry)
	e.carry -= f32(n)
	particles_burst(p, e^, n)
}

// Moves every particle and removes the ones whose life is over. Long stalls count as 0.1 s.
particles_update :: proc(p: ^Particles, dt: f32, f: Particle_Forces = {}) {
	dt := clamp(dt, 0, 0.1)
	if dt == 0 {
		return
	}
	p.time += dt
	take := 1 - math.exp(-max(f.drag, 0) * dt)
	k := 1 / (f.turbulence_size > 0 ? f.turbulence_size : 120)
	for i := 0; i < p.count; {
		it := &p.items[i]
		it.age += dt
		if it.age >= it.life {
			p.count -= 1
			p.items[i] = p.items[p.count]
			continue
		}
		push := f.gravity
		if f.turbulence != 0 {
			q := it.pos * k
			push.x += f.turbulence * math.sin(q.y * 2.1 + p.time * 0.9) * math.cos(q.x * 1.3 - p.time * 0.5)
			push.y += f.turbulence * math.sin(q.x * 1.7 - p.time * 0.7) * math.cos(q.y * 1.1 + p.time * 0.4)
		}
		it.vel += push * dt
		it.vel += (f.wind - it.vel) * take
		it.pos += it.vel * dt
		it.rot += it.spin * dt
		i += 1
	}
}

// Draws the pool with the canvas primitives, one instance per particle. Call it from a canvas
// callback so the particles follow the clip and the opacity of the elements around them.
particles_draw :: proc(ctx: ^Context, p: ^Particles, opacity: f32 = 1) {
	for &it in p.items[:p.count] {
		u := it.age / it.life
		col := color_lerp(it.color[0], it.color[1], u)
		col.a *= opacity
		if it.fade_in > 0 {
			col.a *= min(u / it.fade_in, 1)
		}
		size := it.size[0] + (it.size[1] - it.size[0]) * u
		if col.a <= 0.002 || size <= 0 {
			continue
		}
		switch it.shape {
		case .Dot:
			draw_circle(ctx, it.pos, size, col)
		case .Glow:
			draw_glow(ctx, it.pos, size, col)
		case .Streak:
			draw_line(ctx, it.pos - it.vel * min(it.stretch, it.age), it.pos, col, size) // never longer than its path
		case .Square:
			a := [2]f32{math.cos(it.rot), math.sin(it.rot)} * size
			b := [2]f32{-a.y, a.x}
			draw_quad(ctx, {it.pos - a - b, it.pos + a - b, it.pos + a + b, it.pos - a + b}, col)
		}
	}
}
