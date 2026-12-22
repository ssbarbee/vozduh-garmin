#!/usr/bin/env python3
"""Accessibility audit of the widget's colors on its black screens. Python 3 standard library only.

Reads the level palette (levelColor in pulse-eco/source/services/ColorUtils.mc) and the text colors
(HINT_COLOR, STALE_COLOR, BRAND_COLOR in screens/ScreenLayout.mc), then prints, for each color as
Garmin's 64-color MIP screens show it (fr955; every channel snaps to 00/55/AA/FF), and for the fr55's
own palette on its 8-color screen (channels 00/FF):
  - WCAG 2 contrast against black (AA: 4.5:1 for small text, 3:1 for large text and graphics);
  - CIEDE2000 distance between neighboring levels, as seen with normal vision and simulated
    protanopia, deuteranopia and tritanopia (Machado et al. 2009, severity 1.0);
and the official US EPA AQI and European EAQI scales for comparison.
Exits 1 if a level color is under 4.5:1 or two neighboring levels are closer than 10 for any
vision type.  Usage: python3 scripts/color-audit.py   (or: npm run color-audit)
"""
import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

def lin(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def lum(rgb):
    r, g, b = (lin(x) for x in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b

def contrast(a, b=(0, 0, 0)):
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)

def hx(s):
    s = s.lstrip('#'); return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))

def fmt(rgb): return '#%02X%02X%02X' % rgb

def mip(rgb):  # Garmin MIP: each channel snaps to 00/55/AA/FF
    return tuple(min((0, 85, 170, 255), key=lambda v: abs(v - x)) for x in rgb)

def eight(rgb):  # fr55: 8 colors, each channel 00 or FF
    return tuple(255 if x >= 128 else 0 for x in rgb)

# Machado et al. 2009, severity 1.0, applied in linear RGB
CVD = {
    'protan': ((0.152286, 1.052583, -0.204868), (0.114503, 0.786281, 0.099216), (-0.003882, -0.048116, 1.051998)),
    'deutan': ((0.367322, 0.860646, -0.227968), (0.280085, 0.672501, 0.047413), (-0.011820, 0.042940, 0.968881)),
    'tritan': ((1.255528, -0.076749, -0.178779), (-0.078411, 0.930809, 0.147602), (0.004733, 0.691367, 0.303900)),
}

def simulate(rgb, kind):
    l = [lin(x) for x in rgb]
    m = CVD[kind]
    out = []
    for row in m:
        v = max(0.0, min(1.0, sum(row[i] * l[i] for i in range(3))))
        v = 12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055
        out.append(round(v * 255))
    return tuple(out)

def lab(rgb):
    r, g, b = (lin(x) for x in rgb)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = (0.2126 * r + 0.7152 * g + 0.0722 * b)
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
    f = lambda t: t ** (1 / 3) if t > 216 / 24389 else (24389 / 27 * t + 16) / 116
    return 116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))

def de2000(c1, c2):
    L1, a1, b1 = lab(c1); L2, a2, b2 = lab(c2)
    C1, C2 = math.hypot(a1, b1), math.hypot(a2, b2)
    Cb = (C1 + C2) / 2
    G = 0.5 * (1 - math.sqrt(Cb ** 7 / (Cb ** 7 + 25 ** 7)))
    a1p, a2p = a1 * (1 + G), a2 * (1 + G)
    C1p, C2p = math.hypot(a1p, b1), math.hypot(a2p, b2)
    h1p = math.degrees(math.atan2(b1, a1p)) % 360
    h2p = math.degrees(math.atan2(b2, a2p)) % 360
    dLp, dCp = L2 - L1, C2p - C1p
    dhp = 0 if C1p * C2p == 0 else (h2p - h1p if abs(h2p - h1p) <= 180 else h2p - h1p - 360 if h2p > h1p else h2p - h1p + 360)
    dHp = 2 * math.sqrt(C1p * C2p) * math.sin(math.radians(dhp / 2))
    Lbp, Cbp = (L1 + L2) / 2, (C1p + C2p) / 2
    if C1p * C2p == 0: hbp = h1p + h2p
    elif abs(h1p - h2p) <= 180: hbp = (h1p + h2p) / 2
    else: hbp = (h1p + h2p + 360) / 2 if h1p + h2p < 360 else (h1p + h2p - 360) / 2
    T = 1 - 0.17 * math.cos(math.radians(hbp - 30)) + 0.24 * math.cos(math.radians(2 * hbp)) + 0.32 * math.cos(math.radians(3 * hbp + 6)) - 0.20 * math.cos(math.radians(4 * hbp - 63))
    dth = 30 * math.exp(-((hbp - 275) / 25) ** 2)
    Rc = 2 * math.sqrt(Cbp ** 7 / (Cbp ** 7 + 25 ** 7))
    Sl = 1 + 0.015 * (Lbp - 50) ** 2 / math.sqrt(20 + (Lbp - 50) ** 2)
    Sc, Sh = 1 + 0.045 * Cbp, 1 + 0.015 * Cbp * T
    Rt = -math.sin(math.radians(2 * dth)) * Rc
    return math.sqrt((dLp / Sl) ** 2 + (dCp / Sc) ** 2 + (dHp / Sh) ** 2 + Rt * (dCp / Sc) * (dHp / Sh))

