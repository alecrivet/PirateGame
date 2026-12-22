"""Every model has a turntable GIF that's up to date and small, and the gallery shows them all."""
import pathlib
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

import turntable  # noqa: E402

RUN = "python tools/turntable.py"


def decode(data):
    """A tiny GIF reader: returns (width, height, comments, frames as rows of RGB)."""
    assert data[:6] == b"GIF89a"
    width, height, flags = struct.unpack_from("<HHB", data, 6)
    at = 13
    table = []
    if flags & 0x80:
        table = [tuple(data[at + 3 * i:at + 3 * i + 3]) for i in range(2 << (flags & 7))]
        at += 3 * len(table)

    def blocks():
        nonlocal at
        found = b""
        while data[at]:
            found += data[at + 1:at + 1 + data[at]]
            at += 1 + data[at]
        at += 1
        return found

    canvas = [[None] * width for _ in range(height)]
    comments, frames, clear_index = [], [], None
    while data[at] != 0x3B:
        if data[at] == 0x21:
            label = data[at + 1]
            at += 2
            body = blocks()
            if label == 0xFE:
                comments.append(body.decode("ascii"))
            elif label == 0xF9:
                clear_index = body[3] if body[0] & 1 else None
            continue
        assert data[at] == 0x2C
        left, top, wide, high, local = struct.unpack_from("<HHHHB", data, at + 1)
        assert not local
        least = data[at + 10]
        at += 11
        pixels = unlzw(blocks(), least)
        assert len(pixels) == wide * high
        for i, value in enumerate(pixels):
            if value != clear_index:
                canvas[top + i // wide][left + i % wide] = table[value]
        frames.append([row[:] for row in canvas])
    return width, height, comments, frames


def unlzw(data, least):
    clear, end = 1 << least, (1 << least) + 1
    bits = int.from_bytes(data, "little")
    at, size, table, previous, out = 0, least + 1, [], None, []
    while True:
        code = (bits >> at) & ((1 << size) - 1)
        at += size
        if code == clear:
            table = [[i] for i in range(clear)] + [None, None]
            size, previous = least + 1, None
            continue
        if code == end:
            return out
        entry = table[code] if code < len(table) else previous + previous[:1]
        out += entry
        if previous is not None and len(table) < 4096:
            table.append(previous + entry[:1])
            if len(table) == 1 << size and size < 12:
                size += 1
        previous = entry


class Writer(unittest.TestCase):
    def test_frames_come_back_as_they_went_in(self):
        noise = [[(x * 7 + y * 13) % 50 for x in range(97)] for y in range(83)]
        moved = [row[:] for row in noise]
        moved[10][20], moved[40][60] = 3, 4
        flat = [[1] * 97 for _ in range(83)]
        # Long enough, and varied enough, to fill the code table and start it again.
        wild = [[(x * x * 31 + y * y * 17 + x * y) % 251 for x in range(97)] for y in range(83)]
        palette = [(i, 255 - i, i // 2) for i in range(251)]
        frames = [noise, moved, moved, flat, wild]
        width, height, comments, read = decode(turntable.gif(frames, palette, "hello", 10))
        self.assertEqual((width, height, comments), (97, 83, ["hello"]))
        self.assertEqual(read, [[[palette[i] for i in row] for row in frame] for frame in frames])


class Turntables(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.names = turntable.model_names()

    def test_every_model_has_a_current_gif(self):
        stale = [name for name in self.names if not turntable.up_to_date(name)]
        self.assertEqual(stale, [], f"These models changed or have no GIF. Run: {RUN} {' '.join(stale)}")

    def test_no_gif_is_left_over(self):
        extra = sorted(path.stem for path in turntable.OUT.glob("*.gif") if path.stem not in self.names)
        self.assertEqual(extra, [], f"These models are gone. Run: {RUN}")

    def test_gifs_stay_small(self):
        for name in self.names:
            path = turntable.OUT / f"{name}.gif"
            if path.exists():
                self.assertLessEqual(path.stat().st_size, turntable.limit(name),
                                     f"{name}.gif is too big: draw it smaller in tools/turntable.py, then run: {RUN}")

    def test_the_gallery_matches(self):
        path = turntable.OUT / "README.md"
        self.assertTrue(path.exists() and path.read_text("utf-8") == turntable.gallery(self.names),
                        f"art/previews/README.md is out of date. Run: {RUN}")

    def test_drawing_again_gives_the_same_bytes(self):
        """Also catches a change to the drawing code that forgot to say so."""
        name = "item_stone"
        first = turntable.draw(name)
        self.assertEqual(first, turntable.draw(name))
        self.assertTrue(first == (turntable.OUT / f"{name}.gif").read_bytes(),
                        f"The drawing changed: raise \"version\" in SETTINGS in tools/turntable.py, then run: {RUN}")

    def test_the_little_pirate_is_as_big_as_the_real_one(self):
        low, high = turntable.check.Model(turntable.MODELS / "pirate.glb").bounds()
        for drawn, real in zip(turntable.figure_size(), (high[0] - low[0], high[1] - low[1])):
            self.assertAlmostEqual(drawn, real, delta=0.1, msg="Change \"figure\" in tools/turntable.py to match")

    def test_a_changed_color_is_noticed(self):
        data = (turntable.MODELS / "item_stone.glb").read_bytes()
        model = turntable.check.Model(turntable.MODELS / "item_stone.glb")
        old = struct.pack("<4H", *model.colors[0], 65535)
        self.assertIn(old, data)
        with tempfile.TemporaryDirectory() as folder:
            changed = pathlib.Path(folder) / "item_stone.glb"
            changed.write_bytes(data.replace(old, struct.pack("<4H", 65535, 0, 0, 65535)))
            self.assertNotEqual(turntable.fingerprint(changed), turntable.fingerprint(turntable.MODELS / "item_stone.glb"))


if __name__ == "__main__":
    unittest.main()
