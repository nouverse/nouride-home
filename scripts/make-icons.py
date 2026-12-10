#!/usr/bin/env python3
"""The app's icons, from the Android app's cat (assets/icon_cat.webp, the dashboard's head with its sparkles cut).

macOS draws an app icon as a rounded square on Apple's grid (an 824-pixel body on a 1024 canvas), so the cat's head
sits on its lavender there, as it sits on a disc on Android; the Dev build's is the same cat on yellow. The menu bar's
icon is the head's silhouette as a template image (black and alpha only), which macOS draws in the menu bar's colour;
the app draws the one with the helmet's brim line and its N cut out (tray-helmet.png), and the plain one (tray.png) is
kept.
A template has no colour to tell the Dev build by, so the Dev build's carries a shape: a filled dot in the lower right
corner, cut out of the head with a clear ring so it reads as a badge at menu bar size.

Android TV's launcher shows an app by its banner, 320x180 at xhdpi: the cat's head on its lavender at the left and the
app's name in Fredoka, ink on lavender; the Dev build's on yellow, with its own name.

An iPhone cuts an icon's corners itself and takes no transparency, so the iOS app's is the whole square in lavender
with the cat's head in its middle. Its asset catalogue takes no WebP, so the cat's head and poses are written there as
PNG from the Android app's.

Run from the repository's root: python3 scripts/make-icons.py, then `bunx tauri icon` on each source (README).
"""
import math

from PIL import Image, ImageDraw, ImageFont

CANVAS = 1024
BODY = 824
RADIUS = 185
RELEASE = "#EFEAFB"  # Android's icon_background, the cat's hoodie lavender
DEV = "#FFD84D"  # Android's debug icon_background


