"""Print the screen a GUI test failed on into the job's log, as a small picture.

CI keeps the screen of a stalled gesture as an X window dump (the file Xvfb
writes with -fbdir, copied by TagGuiTests.keepScreen as gesture-*.xwd) and
uploads it as an artifact. An artifact can only be opened by a person with a
browser; whoever reads the log alone (a terminal, an agent) cannot see it. So
this prints the newest such screens as text: a grey PNG, every second pixel,
base64 between two marker lines.

    python tests/screen_to_log.py DIR [--newest N] [--width W]

To see one again, copy the lines between its markers into a file and run

    python tests/screen_to_log.py --decode FILE OUT.png

With an existing folder in place of OUT.png every picture of FILE (the whole
log of a job, say) is written into it, each under its own name.

With --gallery it prints the pictures of the app's windows that
tests/gallery/make_gallery.m took (gallery-*.xwd), in name order, in colour and
at full size, each cut to its window: the file of the same name ending in .txt
holds the window's place on the screen, "x y width height" in pixels from the
top left corner. Without that file, or when the place is off the screen or
shows one colour only, the whole screen is printed.

    python tests/screen_to_log.py --gallery DIR

Standard library only. It changes nothing and never fails a job: a file it
cannot read is said and passed over (exit 0).
"""

import argparse
import base64
import glob
import os
import struct
import sys
import zlib

BEGIN = "-----BEGIN SCREEN %s (png, base64)-----"
END = "-----END SCREEN %s-----"
GALLERY_LIMIT = 14          # pictures --gallery prints at most: a log has to stay readable
MARGIN = 6                  # pixels of the screen shown around a window
HEADER = struct.Struct(">25I")   # an xwd file's header is always written most significant byte first


class NotAScreen(Exception):
    """The file is not an X window dump this script reads."""


