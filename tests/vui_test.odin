package vui_tests

import "core:strings"
import "core:testing"
import ui "../vui"
import vapp "../vui/app"
import "../vui/fonts"

// Builds one frame with `build` at the given viewport and returns the context for inspection.
@(private)
frame :: proc(ctx: ^ui.Context, build: proc(), vp := [2]f32{800, 600}, input := ui.Input{}) {
	ui.begin_frame(ctx, input, vp, 1, ctx.time + 1.0 / 60)
	build()
	ui.end_frame(ctx)
}

@(private)
setup :: proc() -> ^ui.Context {
	ctx := new(ui.Context)
	ui.init(ctx)
	fonts.register(ctx)
	return ctx
}

@(private)
teardown :: proc(ctx: ^ui.Context) {
	ui.destroy(ctx)
	free(ctx)
}

@(private)
find :: proc(ctx: ^ui.Context, class: string) -> ^ui.Node {
	for &n in ctx.nodes {
		if n.class == class {
			return &n
		}
	}
	return nil
}

@(test)
parse_basic_utilities :: proc(t: ^testing.T) {
	th := ui.theme_default()
	defer ui.theme_destroy(&th)
	cs := ui.parse_classes(&th, "flex items-center gap-4 p-6 rounded-xl bg-sky-500/50 hover:bg-sky-600 md:grid-cols-3 -mt-2 w-1/2 text-sm/6 font-semibold")
	defer ui.class_set_destroy(cs)
	testing.expect_value(t, len(cs.unknown), 0)
	s := ui.style_default()
	m := ui.Match_State{viewport = 1000}
	ui.apply_class_set(&s, cs, &m, false)
	testing.expect_value(t, s.display, ui.Display.Flex)
	testing.expect_value(t, s.align_items, ui.Align.Center)
	testing.expect_value(t, s.gap, [2]f32{16, 16})
	testing.expect_value(t, s.padding, [4]f32{24, 24, 24, 24})
	testing.expect_value(t, s.radius[0], 12)
	testing.expect(t, abs(s.bg.a - 0.5) < 0.001, "opacity modifier")
	testing.expect_value(t, s.margin[0], -8)
	testing.expect_value(t, s.width, ui.Size{.Percent, 50})
	testing.expect_value(t, s.font_size, 14)
	testing.expect_value(t, s.line_height, 24)
	testing.expect_value(t, s.font_weight, 600)
	testing.expect_value(t, s.grid_cols.count, 3) // md: matches at 1000px
}

@(test)
parse_variants_gate_rules :: proc(t: ^testing.T) {
	th := ui.theme_default()
	defer ui.theme_destroy(&th)
	cs := ui.parse_classes(&th, "bg-white hover:bg-black dark:bg-gray-900 lg:p-8")
	defer ui.class_set_destroy(cs)
	s := ui.style_default()
	m := ui.Match_State{viewport = 800}
	ui.apply_class_set(&s, cs, &m, false)
	testing.expect_value(t, s.bg, ui.WHITE)
	testing.expect_value(t, s.padding[0], 0)
	s = ui.style_default()
	m = ui.Match_State{flags = {.Hover, .Dark}, viewport = 1200}
	ui.apply_class_set(&s, cs, &m, true)
	testing.expect_value(t, s.padding[0], 32)
	testing.expect(t, s.bg != ui.WHITE, "dark/hover applied")
}

@(test)
unknown_utilities_reported :: proc(t: ^testing.T) {
	th := ui.theme_default()
	defer ui.theme_destroy(&th)
	cs := ui.parse_classes(&th, "p-4 definitely-not-a-class bg-nope-500")
	defer ui.class_set_destroy(cs)
	testing.expect_value(t, len(cs.unknown), 2)
}

