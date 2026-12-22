package vui

import "core:fmt"
import "core:math"
import "core:strings"
import "core:unicode/utf8"

// Focusable form and button primitives. Buttons and form controls come with clean,
// theme-aware defaults (reading semantic tokens like accent, surface, border, ink)
// that caller `class` strings override; pass `.Unstyled` to opt out completely.

// A focusable button with a text label. Returns true when activated (click / Enter / Space).
button :: proc(label: string, class: string = "", flags: Elem_Flags = {}, loc := #caller_location) -> bool {
	ctx := g_ctx
	f := flags
	if .Disabled not_in f {
		f += {.Focusable}
	}
	idx := open_node(ctx, .Text, class, f, loc)
	n := &ctx.nodes[idx]
	n.para = new_paragraph(ctx)
	sp := Span{text = strings.clone(label, ctx.frame_alloc), node = idx, style = n.style}
	sp.style.padding = {}
	sp.style.bg = TRANSPARENT
	sp.style.border_w = {}
	sp.style.radius = {}
	append(&ctx.paras[n.para].spans, sp)
	n.state.prev_children = 0
	if .Disabled in flags && n.style.cursor == .Auto {
		n.style.cursor = .Not_Allowed
	} else if n.style.cursor == .Auto {
		n.style.cursor = .Pointer
	}
	return n.state.clicked && .Disabled not_in flags
}

// ---------------------------------------------------------------------------
// Theme-aware form helpers
// ---------------------------------------------------------------------------

@(private)
theme_color_opt :: proc(ctx: ^Context, names: []string, light_fb, dark_fb: Color) -> Color {
	for name in names {
		if tok, ok := ctx.theme.colors[name]; ok {
			return ctx.dark ? tok.dark : tok.light
		}
	}
	return ctx.dark ? dark_fb : light_fb
}

@(private)
form_accent :: proc(ctx: ^Context) -> Color {
	return theme_color_opt(ctx, {"accent"}, rgb(0x7c3aed), rgb(0xa78bfa))
}

@(private)
form_bg :: proc(ctx: ^Context) -> Color {
	return theme_color_opt(ctx, {"surface"}, WHITE, with_alpha(WHITE, 0.06))
}

@(private)
form_border :: proc(ctx: ^Context) -> Color {
	return theme_color_opt(ctx, {"border", "rule-strong"}, rgb(0xd1d5db), with_alpha(WHITE, 0.16))
}

@(private)
form_ink :: proc(ctx: ^Context) -> Color {
	return theme_color_opt(ctx, {"ink"}, rgb(0x030712), WHITE)
}

@(private)
form_muted :: proc(ctx: ^Context) -> Color {
	return theme_color_opt(ctx, {"ink-muted", "ink-dim"}, rgb(0x9ca3af), rgb(0x6b7280))
}

@(private)
form_track :: proc(ctx: ^Context) -> Color {
	return theme_color_opt(ctx, {"surface-hi", "border"}, rgb(0xe5e7eb), with_alpha(WHITE, 0.15))
}

@(private)
form_selection :: proc(ctx: ^Context, accent: Color) -> Color {
	if tok, ok := ctx.theme.colors["selection"]; ok {
		return ctx.dark ? tok.dark : tok.light
	}
	return with_alpha(accent, 0.32)
}

@(private)
apply_class_override :: proc(ctx: ^Context, idx: i32, class: string, had_default_ring: bool) {
	if class == "" {
		return
	}
	n := &ctx.nodes[idx]
	prev_ring_w := n.style.ring_w
	prev_ring_col := n.style.ring_color
	prev_border_w := n.style.border_w
	prev_outline_w := n.style.outline_w

	cs := class_set_for(ctx, class)
	n.cs = cs
	n.class = cs.source
	ms := Match_State{flags = n.match, viewport = ctx.viewport.x}
	apply_class_set(&n.style, cs, &ms, ctx.dark)
	if cs.is_group {
		n.flags += {.Has_Group}
	}
	if had_default_ring {
		border_added := n.style.border_w != prev_border_w && n.style.border_w != {}
		outline_added := n.style.outline_w != prev_outline_w && n.style.outline_w > 0
		ring_untouched := n.style.ring_w == prev_ring_w && n.style.ring_color == prev_ring_col
		if (border_added || outline_added) && ring_untouched {
			n.style.ring_w = 0
		}
	}
}

@(private)
draw_checkmark :: proc(ctx: ^Context, r: Rect, data: rawptr) {
	col := data != nil ? (^Color)(data)^ : WHITE
	pts := [3][2]f32{
		{r.x + r.w * 0.22, r.y + r.h * 0.52},
		{r.x + r.w * 0.42, r.y + r.h * 0.72},
		{r.x + r.w * 0.78, r.y + r.h * 0.29},
	}
	draw_polyline(ctx, pts[:], col, 2.0)
}

// ---------------------------------------------------------------------------
// Checkbox, Radio, Toggle, Slider
// ---------------------------------------------------------------------------

