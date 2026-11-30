package showroom

import "core:fmt"
import ui "../vui"

page_elements :: proc() {
	para("Every screen in vinland-ui is built from a small set of immediate-mode primitives. Layout containers start unstyled and invisible until you pass utility classes; interaction is queried inline with `ui.clicked()`, `ui.hovered()`, and friends.")
	ref_table({
		{"if ui.div(class, flags) { ... }", "box container; closes automatically at the end of the if block"},
		{"ui.open(class, flags) / ui.close()", "manual container scope for helpers that open on behalf of a caller"},
		{"ui.el(class, flags)", "leaf box with no children: dividers, swatches, bars, spacers"},
		{"ui.text(str, class, flags)", "single-run text element"},
		{"if ui.p(class) { ui.span(str, class) ... }", "paragraph container with styled inline runs"},
		{"ui.icon(handle, class, flags)", "vector icon rasterized at physical pixel density"},
		{"ui.image(img, class, flags)", "raster or external GPU image"},
		{"ui.button(label, class, flags) -> bool", "focusable text button; returns true on click, Enter, or Space"},
		{"ui.canvas(class, draw_proc, data)", "laid-out box drawn with vector primitives"},
	})

	h2("Containers and leaf boxes")
	para("Use `if ui.div(...)` for containers that hold children and `ui.el(...)` for childless boxes such as status dots, dividers, and progress bars.")
	if example() {
		if ui.div("w-full max-w-sm rounded-xl bg-white p-5 shadow-md ring-1 ring-gray-950/5 dark:bg-gray-900 dark:ring-white/10") {
			if ui.div("flex items-center gap-3") {
				ui.el("size-2.5 shrink-0 rounded-full bg-emerald-500")
				ui.text("Build pipeline", "text-sm font-semibold text-gray-950 dark:text-white")
				ui.text("Ready", "ml-auto rounded-full bg-emerald-50 px-2 py-0.5 font-mono text-xs font-medium text-emerald-700 dark:bg-emerald-500/15 dark:text-emerald-300")
			}
			ui.el("my-4 h-px bg-gray-950/5 dark:bg-white/10")
			if ui.div("h-2 w-full overflow-hidden rounded-full bg-gray-100 dark:bg-white/10") {
				ui.el("h-full w-3/4 rounded-full bg-violet-500")
			}
		}
	}

	h2("Text and inline runs")
	para("`ui.text` draws a standalone block of text. When words inside one sentence need different weights, colors, or inline code chips, wrap `ui.span` calls inside `if ui.p(...)`.")
	if example() {
		if ui.div("max-w-md") {
			if ui.p("text-sm/6 text-gray-600 dark:text-gray-300") {
				ui.span("Wrap inline runs inside ")
				ui.span("ui.p", "rounded bg-gray-100 px-1.5 py-0.5 font-mono text-xs font-medium text-gray-950 dark:bg-white/10 dark:text-white")
				ui.span(" so bold words, ")
				ui.span("colored highlights", "font-semibold text-violet-600 dark:text-violet-400")
				ui.span(", and inline code flow together on the same baseline.")
			}
		}
	}

	h2("Buttons and clickable containers")
	para("Use `ui.button` for text buttons. For rich clickable cards or icon buttons, pass `{.Focusable}` and `cursor-pointer` to `ui.div` and check `ui.clicked()`.")
	if example() {
		if ui.div("flex flex-wrap items-center gap-4") {
			if ui.button("Deploy", "rounded-lg bg-violet-600 px-4 py-2 text-sm font-semibold text-white shadow-xs transition hover:bg-violet-500 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-violet-600") {
				s.demo.el_clicks += 1
			}
			if ui.div("group flex cursor-pointer items-center gap-3 rounded-xl bg-white px-4 py-3 ring-1 ring-gray-950/10 transition hover:ring-violet-500 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-violet-600 dark:bg-white/5 dark:ring-white/15", {.Focusable}) {
				ui.icon(IC.sparkles, "size-5 text-violet-600 transition-transform group-hover:scale-110 dark:text-violet-400")
				if ui.div() {
					ui.text("Clickable container", "text-sm font-semibold text-gray-950 dark:text-white")
					ui.text(fmt.tprintf("Activated %d times", s.demo.el_clicks), "text-xs text-gray-500 dark:text-gray-400")
				}
				if ui.clicked() {
					s.demo.el_clicks += 1
				}
			}
		}
	}

	h2("Icons and images")
	para("Icons are SVG paths registered once and rasterized cleanly at any scale; images support `object-cover`, `object-contain`, and `object-fill`.")
	if example() {
		if ui.div("flex items-center gap-6") {
			if ui.div("flex items-center gap-3") {
				ui.icon(IC.bolt, "size-6 text-amber-500")
				ui.icon(IC.heart, "size-6 text-rose-500")
				ui.icon(IC.check_circle, "size-6 text-emerald-500")
			}
			ui.image(DEMO_IMAGE, "h-16 w-28 rounded-lg object-cover ring-1 ring-gray-950/10 dark:ring-white/10")
		}
	}

	h2("Interaction queries")
	para("Query interaction on the innermost open element, or use the `last_*` variants immediately after a leaf call.")
	ref_table({
		{"ui.clicked() / ui.last_clicked()", "true on left-click release over the element (or Space/Enter when focused)"},
		{"ui.clicked_self()", "true only when this element itself was the topmost hit (ideal for modal backdrops)"},
		{"ui.hovered() / ui.last_hovered()", "true while the pointer is inside the element or its descendants"},
		{"ui.active()", "true while the left mouse button is pressed on the element"},
		{"ui.focused()", "true while the element holds keyboard focus"},
		{"ui.double_clicked() / ui.right_clicked()", "true on double-click or right-click release"},
		{"ui.last() / ui.last_style()", "returns the node or mutable Style of the most recently created element"},
	})

	h2("Element flags")
	para("Pass `Elem_Flags` to drive CSS-style variants and widget modes.")
	ref_table({
		{".Selected", "lights up aria-selected: utilities"},
		{".Checked", "lights up checked: utilities"},
		{".Disabled", "lights up disabled:, blocks pointer/focus/input"},
		{".Open", "lights up open: utilities"},
		{".Focusable", "adds the element to Tab focus order and enables Space/Enter activation"},
		{".No_Hit", "ignores pointer hit-testing (same as pointer-events-none)"},
		{".Password", "masks text_input glyphs with bullets and blocks clipboard copy/cut"},
		{".Unstyled", "opts out of default theme chrome on form controls"},
	})

	h2("Identity and persistent state")
	para("Elements are keyed automatically by source location and call occurrence. When items reorder or a helper is called in a loop, pin identity with `ui.key` or `ui.push_id` / `ui.pop_id`, and attach per-element persistent state with `ui.remember`.")
	code(`for item in items {
    ui.key(item.id)
    if ui.div("flex items-center justify-between px-3 py-2", {.Focusable}) {
        ui.text(item.name)
        if ui.clicked() { selected = item.id }
    }
}`)
}