@(test)
flex_grow_distributes_space :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	frame(ctx, proc() {
		if ui.div("flex w-[600px] gap-4") {
			ui.el("a w-[100px] flex-none")
			ui.el("b flex-1")
			ui.el("c flex-1")
		}
	})
	a := find(ctx, "a w-[100px] flex-none")
	b := find(ctx, "b flex-1")
	c := find(ctx, "c flex-1")
	testing.expect_value(t, a.size.x, 100)
	// 600 - 100 - 2 gaps of 16 = 468, split evenly
	testing.expect_value(t, b.size.x, 234)
	testing.expect_value(t, c.size.x, 234)
	testing.expect_value(t, c.rect.x, 366)
}

@(test)
flex_justify_and_align :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	frame(ctx, proc() {
		if ui.div("flex h-[200px] w-[400px] items-center justify-between") {
			ui.el("x size-10")
			ui.el("y size-20")
		}
	})
	x := find(ctx, "x size-10")
	y := find(ctx, "y size-20")
	testing.expect_value(t, x.rect.x, 0)
	testing.expect_value(t, x.rect.y, 80)
	testing.expect_value(t, y.rect.x, 320)
	testing.expect_value(t, y.rect.y, 60)
}

@(test)
grid_columns_and_spans :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	frame(ctx, proc() {
		if ui.div("grid w-[320px] grid-cols-3 gap-4") {
			ui.el("g1 h-10")
			ui.el("g2 col-span-2 h-10")
			ui.el("g3 col-span-3 h-10")
		}
	})
	g1 := find(ctx, "g1 h-10")
	g2 := find(ctx, "g2 col-span-2 h-10")
	g3 := find(ctx, "g3 col-span-3 h-10")
	testing.expect_value(t, g1.size.x, 96)
	testing.expect_value(t, g2.rect.x, 112)
	testing.expect_value(t, g2.size.x, 208)
	testing.expect_value(t, g3.rect.y, 56)
	testing.expect_value(t, g3.size.x, 320)
}

@(test)
block_stretch_and_auto_margins :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	frame(ctx, proc() {
		if ui.div("w-[500px] p-5") {
			ui.el("s1 h-4")
			ui.el("s2 mx-auto h-4 w-[100px]")
		}
	})
	s1 := find(ctx, "s1 h-4")
	s2 := find(ctx, "s2 mx-auto h-4 w-[100px]")
	testing.expect_value(t, s1.size.x, 460)
	testing.expect_value(t, s2.rect.x, 200)
	testing.expect_value(t, s2.rect.y, 36)
}

@(test)
absolute_positioning :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	frame(ctx, proc() {
		if ui.div("relative ml-[50px] h-[200px] w-[300px]") {
			ui.el("abs absolute right-4 bottom-2 size-8")
			ui.el("fill absolute inset-0")
		}
	})
	a := find(ctx, "abs absolute right-4 bottom-2 size-8")
	f := find(ctx, "fill absolute inset-0")
	testing.expect_value(t, a.rect.x, 50 + 300 - 16 - 32)
	testing.expect_value(t, a.rect.y, 200 - 8 - 32)
	testing.expect_value(t, f.size, [2]f32{300, 200})
}

@(test)
text_wraps_and_min_content :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	frame(ctx, proc() {
		if ui.div("w-[120px]") {
			ui.text("The quick brown fox jumps over the lazy dog", "tx text-sm/5")
		}
	})
	n := find(ctx, "tx text-sm/5")
	testing.expect(t, n.size.y >= 60, "text wraps onto several 20px lines")
	testing.expect(t, int(n.size.y) % 20 == 0, "height is a multiple of the line height")
	pr := &ctx.paras[n.para]
	testing.expect(t, pr.min_w > 30 && pr.min_w < 120, "min-content is the longest word")
	testing.expect(t, pr.max_w > 250, "max-content is the unbroken line")
}

@(test)
truncate_adds_ellipsis :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	frame(ctx, proc() {
		if ui.div("w-[100px]") {
			ui.text("A long single line that cannot fit", "tr truncate")
		}
	})
	n := find(ctx, "tr truncate")
	testing.expect_value(t, n.size.y, 24)
	testing.expect(t, ctx.paras[n.para].has_ellipsis, "ellipsis placed")
}