// Focusable checkbox with theme defaults. Returns true when toggled.
checkbox :: proc(value: ^bool, label: string = "", class: string = "", flags: Elem_Flags = {}, loc := #caller_location) -> bool {
	ctx := g_ctx
	f := flags
	if value^ {
		f += {.Checked}
	}
	if .Disabled not_in f {
		f += {.Focusable}
	}
	idx := open_node(ctx, .Box, "", f, loc)
	n := &ctx.nodes[idx]
	changed := false
	if n.state.clicked && .Disabled not_in flags {
		value^ = !value^
		changed = true
		n.match ~= {.Checked}
	}
	if .Unstyled not_in flags {
		n.style.display = .Inline_Flex
		n.style.align_items = .Center
		n.style.gap = {10, 10}
		n.style.color = form_ink(ctx)
		if .Disabled in flags {
			n.style.opacity = 0.5
		}
	}
	apply_class_override(ctx, idx, class, false)
	if .Disabled in flags && n.style.cursor == .Auto {
		n.style.cursor = .Not_Allowed
	} else if n.style.cursor == .Auto {
		n.style.cursor = .Pointer
	}

	acc := n.style.accent_set ? n.style.accent : form_accent(ctx)
	checked := value^
	st := n.state
	push_scope(ctx, idx)
	if .Unstyled not_in flags {
		ind := open_node(ctx, .Box, "", {.No_Hit}, loc)
		push_scope(ctx, ind)
		bs := &ctx.nodes[ind].style
		bs.width = px(18)
		bs.height = px(18)
		bs.shrink = 0
		bs.display = .Flex
		bs.align_items = .Center
		bs.justify = .Center
		bs.radius = {4, 4, 4, 4}
		bs.bg = checked ? acc : form_bg(ctx)
		bs.ring_w = checked ? 0 : 1
		bs.ring_color = st.hovered && .Disabled not_in flags ? fade(form_ink(ctx), 0.35) : form_border(ctx)
		bs.ring_color_set = true
		bs.transition = {.Colors}
		bs.duration_ms = 120
		if st.focused && ctx.focus_visible && .Disabled not_in flags {
			bs.outline_w = 2
			bs.outline_offset = 2
			bs.outline_color = acc
			bs.outline_color_set = true
		}
		if checked {
			col := new(Color, context.temp_allocator)
			col^ = luminance(acc) > 0.55 ? BLACK : WHITE
			canvas("size-full", draw_checkmark, col, {.No_Hit}, loc)
		}
		pop_scope(ctx)
		if label != "" {
			text(label, "text-sm select-none", {.No_Hit}, loc)
		}
	} else if label != "" {
		text(label, "select-none", {.No_Hit}, loc)
	}
	pop_scope(ctx)
	ctx.last_idx = idx
	return changed
}

// Focusable radio option with theme defaults. Selects `option` into *value on activation; returns true when changed.
radio :: proc(value: ^int, option: int, label: string = "", class: string = "", flags: Elem_Flags = {}, loc := #caller_location) -> bool {
	ctx := g_ctx
	f := flags
	if value^ == option {
		f += {.Checked, .Selected}
	}
	if .Disabled not_in f {
		f += {.Focusable}
	}
	idx := open_node(ctx, .Box, "", f, loc)
	n := &ctx.nodes[idx]
	changed := false
	if n.state.clicked && .Disabled not_in flags && value^ != option {
		value^ = option
		changed = true
		n.match += {.Checked, .Selected}
	}
	selected := value^ == option
	if .Unstyled not_in flags {
		n.style.display = .Inline_Flex
		n.style.align_items = .Center
		n.style.gap = {10, 10}
		n.style.color = form_ink(ctx)
		if .Disabled in flags {
			n.style.opacity = 0.5
		}
	}
	apply_class_override(ctx, idx, class, false)
	if .Disabled in flags && n.style.cursor == .Auto {
		n.style.cursor = .Not_Allowed
	} else if n.style.cursor == .Auto {
		n.style.cursor = .Pointer
	}

	acc := n.style.accent_set ? n.style.accent : form_accent(ctx)
	st := n.state
	push_scope(ctx, idx)
	if .Unstyled not_in flags {
		ind := open_node(ctx, .Box, "", {.No_Hit}, loc)
		push_scope(ctx, ind)
		bs := &ctx.nodes[ind].style
		bs.width = px(18)
		bs.height = px(18)
		bs.shrink = 0
		bs.display = .Flex
		bs.align_items = .Center
		bs.justify = .Center
		bs.radius = {9999, 9999, 9999, 9999}
		bs.bg = selected ? acc : form_bg(ctx)
		bs.ring_w = selected ? 0 : 1
		bs.ring_color = st.hovered && .Disabled not_in flags ? fade(form_ink(ctx), 0.35) : form_border(ctx)
		bs.ring_color_set = true
		bs.transition = {.Colors}
		bs.duration_ms = 120
		if st.focused && ctx.focus_visible && .Disabled not_in flags {
			bs.outline_w = 2
			bs.outline_offset = 2
			bs.outline_color = acc
			bs.outline_color_set = true
		}
		if selected {
			el("", {.No_Hit}, loc)
			ds := last_style()
			ds.width = px(7)
			ds.height = px(7)
			ds.radius = {9999, 9999, 9999, 9999}
			ds.bg = luminance(acc) > 0.55 ? BLACK : WHITE
		}
		pop_scope(ctx)
		if label != "" {
			text(label, "text-sm select-none", {.No_Hit}, loc)
		}
	} else if label != "" {
		text(label, "select-none", {.No_Hit}, loc)
	}
	pop_scope(ctx)
	ctx.last_idx = idx
	return changed
}

