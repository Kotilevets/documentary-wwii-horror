"""Bake the 12 hand charts from scratch, in millimetres. Run with Python, Pillow, NumPy, SciPy."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

DEST = Path(__file__).resolve().parents[1] / "assets/textures/cast"
SIZE, ROW, PAD = 2048, 1024, 16
# Width, length to each joint and length of the nail phalanx. Match hand_maps91.
SCALE = [(72., 0., 0., 104.), (16.8, 34., 56., 17.), (17.2, 37., 61., 18.),
         (16., 35., 57., 17.), (14., 28., 45., 15.), (20.2, 32., 56., 20.)]


def sat(v):
    return np.clip(v, 0., 1.)


def gate(a, b, x):
    t = sat((x - a) / (b - a))
    return t * t * (3. - 2. * t)


def bell(d, w):
    return np.exp(-((d / w) ** 2))


def rgb(*channels):
    return np.stack(np.broadcast_arrays(*channels), axis=-1)


def chart(i, dorsal):
    """Shared low-amplitude dermis, individually seeded vascular and surface detail."""
    rng = np.random.default_rng(9100 + i + 6 * dorsal)
    w, h = (256 if i else 768) - PAD * 2, ROW - PAD * 2
    span, mid, distal, tip = SCALE[i]
    start, end = (-.2 * mid, distal + 1.36 * tip) if i else (0., tip)
    dx, dy = span / (w - 1), (end - start) / (h - 1)
    x, y = np.meshgrid(np.linspace(-span / 2, span / 2, w, dtype='f'),
                       np.linspace(end, start, h, dtype='f'))
    u = 2 * x / span
    v = (y - distal) / tip

    def noise(s, t=None):
        t = s if t is None else t
        lattice = rng.standard_normal((int((end - start) / t) + 5, int(span / s) + 5),
                                      dtype=np.float32)
        return map_coordinates(lattice, [(y - start) / t + 2, x / s + span / (2 * s) + 2])

    def pad(cx, cy, a, b):
        return bell(x - cx, a) * bell(y - cy, b)

    cloud = noise(6.)
    fine = noise(.58)
    speck = noise(.21)
    grain = rng.standard_normal(x.shape, dtype=np.float32)
    red = .31 * noise(2.) + .42 * cloud
    warm = .24 * noise(3.2)
    pores = gate(1.05, 2.3, speck + .23 * grain)
    jitter = .24 * noise(2.4) + .064 * fine
    fold = np.zeros_like(y)
    broad = np.zeros_like(y)
    artery = np.zeros_like(y)
    ridge = np.zeros_like(y)
    tendon = np.zeros_like(y)
    nail = np.zeros_like(y)
    cuticle = np.zeros_like(y)
    moon = np.zeros_like(y)
    edge = np.zeros_like(y)
    stria = np.zeros_like(y)

    def furrow(d, envelope=1., width=.25):
        nonlocal fold, broad
        fold += envelope * bell(d, width)
        broad += envelope * bell(d, width * 3.8)

    # Each primary line has a shallow penumbra, tapered ends and fine bifurcations.
    if not i:
        for j in range(3):
            furrow(y - (21. + 3.15 * j) - .0028 * (x - 3 * j)**2 - .044 * x + jitter,
                   (.7 - .19 * j) * bell(x, 26.), .34 - .055 * j)
        if not dorsal:
            life = x - 1.5 - .018 * (y - 47.)**2 + jitter
            head = y - 61. - .17 * x + .0042 * x**2 + jitter
            heart = y - 74. + .17 * x - .0044 * x**2 + jitter
            furrow(life, gate(23., 42., y) * gate(79., 63., y), .39)
            furrow(life + 1.7 + .05 * (y - 47.), .56 * bell(y - 47., 17.), .19)
            furrow(head, gate(22., 9., x) * gate(-32., -21., x), .37)
            furrow(head + .41 * (x - 5.), .55 * bell(x - 11., 8.), .21)
            furrow(heart, gate(23., 1., x), .41)
            furrow(heart - 2.1 + .007 * (x + 25.)**2, .54 * bell(x + 13., 15.), .21)
            furrow(heart + .28 * (x + 3.), .62 * bell(x - 6., 8.), .23)
            furrow(x + 7. + .16 * (y - 37.) + jitter, .5 * bell(y - 49., 17.), .21)
            red += .94 * pad(21., 48., 17., 21.) + .63 * pad(-26., 47., 12., 22.)
            # Ridge fields continue around each fleshy pad and fan out across the heel.
            q = x + .09 * (y - 53.)
            arc = np.hypot(x - 22., .76 * (y - 49.))
            wave = y + .009 * x**2 + .75 * np.sin(.23 * q)
            phase = np.where(q > 1., arc, wave) + .36 * jitter
            ridge = np.sin(12.67 * phase) * gate(.2, 5., abs(q - 1.)) * gate(18., 36., y)
            for k, cx in enumerate((-25., -8., 8., 25.)):
                cy = (82., 86., 88., 85.)[k]
                warm += .78 * pad(cx, cy, 7., 6.)
                furrow(y - cy - 4. - .034 * (x - cx)**2 + jitter, .81 * bell(x - cx, 7.))
        else:
            for k, cx in enumerate((-25., -8., 8., 25.)):
                cy = (84., 88., 91., 87.)[k]
                red += 1.11 * pad(cx, cy, 8., 7.)
                path = x - cx * (.39 + .61 * y / cy) + .61 * np.sin(y * .08 + k)
                tendon += bell(path, 2.4) * bell(y - 62., 32.)
                for j in range(-3, 4):
                    furrow(y - cy - j * 1.44 + (.046 - j * .014) * (x - cx)**2
                           + .79 * jitter, (.74 - abs(j) * .15) * bell(x - cx, 6.7), .23)
            # Tributaries intersect and merge before the wrist, below the skin surface.
            stem = x + 7. - .153 * y + 2.1 * np.sin(.126 * y) + .86 * jitter
            trunk = x - 16. + .058 * y - 2. * np.sin(.152 * y + .4) + jitter
            branch = stem + .47 * (y - 34.) + 1.2 * np.sin(.23 * y + 1.2)
            dorsal_arch = y - 73. + .011 * x * x + 1.83 * np.sin(.31 * x) + jitter
            artery = (.79 * bell(stem, 1.63) + .72 * bell(trunk, 1.4)
                      + .65 * bell(branch, 1.33) * gate(32., 43., y)
                      + .64 * bell(dorsal_arch, 1.42) * bell(x, 21.))
            artery *= gate(4., 23., y) * gate(83., 68., y)
    else:
        for k, joint in enumerate((0., mid, distal)):
            bend = y - joint + (1.36 if dorsal else -.84) * u**2 + .54 * jitter
            red += bell(bend, 4.6) * (.56 if k else .34)
            count = 3 if dorsal else 1
            for j in range(-count, count + 1):
                tilt = rng.uniform(-.48, .48) * u + .39 * j * u**2
                furrow(bend + j * 1.54 + tilt, bell(u, .89) * (.87 - abs(j) * .219), .245)
            if dorsal:
                furrow(bend + 2.9 * u, .42 * bell(u + .49, .43), .16)
                furrow(bend - 3.1 * u, .35 * bell(u - .48, .42), .19)
        red += .74 * bell(v - .79, .53)
        if not dorsal:
            # Individual synthetic print cores. Shear and ridge spacing vary by digit.
            cx = (-.8, .91, -.51, .65, .95)[i - 1]
            cy = (.61, .68, .69, .60, .65)[i - 1]
            b = y - distal - cy * tip
            a = x - cx - .85 * np.sin(.24 * b + i) - .21 * b
            flow = np.hypot(a, .84 * b + .032 * a**2)
            whorl = flow + .36 * jitter + .16 * np.sin(.91 * a + .17 * b)
            arch = y + .13 * x + .049 * x**2 + .28 * jitter
            ridge = np.sin(12.93 * arch) * gate(.39, .03, v)
            ridge += np.sin((12.16 + .31 * i) * whorl) * gate(.01, .37, v)
        else:
            tendon = .45 * bell(x + .35 * np.sin(.15 * y), 2.) * gate(2., 1., (y - mid) / tip)
            root = .394 + .127 * u**2
            lip = 1.10 - .125 * u**2
            wall = .739 - .28 * (v - .78)**2
            distance = np.minimum(np.minimum(v - root, lip - v) * tip, (wall - abs(u)) * .5 * span)
            nail = gate(-.18, .18, distance)
            cuticle = bell(distance + .36, .34)
            moon = nail * gate(.555, .451, v + .151 * u**2)
            edge = nail * gate(.974, 1.039, v + .10 * u**2 + .006 * fine)
            stria = nail * noise(.16, 5.)
            red += .31 * bell(distance + 1., 1.)
            furrow(distance + .57, .81, .21)

    # A network of fine oblique skin lines, pigment spots and pores on dry areas.
    skin = 1. - nail
    groove = gate(.67, .99, np.cos(x * 5. + y * 3.9 + 3.9 * jitter)) * gate(-.3, .7, cloud + fine)
    groove += gate(.68, .99, np.cos(x * 3.7 - y * 6. + 2. * jitter)) * gate(.3, 1., fine)
    groove *= skin * (1. if dorsal else .25)
    spots = gate(1.48, 2.58, noise(.96) + .24 * speck) * skin * float(dorsal)
    pores *= skin * (1. if dorsal else .16)
    fold = sat(fold * (1. + .17 * fine))
    broad = sat(broad)
    artery = sat(artery)
    red *= 1. - .82 * nail
    warm *= skin
    light = ((3.48 * cloud + 2.82 * fine + 1.53 * speck + 1.72 * grain) * (1. - .69 * nail)
             - 18. * fold - 7. * broad - 4.1 * groove - 10. * pores + 2.1 * ridge
             + 2.1 * tendon + 2.3 * stria + 7. * moon + 12. * edge + 4. * cuticle)
    color = rgb(185. + light + 7.1 * red + 4. * warm - 13. * artery - 15. * spots + 3. * nail,
                134. + light - 4.7 * red + 3. * warm - 2.3 * artery - 21. * spots + 3. * edge,
                109. + light - 3.8 * red - 5. * warm + 2.2 * artery - 15. * spots + 5. * nail)
    height = ((.0091 * fine + .0054 * speck + .0036 * grain) * (1. - .85 * nail)
              + .045 * cloud - .066 * fold - .067 * broad - .014 * groove - .024 * pores
              + .015 * ridge + .16 * tendon + .126 * artery + .108 * nail
              + .068 * cuticle + .006 * stria + .012 * edge)
    # Row zero is distal. Positive normal Y points towards the fingertips.
    gy, gx = np.gradient(height, -dy, dx)
    normal = rgb(-gx, -gy, 1.) / np.sqrt(1. + gx**2 + gy**2)[..., None]
    ao = 1. - .157 * fold - .09 * broad - .048 * pores - .045 * groove
    rough = (.631 + .044 * fine + .042 * cloud + .028 * speck + .023 * groove
             + .049 * fold + .018 * ridge - .046 * red)
    rough = rough * skin + nail * (.352 + .028 * stria + .036 * edge + .068 * moon)
    weathering = .78 * artery + .88 * spots + .57 * groove + .61 * fold + .19 * broad + .14 * pores
    return (color, 127.5 * (1. + normal), 255. * rgb(ao, rough, weathering))


def bake():
    DEST.mkdir(parents=True, exist_ok=True)
    atlases = [np.zeros((SIZE, SIZE, 3), dtype=np.uint8) for _ in range(3)]
    for row in range(2):
        x0 = 0
        for i in range(6):
            fields = chart(i, bool(row))
            width = fields[0].shape[1] + PAD * 2
            for atlas, signal in zip(atlases, fields):
                pixels = np.clip(np.rint(signal), 0, 255).astype(np.uint8)
                atlas[row * ROW:(row + 1) * ROW, x0:x0 + width] = np.pad(
                    pixels, ((PAD, PAD), (PAD, PAD), (0, 0)), mode="edge")
            x0 += width
        assert x0 == SIZE
    for name, pixels in zip(("color", "normal", "material"), atlases):
        path = DEST / f"hand_{name}91.png"
        Image.fromarray(pixels).save(path)
        print(path.name, path.stat().st_size)


if __name__ == "__main__":
    bake()
