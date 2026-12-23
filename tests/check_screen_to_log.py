"""Check tests/screen_to_log.py on X window dumps made here (no X server, standard library only).

    python tests/check_screen_to_log.py        # prints "check_screen_to_log: OK"

A made-up screen (grey, with a window of known colours on it) is written as
Xvfb writes one, printed, decoded again and compared pixel by pixel: small and
grey for a stalled gesture, in colour and cut to the window for the gallery.
"""
import contextlib
import io
import os
import struct
import sys
import tempfile
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import screen_to_log  # noqa: E402  (this folder has to be on the path first)

WIDTH, HEIGHT = 200, 120
WINDOW = (40, 30, 80, 50)                    # x, y, width, height


def pixel(x, y):
    """The made-up screen's colour at (x, y)."""
    left, top, w, h = WINDOW
    if left <= x < left + w and top <= y < top + h:
        return (0x3B, 0x82, 0xC4) if x < left + w // 2 else (0xD3, y, 0x3D)
    return (0x60, 0x60, 0x60)


def xwd():
    """The screen as a 24-bit little-endian ZPixmap dump with 32 bits a pixel, as Xvfb writes it."""
    name = b"Xvfb\0\0\0\0"
    header = struct.pack(">25I", 100 + len(name), 7, 2, 24, WIDTH, HEIGHT, 0, 0, 32, 0, 32, 32, 4 * WIDTH,
                         4, 0xFF0000, 0xFF00, 0xFF, 8, 256, 0, WIDTH, HEIGHT, 0, 0, 0)
    body = bytearray()
    for y in range(HEIGHT):
        for x in range(WIDTH):
            r, g, b = pixel(x, y)
            body += bytes((b, g, r, 0))
    return header + name + bytes(body)


def read_png(path):
    """(width, height, bytes per pixel, rows) of a PNG whose rows have no filter."""
    with open(path, "rb") as f:
        data = f.read()
    width, height, _depth, kind = struct.unpack(">IIBB", data[16:26])
    at, packed = 8, b""
    while at < len(data):
        size, name = struct.unpack(">I4s", data[at:at + 8])
        if name == b"IDAT":
            packed += data[at + 8:at + 8 + size]
        at += 12 + size
    raw = zlib.decompress(packed)
    n = 3 if kind == 2 else 1
    return width, height, n, [raw[y * (n * width + 1) + 1:(y + 1) * (n * width + 1)] for y in range(height)]


def printed(*args):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        assert screen_to_log.main(list(args)) == 0
    return out.getvalue()


def main():
    with tempfile.TemporaryDirectory() as d:
        def write(name, body):
            with open(os.path.join(d, name), "wb") as f:
                f.write(body)

        write("gesture-1.xwd", xwd())
        write("gallery-01-cut.xwd", xwd())
        write("gallery-01-cut.txt", b"40 30 80 50\n")
        write("gallery-02-whole.xwd", xwd())             # no place: the whole screen
        write("gallery-03-empty.xwd", xwd())
        write("gallery-03-empty.txt", b"150 5 40 20\n")  # nothing but the background is there
        write("gallery-04-bad.xwd", b"not a screen")
        write("gallery-05-off.xwd", xwd())
        write("gallery-05-off.txt", b"900 900 80 50\n")
        log, out = os.path.join(d, "log.txt"), os.path.join(d, "out")
        os.mkdir(out)

        # A stalled gesture's screen: small and grey, as before.
        text = printed(d, "--width", "100")
        assert "gallery" not in text
        with open(log, "w", encoding="utf-8") as f:
            f.write(text)
        one = os.path.join(d, "one.png")
        screen_to_log.main(["--decode", log, one])
        width, height, n, rows = read_png(one)
        assert (width, height, n) == (100, 60, 1), (width, height, n)
        assert rows[0][0] == 0x60 and rows[20][25] == (30 * 0x3B + 59 * 0x82 + 11 * 0xC4) // 100

        # The gallery, from log lines with GitHub's time stamps in front.
        text = printed(d, "--gallery")
        assert "gesture" not in text and "(gallery-04-bad.xwd is not shown: " in text
        with open(log, "w", encoding="utf-8") as f:
            f.writelines("2026-12-22T10:00:00.0000000Z " + line + "\n" for line in text.splitlines())
        screen_to_log.main(["--decode", log, out])
        assert sorted(os.listdir(out)) == ["gallery-01-cut.png", "gallery-02-whole.png",
                                           "gallery-03-empty.png", "gallery-05-off.png"]
        m = screen_to_log.MARGIN
        expected = {"gallery-01-cut.png": (40 - m, 30 - m, 80 + 2 * m, 50 + 2 * m)}
        for name in os.listdir(out):
            left, top, w, h = expected.get(name, (0, 0, WIDTH, HEIGHT))
            width, height, n, rows = read_png(os.path.join(out, name))
            assert (width, height, n) == (w, h, 3), (name, width, height, n)
            for y in range(h):
                for x in range(w):
                    assert tuple(rows[y][3 * x:3 * x + 3]) == pixel(left + x, top + y), (name, x, y)

        empty = os.path.join(d, "nothing")
        os.mkdir(empty)
        assert printed(empty, "--gallery").startswith("(no picture") and printed(empty).startswith("(no screen")
    print("check_screen_to_log: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
