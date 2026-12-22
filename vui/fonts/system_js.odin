#+build js
package vui_fonts

import vui ".."

// A browser gives no access to system font files.
register_system_fallbacks :: proc(ctx: ^vui.Context, max_faces := 1) -> int {
	return 0
}