@(test)
click_detection_across_frames :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	@(static) clicks := 0
	build :: proc() {
		if ui.button("Press", "btn absolute top-[10px] left-[10px] h-10 w-24") {
			clicks += 1
		}
	}
	frame(ctx, build)
	frame(ctx, build, input = {mouse = {40, 30}, mouse_inside = true})
	frame(ctx, build, input = {mouse = {40, 30}, mouse_inside = true, buttons = {.Left}, pressed = {.Left}})
	frame(ctx, build, input = {mouse = {40, 30}, mouse_inside = true, released = {.Left}})
	testing.expect_value(t, clicks, 1)
	// a press outside does not click
	frame(ctx, build, input = {mouse = {400, 300}, mouse_inside = true, buttons = {.Left}, pressed = {.Left}})
	frame(ctx, build, input = {mouse = {400, 300}, mouse_inside = true, released = {.Left}})
	testing.expect_value(t, clicks, 1)
}

@(test)
tokens_from_json :: proc(t: ^testing.T) {
	th := ui.theme_default()
	defer ui.theme_destroy(&th)
	err := ui.theme_apply_json(&th, transmute([]u8)string(`{"colors":{"brand":{"light":"#ff0000","dark":"sky-400"}},"radius":{"card":14}}`))
	testing.expect_value(t, err, "")
	testing.expect_value(t, th.colors["brand"].light, ui.Color{1, 0, 0, 1})
	testing.expect_value(t, th.radius["card"], 14)
	cs := ui.parse_classes(&th, "rounded-card bg-brand")
	defer ui.class_set_destroy(cs)
	testing.expect_value(t, len(cs.unknown), 0)
}

@(test)
variant_rules_win_over_base_regardless_of_order :: proc(t: ^testing.T) {
	th := ui.theme_default()
	defer ui.theme_destroy(&th)
	cs := ui.parse_classes(&th, "hover:bg-black md:p-8 bg-white p-2 lg:p-4")
	defer ui.class_set_destroy(cs)
	s := ui.style_default()
	m := ui.Match_State{flags = {.Hover}, viewport = 1100}
	ui.apply_class_set(&s, cs, &m, false)
	testing.expect_value(t, s.bg, ui.BLACK)
	testing.expect_value(t, s.padding[0], 16) // lg beats md and base
}

@(test)
oklch_matches_css :: proc(t: ^testing.T) {
	// oklch(0.637 0.237 25.331) is Tailwind v4 red-500 = #fb2c36
	c := ui.oklch(0.637, 0.237, 25.331)
	testing.expect(t, abs(c.r - 0xfb / 255.0) < 0.02 && abs(c.g - 0x2c / 255.0) < 0.03 && abs(c.b - 0x36 / 255.0) < 0.03)
	p, ok := ui.parse_css_color("oklch(63.7% 0.237 25.331 / 0.5)")
	testing.expect(t, ok)
	testing.expect(t, abs(p.r - c.r) < 0.001 && abs(p.a - 0.5) < 0.001)
}

@(test)
arbitrary_unitless_leading_is_multiplier :: proc(t: ^testing.T) {
	th := ui.theme_default()
	defer ui.theme_destroy(&th)
	a := ui.parse_classes(&th, "leading-[1.4]")
	defer ui.class_set_destroy(a)
	b := ui.parse_classes(&th, "leading-[22px]")
	defer ui.class_set_destroy(b)
	testing.expect_value(t, len(a.unknown), 0)
	sa := ui.style_default()
	sb := ui.style_default()
	m := ui.Match_State{viewport = 1000}
	ui.apply_class_set(&sa, a, &m, false)
	ui.apply_class_set(&sb, b, &m, false)
	testing.expect(t, !sa.line_height_px && abs(sa.line_height - 1.4) < 1e-4)
	testing.expect(t, sb.line_height_px && sb.line_height == 22)
}

