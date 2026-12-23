"""Paints the ground textures of the adventure map (docs/art/strategic-map-graphics.md).

    blender --background --factory-startup --python raw_assets/world/build_ground.py -- godot_files/assets/world/ground

Needs only numpy, so any Python that has it works too: python build_ground.py <out dir>. Fixed seeds: the same pictures
every time. It writes
  ground_layers.png   4 x 3 squares of 512, one per ground layer in the order of LAYERS (WorldStyle.layers must match);
                      RGB = colour, A = painted height (the shader mixes neighbouring layers by it)
  noise.png           256 x 256, three independent smooth noises
Everything wraps around its edges, so it repeats without seams.
"""
import math, os, struct, sys, zlib
import numpy as np
N = 512
SATURATION, BRIGHTNESS = 0.85, 0.55
# The atlas has 12 squares; the last one repeats the rock.
LAYERS = ['grass', 'dirt', 'sand', 'rough', 'forest_floor', 'snow', 'mud', 'road', 'rubble', 'rock', 'riverbed']

def write_png(path, a):
    h, w, c = a.shape
    raw = b''.join(b'\0' + a[y].tobytes() for y in range(h))
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {1: 0, 3: 2, 4: 6}[c], 0, 0, 0))
                           + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

def smooth_noise(rng, cells, octaves=3):
    out = np.zeros((N, N)); amp = 1.0; total = 0
    for o in range(octaves):
        g = rng.random((cells << o, cells << o)); k = cells << o
        t = np.arange(N) * k / N; i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f); j = (i + 1) % k
        a = g[np.ix_(i, i)] * (1 - f)[None, :] + g[np.ix_(i, j)] * f[None, :]
        b = g[np.ix_(j, i)] * (1 - f)[None, :] + g[np.ix_(j, j)] * f[None, :]
        out += amp * (a * (1 - f)[:, None] + b * f[:, None]); total += amp; amp *= 0.5
    return out / total

class Canvas:
    def __init__(s, seed, base, jitter=0.0):
        s.rng = np.random.default_rng(seed); s.c = np.empty((N, N, 3)); s.c[:] = np.array(base) / 255.0
        s.h = np.full((N, N), 0.35)
        if jitter: s.c *= (1 + jitter * (smooth_noise(s.rng, 4) - 0.5) * 2)[..., None]
    def dabs(s, count, length, width, colors, alpha=0.6, angle=(0, math.pi), dh=0.05, soft=0.6, bristle=0.35, shade=0.0):
        r = s.rng; colors = np.array(colors) / 255.0
        for _ in range(count):
            l = r.uniform(*length); w = r.uniform(*width); a = r.uniform(*angle); cx, cy = r.integers(0, N, 2)
            k = int(math.ceil(max(l, w) / 2)) + 1; ys, xs = np.mgrid[-k:k + 1, -k:k + 1]
            u = (xs * math.cos(a) + ys * math.sin(a)) / (l / 2); v = (-xs * math.sin(a) + ys * math.cos(a)) / (w / 2)
            m = np.clip((1 - u * u - v * v) / soft, 0, 1)
            streak = 1 - bristle * r.random(9)[np.clip(((v + 1) * 4.5).astype(int), 0, 8)]
            m = m * alpha * streak
            col = colors[r.integers(len(colors))] * r.uniform(0.94, 1.06)
            iy = (cy + ys) % N; ix = (cx + xs) % N
            # Light from the top left across the dab gives it a body.
            tone = 1 + shade * (-(xs + ys) / (k * 1.4))
            s.c[iy, ix] = s.c[iy, ix] * (1 - m[..., None]) + np.clip(col * tone[..., None], 0, 1) * m[..., None]
            s.h[iy, ix] = np.clip(s.h[iy, ix] + dh * m, 0, 1)
    def stones(s, count, size, colors, dh=0.4, gap=(60, 54, 48)):
        r = s.rng
        for _ in range(count):
            d = r.uniform(*size); cx, cy = r.integers(0, N, 2); k = int(d / 2) + 4; ys, xs = np.mgrid[-k:k + 1, -k:k + 1]
            n = r.integers(5, 8); ph = r.uniform(0, 6.28); q = np.full(xs.shape, -9.0)
            for i in range(n):
                t = ph + i * 6.2832 / n; q = np.maximum(q, (xs * math.cos(t) + ys * math.sin(t)) - d / 2 * r.uniform(0.75, 1.0))
            m = np.clip(-q / 1.5, 0, 1); edge = np.clip((q + 5) / 5, 0, 1) * m; out = np.clip(1 - np.abs(q - 1) / 3, 0, 1) * 0.55
            iy = (cy + ys) % N; ix = (cx + xs) % N; col = np.array(colors[r.integers(len(colors))]) / 255 * r.uniform(0.9, 1.08)
            tone = 1 + 0.35 * (-(xs + ys) / (d * 1.2)) - 0.18 * edge
            s.c[iy, ix] = s.c[iy, ix] * (1 - out[..., None]) + np.array(gap) / 255 * out[..., None]
            s.c[iy, ix] = s.c[iy, ix] * (1 - m[..., None]) + np.clip(col * tone[..., None], 0, 1) * m[..., None]
            s.h[iy, ix] = np.maximum(s.h[iy, ix], m * (0.35 + dh))
    def image(s):
        h = (s.h - s.h.min()) / max(np.ptp(s.h), 1e-6)
        return (np.dstack([grade(np.clip(s.c, 0, 1)), h]) * 255 + 0.5).astype(np.uint8)

