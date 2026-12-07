# Icônes de Taskable (liste à cocher dans la couleur de l'application, sur
# fond blanc), sans dépendance :
#     python tool/generate_icon.py
# Une icône par couleur de `AppAccent` (lib/config/accent.dart) ; l'orange,
# couleur par défaut, sert d'icône à l'application.
import math
import os
import re
import struct
import zlib

RES = 'android/app/src/main/res'
WINDOWS = 'windows/runner/resources'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
DEFAULT = 'orange'
WHITE = (255, 255, 255)

# Dessin, en coordonnées de 0 à 1 dans le carré arrondi : trois carrés à
# gauche, trois coches à droite.
ROWS = (0.22, 0.50, 0.78)
SQUARE = (0.16, 0.37, 0.105)  # gauche, droite, demi-hauteur
CHECK = ((0.52, 0.00), (0.58, -0.06), (0.65, 0.01),
         (0.80, -0.12), (0.86, -0.06), (0.65, 0.13))
SHAPES = [((SQUARE[0], y - SQUARE[2]), (SQUARE[1], y - SQUARE[2]),
           (SQUARE[1], y + SQUARE[2]), (SQUARE[0], y + SQUARE[2]))
          for y in ROWS]
SHAPES += [tuple((x, y + dy) for x, dy in CHECK) for y in ROWS]
RADIUS = 0.09
# Part de l'icône adaptative (108 dp) occupée par le carré du dessin : tout
# reste dans la zone garantie visible (cercle de 66 dp).
ADAPTIVE = 0.56


def accents():
    """Couleurs de l'application : {nom: (r, v, b)}, dans l'ordre de l'appli."""
    with open('lib/config/accent.dart', encoding='utf-8') as f:
        found = re.findall(r'^\s+(\w+)\(0xFF([0-9A-F]{6})\)', f.read(), re.M)
    return {name: tuple(bytes.fromhex(value)) for name, value in found}


def inside(x, y, polygon):
    result = False
    for (ax, ay), (bx, by) in zip(polygon, polygon[1:] + polygon[:1]):
        if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay):
            result = not result
    return result


def pixel(x, y, ink, background, scale):
    """Couleur RGBA du point (x, y), coordonnées de 0 à 1."""
    cx, cy = 0.5 + (x - 0.5) / scale, 0.5 + (y - 0.5) / scale
    if any(inside(cx, cy, shape) for shape in SHAPES):
        return ink + (255,)
    if background:
        # Carré arrondi.
        qx = max(abs(x - 0.5) - (0.5 - RADIUS), 0)
        qy = max(abs(y - 0.5) - (0.5 - RADIUS), 0)
        if math.hypot(qx, qy) <= RADIUS:
            return background + (255,)
    return (0, 0, 0, 0)


def png(size, ink, background=WHITE, scale=1.0):
    n = 4  # lissage : n × n échantillons par pixel
    rows = bytearray()
    for j in range(size):
        rows.append(0)
        for i in range(size):
            total = [0, 0, 0, 0]
            for v in range(n):
                for u in range(n):
                    r, g, b, a = pixel((i + (u + 0.5) / n) / size,
                                       (j + (v + 0.5) / n) / size,
                                       ink, background, scale)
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
    if isinstance(data, str):
        data = data.encode('utf-8')
    with open(path, 'wb') as f:
        f.write(data)


def ico(color, sizes=(16, 32, 48, 64, 128, 256)):
    images = [png(s, color) for s in sizes]
    offset = 6 + 16 * len(sizes)
    out = struct.pack('<HHH', 0, 1, len(sizes))
    for size, data in zip(sizes, images):
        out += struct.pack('<BBBBHHII', size % 256, size % 256, 0, 0, 1, 32, len(data), offset)
        offset += len(data)
    return out + b''.join(images)


HEADER = ('<?xml version="1.0" encoding="utf-8"?>\n'
          '<!-- Généré par tool/generate_icon.py. -->\n')


def foreground(color):
    """Dessin des icônes adaptatives (Android 8+), en vectoriel."""
    def point(p):
        return ','.join(f'{54 + (v - 0.5) * ADAPTIVE * 108:.2f}' for v in p)

    path = ' '.join('M' + ' L'.join(point(p) for p in shape) + ' Z' for shape in SHAPES)
    return (HEADER +
            '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
            '    android:width="108dp"\n    android:height="108dp"\n'
            '    android:viewportWidth="108"\n    android:viewportHeight="108">\n'
            f'    <path\n        android:fillColor="#{bytes(color).hex().upper()}"\n        android:pathData="{path}" />\n'
            '</vector>\n')


def adaptive(name):
    return (HEADER +
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@android:color/white" />\n'
            f'    <foreground android:drawable="@drawable/ic_launcher_foreground_{name}" />\n'
            f'    <monochrome android:drawable="@drawable/ic_launcher_foreground_{name}" />\n'
            '</adaptive-icon>\n')


if __name__ == '__main__':
    os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    colors = accents()
    for name, color in colors.items():
        # « ic_launcher » (application) puis « ic_launcher_<couleur> » (alias).
        write(f'{RES}/drawable/ic_launcher_foreground_{name}.xml', foreground(color))
        files = [f'ic_launcher_{name}'] + (['ic_launcher'] if name == DEFAULT else [])
        for file in files:
            write(f'{RES}/mipmap-anydpi-v26/{file}.xml', adaptive(name))
        for density, factor in DENSITIES.items():
            data = png(round(48 * factor), color)
            for file in files:
                write(f'{RES}/mipmap-{density}/{file}.png', data)
        # Windows : icône de la fenêtre et de la barre des tâches.
        suffix = '' if name == DEFAULT else f'_{name}'
        write(f'{WINDOWS}/app_icon{suffix}.ico', ico(color))
    # Notification : le dessin seul, en blanc.
    for density, factor in DENSITIES.items():
        write(f'{RES}/drawable-{density}/ic_notification.png',
              png(round(24 * factor), WHITE, None, scale=1.2))
    print(f'Icônes écrites ({len(colors)} couleurs).')