@(private)
draw_probe :: proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
	ui.draw_line(ctx, {r.x, r.y}, {r.x + r.w, r.y + r.h}, ui.WHITE, 2)
	ui.draw_arc(ctx, {r.x + 20, r.y + 20}, 10, 0, 3, ui.WHITE, 2)
	pts := [3][2]f32{{r.x, r.y + 10}, {r.x + 10, r.y + 5}, {r.x + 20, r.y + 8}}
	ui.draw_area(ctx, pts[:], r.y + r.h, ui.WHITE, ui.BLACK)
	(^int)(data)^ += 1
}

@(test)
canvas_primitives_emit_instances :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	calls := 0
	@(static) g_calls: ^int
	g_calls = &calls
	defer g_calls = nil
	build :: proc() {
		ui.canvas("h-20 w-40", draw_probe, g_calls)
	}
	frame(ctx, build)
	testing.expect_value(t, calls, 1)
	kinds: [8]int
	for c in ctx.draw.cmds {
		kinds[int(c.params.x)] += 1
	}
	testing.expect_value(t, kinds[int(ui.Cmd_Kind.Segment)], 1)
	testing.expect_value(t, kinds[int(ui.Cmd_Kind.Arc)], 1)
	testing.expect_value(t, kinds[int(ui.Cmd_Kind.Area)], 2)
}


@(test)
particles_are_bounded_and_repeatable :: proc(t: ^testing.T) {
	e := ui.Particle_Emitter{area = {0, 0, 100, 10}, angle = -1.5, spread = 1, speed = {20, 60}, life = {0.5, 1}, size = {1, 3}, color = ui.WHITE}
	run :: proc(e: ui.Particle_Emitter, fps: int) -> (p: ui.Particles, peak: int) {
		e := e
		p = ui.particles_make(64, 7)
		for _ in 0 ..< fps * 2 {
			ui.particles_flow(&p, &e, 30, 1 / f32(fps))
			ui.particles_update(&p, 1 / f32(fps), {gravity = {0, 40}, drag = 0.5, turbulence = 30})
			peak = max(peak, p.count)
		}
		return
	}
	a, _ := run(e, 60)
	b, _ := run(e, 60)
	slow, _ := run(e, 20)
	defer ui.particles_destroy(&a)
	defer ui.particles_destroy(&b)
	defer ui.particles_destroy(&slow)
	testing.expect(t, a.count > 10 && a.count == b.count && a.items[0].pos == b.items[0].pos, "same seed, same picture")
	testing.expectf(t, abs(a.count - slow.count) <= 4, "flow does not depend on the frame rate: %d vs %d", a.count, slow.count)

	testing.expect_value(t, ui.particles_burst(&a, e, 1000), 64 - b.count)
	testing.expect_value(t, a.count, 64)
	for _ in 0 ..< 80 {
		ui.particles_update(&a, 1.0 / 60)
	}
	testing.expect_value(t, a.count, 0)
}

@(test)
particles_draw_one_instance_each :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	@(static) pool: ui.Particles
	pool = ui.particles_make(8)
	defer ui.particles_destroy(&pool)
	for shape in ui.Particle_Shape {
		ui.particles_burst(&pool, {area = {20, 20, 10, 10}, speed = {50, 50}, life = {1, 1}, size = {4, 4}, size_end = 1, color = ui.WHITE, shape = shape, stretch = 0.1}, 1)
	}
	frame(ctx, proc() {
		ui.canvas("h-40 w-40", proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
			before := len(ctx.draw.cmds)
			ui.particles_draw(ctx, &pool)
			assert(len(ctx.draw.cmds) - before == len(ui.Particle_Shape))
		})
	})
	glows := 0
	for c in ctx.draw.cmds {
		glows += int(c.params.x) == int(ui.Cmd_Kind.Shadow) ? 1 : 0
	}
	testing.expect_value(t, glows, 1)
}