def grade(c):
    """Calmer and darker, in linear light: the map's sun and sky brighten everything (and washed out snow and sand)."""
    linear = c ** 2.2; grey = linear @ np.array([0.3, 0.59, 0.11])
    return np.clip((grey[..., None] * (1 - SATURATION) + linear * SATURATION) * BRIGHTNESS, 0, 1) ** (1 / 2.2)

UP = (math.pi / 2 - 0.5, math.pi / 2 + 0.5); FLAT = (-0.18, 0.18)
def grass(seed=1, base=(94, 124, 56), t=(1, 1, 1)):
    f = lambda cs: [tuple(int(a * b) for a, b in zip(c, t)) for c in cs]
    c = Canvas(seed, f([base])[0], 0.12)
    c.dabs(90, (90, 170), (50, 100), f([(82, 112, 48), (108, 134, 58), (116, 138, 64), (90, 122, 60)]), 0.35, soft=1.0, dh=0)
    c.dabs(1100, (22, 44), (8, 14), f([(80, 112, 46), (98, 130, 56), (112, 142, 62), (122, 148, 72)]), 0.5, UP, 0.03)
    c.dabs(1500, (12, 22), (3, 6), f([(128, 156, 74), (110, 144, 60), (74, 104, 44), (140, 164, 84)]), 0.75, UP, 0.08)
    return c
def dirt(seed=2):
    c = Canvas(seed, (142, 104, 70), 0.12)
    c.dabs(80, (90, 180), (50, 110), [(128, 92, 62), (156, 116, 78), (150, 106, 68)], 0.4, soft=1.0, dh=0)
    c.dabs(900, (24, 60), (8, 18), [(130, 94, 62), (154, 116, 80), (164, 126, 88), (120, 86, 58)], 0.45, (-0.5, 0.5), 0.03)
    c.stones(70, (5, 13), [(150, 126, 102), (128, 106, 86)], 0.3, (96, 68, 46)); return c
def sand(seed=3):
    c = Canvas(seed, (212, 184, 124), 0.08)
    c.dabs(60, (120, 220), (50, 90), [(202, 172, 112), (222, 196, 138)], 0.4, FLAT, 0, 1.0)
    c.dabs(700, (50, 120), (6, 11), [(198, 168, 108), (226, 202, 146), (218, 190, 130), (232, 208, 154)], 0.5, FLAT, 0.05); return c
def rough(seed=4):
    c = Canvas(seed, (134, 126, 78), 0.12)
    c.dabs(1000, (20, 44), (7, 14), [(120, 116, 68), (146, 138, 84), (154, 142, 92), (112, 112, 62)], 0.5, UP, 0.03)
    c.dabs(600, (12, 24), (3, 5), [(168, 156, 100), (106, 108, 58)], 0.7, UP, 0.06)
    c.stones(120, (8, 26), [(146, 138, 124), (128, 120, 108), (158, 148, 130)], 0.4, (84, 78, 50)); return c
def forest_floor(seed=5):
    c = Canvas(seed, (70, 84, 44), 0.18)
    c.dabs(900, (20, 46), (9, 18), [(58, 74, 38), (82, 96, 50), (78, 80, 44), (64, 86, 46)], 0.5, dh=0.03)
    c.dabs(1200, (7, 13), (4, 7), [(112, 90, 50), (96, 104, 56), (128, 104, 58), (52, 66, 34)], 0.75, dh=0.08, shade=0.2); return c
def snow(seed=6):
    c = Canvas(seed, (204, 212, 226), 0.03)
    c.dabs(260, (60, 150), (26, 60), [(190, 202, 222), (216, 222, 232), (180, 194, 218)], 0.35, (-0.4, 0.4), 0.04, 1.0, 0.15)
    c.dabs(350, (20, 60), (5, 10), [(226, 231, 238), (184, 198, 220)], 0.45, (-0.4, 0.4), 0.05); return c