def report(name, levels, shown):
    print(f'\n== {name}')
    print('  level       spec      shown        contrast   Lstar')
    cols = [shown(hx(c)) for c in levels.values()]
    for (lvl, c), s in zip(levels.items(), cols):
        print(f'  {lvl:<10}  {c:<8}  {fmt(s):<13}  {contrast(s):5.1f}:1    {lab(s)[0]:5.1f}')
    for kind in ('normal', 'protan', 'deutan', 'tritan'):
        sim = cols if kind == 'normal' else [simulate(c, kind) for c in cols]
        des = [de2000(sim[i], sim[i + 1]) for i in range(len(sim) - 1)]
        print(f'  {kind:<7} adjacent dE2000: ' + '  '.join(f'{d:5.1f}' for d in des) + f'   min {min(des):5.1f}')


LEVELS = ['Good', 'Moderate', 'Bad', 'Very bad', 'Hazardous']


def app_palette(annotation):
    text = (ROOT / 'pulse-eco/source/services/ColorUtils.mc').read_text()
    body = re.search(r':' + annotation + r'\)\nfunction levelColor[^{]*\{(.*?)\n\}', text, re.S).group(1)
    return ['#' + c.upper() for c in re.findall(r'0x([0-9a-fA-F]{6})', body)]


def text_colors():
    text = (ROOT / 'pulse-eco/source/screens/ScreenLayout.mc').read_text()
    colors = {n: '#' + v.upper() for n, v in re.findall(r'const (\w+_COLOR) = 0x([0-9a-fA-F]{6});', text)}
    colors['labels, footer (COLOR_LT_GRAY)'] = '#AAAAAA'
    colors['gauge track'] = '#333333'
    return colors


def worst(levels, shown):
    cols = [shown(hx(c)) for c in levels]
    low = min(contrast(c) for c in cols)
    dist = min(de2000(a, b) for kind in ('normal', 'protan', 'deutan', 'tritan')
               for a, b in zip(*(lambda s: (s, s[1:]))(cols if kind == 'normal' else [simulate(c, kind) for c in cols])))
    return low, dist


if __name__ == '__main__':
    palettes = {'64 colors': (app_palette('colors64'), mip), 'fr55, 8 colors': (app_palette('colors8'), eight)}
    for name, (palette, shown) in palettes.items():
        if len(palette) != len(LEVELS):
            sys.exit(f'expected {len(LEVELS)} level colors in levelColor, found {palette}')
        report(f'app levels (levelColor), {name}', dict(zip(LEVELS, palette)), shown)
    report('reference: US EPA AQI, first five', dict(zip(LEVELS, ['#00E400', '#FFFF00', '#FF7E00', '#FF0000', '#8F3F97'])), mip)
    report('reference: European EAQI (Good, Moderate, Poor, Very poor, Extremely poor)',
           dict(zip(LEVELS, ['#50F0E6', '#F0E641', '#FF5050', '#960032', '#7D2181'])), mip)
    print('\n== text colors on black, as a MIP screen shows them')
    for name, c in text_colors().items():
        s = mip(hx(c))
        print(f'  {name:<32} {c} -> {fmt(s)}  {contrast(s):5.1f}:1')
    print()
    for name, (palette, shown) in palettes.items():
        low, dist = worst(palette, shown)
        print(f'levels, {name}: lowest contrast {low:.1f}:1, closest neighbors dE2000 {dist:.1f}')
        if low < 4.5 or dist < 10:
            sys.exit('FAIL: level colors need at least 4.5:1 on black and dE2000 >= 10 between neighbors')
    print('OK')