@(test)
clipboard_helper_preserves_text_and_newlines :: proc(t: ^testing.T) {
	text, ok := vapp.clipboard_from_argv([]string{"sh", "-c", "printf 'clipboard-test\nsecond-line'"}, context.allocator)
	defer delete(text)
	testing.expect(t, ok, "clipboard helper ran")
	testing.expect(t, strings.contains(text, "clipboard-test"), text)
	testing.expect(t, strings.contains(text, "\nsecond-line"), text)
}

@(test)
unscrolled_container_does_not_animate_scrollbar_at_startup :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	build :: proc() {
		if ui.div("scroll-box h-[100px] w-[200px] overflow-y-auto") {
			ui.el("h-[400px]")
		}
	}
	// Initial frames at startup (ctx.time < 0.9, mouse outside): no scrollbar animation or visible thumb.
	frame(ctx, build)
	testing.expect(t, !ctx.animating, "unscrolled container should not animate at startup")
	for c in ctx.draw.cmds {
		testing.expect(t, c.fill0.a == 0, "unscrolled container should not draw a visible scrollbar thumb")
	}

	// Wheel scrolling activates the overlay scrollbar and animation.
	frame(ctx, build, input = {mouse = {50, 50}, mouse_inside = true, wheel = {0, 80}})
	frame(ctx, build, input = {mouse = {50, 50}, mouse_inside = false})
	n := find(ctx, "scroll-box h-[100px] w-[200px] overflow-y-auto")
	testing.expect(t, n != nil && n.state != nil, "scroll container state exists")
	testing.expect(t, ctx.animating, "scrolling activates scrollbar animation")
	testing.expect(t, n.state.scroll_active_t >= 0, "scrolling records scroll_active_t")

	// Running 120 frames (2.0s at 60fps) settles smooth scrolling and completes the 1.3s fade window.
	for _ in 0 ..< 120 {
		frame(ctx, build)
	}
	testing.expect(t, !ctx.animating, "scrollbar animation stops after fade window")
}

@(test)
text_input_caret_and_selection_render_inside_box :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	@(static) buf: [dynamic]u8
	clear(&buf)
	defer delete(buf)
	append(&buf, "hello world")

	@(static) res: ui.Input_Result
	build :: proc() {
		if ui.div("p-4 w-[300px]") {
			res = ui.text_input(&buf, "w-full", "Placeholder")
		}
	}

	frame(ctx, build)
	ui.focus(res.id)
	frame(ctx, build, input = {keys_pressed = {.A}, mods = {.Ctrl}})
	testing.expect(t, res.focused, "text_input is focused")
	testing.expect(t, ctx.animating, "focused text_input animates caret blink")

	// Find inner clip box, selection box, and caret box inside ctx.nodes
	clip_idx := -1
	for &n, i in ctx.nodes {
		if n.kind == .Box && n.class == "relative flex min-w-0 flex-1 items-center overflow-hidden" {
			clip_idx = i
			break
		}
	}
	testing.expect(t, clip_idx >= 0, "inner clip box exists")

	sel_ok := false
	caret_ok := false
	for &n in ctx.nodes {
		if n.kind == .Box && n.parent == i32(clip_idx) && n.style.position == .Absolute {
			testing.expect_value(t, n.cb, i32(clip_idx))
			if n.size.x > 10 && n.size.y > 10 {
				sel_ok = true
			} else if n.size.x > 0 && n.size.x <= 3 && n.size.y > 10 {
				caret_ok = true
			}
		}
	}
	testing.expect(t, sel_ok, "selection box laid out with valid cb and non-zero size")
	testing.expect(t, caret_ok, "caret box laid out with valid cb and non-zero size")
}

@(test)
text_input_last_and_result_id_focus :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	@(static) buf: [dynamic]u8
	clear(&buf)
	defer delete(buf)

	@(static) res: ui.Input_Result
	@(static) last_id: ui.Id
	build :: proc() {
		res = ui.text_input(&buf, "w-64", "Type here")
		last_id = ui.last().id
	}

	frame(ctx, build)
	testing.expect_value(t, last_id, res.id)
	ui.focus(res.id)
	testing.expect(t, ctx.animating, "ui.focus wakes next frame")
	frame(ctx, build)
	testing.expect(t, res.focused, "text_input reports focused after ui.focus(res.id)")
}