// Focusable toggle switch with theme defaults. Returns true when toggled.
toggle :: proc(value: ^bool, label: string = "", class: string = "", flags: Elem_Flags = {}, loc := #caller_location) -> bool {
	ctx := g_ctx
	f := flags
	if value^ {
		f += {.Checked}
	}
	if .Disabled not_in f {
		f += {.Focusable}
	}
	idx := open_node(ctx, .Box, "", f, loc)
	n := &ctx.nodes[idx]
	changed := false
	if n.state.clicked && .Disabled not_in flags {
		value^ = !value^
		changed = true
		n.match ~= {.Checked}
	}
	if .Unstyled not_in flags {
		n.style.display = .Inline_Flex
		n.style.align_items = .Center
		n.style.gap = {10, 10}
		n.style.color = form_ink(ctx)
		if .Disabled in flags {
			n.style.opacity = 0.5
		}
	}
	apply_class_override(ctx, idx, class, false)
	if .Disabled in flags && n.style.cursor == .Auto {
		n.style.cursor = .Not_Allowed
	} else if n.style.cursor == .Auto {
		n.style.cursor = .Pointer
	}

	acc := n.style.accent_set ? n.style.accent : form_accent(ctx)
	on := value^
	st := n.state
	push_scope(ctx, idx)
	if .Unstyled not_in flags {
		track := open_node(ctx, .Box, "", {.No_Hit}, loc)
		push_scope(ctx, track)
		ts := &ctx.nodes[track].style
		ts.display = .Flex
		ts.align_items = .Center
		ts.width = px(44)
		ts.height = px(24)
		ts.padding = {2, 2, 2, 2}
		ts.shrink = 0
		ts.radius = {9999, 9999, 9999, 9999}
		ts.bg = on ? acc : form_track(ctx)
		ts.transition = {.Colors}
		ts.duration_ms = 150
		if st.focused && ctx.focus_visible && .Disabled not_in flags {
			ts.outline_w = 2
			ts.outline_offset = 2
			ts.outline_color = acc
			ts.outline_color_set = true
		}
		el("", {.No_Hit}, loc)
		ks := last_style()
		ks.width = px(20)
		ks.height = px(20)
		ks.radius = {9999, 9999, 9999, 9999}
		ks.bg = WHITE
		ks.shadows = ctx.theme.shadows["xs"]
		ks.translate = {px(on ? 20 : 0), px(0)}
		ks.transition = {.Transform}
		ks.duration_ms = 150
		ks.easing = EASE_OUT
		pop_scope(ctx)
		if label != "" {
			text(label, "text-sm select-none", {.No_Hit}, loc)
		}
	} else if label != "" {
		text(label, "select-none", {.No_Hit}, loc)
	}
	pop_scope(ctx)
	ctx.last_idx = idx
	return changed
}

