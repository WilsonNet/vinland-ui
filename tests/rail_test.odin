package vui_tests

import "core:testing"
import ui "../vui"
import "../vui/rail"

@(test)
rail_kit_draws_with_known_classes :: proc(t: ^testing.T) {
	ctx := setup()
	defer teardown(ctx)
	rail.register(ctx)
	build :: proc() {
		if rail.panel("flex gap-4 p-4") {
			rail.gauge("size-40", {value = 38, max = 60, limit = 45, next = 25, unit = "km/h", digital = true})
			rail.controller("h-40 w-24", {power = 3, power_max = 5, brake_max = 8})
			rail.stop_tape("h-40 w-20", {distance = 12, span = 100, tolerance = 1, brake_distance = 8})
			rail.signal("h-24 w-9", .Caution)
			rail.line_strip("h-20 w-96", {stops = {{"A", 0, true}, {"B", 2, false}}, km = 1, dir = 1, next = 1, length = 2})
			rail.station_board({"EN01", "A", "a", "A", "", "B"})
			rail.flaps("12:34")
			_ = rail.push("Go", true)
		}
	}
	frame(ctx, build)
	testing.expect(t, len(ctx.draw.cmds) > 100, "instruments emit primitives")
	testing.expect_value(t, len(ui.unknown_classes(ctx)), 0)
}