@(test)
text_input_editing_undo_redo_and_word_boundaries :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	@(static) buf: [dynamic]u8
	clear(&buf)
	defer delete(buf)

	@(static) res: ui.Input_Result
	@(static) pass_buf: [dynamic]u8
	clear(&pass_buf)
	defer delete(pass_buf)
	append(&pass_buf, "secret")
	@(static) pass_res: ui.Input_Result
	@(static) copied: string
	ctx.clipboard_set = proc(s: string) {
		copied = strings.clone(s, context.temp_allocator)
	}

	build :: proc() {
		if ui.div("flex flex-col gap-2 w-[300px]") {
			res = ui.text_input(&buf, "w-full", "URL")
			pass_res = ui.text_input(&pass_buf, "w-full", "Pass", {.Password})
		}
	}

	frame(ctx, build)
	ui.focus(res.id)
	frame(ctx, build, input = {text = "https://a-b"})
	testing.expect(t, res.changed, "typing marks changed")
	testing.expect_value(t, string(buf[:]), "https://a-b")

	// Word-left stops at '-' boundary ("b"), then Backspace deletes "b"
	frame(ctx, build, input = {keys_pressed = {.Left}, mods = {.Ctrl}})
	frame(ctx, build, input = {keys_pressed = {.Delete}})
	testing.expect_value(t, string(buf[:]), "https://a-")

	// Ctrl+Z undoes Delete, Ctrl+Z again undoes coalesced typed run
	frame(ctx, build, input = {keys_pressed = {.Z}, mods = {.Ctrl}})
	testing.expect_value(t, string(buf[:]), "https://a-b")
	frame(ctx, build, input = {keys_pressed = {.Z}, mods = {.Ctrl}})
	testing.expect_value(t, string(buf[:]), "")

	// Ctrl+Shift+Z redoes back
	frame(ctx, build, input = {keys_pressed = {.Z}, mods = {.Ctrl, .Shift}})
	testing.expect_value(t, string(buf[:]), "https://a-b")

	// Ctrl+A + typing replaces whole text
	frame(ctx, build, input = {keys_pressed = {.A}, mods = {.Ctrl}})
	frame(ctx, build, input = {text = "new"})
	testing.expect_value(t, string(buf[:]), "new")

	// Double-click selects word, triple-click selects all
	ui.focus(res.id)
	frame(ctx, build, input = {text = " one"})
	testing.expect_value(t, string(buf[:]), "new one")
	st := ctx.states[res.id]
	cx := st.rect.x + 18
	cy := st.rect.y + st.rect.h * 0.5
	frame(ctx, build, input = {mouse = {cx, cy}, mouse_inside = true, buttons = {.Left}, pressed = {.Left}, click_count = 2})
	frame(ctx, build, input = {mouse = {cx, cy}, mouse_inside = true, released = {.Left}})
	testing.expect(t, st.edit.cursor != st.edit.anchor, "double click selects word")
	frame(ctx, build, input = {mouse = {cx, cy}, mouse_inside = true, buttons = {.Left}, pressed = {.Left}, click_count = 3})
	frame(ctx, build, input = {mouse = {cx, cy}, mouse_inside = true, released = {.Left}})
	testing.expect_value(t, min(st.edit.cursor, st.edit.anchor), 0)
	testing.expect_value(t, max(st.edit.cursor, st.edit.anchor), len(buf))

	// Password blocks clipboard copy
	copied = ""
	ui.focus(pass_res.id)
	frame(ctx, build, input = {keys_pressed = {.A}, mods = {.Ctrl}})
	frame(ctx, build, input = {keys_pressed = {.C}, mods = {.Ctrl}})
	testing.expect_value(t, copied, "")
}