// Horizontal slider with theme defaults. Pass empty strings for theme-styled track/fill/thumb,
// or pass utility classes to customize any part. Returns true when the value changed.
slider :: proc(value: ^f32, lo, hi: f32, class: string = "", fill_class: string = "", thumb_class: string = "", step: f32 = 0, flags: Elem_Flags = {}, loc := #caller_location) -> bool {
	ctx := g_ctx
	f := flags
	if .Disabled not_in f {
		f += {.Focusable}
	}
	idx := open_node(ctx, .Box, "", f, loc)
	n := &ctx.nodes[idx]
	if .Unstyled not_in flags {
		n.style.width = pct(100)
		n.style.height = px(6)
		n.style.radius = {9999, 9999, 9999, 9999}
		n.style.bg = form_track(ctx)
		if .Disabled in flags {
			n.style.opacity = 0.5
		}
	}
	apply_class_override(ctx, idx, class, false)
	if .Disabled in flags && n.style.cursor == .Auto {
		n.style.cursor = .Not_Allowed
	} else if n.style.cursor == .Auto {
		n.style.cursor = .Pointer
	}
	if n.style.position == .Static {
		n.style.position = .Relative
	}

	st := n.state
	changed := false
	r := st.rect
	if .Disabled not_in flags {
		if st.active && r.w > 0 {
			t := clamp((ctx.input.mouse.x - r.x) / r.w, 0, 1)
			v := lo + (hi - lo) * t
			if step > 0 {
				v = clamp(math.round((v - lo) / step) * step + lo, lo, hi)
			}
			if v != value^ {
				value^ = v
				changed = true
			}
		}
		if st.focused {
			dv := step > 0 ? step : (hi - lo) / 100
			if .Shift in ctx.input.mods {
				dv *= 10
			}
			next_v := value^
			if .Left in ctx.input.keys_pressed || .Down in ctx.input.keys_pressed {
				next_v = clamp(value^ - dv, lo, hi)
			}
			if .Right in ctx.input.keys_pressed || .Up in ctx.input.keys_pressed {
				next_v = clamp(value^ + dv, lo, hi)
			}
			if .Home in ctx.input.keys_pressed {
				next_v = lo
			}
			if .End in ctx.input.keys_pressed {
				next_v = hi
			}
			if next_v != value^ {
				value^ = next_v
				changed = true
			}
		}
	}

	acc := n.style.accent_set ? n.style.accent : form_accent(ctx)
	t := hi > lo ? clamp((value^ - lo) / (hi - lo), 0, 1) : 0

	push_scope(ctx, idx)
	// fill
	fi := open_node(ctx, .Box, "", {.No_Hit}, loc)
	if fill_class == "" {
		ctx.nodes[fi].style.radius = {9999, 9999, 9999, 9999}
		ctx.nodes[fi].style.bg = acc
	} else {
		apply_class_override(ctx, fi, fill_class, false)
	}
	ctx.nodes[fi].style.position = .Absolute
	ctx.nodes[fi].cb = idx
	ctx.nodes[fi].style.inset = {px(0), AUTO, px(0), px(0)}
	ctx.nodes[fi].style.width = pct(t * 100)

	// thumb
	ti := open_node(ctx, .Box, "", {.No_Hit}, loc)
	if st.focused {
		ctx.nodes[ti].match += {.Focus}
		if ctx.focus_visible {
			ctx.nodes[ti].match += {.Focus_Visible}
		}
	}
	if thumb_class == "" {
		ts := &ctx.nodes[ti].style
		ts.width = px(16)
		ts.height = px(16)
		ts.radius = {9999, 9999, 9999, 9999}
		ts.bg = WHITE
		ts.shadows = ctx.theme.shadows["xs"]
		ts.ring_w = st.focused ? 2 : 1
		ts.ring_color = st.focused ? acc : Color{0, 0, 0, 0.18}
		ts.ring_color_set = true
	} else {
		apply_class_override(ctx, ti, thumb_class, false)
	}
	ctx.nodes[ti].style.position = .Absolute
	ctx.nodes[ti].cb = idx
	ctx.nodes[ti].style.inset = {pct(50), AUTO, AUTO, pct(t * 100)}
	ctx.nodes[ti].style.translate = {pct(-50), pct(-50)}

	pop_scope(ctx)
	ctx.last_idx = idx
	return changed
}

// ---------------------------------------------------------------------------
// Text input
// ---------------------------------------------------------------------------

Input_Result :: struct {
	id:        Id,
	changed:   bool,
	submitted: bool,
	focused:   bool,
}

@(private)
prev_rune_offset :: proc(s: string, i: int) -> int {
	if i <= 0 {
		return 0
	}
	_, size := utf8.decode_last_rune_in_string(s[:i])
	return i - size
}

@(private)
next_rune_offset :: proc(s: string, i: int) -> int {
	if i >= len(s) {
		return len(s)
	}
	_, size := utf8.decode_rune_in_string(s[i:])
	return i + size
}

@(private)
snap_utf8_offset :: proc(s: string, i: int) -> int {
	j := clamp(i, 0, len(s))
	for j > 0 && j < len(s) && (s[j] & 0xC0) == 0x80 {
		j -= 1
	}
	return j
}

@(private)
word_gap :: proc(c: u8) -> bool {
	return c == ' ' || c == '\t' || c == '/' || c == '\\' || c == '_' || c == '-' ||
		c == '.' || c == ':' || c == ',' || c == ';' || c == '=' || c == '?' || c == '&'
}

@(private)
word_left :: proc(s: string, i: int) -> int {
	j := clamp(i, 0, len(s))
	for j > 0 && word_gap(s[j - 1]) {
		j -= 1
	}
	for j > 0 && !word_gap(s[j - 1]) {
		j -= 1
	}
	return snap_utf8_offset(s, j)
}

@(private)
word_right :: proc(s: string, i: int) -> int {
	j := clamp(i, 0, len(s))
	for j < len(s) && word_gap(s[j]) {
		j += 1
	}
	for j < len(s) && !word_gap(s[j]) {
		j += 1
	}
	return snap_utf8_offset(s, j)
}

@(private)
edit_push_undo :: proc(ed: ^Edit_State, s: string) {
	if ed.undo_count >= EDIT_UNDO_MAX {
		delete(ed.undo[0].text)
		for i in 1 ..< EDIT_UNDO_MAX {
			ed.undo[i - 1] = ed.undo[i]
		}
		ed.undo_count -= 1
	}
	snap := make([]u8, len(s))
	copy(snap, s)
	ed.undo[ed.undo_count] = {
		text   = snap,
		cursor = ed.cursor,
		anchor = ed.anchor,
	}
	ed.undo_count += 1
	for i in 0 ..< ed.redo_count {
		delete(ed.redo[i].text)
		ed.redo[i] = {}
	}
	ed.redo_count = 0
}

@(private)
edit_restore :: proc(buf: ^[dynamic]u8, ed: ^Edit_State, snap: Text_Snapshot) {
	resize(buf, len(snap.text))
	copy(buf[:], snap.text)
	ed.cursor = clamp(snap.cursor, 0, len(snap.text))
	ed.anchor = clamp(snap.anchor, 0, len(snap.text))
}

