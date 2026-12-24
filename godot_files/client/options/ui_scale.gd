class_name UiScale
extends RefCounted
## The UI size as the factor of Window.content_scale_factor (docs/ui/display-options.md). Pure. The project stretches a
## base canvas (1152x648) over the window; the factor makes everything on it larger, so fewer canvas units fit the screen.

## The choice that follows the device: as designed on a desktop, finger-sized buttons on a phone.
const AUTO := 0
## The fixed sizes, in percent.
const SIZES: Array[int] = [75, 100, 125, 150]
const LARGEST := 1.5
## The narrowest canvas on which the battle HUD's two columns and the collapsed turn feed stand side by side.
const MIN_CANVAS_WIDTH := 820.0
## Android's smallest touch target: 48 dp, where a dp is a pixel at 160 dpi (7.6 mm).
const TOUCH_DP := 48.0
const DP_DPI := 160.0


## What the player can choose. Below 100 % a phone's buttons are too small to hit.
static func choices(is_mobile: bool) -> Array[int]:
	var out: Array[int] = [AUTO]
	for percent in SIZES:
		if percent >= 100 or not is_mobile:
			out.append(percent)
	return out


## The factor for a choice in a window of `window` pixels, never more than fits it. `dpi` counts only for AUTO on a phone.
static func factor(percent: int, window: Vector2, base: Vector2, dpi: int, is_mobile: bool) -> float:
	var wanted := percent / 100.0
	if percent == AUTO:
		wanted = _finger_sized(window, base, dpi) if is_mobile else 1.0
	return minf(wanted, limit(window, base))


## The largest factor that leaves MIN_CANVAS_WIDTH; 1 for a window without a size (minimised).
static func limit(window: Vector2, base: Vector2) -> float:
	var pixels := _pixels_per_unit(window, base)
	return window.x / pixels / MIN_CANVAS_WIDTH if pixels > 0.0 else 1.0


## Makes a HudColumn.TOUCH_HEIGHT button TOUCH_DP tall. An unknown dpi comes as a low one, which changes nothing.
static func _finger_sized(window: Vector2, base: Vector2, dpi: int) -> float:
	var pixels := _pixels_per_unit(window, base)
	if pixels <= 0.0:
		return 1.0
	return clampf(TOUCH_DP * dpi / DP_DPI / (HudColumn.TOUCH_HEIGHT * pixels), 1.0, LARGEST)


## Window pixels per canvas unit at factor 1 (stretch aspect "expand": the base always fits whole).
static func _pixels_per_unit(window: Vector2, base: Vector2) -> float:
	return minf(window.x / base.x, window.y / base.y)