@(test)
modal_traps_tab_focus_and_selects_text_input :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	@(static) a_buf: [dynamic]u8
	@(static) b_buf: [dynamic]u8
	clear(&a_buf)
	clear(&b_buf)
	defer delete(a_buf)
	defer delete(b_buf)
	append(&a_buf, "alpha")
	append(&b_buf, "beta")

	@(static) bg_id: ui.Id
	@(static) a_res: ui.Input_Result
	@(static) b_res: ui.Input_Result
	@(static) ok_id: ui.Id
	build :: proc() {
		if ui.div("flex flex-col p-4") {
			_ = ui.button("Background", "px-3 py-1")
			bg_id = ui.last().id
		}
		if ui.div("fixed inset-0 z-50 flex items-center justify-center bg-black/50") {
			if ui.div("w-[300px] bg-white p-4 flex flex-col gap-2") {
				a_res = ui.text_input(&a_buf, "w-full")
				b_res = ui.text_input(&b_buf, "w-full")
				_ = ui.button("OK", "px-3 py-1")
				ok_id = ui.last().id
			}
		}
	}

	frame(ctx, build)
	ui.focus(a_res.id)
	frame(ctx, build)
	testing.expect_value(t, ctx.focus_id, a_res.id)

	// Tab -> b_res (and auto-selects "beta")
	frame(ctx, build, input = {keys_pressed = {.Tab}})
	testing.expect_value(t, ctx.focus_id, b_res.id)
	frame(ctx, build)
	bst := ctx.states[b_res.id]
	testing.expect_value(t, min(bst.edit.cursor, bst.edit.anchor), 0)
	testing.expect_value(t, max(bst.edit.cursor, bst.edit.anchor), len(b_buf))

	// Tab -> OK -> Tab wraps back to a_res, never to Background button
	frame(ctx, build, input = {keys_pressed = {.Tab}})
	testing.expect_value(t, ctx.focus_id, ok_id)
	frame(ctx, build, input = {keys_pressed = {.Tab}})
	testing.expect_value(t, ctx.focus_id, a_res.id)
	testing.expect(t, ctx.focus_id != bg_id, "Tab trapped inside fixed modal")

	// Shift+Tab wraps back to OK
	frame(ctx, build, input = {keys_pressed = {.Tab}, mods = {.Shift}})
	testing.expect_value(t, ctx.focus_id, ok_id)
}

@(test)
form_controls_defaults_and_interactions :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	@(static) chk: bool
	@(static) tog: bool
	@(static) rad: int
	@(static) val: f32
	chk = false
	tog = false
	rad = 0
	val = 50

	@(static) chk_id: ui.Id
	@(static) tog_id: ui.Id
	@(static) rad2_id: ui.Id
	@(static) sld_id: ui.Id
	build :: proc() {
		if ui.div("flex w-[300px] flex-col gap-3 p-4") {
			ui.checkbox(&chk, "Agree")
			chk_id = ui.last().id
			ui.toggle(&tog, "Alerts")
			tog_id = ui.last().id
			ui.radio(&rad, 0, "One")
			ui.radio(&rad, 1, "Two")
			rad2_id = ui.last().id
			ui.slider(&val, 0, 100, step = 10)
			sld_id = ui.last().id
		}
	}

	frame(ctx, build)
	// Slider fill and thumb nodes must have valid cb == slider node and non-zero thumb size
	sld_idx := -1
	for &n, i in ctx.nodes {
		if n.id == sld_id {
			sld_idx = i
			break
		}
	}
	testing.expect(t, sld_idx >= 0, "slider node exists")
	child_abs := 0
	for &n in ctx.nodes {
		if n.parent == i32(sld_idx) && n.style.position == .Absolute {
			testing.expect_value(t, n.cb, i32(sld_idx))
			child_abs += 1
		}
	}
	testing.expect_value(t, child_abs, 2)

	// Keyboard activation on checkbox, toggle, radio, slider
	ui.focus(chk_id)
	frame(ctx, build, input = {keys_pressed = {.Space}})
	testing.expect(t, chk, "Space toggles checkbox")

	ui.focus(tog_id)
	frame(ctx, build, input = {keys_pressed = {.Enter}})
	testing.expect(t, tog, "Enter toggles switch")

	ui.focus(rad2_id)
	frame(ctx, build, input = {keys_pressed = {.Space}})
	testing.expect_value(t, rad, 1)

	ui.focus(sld_id)
	frame(ctx, build, input = {keys_pressed = {.Right}})
	testing.expect_value(t, val, 60)
	frame(ctx, build, input = {keys_pressed = {.Home}})
	testing.expect_value(t, val, 0)
	frame(ctx, build, input = {keys_pressed = {.End}})
	testing.expect_value(t, val, 100)
}