@(private)
edit_undo :: proc(buf: ^[dynamic]u8, ed: ^Edit_State) -> bool {
	if ed.undo_count <= 0 {
		return false
	}
	if ed.redo_count < EDIT_UNDO_MAX {
		cur := make([]u8, len(buf^))
		copy(cur, buf[:])
		ed.redo[ed.redo_count] = {
			text   = cur,
			cursor = ed.cursor,
			anchor = ed.anchor,
		}
		ed.redo_count += 1
	}
	ed.undo_count -= 1
	snap := ed.undo[ed.undo_count]
	edit_restore(buf, ed, snap)
	delete(snap.text)
	ed.undo[ed.undo_count] = {}
	ed.typing = false
	return true
}

@(private)
edit_redo :: proc(buf: ^[dynamic]u8, ed: ^Edit_State) -> bool {
	if ed.redo_count <= 0 {
		return false
	}
	if ed.undo_count < EDIT_UNDO_MAX {
		cur := make([]u8, len(buf^))
		copy(cur, buf[:])
		ed.undo[ed.undo_count] = {
			text   = cur,
			cursor = ed.cursor,
			anchor = ed.anchor,
		}
		ed.undo_count += 1
	}
	ed.redo_count -= 1
	snap := ed.redo[ed.redo_count]
	edit_restore(buf, ed, snap)
	delete(snap.text)
	ed.redo[ed.redo_count] = {}
	ed.typing = false
	return true
}

@(private)
edit_sanitize_paste :: proc(text: string, allocator := context.temp_allocator) -> string {
	b := strings.builder_make(allocator)
	for r in text {
		if r == '\n' || r == '\r' || r == '\t' {
			strings.write_byte(&b, ' ')
		} else if r >= 32 {
			strings.write_rune(&b, r)
		}
	}
	return strings.to_string(b)
}

@(private)
stop_for_offset :: proc(offsets: []int, off: int) -> int {
	for o, i in offsets {
		if o >= off {
			return i
		}
	}
	return len(offsets) - 1
}

@(private)
stop_at_x :: proc(xs: []f32, x: f32) -> int {
	best := 0
	bd := f32(1e30)
	for v, i in xs {
		d := abs(v - x)
		if d < bd {
			bd = d
			best = i
		}
	}
	return best
}

