package showroom

import "core:fmt"
import "core:strings"
import ui "../vui"

page_forms :: proc() {
	para("Form controls (`ui.text_input`, `ui.checkbox`, `ui.radio`, `ui.toggle`, and `ui.slider`) ship with clean, theme-aware defaults and full desktop interaction out of the box. Override any part with utility classes, or pass `{.Unstyled}` when building completely custom chrome.")
	ref_table({
		{"ui.text_input(&buf, class, placeholder, flags)", "single-line field editing a [dynamic]u8; returns {id, changed, submitted, focused}"},
		{"ui.checkbox(&val, label, class, flags)", "toggles *val on click/Space/Enter; returns changed: bool"},
		{"ui.radio(&val, option, label, class, flags)", "selects option into *val; returns changed: bool"},
		{"ui.toggle(&val, label, class, flags)", "pill switch toggling *val; returns changed: bool"},
		{"ui.slider(&val, lo, hi, class, fill, thumb, step, flags)", "horizontal slider with drag and arrow/Home/End keys"},
	})

	h2("Text inputs out of the box")
	para("With an empty or minimal class string, `ui.text_input` reads your theme's `surface`, `border`, `ink`, `ink-muted`, and `accent` tokens. Pass `{.Password}` to mask characters or `{.Disabled}` to lock the field.")
	if example() {
		if ui.div("flex w-full max-w-sm flex-col gap-3") {
			ui.text_input(&s.demo.form_name, "w-full", "Full name")
			ui.text_input(&s.demo.form_pass, "w-full", "Password", {.Password})
			ui.text_input(&s.demo.form_disabled, "w-full", "Disabled", {.Disabled})
		}
	}

	h2("Customizing text inputs")
	para("Layer Tailwind utilities on top of the defaults (`caret-*`, `selection:bg-*`, `focus:ring-*`, `border-*`), or pass `{.Unstyled}` inside a custom wrapper for leading icons and command bars.")
	if example() {
		if ui.div("flex w-full max-w-sm flex-col gap-3") {
			ui.text_input(&s.demo.form_custom, "w-full caret-pink-500 selection:bg-pink-500/25 focus:ring-pink-500", "Custom caret & selection…")
			ui.text_input(&s.demo.form_border, "w-full border-2 border-gray-300 focus:border-emerald-500 dark:border-white/15", "Border-only override")
			if ui.div("flex items-center gap-2.5 rounded-full bg-gray-100 px-3.5 py-2 ring-1 ring-gray-950/10 focus-within:ring-2 focus-within:ring-violet-500 dark:bg-white/5 dark:ring-white/15") {
				ui.icon(IC.magnifying_glass, "size-4 shrink-0 text-gray-400")
				ui.text_input(&s.demo.form_search, "min-w-0 flex-1 text-sm text-ink placeholder:text-gray-400", "Search with {.Unstyled}…", {.Unstyled})
			}
		}
	}

	h2("Checkboxes, radios and toggles")
	para("Boolean and choice controls work with zero classes and honor `accent-<color>` for custom highlight colors.")
	if example() {
		if ui.div("grid w-full max-w-md grid-cols-1 gap-6 sm:grid-cols-2") {
			if ui.div("flex flex-col gap-3") {
				ui.checkbox(&s.demo.form_agree, "Accept terms")
				ui.checkbox(&s.demo.checked[3], "Emerald accent", "accent-emerald-500")
				ui.toggle(&s.demo.form_notify, "Email alerts", "accent-sky-500")
				ui.checkbox(&s.demo.checked[0], "Disabled option", "", {.Disabled})
			}
			if ui.div("flex flex-col gap-3") {
				for label, i in ([]string{"Starter", "Pro", "Studio"}) {
					ui.key(label)
					ui.radio(&s.demo.form_plan, i, label, "accent-violet-500")
				}
			}
		}
	}

	h2("Sliders")
	para("`ui.slider` draws a theme-styled track, fill, and thumb automatically when you omit the per-part classes, and still accepts custom track, fill, and thumb classes whenever needed.")
	if example() {
		if ui.div("flex w-full max-w-sm flex-col gap-4") {
			if ui.div("flex flex-col gap-1.5") {
				ui.text(fmt.tprintf("Default theme slider: %.0f%%", s.demo.form_slider), "text-xs font-medium text-gray-600 dark:text-gray-400")
				ui.slider(&s.demo.form_slider, 0, 100, step = 1)
			}
			if ui.div("flex flex-col gap-1.5") {
				ui.text(fmt.tprintf("Custom styled slider: %.0f", s.demo.slider), "text-xs font-medium text-gray-600 dark:text-gray-400")
				ui.slider(&s.demo.slider, 0, 100, "h-2 rounded-full bg-gray-200 dark:bg-white/10", "rounded-full bg-emerald-500", "size-4 rounded-full bg-white shadow ring-2 ring-emerald-500", 1)
			}
		}
	}

	h2("Complete interactive form")
	para("Press `Tab` / `Shift+Tab` to move between controls, type and select text, or press `Enter` inside a text input to submit.")
	if example("p-8", false) {
		if ui.div("w-full max-w-md rounded-xl bg-white p-6 shadow-sm ring-1 ring-gray-950/10 dark:bg-gray-900 dark:ring-white/10") {
			ui.text("Project settings", "text-base font-semibold text-gray-950 dark:text-white")
			ui.text("Configure workspace defaults and notifications.", "mt-1 text-sm text-gray-500 dark:text-gray-400")
			submit := false
			if ui.div("mt-5 flex flex-col gap-4") {
				if ui.div("flex flex-col gap-1.5") {
					ui.text("Project name", "text-sm font-medium text-gray-900 dark:text-gray-100")
					if ui.text_input(&s.demo.form_project, "w-full", "e.g. synth-tracker").submitted {
						submit = true
					}
				}
				if ui.div("flex flex-col gap-1.5") {
					ui.text("Maintainer email", "text-sm font-medium text-gray-900 dark:text-gray-100")
					if ui.text_input(&s.demo.form_email, "w-full", "you@studio.dev").submitted {
						submit = true
					}
				}
				if ui.div("flex items-center justify-between pt-1") {
					ui.toggle(&s.demo.form_notify, "Release alerts")
					ui.checkbox(&s.demo.form_agree, "Public listing")
				}
				if ui.div("flex flex-col gap-2") {
					ui.text(fmt.tprintf("Quality preset: %.0f%%", s.demo.form_slider), "text-sm font-medium text-gray-900 dark:text-gray-100")
					ui.slider(&s.demo.form_slider, 0, 100, step = 5)
				}
			}
			if s.demo.form_saved != "" {
				ui.text(s.demo.form_saved, "mt-4 rounded-md bg-emerald-50 px-3 py-2 text-xs font-medium text-emerald-700 dark:bg-emerald-500/15 dark:text-emerald-300")
			}
			if ui.div("mt-6 flex justify-end gap-2") {
				if ui.button("Reset", "rounded-md px-3 py-2 text-sm font-semibold text-gray-700 hover:bg-gray-100 dark:text-gray-300 dark:hover:bg-white/10") {
					clear(&s.demo.form_project)
					clear(&s.demo.form_email)
					delete(s.demo.form_saved)
					s.demo.form_saved = ""
				}
				if ui.button("Save changes", "rounded-md bg-violet-600 px-3.5 py-2 text-sm font-semibold text-white shadow-xs hover:bg-violet-500 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-violet-600") {
					submit = true
				}
			}
			if submit {
				delete(s.demo.form_saved)
				name := strings.trim_space(string(s.demo.form_project[:]))
				if name == "" {
					name = "Untitled"
				}
				s.demo.form_saved = fmt.aprintf("Saved '%s' (quality %.0f%%)", name, s.demo.form_slider)
			}
		}
	}

	h2("Built-in interactions")
	para("Every `ui.text_input` and form control includes desktop keyboard and pointer behavior without extra app code.")
	ref_table({
		{"Click / Drag / Shift+Click", "places caret at nearest glyph boundary and drags horizontal selection with auto-scroll"},
		{"Double-click / Triple-click", "selects the word under the pointer / selects the entire field"},
		{"Ctrl/Alt + Left / Right / Backspace / Delete", "jumps or deletes across word and path/punctuation boundaries"},
		{"Home / End / Cmd+Left / Cmd+Right", "jumps to start or end of line (extend with Shift)"},
		{"Ctrl/Cmd + A / C / X / V", "select all, copy, cut, and single-line sanitized paste"},
		{"Ctrl/Cmd + Z / Shift+Z / Y", "32-step undo and redo with coalesced typing runs"},
		{"Tab / Shift+Tab", "moves focus in order, selects text on entry, and stays trapped inside fixed modals"},
	})

	h2("Theme tokens for forms")
	para("Define any of these semantic tokens on `ctx.theme` and all default form controls adapt automatically in both light and dark schemes.")
	ref_table({
		{"accent", "focused input ring, caret, checked/active fills, slider progress"},
		{"surface", "input, checkbox, and radio background fill"},
		{"border / rule-strong", "resting border ring on inputs, checkboxes, and radios"},
		{"ink", "typed text and control labels"},
		{"ink-muted / ink-dim", "placeholder text color"},
		{"surface-hi", "off-state toggle and slider track background"},
		{"selection", "optional override for text selection highlight (defaults to translucent accent)"},
	})
}