@(test)
images_can_be_updated_and_drawn_on_a_canvas :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	px := [16]u8{0 ..< 16 = 9}
	@(static) img: ui.Image_Id
	img = ui.image_register(ctx, px[:], 2, 2)
	ctx.images[img - 1].dirty = false
	px[0] = 200
	testing.expect(t, !ui.image_update(ctx, img, px[:12]), "too few pixels")
	testing.expect(t, !ui.image_update(ctx, 0, px[:]) && !ui.image_update(ctx, img + 1, px[:]), "no such image")
	testing.expect(t, !ctx.images[img - 1].dirty, "a refused update changes nothing")
	testing.expect(t, ui.image_update(ctx, img, px[:]))
	testing.expect(t, ctx.images[img - 1].dirty && ctx.images[img - 1].pixels[0] == 200)
	outside := ui.image_register_external(ctx, 7, 2, 2)
	testing.expect(t, !ui.image_update(ctx, outside, px[:]), "the host owns this one")

	frame(ctx, proc() {
		ui.canvas("h-10 w-10 opacity-50", proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
			ui.draw_image(ctx, r, img, {1, 0, 0, 1}, {1, 0, -1, 1})
			ui.draw_image(ctx, r, 0) // nothing to draw
		})
	})
	found := 0
	for c in ctx.draw.cmds {
		if u32(c.params.x) == u32(ui.Cmd_Kind.Image) {
			found += 1
			testing.expect_value(t, c.uv, [4]f32{1, 0, -1, 1})
			testing.expect(t, c.fill0.r == 1 && c.fill0.g == 0 && abs(c.fill0.a - 0.5) < 0.01, "tint and opacity")
		}
	}
	testing.expect_value(t, found, 1)
}

@(test)
canvas_follows_ancestor_clip_and_opacity :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	build :: proc() {
		if ui.div("h-10 w-10 overflow-hidden opacity-50") {
			ui.canvas("h-40 w-40 shrink-0", proc(ctx: ^ui.Context, r: ui.Rect, data: rawptr) {
				ui.draw_quad(ctx, {{r.x, r.y}, {r.x + r.w, r.y}, {r.x + r.w, r.y + r.h}, {r.x, r.y + r.h}}, {1, 0, 0, 1})
			})
		}
	}
	frame(ctx, build)
	found := false
	for c in ctx.draw.cmds {
		if c.params.x == f32(ui.Cmd_Kind.Quad) {
			found = true
			testing.expect(t, c.clip.z - c.clip.x <= 40.5 && c.clip.w - c.clip.y <= 40.5, "canvas drawing is clipped by its overflow-hidden parent")
			testing.expect(t, abs(c.fill0.a - 0.5) < 0.01, "canvas drawing fades with its parent")
		}
	}
	testing.expect(t, found, "quad emitted")
}

@(test)
focused_input_sleeps_between_caret_blinks :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	@(static) buf: [dynamic]u8
	build :: proc() {
		res := ui.text_input(&buf, "w-40")
		ui.focus(res.id)
	}
	for _ in 0 ..< 60 {
		frame(ctx, build)
	}
	testing.expect(t, !ctx.animating, "a focused input does not keep the app rendering")
	testing.expect(t, ctx.wake_at > ctx.time && ctx.wake_at <= ctx.time + 0.54, "it asks for a frame at the next blink")
}