// Single-line text field editing `buf` with theme-aware defaults and full desktop interactions
// (selection, mouse drag, double/triple click, word jumps, clipboard, 32-step undo/redo).
// Customize with utilities (`caret-*`, `selection:bg-*`, `placeholder:text-*`, `focus:ring-*`,
// `border-*`) or pass `.Password` / `.Unstyled` / `.Disabled` in `flags`.
text_input :: proc(buf: ^[dynamic]u8, class: string = "", placeholder: string = "", flags: Elem_Flags = {}, loc := #caller_location) -> (res: Input_Result) {
	ctx := g_ctx
	f := flags
	if .Disabled not_in f {
		f += {.Focusable}
	}
	idx := open_node(ctx, .Box, "", f, loc)
	n := &ctx.nodes[idx]
	n.flags += {.Text_Input}
	st := n.state
	ed := &st.edit

	had_default_ring := false
	prev_w: Size
	prev_min_w: Size
	if .Unstyled not_in flags {
		acc := form_accent(ctx)
		n.style.padding = {8, 12, 8, 12}
		n.style.min_w = px(160)
		prev_w = n.style.width
		prev_min_w = n.style.min_w
		rad := ctx.theme.radius["md"]
		if rad <= 0 {
			rad = 6
		}
		n.style.radius = {rad, rad, rad, rad}
		n.style.bg = form_bg(ctx)
		n.style.color = form_ink(ctx)
		n.style.font_size = 14
		n.style.line_height = 20.0 / 14.0
		n.style.line_height_px = false
		n.style.transition = {.Colors}
		n.style.duration_ms = 120
		if st.focused && .Disabled not_in flags {
			n.style.ring_w = 2
			n.style.ring_color = acc
		} else if st.hovered && .Disabled not_in flags {
			n.style.ring_w = 1
			n.style.ring_color = fade(form_ink(ctx), 0.28)
		} else {
			n.style.ring_w = 1
			n.style.ring_color = form_border(ctx)
		}
		n.style.ring_color_set = true
		if .Disabled in flags {
			n.style.opacity = 0.5
		}
		had_default_ring = true
	}
	apply_class_override(ctx, idx, class, had_default_ring)
	if had_default_ring && n.style.width != prev_w && n.style.min_w == prev_min_w {
		n.style.min_w = AUTO
	}

	if .Disabled in flags && n.style.cursor == .Auto {
		n.style.cursor = .Not_Allowed
	} else if n.style.cursor == .Auto {
		n.style.cursor = .Text
	}
	if n.style.overflow_x == .Visible {
		n.style.overflow_x = .Hidden
	}
	if n.style.display == .Block {
		n.style.display = .Flex
		n.style.align_items = .Center
	}
	if n.style.position == .Static {
		n.style.position = .Relative
	}

	res.id = n.id
	res.focused = st.focused && .Disabled not_in flags

	s := string(buf[:])
	ed.cursor = snap_utf8_offset(s, ed.cursor)
	ed.anchor = snap_utf8_offset(s, ed.anchor)

	// Focus entry: Tab selects all text; programmatic focus places caret at end.
	if st.focused && !ed.was_focused {
		ed.blink_t = ctx.time
		ed.typing = false
		if ctx.focus_visible && len(s) > 0 {
			ed.anchor = 0
			ed.cursor = len(s)
		} else if !st.pressed_now {
			ed.cursor = len(s)
			ed.anchor = len(s)
		}
	}
	ed.was_focused = st.focused

	in_ := &ctx.input
	style_copy := n.style

	if st.focused && .Disabled not_in flags {
		ctx.text_input_wanted = true
		ctx.text_input_rect = st.rect
		shift := .Shift in in_.mods
		ctrl := .Ctrl in in_.mods
		super := .Super in in_.mods
		alt := .Alt in in_.mods
		cmd := ctrl || super
		word_mod := ctrl || alt
		lo := min(ed.cursor, ed.anchor)
		hi := max(ed.cursor, ed.anchor)

		delete_sel :: proc(buf: ^[dynamic]u8, ed: ^Edit_State) -> bool {
			lo := min(ed.cursor, ed.anchor)
			hi := max(ed.cursor, ed.anchor)
			if lo == hi {
				return false
			}
			remove_range(buf, lo, hi)
			ed.cursor = lo
			ed.anchor = lo
			return true
		}
		move :: proc(ed: ^Edit_State, to: int, shift: bool) {
			ed.cursor = to
			if !shift {
				ed.anchor = to
			}
			ed.typing = false
		}

		k := in_.keys_pressed
		if cmd && .Z in k {
			if shift {
				res.changed = edit_redo(buf, ed) || res.changed
			} else {
				res.changed = edit_undo(buf, ed) || res.changed
			}
		} else if cmd && .Y in k {
			res.changed = edit_redo(buf, ed) || res.changed
		}
		s = string(buf[:])
		lo = min(ed.cursor, ed.anchor)
		hi = max(ed.cursor, ed.anchor)

		if cmd && .A in k {
			ed.anchor = 0
			ed.cursor = len(s)
			ed.typing = false
		}
		if cmd && (.C in k || .X in k) && lo != hi && .Password not_in flags {
			if ctx.clipboard_set != nil {
				ctx.clipboard_set(s[lo:hi])
			}
			if .X in k {
				edit_push_undo(ed, s)
				res.changed = delete_sel(buf, ed) || res.changed
				ed.typing = false
			}
		}
		if cmd && .V in k && ctx.clipboard_get != nil {
			clip := edit_sanitize_paste(ctx.clipboard_get(context.temp_allocator))
			if clip != "" {
				edit_push_undo(ed, string(buf[:]))
				delete_sel(buf, ed)
				inject_at(buf, ed.cursor, ..transmute([]u8)clip)
				ed.cursor += len(clip)
				ed.anchor = ed.cursor
				ed.typing = false
				res.changed = true
			}
		}
		if len(in_.text) > 0 && !cmd {
			if !ed.typing {
				edit_push_undo(ed, string(buf[:]))
			}
			delete_sel(buf, ed)
			inject_at(buf, ed.cursor, ..transmute([]u8)in_.text)
			ed.cursor += len(in_.text)
			ed.anchor = ed.cursor
			ed.typing = true
			res.changed = true
		}
		s = string(buf[:])
		if .Backspace in k {
			if ed.cursor != ed.anchor {
				edit_push_undo(ed, s)
				_ = delete_sel(buf, ed)
				ed.typing = false
				res.changed = true
			} else if ed.cursor > 0 {
				edit_push_undo(ed, s)
				from := super ? 0 : (word_mod ? word_left(s, ed.cursor) : prev_rune_offset(s, ed.cursor))
				remove_range(buf, from, ed.cursor)
				ed.cursor = from
				ed.anchor = from
				ed.typing = false
				res.changed = true
			}
		}
		s = string(buf[:])
		if .Delete in k {
			if ed.cursor != ed.anchor {
				edit_push_undo(ed, s)
				_ = delete_sel(buf, ed)
				ed.typing = false
				res.changed = true
			} else if ed.cursor < len(s) {
				edit_push_undo(ed, s)
				to := word_mod ? word_right(s, ed.cursor) : next_rune_offset(s, ed.cursor)
				remove_range(buf, ed.cursor, to)
				ed.typing = false
				res.changed = true
			}
		}
		s = string(buf[:])
		lo = min(ed.cursor, ed.anchor)
		hi = max(ed.cursor, ed.anchor)
		if .Left in k {
			if super {
				move(ed, 0, shift)
			} else if lo != hi && !shift {
				move(ed, lo, false)
			} else {
				move(ed, word_mod ? word_left(s, ed.cursor) : prev_rune_offset(s, ed.cursor), shift)
			}
		}
		if .Right in k {
			if super {
				move(ed, len(s), shift)
			} else if lo != hi && !shift {
				move(ed, hi, false)
			} else {
				move(ed, word_mod ? word_right(s, ed.cursor) : next_rune_offset(s, ed.cursor), shift)
			}
		}
		if .Home in k {
			move(ed, 0, shift)
		}
		if .End in k {
			move(ed, len(s), shift)
		}
		if .Enter in k {
			res.submitted = true
		}
		if k != {} || len(in_.text) > 0 {
			ed.blink_t = ctx.time
		}
	}
	s = string(buf[:])
	ed.cursor = snap_utf8_offset(s, ed.cursor)
	ed.anchor = snap_utf8_offset(s, ed.anchor)

	// Build display string (masked bullets for .Password) and byte-offset mapping.
	display := s
	plain_offs: []int
	if .Password in flags && len(s) > 0 {
		rc := utf8.rune_count(s)
		po := make([]int, rc + 1, context.temp_allocator)
		b := strings.builder_make(context.temp_allocator)
		k := 0
		for _, off in s {
			po[k] = off
			strings.write_rune(&b, '\u2022')
			k += 1
		}
		po[rc] = len(s)
		display = strings.to_string(b)
		plain_offs = po
	}

	disp_offsets, xs := caret_stops(&ctx.fonts, &ctx.theme, display, &style_copy)
	stop_to_plain := proc(plain_offs: []int, disp_offsets: []int, stop: int) -> int {
		offs := len(plain_offs) > 0 ? plain_offs : disp_offsets
		return offs[clamp(stop, 0, len(offs) - 1)]
	}
	plain_to_stop := proc(plain_offs: []int, disp_offsets: []int, off: int) -> int {
		if len(plain_offs) > 0 {
			return stop_for_offset(plain_offs, off)
		}
		return stop_for_offset(disp_offsets, off)
	}

	lh := line_height_px(&style_copy)
	push_scope(ctx, idx)
	inner_idx := open_node(ctx, .Box, "relative flex min-w-0 flex-1 items-center overflow-hidden", {.No_Hit}, loc)
	ctx.nodes[inner_idx].style.min_h = px(lh)
	inner_rect := ctx.nodes[inner_idx].state.rect
	if inner_rect.w <= 0 && st.rect.w > 0 {
		pb := pad_border(&style_copy)
		inner_rect = {st.rect.x + pb[3], st.rect.y + pb[0], max(0, st.rect.w - pb[1] - pb[3]), max(0, st.rect.h - pb[0] - pb[2])}
	}

	// Pointer caret positioning & selection (click, Shift+click, double-click word, triple-click all, drag).
	if .Disabled not_in flags {
		if st.pressed_now {
			stop := stop_at_x(xs, in_.mouse.x - inner_rect.x + ed.scroll_x)
			off := stop_to_plain(plain_offs, disp_offsets, stop)
			switch {
			case in_.click_count >= 3:
				ed.anchor = 0
				ed.cursor = len(s)
				ed.drag_multi = true
			case in_.click_count == 2:
				if .Password in flags {
					ed.anchor = 0
					ed.cursor = len(s)
				} else {
					ed.anchor = word_left(s, off)
					ed.cursor = word_right(s, off)
				}
				ed.drag_multi = true
			case .Shift in in_.mods:
				ed.cursor = off
				ed.drag_multi = false
			case:
				ed.cursor = off
				ed.anchor = off
				ed.drag_multi = false
			}
			ed.dragging = true
			ed.typing = false
			ed.blink_t = ctx.time
		} else if st.active && ed.dragging && !ed.drag_multi {
			stop := stop_at_x(xs, in_.mouse.x - inner_rect.x + ed.scroll_x)
			ed.cursor = stop_to_plain(plain_offs, disp_offsets, stop)
			ed.blink_t = ctx.time
		}
		if !st.active {
			ed.dragging = false
			ed.drag_multi = false
		}
	}

	cursor_stop := plain_to_stop(plain_offs, disp_offsets, ed.cursor)
	anchor_stop := plain_to_stop(plain_offs, disp_offsets, ed.anchor)
	cursor_x := xs[clamp(cursor_stop, 0, len(xs) - 1)]
	anchor_x := xs[clamp(anchor_stop, 0, len(xs) - 1)]

	inner_w := inner_rect.w
	if inner_w > 4 {
		if cursor_x - ed.scroll_x > inner_w - 2 {
			ed.scroll_x = cursor_x - inner_w + 2
		}
		if cursor_x - ed.scroll_x < 0 {
			ed.scroll_x = cursor_x
		}
		ed.scroll_x = clamp(ed.scroll_x, 0, max(0, xs[len(xs) - 1] - inner_w + 2))
	}

	push_scope(ctx, inner_idx)
	{
		if st.focused && .Disabled not_in flags && ed.cursor != ed.anchor {
			acc := style_copy.accent_set ? style_copy.accent : form_accent(ctx)
			sel_col := style_copy.selection_set ? style_copy.selection_bg : form_selection(ctx, acc)
			x0 := min(cursor_x, anchor_x) - ed.scroll_x
			x1 := max(cursor_x, anchor_x) - ed.scroll_x
			el("absolute", {.No_Hit}, loc)
			ss := last_style()
			ss.inset = {pct(50), AUTO, AUTO, px(x0)}
			ss.translate = {px(0), pct(-50)}
			ss.width = px(max(x1 - x0, 1))
			ss.height = px(lh + 2)
			ss.radius = {2, 2, 2, 2}
			ss.bg = sel_col
		}

		show := display
		if len(display) == 0 && placeholder != "" {
			show = placeholder
		}
		text(show, "whitespace-pre", {.No_Hit}, loc)
		ts := last_style()
		if len(display) == 0 {
			ts.color = style_copy.placeholder_set ? style_copy.placeholder : form_muted(ctx)
		}
		ts.margin[3] = -ed.scroll_x

		if st.focused && .Disabled not_in flags {
			// Blinking needs a frame at each edge, not a full-rate loop
			phase := math.mod(max(ctx.time - ed.blink_t, 0), 1.06)
			if !ctx.steady_caret {
				edge := ctx.time + (phase < 0.53 ? 0.53 : 1.06) - phase
				ctx.wake_at = ctx.wake_at > 0 ? min(ctx.wake_at, edge) : edge
			}
			if ctx.steady_caret || phase < 0.53 {
				acc := style_copy.accent_set ? style_copy.accent : form_accent(ctx)
				el("absolute", {.No_Hit}, loc)
				cs := last_style()
				cs.width = px(1.5)
				cs.height = px(lh)
				cs.inset = {pct(50), AUTO, AUTO, px(cursor_x - ed.scroll_x)}
				cs.translate = {px(0), pct(-50)}
				cs.radius = {1, 1, 1, 1}
				cs.bg = style_copy.caret_set ? style_copy.caret : acc
			}
		}
	}
	pop_scope(ctx)
	pop_scope(ctx)
	ctx.last_idx = idx
	return
}

