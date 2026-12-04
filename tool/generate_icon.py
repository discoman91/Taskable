# Icônes de Taskable (coche blanche sur orange), sans dépendance :
#     python tool/generate_icon.py
import math
import os
import struct
import zlib

ORANGE = (0xE8, 0x67, 0x0D)
RES = 'android/app/src/main/res'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
CHECK = [((0.27, 0.52), (0.43, 0.68)), ((0.43, 0.68), (0.74, 0.35))]


def segment(px, py, a, b):
    (ax, ay), (bx, by) = a, b
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def pixel(x, y, background, scale):
    """Couleur RGBA du point (x, y), coordonnées de 0 à 1."""
    cx, cy = 0.5 + (x - 0.5) / scale, 0.5 + (y - 0.5) / scale
    if min(segment(cx, cy, a, b) for a, b in CHECK) <= 0.065:
        return (255, 255, 255, 255)
    if background:
        # Carré arrondi.
        r = 0.22
        qx = max(abs(x - 0.5) - (0.5 - r), 0)
        qy = max(abs(y - 0.5) - (0.5 - r), 0)
        if math.hypot(qx, qy) <= r:
            return ORANGE + (255,)
    return (0, 0, 0, 0)


def png(size, background=True, scale=1.0):
    n = 4  # lissage : n × n échantillons par pixel
    rows = bytearray()
    for j in range(size):
        rows.append(0)
        for i in range(size):
            total = [0, 0, 0, 0]
            for v in range(n):
                for u in range(n):
                    r, g, b, a = pixel((i + (u + 0.5) / n) / size,
                                       (j + (v + 0.5) / n) / size, background, scale)
                    total[0] += r * a
                    total[1] += g * a
                    total[2] += b * a
                    total[3] += a
            alpha = total[3]
            rows += bytes((round(total[k] / alpha) if alpha else 0) for k in range(3))
            rows.append(round(alpha / (n * n)))

    def chunk(kind, data):
        body = kind + data
        return struct.pack('>I', len(data)) + body + struct.pack('>I', zlib.crc32(body))

    header = struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0)
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header)
            + chunk(b'IDAT', zlib.compress(bytes(rows), 9)) + chunk(b'IEND', b''))


def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f:
        f.write(data)


def ico(sizes):
    images = [png(s) for s in sizes]
    offset = 6 + 16 * len(sizes)
    out = struct.pack('<HHH', 0, 1, len(sizes))
    for size, data in zip(sizes, images):
        out += struct.pack('<BBBBHHII', size % 256, size % 256, 0, 0, 1, 32, len(data), offset)
        offset += len(data)
    return out + b''.join(images)


if __name__ == '__main__':
    os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    for name, factor in DENSITIES.items():
        write(f'{RES}/mipmap-{name}/ic_launcher.png', png(round(48 * factor)))
        write(f'{RES}/drawable-{name}/ic_notification.png',
              png(round(24 * factor), background=False, scale=1.5))
    write('windows/runner/resources/app_icon.ico', ico([16, 32, 48, 64, 128, 256]))
    print('Icônes écrites.')
