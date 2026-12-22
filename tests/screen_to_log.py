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
HEADER = struct.Struct(">25I")   # an xwd file's header is always written most significant byte first


class NotAScreen(Exception):
    """The file is not an X window dump this script reads."""


def read_xwd(data):
    """(width, height, rows) of an X window dump: each row a bytes of 8-bit grey values."""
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
        rows.append(bytes((30 * red[x] + 59 * green[x] + 11 * blue[x]) // 100 for x in range(width)))
    return width, height, rows


def smaller(width, height, rows, max_width):
    """Every k-th pixel of every k-th row, k the least that fits MAX_WIDTH."""
    k = max(1, -(-width // max_width))
    rows = [row[::k] for row in rows[::k]]
    return len(rows[0]), len(rows), rows


def png(width, height, rows):
    """An 8-bit grey PNG of ROWS."""
    def chunk(kind, body):
        return (struct.pack(">I", len(body)) + kind + body
                + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF))
    raw = b"".join(b"\x00" + row for row in rows)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def show(path, max_width, out=sys.stdout):
    name = os.path.basename(path)
    try:
        with open(path, "rb") as f:
            width, height, rows = read_xwd(f.read())
    except (OSError, NotAScreen) as exc:
        print(f"({name} is not shown: {exc})", file=out)
        return False
    width, height, rows = smaller(width, height, rows, max_width)
    text = base64.b64encode(png(width, height, rows)).decode("ascii")
    print(BEGIN % name, file=out)
    for i in range(0, len(text), 76):
        print(text[i:i + 76], file=out)
    print(END % name, file=out)
    return True


def decode(text_file, png_file):
    """Write the first picture found in TEXT_FILE (log lines, with or without their time stamps)."""
    lines, inside = [], False
    with open(text_file, encoding="utf-8", errors="replace") as f:
        for line in f:
            word = line.split()[-1] if line.split() else ""
            if "-----BEGIN SCREEN" in line:
                inside = True
            elif "-----END SCREEN" in line:
                break
            elif inside:
                lines.append(word)
    if not lines:
        sys.exit("no picture between the markers in " + text_file)
    with open(png_file, "wb") as f:
        f.write(base64.b64decode("".join(lines)))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("folder", help="the folder of gesture-*.xwd files, or with --decode the text file")
    ap.add_argument("out", nargs="?", help="with --decode: the PNG to write")
    ap.add_argument("--newest", type=int, default=2, metavar="N", help="how many to print (default 2)")
    ap.add_argument("--width", type=int, default=960, metavar="W", help="widest picture printed (default 960)")
    ap.add_argument("--decode", action="store_true", help="write a printed picture back as a PNG")
    args = ap.parse_args(argv)
    if args.decode:
        if not args.out:
            ap.error("--decode needs the PNG to write")
        decode(args.folder, args.out)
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