// ---------------------------------------------------------------------------
// Debug dump (used by the control CLI)
// ---------------------------------------------------------------------------

// Writes the current tree (as of the last end_frame) as JSON lines into sb.
debug_tree :: proc(ctx: ^Context, sb: ^strings.Builder, max_depth := 64) {
	strings.write_string(sb, "[")
	first := true
	walk :: proc(ctx: ^Context, ni: i32, depth: int, max_depth: int, sb: ^strings.Builder, first: ^bool) {
		if depth > max_depth {
			return
		}
		n := &ctx.nodes[ni]
		if n.style.display == .None {
			return
		}
		if !first^ {
			strings.write_string(sb, ",")
		}
		first^ = false
		txt := ""
		if n.para >= 0 {
			pr := &ctx.paras[n.para]
			b := strings.builder_make(context.temp_allocator)
			for sp in pr.spans {
				strings.write_string(&b, sp.text)
			}
			txt = strings.to_string(b)
		}
		fmt.sbprintf(sb, `{{"i":%d,"d":%d,"id":"%x","k":"%v","x":%.1f,"y":%.1f,"w":%.1f,"h":%.1f`, ni, depth, u64(n.id), n.kind, n.rect.x, n.rect.y, n.rect.w, n.rect.h)
		if n.class != "" {
			strings.write_string(sb, `,"c":`)
			json_str(sb, n.class)
		}
		if txt != "" {
			strings.write_string(sb, `,"t":`)
			json_str(sb, txt)
		}
		if n.state != nil && n.state.hovered {
			strings.write_string(sb, `,"hover":true`)
		}
		if n.state != nil && n.state.focused {
			strings.write_string(sb, `,"focus":true`)
		}
		strings.write_string(sb, "}")
		for c := n.first; c >= 0; c = ctx.nodes[c].next {
			walk(ctx, c, depth + 1, max_depth, sb, first)
		}
	}
	if len(ctx.nodes) > 0 {
		walk(ctx, 0, 0, max_depth, sb, &first)
	}
	strings.write_string(sb, "]")
}

