# vinland-ui

A utility-first UI framework for [Odin](https://odin-lang.org). Write UI in Odin, style it with
Tailwind CSS class names that resolve through design tokens, and let a small GPU renderer draw it
at your display's real pixel density.

[![Showroom tour — search palette, interactive forms, dark mode, vector canvas, and game UI](docs/showroom-demo.gif)](docs/showroom-demo.mp4)

> Full-resolution interactive tour: [`docs/showroom-demo.mp4`](docs/showroom-demo.mp4) (`1280×800`, ~15s at 24 fps)

| Light mode (`showcase`) | Dark mode (`forms`) |
|---|---|
| ![Showroom, light](docs/showroom-light.png) | ![Showroom, dark](docs/showroom-dark.png) |

| Vector canvas & charts | Game UI (bevels & textures) |
|---|---|
| ![Showroom, canvas & charts](docs/showroom-canvas.png) | ![Showroom, game UI](docs/showroom-game-ui.png) |

```odin
if ui.div("flex items-center gap-4 rounded-xl bg-white p-6 shadow-lg ring-1 ring-gray-950/5 dark:bg-gray-900") {
    ui.icon(IC.sparkles, "size-6 text-violet-500")
    if ui.div() {
        ui.text("Ship it natively", "font-semibold text-gray-950 dark:text-white")
        ui.text("One binary, no webview, sharp text.", "text-sm text-gray-500")
    }
    if ui.button("Get started", "ml-auto rounded-lg bg-violet-600 px-3 py-2 text-sm font-semibold text-white hover:bg-violet-500") {
        start()
    }
}
```

## Why

Native Odin tools and games deserve UI that holds up next to a good web app. Most immediate-mode
UI libraries look "programmer art" because of two things: text and taste. vinland-ui fixes the
first in the renderer and hands the second to a vocabulary people already know.

- **Crisp text.** Glyphs are rasterized at the exact physical size (font size × display scale),
  positioned with 1/4-pixel precision and snapped to whole-pixel baselines. Windows use SDL3
  high-density mode, so fractional scales such as 1.25 or 1.333 render natively instead of being
  stretched by the compositor. Icons go through the same rasterizer.
- **Tailwind vocabulary.** `flex`, `gap-4`, `rounded-xl`, `shadow-lg`, `hover:bg-sky-600`,
  `dark:text-white`, `md:grid-cols-3`, `group-hover:`, `bg-linear-to-r from-violet-500 to-fuchsia-500`.
  The palette and scales are Tailwind CSS v4's.
- **Design tokens.** Every utility resolves through a `Theme` (colors, spacing, radii, shadows,
  type, breakpoints...). Tokens can carry light and dark values and can be loaded from JSON, so an
  app can be re-skinned without touching component code.
- **Unstyled layout, themed forms.** A `ui.div` is an empty box. Form controls (`text_input`,
  `checkbox`, `radio`, `toggle`, `slider`) ship with theme-aware defaults and full desktop
  keyboard/pointer interactions, and customize with utility classes or `.Unstyled`.
- **Real layout.** Block flow, flexbox (grow/shrink/wrap/auto margins), grid (fr/px/auto tracks,
  spans), absolute/fixed positioning, scroll containers.
- **Vector canvas.** `ui.canvas` boxes draw charts, meters and dials with GPU primitives
  (`draw_line`, `draw_polyline`, `draw_arc`, `draw_area`, `draw_circle`, `draw_glow`), anti-aliased by SDF.
- **Particles.** Sparks, embers, rain and confetti on a canvas (`particles_flow`, `particles_burst`):
  fixed-size pools, repeatable for a given seed, one GPU instance per particle.
- **Fast.** Idle apps sleep; one instanced draw call per frame; a full mixing-desk UI renders in
  about 2 ms.
- **Game UI.** Ornate geometry (`corner-bevel`, `corner-scoop`, `corner-notch`, `corner-t-arch`),
  textured fills (`bg-tex-hammered bg-tile-96`) from procedural materials (`vui/materials`), a game
  icon set and display fonts, and embeddable renderers so a HUD runs inside a game that owns
  its window and frame loop: `vui/sdlgpu` (the game's own SDL3 GPU render pass, Metal/Vulkan),
  `vui/gl` and the `vui/raylib` bridge (OpenGL/raylib games).
- **Optional hot reload.** `vui-hot my_app` rebuilds on save and swaps the code into the running
  window in about 2 ms on top of the ~1 s compile, keeping the window, widget state and the
  globals you `app.keep` (migrated field by field when their types change). Compile errors draw
  over the still-running app; crashes roll back. A plain `odin build` is unchanged and never
  needs it.
- **Agent-drivable.** Apps expose a local control port; `vui-ctl` clicks, types, scrolls, resizes,
  toggles dark mode, dumps the element tree and takes screenshots. An agent skill ships in
  [`skills/vinland-ui`](skills/vinland-ui/SKILL.md) (symlinked at `.agents/skills/vinland-ui`).

Inspired by Jetpack Compose (UI in the host language), Flutter (own the renderer), Quickshell
(small, animated desktop UI) and Tailwind CSS (the vocabulary).

## Quick start

Requirements: Odin `dev-2026-12` or newer (the version it is developed with is in [`.tool-versions`](.tool-versions)), SDL3 development files, Metal (macOS) or Vulkan (Linux), or OpenGL 3.3 (automatic fallback).

```bash
git clone https://github.com/WilsonNet/vinland-ui
cd vinland-ui
./build.sh            # build/showroom, build/vui-ctl, build/vui-test, build/vui-hot, build/hello, build/counter
./build/showroom      # the documentation app
```

A first window:

```odin
package my_app

import ui "vinland:vui"
import "vinland:vui/app"
import "vinland:vui/fonts"

main :: proc() {
    ctx: ui.Context
    ui.init(&ctx)
    defer ui.destroy(&ctx)
    fonts.register(&ctx)

    a: app.App
    if !app.init(&a, {title = "Hello", size = {960, 640}, control_port = 7420}, &ctx) do return
    defer app.shutdown(&a)

    for app.next_frame(&a) {
        if ui.div("flex h-full items-center justify-center bg-white dark:bg-gray-950") {
            ui.text("Hello from Odin", "text-4xl font-semibold tracking-tight text-gray-950 dark:text-white")
        }
        app.end_frame(&a)
    }
}
```

```bash
odin build my_app -collection:vinland=path/to/vinland-ui
```

The same app can be written as an `app.Program`: `app.run` owns the context, window and loop,
behaves identically in a normal build, and is what lets hot reload keep the window open:

```odin
State :: struct { count: int }
s: State

main :: proc() {
    app.run({
        config = {title = "Counter", size = {480, 320}},
        setup  = proc(a: ^app.App) { fonts.register(a.ctx); app.keep(&s) },   // every load
        init   = proc(a: ^app.App) { s.count = 0 },                            // once per window
        frame  = proc(a: ^app.App) {
            if ui.button(fmt.tprintf("Clicked %d times", s.count), "rounded-lg bg-sky-600 px-4 py-2 text-white") {
                s.count += 1
            }
        },
    })
}
```

## Hot reload (optional)

Odin builds fast, so rebuilding by hand works fine. Hot reload is for when you also want to keep
what the running app is showing: the page you navigated to, a form, the scroll position, dark mode.

```bash
./build/vui-hot examples/counter                  # edit examples/counter/main.odin, save
./build/vui-hot showroom -- --page=colors         # app args after --
VUI_HIDDEN=1 VUI_PORT=7421 ./build/vui-hot my_app # sandboxed, for agents and tests
```

`vui-hot` watches the package, every local package it imports and every `#load`-ed file
(polling with content hashes: atomic saves are coalesced and a save without changes never
rebuilds), builds the package as a shared library and tells a runner process to swap it in. The
window, GPU device, `ui.Context` (scroll offsets, focus, text edits, caches) and every
`app.keep(&global)` survive. When a kept type changes, the value is migrated: fields matched by
name, sizes of integers and floats converted, new fields defaulted, incompatible ones reset, and
the result is listed in `vui-ctl info` under `hot.notes`.

When something breaks, the app keeps running: a compile error leaves the previous build live with
the compiler output drawn over it; a build that crashes right after loading is rolled back; a
crash loop stops respawning until the next save; an edit during a build cancels the stale compile.
Old builds stay mapped (live state can point at their string literals and code) but each one
releases its scratch arenas on hand-off and the kernel may drop its pages.

Measured on the showroom (16 cores, Linux, sandboxed): save to new code live **1.3 to 1.4 s**,
of which the compile is 1.1 to 1.2 s and the swap **about 2 ms**; a traditional rebuild and
relaunch takes about 1.35 s and loses the state. Watching costs about 0.4% of one core. Details,
methodology and the design research: [tools/vui-hot/BENCHMARKS.md](tools/vui-hot/BENCHMARKS.md).
Tests: `python3 tests/hot/test_hot.py` (37 end-to-end cases, positive and negative) and
`odin test tests` (fingerprints, migration, watcher, protocol).

## Website

https://wilsonnet.github.io/vinland-ui/ is the showroom published as a static site that mirrors
the desktop app (same sidebar, hatched gutters, previews and code panels): every page's text,
tables and code are real HTML, previews are screenshots captured from the native showroom
(light and dark), and the component showcase and the particles run live through WebAssembly + WebGL2.

```bash
./build.sh release
python3 tools/site/build.py build/site        # sandboxed capture + HTML into build/site
# validate with Playwright, then publish build/site to the gh-pages branch
```

GitHub Pages serves the `gh-pages` branch. (`website/` holds an experimental Astro Starlight
version that is not deployed.)

## The showroom

`showroom/` is the documentation: every Tailwind docs page plus guides (Elements, Forms & inputs,
Layout, Canvas, Game UI, Testing), each with its class reference and live examples whose code is the
real source cut from the showroom files. Search with Ctrl+K, toggle dark mode from the top bar.

## Driving an app from the terminal

```bash
VUI_HIDDEN=1 VUI_SCALE=2 ./build/showroom &      # offscreen, 2x
./build/vui-ctl nav page=box-shadow
./build/vui-ctl dark on
./build/vui-ctl screenshot shadow.png
./build/vui-ctl click-text "Show all"
./build/vui-ctl tree 6
```

See `vui-ctl --help` and the "Agent skill & CLI" page in the showroom.

Input from `vui-ctl` is injected inside the app: pointer commands never warp or
click the real OS pointer, never raise the window and never request focus. For a
visible window that must not disturb the user (gaming, calls, another editor),
start the app with `VUI_BACKGROUND=1`: the window is mapped without activation
and with SDL's non-focusable hint (and `SDL_MAC_BACKGROUND_APP=1` on macOS so no
Dock icon or focus steal occurs). X11 window managers and macOS honor those hints;
Wayland has no togglable focus flag, so the compositor still decides — use a no-focus
window rule there, or `VUI_HIDDEN=1`, which is the only hard
no-desktop-contact guarantee. `vui-ctl info` reports `background`, `focusable`,
`keyboard_focus`, `mouse_inside`, `pointer_synthetic` and `video_driver` so a
test can assert what actually happened. When a flow really needs the OS window —
native file dialog, IME, human takeover — use `vui-ctl foreground`; on Wayland
the compositor may refuse to make an existing surface focusable, so restart
without `VUI_BACKGROUND=1` if the response says it could not.
`vui-ctl background` returns to non-focusable driving afterward.

## End-to-end tests (`vui-test`)

Playwright-style suites for any vinland-ui app: launch, click by text, drag, type, assert on the
element tree, take screenshots and diff them against baselines, with an HTML report.

```
# tests/e2e/showroom.vt
app ../../build/showroom
baselines baselines

test "navigate to canvas page"
  click "Canvas & charts"
  expect-text "Drawing primitives"
  expect-class "Canvas & charts" text-accent
  expect-frame-ms 40
  screenshot canvas
```

```bash
./build/vui-test tests/e2e/showroom.vt            # --update rewrites baselines
```

`scripts/check-background.sh` proves the background-input guarantee on a real
X11 window under Xvfb: the window is mapped and not active, `vui-ctl click-text`
leaves the OS pointer untouched, and `foreground`/`background` round-trip. The
script unsets `WAYLAND_DISPLAY` and forces `SDL_VIDEO_DRIVER=x11`; without that,
SDL would prefer the user's live Wayland compositor even inside Xvfb.

**Headless runs cannot touch your desktop.** On Linux, `VUI_HIDDEN=1` (used by `vui-test`, agents and the
site generator) runs on SDL's offscreen video driver with Mesa's llvmpipe software rasterizer: no
compositor connection, no GPU memory, no `/dev/dri` handles, the same isolation headless browsers
get from SwiftShader. The app refuses to start headless on a hardware renderer, and `vui-test`
refuses to drive an app that is not sandboxed. On macOS, where Mesa offscreen GL is unavailable,
`VUI_HIDDEN=1` sets `SDL_MAC_BACKGROUND_APP=1` with a hidden Cocoa window rendering offscreen via
Metal (or OpenGL fallback) without mapping a window or Dock icon. The runner also owns `VUI_HIDDEN`,
`SDL_VIDEO_DRIVER` and the display variables: a suite's `env` cannot override them, so a test
cannot accidentally map a window on the live desktop. `VUI_HIDDEN_GPU=1` opts into the GPU
deliberately on Linux.
Visible windows keep at most one frame in flight on the GPU, and occluded windows are paced.

Why this matters: on APUs with a small VRAM carveout (e.g. Radeon 680M, 2 GB), an app that queues
GPU work faster than it retires can fill VRAM until the compositor cannot pin its scanout buffer
(`amdgpu: Not enough memory for command submission`, `prepare_fb bind failed: -ENOSPC`) and
crashes. For deliberate GPU benchmarks, wrap the run in the watchdog:

```bash
tools/gpu-guard.sh --limit 150 -- env VUI_HIDDEN=1 VUI_HIDDEN_GPU=1 ./build/showroom
# gpu-guard: vram carveout 2048 MB | start 1003 MB | after warmup 1134 MB | peak 1134 MB (+131) | OK
```

Measured (tracker, continuous rendering, 1770×1140): GPU 1.1 ms/frame with flat memory
(+115 MB, 800 frames); sandboxed llvmpipe 5 ms/frame with zero GPU memory.

## Layout of the repo

| Path | |
|---|---|
| `vui/` | core: tree builder, utility parser, tokens, layout, text, paint |
| `vui/rail/` | Railway HUD kit: cab gauges, controller ladder, line strip, stopping tape, signal lamps, station boards |
| `vui/app/` | SDL3 host (Metal on macOS and Vulkan on Linux via SDL GPU, OpenGL 3.3 fallback) and control server |
| `vui/fonts/` | embedded Inter, IBM Plex Mono, Source Serif 4 (OFL) |
| `vui/icons/` | Heroicons (MIT) |
| `tools/vui-ctl/` | control CLI |
| `tools/vui-test/` | end-to-end test runner (suites in `tests/e2e/`) |
| `vui/hot/` | hot reload core shared by the runner and apps: host ABI, type fingerprints, state migration, watcher |
| `tools/vui-hot/` | hot reload supervisor and runner (`vui-hot`) |
| `examples/` | `hello` (classic loop), `counter` (`app.Program`, hot-reloadable) |
| `tools/gen/` | generators for the palette, icons and reference tables |
| `showroom/` | documentation app |
| `skills/vinland-ui/` | skill for coding agents |

## Used by

- [tracker](https://github.com/WilsonNet/tracker): a keyboard-first multitrack recorder; its
  whole window (track strips, knobs, meters, FX rack graphs) is vinland-ui.
- [tabmaster-2000](https://github.com/WilsonNet/tabmaster-2000): a keyboard-driven guitar and
  music practice workstation for YouTube tab videos (loop ruler, library drawer, bookmarks,
  modal forms, and an embedded `libmpv` video stage).

## Status

Early (v0.1). Linux (Vulkan / OpenGL 3.3) and macOS (Metal / OpenGL 3.3) are tested and supported;
Windows is untested — see [PLATFORMS.md](PLATFORMS.md) for the backend matrix and cross-OS
verification checklist. Not yet rendered: blur and backdrop filters, blend modes, masks, 3D
transforms, multi-font fallback for missing glyphs, complex-script shaping (Latin text with kerning
is supported). Unsupported utilities parse without errors and are listed by `vui-ctl info` when
unknown.

## License

MIT. Bundled fonts are under the SIL Open Font License; Heroicons and the Tailwind-derived palette
and scales are MIT. See [LICENSE](LICENSE).
