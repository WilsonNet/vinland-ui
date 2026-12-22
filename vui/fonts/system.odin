#+build !js
package vui_fonts

import "core:os"
import vui ".."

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
