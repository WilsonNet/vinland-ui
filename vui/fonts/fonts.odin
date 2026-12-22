// Optional embedded font set: Inter (sans), IBM Plex Mono (mono), Source Serif 4 (serif).
// All SIL Open Font License 1.1 (see assets/fonts/*-OFL*). Import this package and call
// fonts.register(&ctx) once; skip it to ship your own fonts via vui.font_register.
package vui_fonts

import "core:os"
import vui ".."

INTER_THIN :: #load("../../assets/fonts/Inter-Thin.ttf")
INTER_EXTRALIGHT :: #load("../../assets/fonts/Inter-ExtraLight.ttf")
INTER_LIGHT :: #load("../../assets/fonts/Inter-Light.ttf")
INTER_REGULAR :: #load("../../assets/fonts/Inter-Regular.ttf")
INTER_MEDIUM :: #load("../../assets/fonts/Inter-Medium.ttf")
INTER_SEMIBOLD :: #load("../../assets/fonts/Inter-SemiBold.ttf")
INTER_BOLD :: #load("../../assets/fonts/Inter-Bold.ttf")
INTER_EXTRABOLD :: #load("../../assets/fonts/Inter-ExtraBold.ttf")
INTER_BLACK :: #load("../../assets/fonts/Inter-Black.ttf")
INTER_ITALIC :: #load("../../assets/fonts/Inter-Italic.ttf")
INTER_MEDIUM_ITALIC :: #load("../../assets/fonts/Inter-MediumItalic.ttf")
INTER_SEMIBOLD_ITALIC :: #load("../../assets/fonts/Inter-SemiBoldItalic.ttf")
INTER_BOLD_ITALIC :: #load("../../assets/fonts/Inter-BoldItalic.ttf")
PLEX_MONO_REGULAR :: #load("../../assets/fonts/IBMPlexMono-Regular.ttf")
PLEX_MONO_ITALIC :: #load("../../assets/fonts/IBMPlexMono-Italic.ttf")
PLEX_MONO_MEDIUM :: #load("../../assets/fonts/IBMPlexMono-Medium.ttf")
PLEX_MONO_SEMIBOLD :: #load("../../assets/fonts/IBMPlexMono-SemiBold.ttf")
PLEX_MONO_BOLD :: #load("../../assets/fonts/IBMPlexMono-Bold.ttf")
SERIF_REGULAR :: #load("../../assets/fonts/SourceSerif4-Regular.ttf")
SERIF_ITALIC :: #load("../../assets/fonts/SourceSerif4-It.ttf")
SERIF_SEMIBOLD :: #load("../../assets/fonts/SourceSerif4-Semibold.ttf")
SERIF_BOLD :: #load("../../assets/fonts/SourceSerif4-Bold.ttf")

register :: proc(ctx: ^vui.Context) {
	f := &ctx.fonts
	vui.font_register(f, "Inter", INTER_REGULAR, 400)
	vui.font_register(f, "Inter", INTER_THIN, 100)
	vui.font_register(f, "Inter", INTER_EXTRALIGHT, 200)
	vui.font_register(f, "Inter", INTER_LIGHT, 300)
	vui.font_register(f, "Inter", INTER_MEDIUM, 500)
	vui.font_register(f, "Inter", INTER_SEMIBOLD, 600)
	vui.font_register(f, "Inter", INTER_BOLD, 700)
	vui.font_register(f, "Inter", INTER_EXTRABOLD, 800)
	vui.font_register(f, "Inter", INTER_BLACK, 900)
	vui.font_register(f, "Inter", INTER_ITALIC, 400, true)
	vui.font_register(f, "Inter", INTER_MEDIUM_ITALIC, 500, true)
	vui.font_register(f, "Inter", INTER_SEMIBOLD_ITALIC, 600, true)
	vui.font_register(f, "Inter", INTER_BOLD_ITALIC, 700, true)
	vui.font_register(f, "IBM Plex Mono", PLEX_MONO_REGULAR, 400)
	vui.font_register(f, "IBM Plex Mono", PLEX_MONO_ITALIC, 400, true)
	vui.font_register(f, "IBM Plex Mono", PLEX_MONO_MEDIUM, 500)
	vui.font_register(f, "IBM Plex Mono", PLEX_MONO_SEMIBOLD, 600)
	vui.font_register(f, "IBM Plex Mono", PLEX_MONO_BOLD, 700)
	vui.font_register(f, "Source Serif 4", SERIF_REGULAR, 400)
	vui.font_register(f, "Source Serif 4", SERIF_ITALIC, 400, true)
	vui.font_register(f, "Source Serif 4", SERIF_SEMIBOLD, 600)
	vui.font_register(f, "Source Serif 4", SERIF_BOLD, 700)
}

// Common system font files with wide Unicode coverage (CJK first, then symbols), probed by
// register_system_fallbacks. Only the first face of a .ttc collection is used.
SYSTEM_FALLBACK_PATHS := [?]string{
	"/usr/share/fonts/noto-cjk/NotoSansCJK-Bold.ttc",
	"/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
	"/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/google-noto-cjk/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/adobe-source-han-sans/SourceHanSansJP-Bold.otf",
	"/System/Library/Fonts/Hiragino Sans GB.ttc",
	"/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc",
	"/System/Library/Fonts/AppleSDGothicNeo.ttc",
	"C:/Windows/Fonts/YuGothB.ttc",
	"C:/Windows/Fonts/msgothic.ttc",
	"C:/Windows/Fonts/malgun.ttf",
	"/usr/share/fonts/noto/NotoSansSymbols2-Regular.ttf",
}

@(private)
system_fallback_data: [dynamic][]u8

// Registers the first available system font from each script group in
// SYSTEM_FALLBACK_PATHS as a glyph fallback, so text in scripts the embedded fonts lack
// (Japanese, Chinese, Korean lyrics and titles) renders instead of disappearing. Safe to
// call more than once; returns how many fallback faces are active.
register_system_fallbacks :: proc(ctx: ^vui.Context, max_faces := 1) -> int {
	when ODIN_OS == .JS || ODIN_OS == .WASI || ODIN_OS == .Freestanding {
		return 0
	}
	if len(ctx.fonts.fallbacks) > 0 {
		return len(ctx.fonts.fallbacks)
	}
	for path in SYSTEM_FALLBACK_PATHS {
		if len(ctx.fonts.fallbacks) >= max_faces {
			break
		}
		if !os.exists(path) {
			continue
		}
		data, err := os.read_entire_file(path, context.allocator)
		if err != nil {
			continue
		}
		if _, ok := vui.font_register_fallback(&ctx.fonts, path, data, 400); ok {
			append(&system_fallback_data, data)
		} else {
			delete(data)
		}
	}
	return len(ctx.fonts.fallbacks)
}