def app_icon(color: str, out: str) -> None:
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    plate = Image.new("RGBA", (BODY, BODY), (0, 0, 0, 0))
    ImageDraw.Draw(plate).rounded_rectangle((0, 0, BODY - 1, BODY - 1), RADIUS, fill=color)
    cat = Image.open("assets/icon_cat.webp").convert("RGBA")
    size = int(BODY * 0.84)
    cat = cat.resize((size, size), Image.LANCZOS)
    plate.alpha_composite(cat, ((BODY - size) // 2, (BODY - size) // 2))
    off = (CANVAS - BODY) // 2
    canvas.alpha_composite(plate, (off, off))
    canvas.save(out)


def tray_icon(out: str, px: int, dev: bool = False) -> None:
    cat = Image.open("assets/icon_cat.webp").convert("RGBA")
    box = cat.getbbox()
    cat = cat.crop(box)
    side = max(cat.size)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.alpha_composite(cat, ((side - cat.size[0]) // 2, (side - cat.size[1]) // 2))
    alpha = square.split()[3].resize((px, px), Image.LANCZOS)
    if dev:
        alpha = dev_badge(alpha, px)
    template = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    template.putalpha(alpha)
    template.save(out)


# The helmet's lines, in icon_cat.webp's pixels: the brim's top edge, left to right, and the N on the dome, centred
# between the ears and turned with the head.
BRIM = [(42.1, 291.9), (107.8, 261.0), (186.7, 234.1), (285.4, 215.0), (351.1, 211.7), (416.9, 224.9)]
BRIM_WIDTH = 15.8
N_CENTRE = (235.4, 164.4)
N_SIZE = (48.7, 71.0)
N_WIDTH = 13.8
N_TURN = -14  # degrees
N_LEAN = -0.05  # horizontal shift per unit of height


def n_stroke(scale: float) -> list[tuple[float, float]]:
    """The N as one stroke: left stem up, the diagonal down, right stem up."""
    w, h = N_SIZE
    turn = math.radians(N_TURN)
    points = []
    for x, y in ((-w / 2, h / 2), (-w / 2, -h / 2), (w / 2, h / 2), (w / 2, -h / 2)):
        x += N_LEAN * y
        rx = x * math.cos(turn) - y * math.sin(turn)
        ry = x * math.sin(turn) + y * math.cos(turn)
        points.append(((N_CENTRE[0] + rx) * scale, (N_CENTRE[1] + ry) * scale))
    return points


def helmet_tray_icon(out: str, px: int, dev: bool = False) -> None:
    """The head's silhouette with the helmet's brim line and its N cut out, drawn at four times the cat's size."""
    scale = 4
    cat = Image.open("assets/icon_cat.webp").convert("RGBA")
    box = cat.getbbox()
    alpha = cat.split()[3].resize((cat.width * scale, cat.height * scale), Image.LANCZOS)
    draw = ImageDraw.Draw(alpha)
    draw.line([(x * scale, y * scale) for x, y in BRIM], fill=0, width=round(BRIM_WIDTH * scale), joint="curve")
    stroke = n_stroke(scale)
    width = round(N_WIDTH * scale)
    draw.line(stroke, fill=0, width=width, joint="curve")
    for x, y in (stroke[0], stroke[-1]):
        draw.ellipse((x - width / 2, y - width / 2, x + width / 2, y + width / 2), fill=0)
    alpha = alpha.crop(tuple(v * scale for v in box))
    side = max(alpha.size)
    square = Image.new("L", (side, side), 0)
    square.paste(alpha, ((side - alpha.width) // 2, (side - alpha.height) // 2))
    alpha = square.resize((px, px), Image.LANCZOS)
    if dev:
        alpha = dev_badge(alpha, px)
    template = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    template.putalpha(alpha)
    template.save(out)


def dev_badge(alpha: Image.Image, px: int) -> Image.Image:
    """The Dev mark, drawn at eight times the size and scaled down so its edges are smooth."""
    scale = 8
    big = px * scale
    dot = int(px * 0.36) * scale
    ring = int(px * 0.08) * scale
    mask = alpha.resize((big, big), Image.LANCZOS)
    draw = ImageDraw.Draw(mask)
    x1 = y1 = big - 1
    draw.ellipse((x1 - dot - 2 * ring, y1 - dot - 2 * ring, x1, y1), fill=0)
    draw.ellipse((x1 - dot - ring, y1 - dot - ring, x1 - ring, y1 - ring), fill=255)
    return mask.resize((px, px), Image.LANCZOS)


BANNER = (320, 180)
INK = "#221E2E"  # Android's ink
FREDOKA = "apps/android/app/src/main/assets/fonts/fredoka_medium.ttf"


def tv_banner(color: str, name: str, out: str) -> None:
    """Drawn at four times its size and scaled down, so the cat's edge and the words stay smooth."""
    scale = 4
    w, h = BANNER[0] * scale, BANNER[1] * scale
    banner = Image.new("RGBA", (w, h), color)
    cat = Image.open("assets/icon_cat.webp").convert("RGBA")
    side = int(h * 0.78)
    cat = cat.resize((side, side), Image.LANCZOS)
    left = int(h * 0.12)
    banner.alpha_composite(cat, (left, (h - side) // 2))
    draw = ImageDraw.Draw(banner)
    x = left + side + int(h * 0.06)
    room = w - x - int(h * 0.12)
    lines = name.split(" ", 1)
    size = int(h * 0.30)
    while True:
        font = ImageFont.truetype(FREDOKA, size)
        if max(draw.textlength(line, font=font) for line in lines) <= room:
            break
        size -= 2
    gap = int(size * 0.15)
    tall = len(lines) * size + (len(lines) - 1) * gap
    y = (h - tall) // 2
    for line in lines:
        draw.text((x, y), line, font=font, fill=INK, anchor="lt")
        y += size + gap
    banner.convert("RGB").resize(BANNER, Image.LANCZOS).save(out)


IOS_ASSETS = "apps/ios/App/Assets.xcassets"
ANDROID_PICTURES = "apps/android/app/src/main/res/drawable-nodpi"


def ios_icon(color: str, out: str) -> None:
    icon = Image.new("RGBA", (CANVAS, CANVAS), color)
    cat = Image.open("assets/icon_cat.webp").convert("RGBA")
    size = int(CANVAS * 0.74)
    cat = cat.resize((size, size), Image.LANCZOS)
    icon.alpha_composite(cat, ((CANVAS - size) // 2, (CANVAS - size) // 2))
    icon.convert("RGB").save(out)


def ios_pictures() -> None:
    for name in ("icon_cat", "mascot_hello", "mascot_ride", "mascot_thumbs", "mascot_unplugged"):
        Image.open(f"{ANDROID_PICTURES}/{name}.webp").convert("RGBA").save(f"{IOS_ASSETS}/{name}.imageset/{name}.png")


if __name__ == "__main__":
    tv_banner(RELEASE, "Nouride Home", "apps/android/app/src/main/res/drawable-xhdpi/banner.png")
    tv_banner(DEV, "Nouride Home Dev", "apps/android/app/src/debug/res/drawable-xhdpi/banner.png")
    app_icon(RELEASE, "apps/desktop/src-tauri/icons/source.png")
    app_icon(DEV, "apps/desktop/src-tauri/icons-dev/source.png")
    tray_icon("apps/desktop/src-tauri/icons/tray.png", 44)
    tray_icon("apps/desktop/src-tauri/icons-dev/tray.png", 44, dev=True)
    helmet_tray_icon("apps/desktop/src-tauri/icons/tray-helmet.png", 44)
    helmet_tray_icon("apps/desktop/src-tauri/icons-dev/tray-helmet.png", 44, dev=True)
    ios_icon(RELEASE, f"{IOS_ASSETS}/AppIcon.appiconset/icon.png")
    ios_pictures()
    print("icons written")