def mud(seed=7):
    c = Canvas(seed, (92, 90, 60), 0.15)
    c.dabs(500, (30, 80), (14, 34), [(80, 80, 52), (104, 100, 66), (74, 84, 54)], 0.45, (-0.4, 0.4), 0.03)
    c.dabs(70, (50, 120), (24, 50), [(56, 72, 62), (62, 80, 68)], 0.75, FLAT, -0.25, 0.5, 0.1)
    c.dabs(700, (10, 20), (3, 5), [(118, 122, 70), (98, 110, 58)], 0.7, UP, 0.08); return c
def road(seed=8):
    c = Canvas(seed, (180, 154, 112), 0.08)
    c.dabs(900, (24, 60), (9, 18), [(170, 144, 102), (190, 166, 124), (196, 172, 130), (162, 136, 96)], 0.5, dh=0.03)
    c.stones(110, (5, 12), [(196, 178, 146), (160, 140, 110)], 0.2, (140, 116, 82)); return c
def rubble(seed=9):
    c = Canvas(seed, (112, 104, 88), 0.12)
    c.dabs(500, (16, 40), (8, 16), [(100, 94, 78), (122, 114, 96), (96, 104, 74)], 0.5, dh=0.02)
    c.stones(330, (16, 44), [(158, 152, 138), (142, 136, 124), (170, 162, 146), (130, 128, 118)], 0.45, (74, 68, 56)); return c
def facets(c, count, stretch, tones, crack, crack_width):
    """Flat chiselled planes: stretched Voronoi cells, each with its own tone and tilt, dark cracks between them."""
    r = c.rng; ys, xs = np.mgrid[0:N, 0:N]; px, py = r.random((2, count)) * N
    d1 = np.full((N, N), 1e9); d2 = d1.copy(); near = np.zeros((N, N), int); tilt = np.zeros((N, N))
    wx = (smooth_noise(r, 6) - 0.5) * 34; wy = (smooth_noise(r, 6) - 0.5) * 34
    for i in range(count):
        dx = (xs + wx - px[i] + N / 2) % N - N / 2; dy = (ys + wy - py[i] + N / 2) % N - N / 2; a = r.uniform(0, 6.28)
        d = np.hypot(dx, dy * stretch); closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d)); d1 = np.where(closer, d, d1); near[closer] = i
        tilt = np.where(closer, (dx * math.cos(a) + dy * math.sin(a)) / 90.0, tilt)
    tones = np.array(tones)[r.integers(0, len(tones), count)] / 255.0
    line = np.clip(1 - (d2 - d1) / crack_width, 0, 1)
    col = tones[near] * (1 + 0.16 * np.clip(tilt, -1, 1))[..., None]
    c.c = col * (1 - line[..., None] * 0.55) + np.array(crack) / 255.0 * line[..., None] * 0.55
    c.h = np.clip(0.75 - 0.5 * line + 0.15 * tilt, 0, 1)
def rock(seed=10):
    c = Canvas(seed, (122, 113, 107))
    facets(c, 46, 0.62, [(118, 110, 105), (130, 121, 114), (142, 132, 122), (109, 102, 99), (136, 127, 120)], (74, 68, 68), 9.0)
    c.dabs(220, (60, 140), (18, 40), [(150, 140, 130), (104, 97, 95), (128, 119, 112)], 0.22, (0.5, 1.0), 0.0, 0.9, 0.2); return c
def riverbed(seed=11):
    c = Canvas(seed, (92, 108, 88), 0.12)
    c.dabs(500, (30, 70), (12, 24), [(82, 100, 84), (104, 118, 94)], 0.5, FLAT, 0.02)
    c.stones(260, (8, 22), [(118, 126, 108), (100, 112, 100), (134, 136, 114)], 0.3, (66, 80, 68)); return c

if __name__ == '__main__':
    out = sys.argv[-1]; os.makedirs(out, exist_ok=True)
    tiles = [globals()[n]().image() for n in LAYERS]; tiles.append(tiles[9])
    write_png(os.path.join(out, 'ground_layers.png'), np.vstack([np.hstack(tiles[r * 4:r * 4 + 4]) for r in range(3)]))
    r = np.random.default_rng(99); N = 256
    write_png(os.path.join(out, 'noise.png'), (np.dstack([smooth_noise(r, 8, 4) for _ in range(3)]) * 255).astype(np.uint8))