json_str :: proc(sb: ^strings.Builder, s: string) {
	strings.write_byte(sb, '"')
	for r in s {
		switch r {
		case '"':
			strings.write_string(sb, `\"`)
		case '\\':
			strings.write_string(sb, `\\`)
		case '\n':
			strings.write_string(sb, `\n`)
		case '\t':
			strings.write_string(sb, `\t`)
		case:
			if r < 0x20 {
				fmt.sbprintf(sb, `\u%04x`, r)
			} else {
				strings.write_rune(sb, r)
			}
		}
	}
	strings.write_byte(sb, '"')
}

// Finds the first node whose text contains `needle` (case-insensitive). Returns its center.
find_text :: proc(ctx: ^Context, needle: string, nth := 0, exact := false) -> (center: [2]f32, ok: bool) {
	lower := strings.to_lower(needle, context.temp_allocator)
	count := 0
	for &n, i in ctx.nodes {
		if n.para < 0 || n.style.display == .None || n.style.visibility != .Visible || n.rect.w <= 0 || n.opacity <= 0.01 {
			continue
		}
		_ = i
		pr := &ctx.paras[n.para]
		b := strings.builder_make(context.temp_allocator)
		for sp in pr.spans {
			strings.write_string(&b, sp.text)
		}
		t := strings.to_lower(strings.to_string(b), context.temp_allocator)
		if (exact && strings.trim_space(t) == lower) || (!exact && strings.contains(t, lower)) {
			if count == nth {
				c := [2]f32{n.rect.x + n.rect.w / 2, n.rect.y + n.rect.h / 2}
				return xform_apply(n.xform, c), true
			}
			count += 1
		}
	}
	return {}, false
}
