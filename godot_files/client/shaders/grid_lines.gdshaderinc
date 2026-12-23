// The tile grid of the battle board and the adventure map.

// Coverage of a thin line on every side of a cell (each cell draws its half), faded out as cells get small on screen.
// `local` = position in the cell (0..1), `px` = one screen pixel in cells along x and y (take the derivatives before any
// branch), `fade_px` = the cell sizes in pixels at which the line is gone and at which it is fully there.
float grid_line(vec2 local, vec2 px, float width_px, vec2 fade_px) {
	vec2 line_px = min(local, vec2(1.0) - local) / px;
	float line = 1.0 - smoothstep(width_px * 0.5 - 0.5, width_px * 0.5 + 0.5, min(line_px.x, line_px.y));
	return line * smoothstep(fade_px.x, fade_px.y, 1.0 / max(px.x, px.y));
}