def read_xwd(data, colour=False):
    """(width, height, rows) of an X window dump: each row a bytes of 8-bit grey values.

    With COLOUR each row holds three bytes a pixel, red, green and blue."""
    if len(data) < HEADER.size:
        raise NotAScreen("shorter than an xwd header")
    (header_size, version, pixmap_format, _depth, width, height, _xoffset, byte_order,
     _unit, _bit_order, _pad, bits_per_pixel, bytes_per_line, _visual, red_mask,
     green_mask, blue_mask, _bits_per_rgb, _entries, ncolors, *_window) = HEADER.unpack_from(data)
    if version != 7 or pixmap_format != 2:
        raise NotAScreen("not a version 7 ZPixmap dump")
    if bits_per_pixel not in (24, 32) or not (0 < width <= 16384 and 0 < height <= 16384):
        raise NotAScreen(f"{bits_per_pixel} bits per pixel, {width} x {height}")
    start = header_size + 12 * ncolors
    if len(data) < start + bytes_per_line * height:
        raise NotAScreen("cut short")
    size = bits_per_pixel // 8
    order = "little" if byte_order == 0 else "big"

    def place(mask):
        """Index within a pixel of the byte a colour mask covers (masks are whole bytes here)."""
        for k in range(size):
            if mask == 0xFF << (8 * k):
                return k if order == "little" else size - 1 - k
        raise NotAScreen(f"a colour mask of 0x{mask:x}")

    r, g, b = place(red_mask), place(green_mask), place(blue_mask)
    rows = []
    for y in range(height):
        line = data[start + y * bytes_per_line: start + y * bytes_per_line + width * size]
        red, green, blue = line[r::size], line[g::size], line[b::size]
        if colour:
            row = bytearray(3 * width)
            row[0::3], row[1::3], row[2::3] = red, green, blue
            rows.append(bytes(row))
            continue
        rows.append(bytes((30 * red[x] + 59 * green[x] + 11 * blue[x]) // 100 for x in range(width)))
    return width, height, rows


def smaller(width, height, rows, max_width):
    """Every k-th pixel of every k-th row, k the least that fits MAX_WIDTH."""
    k = max(1, -(-width // max_width))
    rows = [row[::k] for row in rows[::k]]
    return len(rows[0]), len(rows), rows


def cut(width, height, rows, place):
    """The part of the colour picture ROWS at PLACE (x, y, width, height), with a margin; all of it if there is none."""
    if place is None:
        return width, height, rows
    x, y, w, h = place
    left, top = max(0, x - MARGIN), max(0, y - MARGIN)
    right, bottom = min(width, x + w + MARGIN), min(height, y + h + MARGIN)
    if right - left < 16 or bottom - top < 16:
        return width, height, rows
    part = [row[3 * left:3 * right] for row in rows[top:bottom]]
    if len(set(part)) == 1 and part[0] == part[0][:3] * (right - left):
        return width, height, rows          # one colour: the window is not there
    return right - left, bottom - top, part


def read_place(path):
    """The four whole numbers of the .txt file beside a gallery picture, or None."""
    try:
        with open(os.path.splitext(path)[0] + ".txt", encoding="ascii") as f:
            numbers = [int(word) for word in f.read().split()]
    except (OSError, ValueError):
        return None
    return tuple(numbers) if len(numbers) == 4 else None


def png(width, height, rows, colour=False):
    """An 8-bit PNG of ROWS: grey, or with COLOUR three bytes a pixel."""
    def chunk(kind, body):
        return (struct.pack(">I", len(body)) + kind + body
                + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF))
    raw = b"".join(b"\x00" + row for row in rows)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2 if colour else 0, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def show(path, max_width, out=None, gallery=False):
    """Print the picture of PATH: small and grey, or with GALLERY in colour and cut to its window."""
    out = out or sys.stdout
    name = os.path.basename(path)
    try:
        with open(path, "rb") as f:
            width, height, rows = read_xwd(f.read(), colour=gallery)
    except (OSError, NotAScreen) as exc:
        print(f"({name} is not shown: {exc})", file=out)
        return False
    if gallery:
        width, height, rows = cut(width, height, rows, read_place(path))
    else:
        width, height, rows = smaller(width, height, rows, max_width)
    text = base64.b64encode(png(width, height, rows, colour=gallery)).decode("ascii")
    print(BEGIN % name, file=out)
    for i in range(0, len(text), 76):
        print(text[i:i + 76], file=out)
    print(END % name, file=out)
    return True


def pictures(text_file):
    """(name, PNG bytes) of each picture in TEXT_FILE (log lines, with or without their time stamps)."""
    found, name, lines = [], None, []
    with open(text_file, encoding="utf-8", errors="replace") as f:
        for line in f:
            words = line.split()
            if "-----BEGIN SCREEN" in line:
                name, lines = line.split("BEGIN SCREEN", 1)[1].split(" (png", 1)[0].strip(), []
            elif "-----END SCREEN" in line:
                if name is not None and lines:
                    found.append((name, base64.b64decode("".join(lines))))
                name = None
            elif name is not None and words:
                lines.append(words[-1])
    return found


def decode(text_file, target):
    """Write the first picture of TEXT_FILE to the file TARGET, or every one into the folder TARGET."""
    found = pictures(text_file)
    if not found:
        sys.exit("no picture between the markers in " + text_file)
    if not os.path.isdir(target):
        found = found[:1]
    for name, body in found:
        path = target
        if os.path.isdir(target):
            path = os.path.join(target, os.path.splitext(os.path.basename(name))[0] + ".png")
        with open(path, "wb") as f:
            f.write(body)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("folder", help="the folder of gesture-*.xwd (gallery-*.xwd) files, or with --decode the text file")
    ap.add_argument("out", nargs="?", help="with --decode: the PNG to write, or a folder for every picture")
    ap.add_argument("--newest", type=int, default=2, metavar="N", help="how many to print (default 2)")
    ap.add_argument("--width", type=int, default=960, metavar="W", help="widest picture printed (default 960)")
    ap.add_argument("--gallery", action="store_true",
                    help="print the pictures of the app's windows, in colour and at full size")
    ap.add_argument("--decode", action="store_true", help="write a printed picture back as a PNG")
    args = ap.parse_args(argv)
    if args.decode:
        if not args.out:
            ap.error("--decode needs the PNG to write")
        decode(args.folder, args.out)
        return 0
    if args.gallery:
        files = sorted(glob.glob(os.path.join(args.folder, "gallery-*.xwd")))
        if not files:
            print(f"(no picture of the app's windows was kept in {args.folder})")
        for path in files[:GALLERY_LIMIT]:
            show(path, 0, gallery=True)
        for path in files[GALLERY_LIMIT:]:
            print(f"({os.path.basename(path)} is not shown: {GALLERY_LIMIT} pictures at most)")
        return 0
    files = sorted(glob.glob(os.path.join(args.folder, "gesture-*.xwd")), key=os.path.getmtime)
    if not files:
        print(f"(no screen of a stalled gesture was kept in {args.folder})")
        return 0
    for path in files[-max(1, args.newest):]:
        show(path, max(16, args.width))
    return 0


if __name__ == "__main__":
    sys.exit(main())
