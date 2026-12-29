"""Draws the placeholder icons of the adventure map (docs/art/strategic-map-graphics.md). Needs Pillow.

    python raw_assets/ui/build_icons.py godot_files/assets/ui/icons

guard.png: two crossed swords, for neutral guards seen from far away. A square picture with transparency replaces it as it is.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

SIZE = 128
# Drawn larger and scaled down, for smooth edges.
SCALE = 8
DARK = (26, 28, 32)


def sword(draw, angle):
    """One sword through the middle, its point `angle` degrees clockwise from the top; lengths in shares of the picture."""
    turn = math.radians(angle)

    def at(across, along):
        x = 0.5 + across * math.cos(turn) + along * math.sin(turn)
        y = 0.5 + across * math.sin(turn) - along * math.cos(turn)
        return x * SIZE * SCALE, y * SIZE * SCALE

    blade = [(-0.055, -0.2), (-0.055, 0.42), (0.0, 0.52), (0.055, 0.42), (0.055, -0.2)]
    crossguard = [(-0.17, -0.27), (-0.17, -0.19), (0.17, -0.19), (0.17, -0.27)]
    grip = [(-0.04, -0.45), (-0.04, -0.25), (0.04, -0.25), (0.04, -0.45)]
    for part in (blade, crossguard, grip):
        draw.polygon([at(*corner) for corner in part], fill=255)
    x, y = at(0.0, -0.46)
    radius = 0.06 * SIZE * SCALE
    draw.ellipse([x - radius, y - radius, x + radius, y + radius], fill=255)


def main(folder):
    shape = Image.new("L", (SIZE * SCALE, SIZE * SCALE), 0)
    for angle in (45, -45):
        sword(ImageDraw.Draw(shape), angle)
    # The colour goes everywhere, so that transparent pixels don't bleed into the edges.
    icon = Image.new("RGBA", (SIZE, SIZE), DARK + (0,))
    icon.putalpha(shape.resize((SIZE, SIZE), Image.LANCZOS))
    icon.save(os.path.join(folder, "guard.png"))


main(sys.argv[1])
