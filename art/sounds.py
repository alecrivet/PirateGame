"""Makes the game's sounds from filtered noise, so there are no licenses to track.

    python art/sounds.py
"""
import array
import math
import pathlib
import random
import struct
import sys

SOUNDS = pathlib.Path(__file__).resolve().parent.parent / "game" / "assets" / "sounds"
RATE = 44100


def noise(count, seed):
    chance = random.Random(seed)
    return [chance.random() * 2 - 1 for _ in range(count)]


def low_pass(samples, hertz, looped=False):
    """Softens everything above `hertz`. A looped sound is filtered as if already repeating."""
    amount = 1 - math.exp(-math.tau * hertz / RATE)
    level = 0.0
    if looped:
        for s in samples[-RATE:]:
            level += amount * (s - level)
    out = []
    for s in samples:
        level += amount * (s - level)
        out.append(level)
    return out


def band(samples, low, high, looped=False):
    top = low_pass(low_pass(samples, high, looped), high, looped)
    return [a - b for a, b in zip(top, low_pass(top, low, looped))]


def leveled(samples, peak):
    loudest = max(map(abs, samples))
    return [s * peak / loudest for s in samples]


def waves():
    """Two sets of swells washing past, over a steady low rumble. Everything repeats every 10 s."""
    count = RATE * 10
    rumble = leveled(band(noise(count, 1), 40, 220, True), 1.0)
    wash = leveled(band(noise(count, 2), 250, 1100, True), 1.0)
    hiss = leveled(band(noise(count, 3), 1500, 5000, True), 1.0)
    out = []
    for i in range(count):
        turn = math.tau * i / count
        # Whole numbers of swells per loop, so the end flows into the start.
        first = (0.5 + 0.5 * math.sin(2 * turn + 0.6 * math.sin(turn))) ** 2
        second = (0.5 + 0.5 * math.sin(3 * turn + 2.1)) ** 3
        late = (0.5 + 0.5 * math.sin(2 * turn - 0.7)) ** 3  # foam hisses after the swell passes
        out.append(rumble[i] * (0.4 + 0.25 * first) + wash[i] * (0.18 + 0.5 * first + 0.3 * second)
                   + hiss[i] * (0.04 + 0.22 * late + 0.1 * second))
    return leveled(out, 0.6)


def sail():
    """Canvas catching the wind: one big snap, then a few smaller flutters."""
    count = int(RATE * 0.9)
    body = leveled(band(noise(count, 4), 90, 500), 1.0)
    snap = leveled(band(noise(count, 5), 700, 3200), 1.0)
    out = [0.0] * count
    for start, loud in ((0.02, 1.0), (0.17, 0.5), (0.28, 0.6), (0.40, 0.32), (0.50, 0.22), (0.61, 0.12)):
        for i in range(int(start * RATE), count):
            t = i / RATE - start
            rise = min(1.0, t / 0.006)
            thump = math.sin(math.tau * (62 + 50 * math.exp(-t * 30)) * t) * math.exp(-t * 26)
            out[i] += loud * rise * (0.7 * body[i] * math.exp(-t * 20) + 0.55 * snap[i] * math.exp(-t * 45)
                                     + 0.45 * thump)
    fade = int(RATE * 0.1)
    for i in range(fade):
        out[count - 1 - i] *= i / fade
    return leveled(out, 0.8)


def _bite(seed, low, high, grit, thud, seconds):
    """A blade biting into the ground: a scrape of grit, then a thud as the block comes loose."""
    count = int(RATE * seconds)
    scrape = leveled(band(noise(count, seed), low, high), 1.0)
    crumbs = leveled(band(noise(count, seed + 1), 60, 380), 1.0)
    out = []
    for i in range(count):
        t = i / RATE
        rub = min(1.0, t / 0.02) * math.exp(-max(0.0, t - 0.05) * 32) * (0.75 + 0.25 * math.sin(math.tau * grit * t))
        late = max(0.0, t - 0.06)
        fall = min(1.0, late / 0.004) * math.exp(-late * 24)
        thump = math.sin(math.tau * (thud + thud * math.exp(-late * 40)) * late)
        out.append(0.6 * scrape[i] * rub + fall * (0.5 * crumbs[i] + 0.7 * thump))
    fade = int(RATE * 0.04)
    for i in range(fade):
        out[count - 1 - i] *= i / fade
    return leveled(out, 0.8)


def dig_soft():
    return _bite(6, 500, 2600, 38, 70, 0.32)


def dig_hard():
    """Stone rings as well: two high notes that don't quite agree."""
    out = _bite(8, 1800, 6500, 55, 95, 0.4)
    for i in range(len(out)):
        t = i / RATE
        out[i] += min(1.0, t / 0.002) * math.exp(-t * 26) * 0.35 * (
            math.sin(math.tau * 2350 * t) + 0.7 * math.sin(math.tau * 3610 * t))
    fade = int(RATE * 0.04)
    for i in range(fade):
        out[len(out) - 1 - i] *= i / fade
    return leveled(out, 0.7)


def hum():
    """One huge closed-mouth note that swells and sags, a little out of tune with itself. It repeats every 6 s."""
    seconds = 6
    count = RATE * seconds
    out = [0.0] * count
    # Whole numbers of waves, wobbles and swells fit in the loop, so it has no seam.
    for voice, (hertz, loud, wobble) in enumerate(((82.5, 1.0, 27), (83.0, 0.7, 31), (123.0, 0.45, 23), (165.5, 0.3, 29))):
        for harmonic, share in enumerate((1.0, 0.7, 0.55, 0.3, 0.2, 0.1, 0.07), 1):
            for i in range(count):
                turn = math.tau * i / count
                phase = harmonic * (turn * hertz * seconds + 0.45 * math.sin(wobble * turn + voice))
                swell = 0.8 + 0.2 * math.sin((voice + 1) * turn + 2 * voice)
                out[i] += loud * share * swell * math.sin(phase)
    return leveled(out, 0.7)


def bang(seconds, crack, boom, pitch, seed):
    """Gunpowder: a sharp crack, a falling thump and a rumbling tail. Higher `boom` lasts longer."""
    count = int(RATE * seconds)
    sharp = leveled(band(noise(count, seed), 900, 6000), 1.0)
    body = leveled(band(noise(count, seed + 1), 60, 700), 1.0)
    tail = leveled(band(noise(count, seed + 2), 30, 240), 1.0)
    out = []
    for i in range(count):
        t = i / RATE
        thump = math.sin(math.tau * (pitch * t + pitch * 0.12 * (1 - math.exp(-t * 20))))
        fade = min(1.0, (count - i) / (RATE * 0.1))
        out.append(fade * min(1.0, t / 0.002) * math.tanh(
            1.6 * (crack * sharp[i] * math.exp(-t * 28) + body[i] * math.exp(-t * 9 / boom)
                   + thump * math.exp(-t * 7 / boom) + 0.5 * tail[i] * math.exp(-t * 2.5 / boom))))
    return leveled(out, 0.85)


def lob():
    """A hollow "foomp", as if from a very large bottle."""
    count = int(RATE * 0.6)
    air = leveled(band(noise(count, 20), 120, 900), 1.0)
    out = []
    for i in range(count):
        t = i / RATE
        tone = math.sin(math.tau * (95 * t + 9 * (1 - math.exp(-t * 14))))
        fade = min(1.0, (count - i) / (RATE * 0.1))
        out.append(fade * min(1.0, t / 0.004) * (tone * math.exp(-t * 11) + 0.7 * air[i] * math.exp(-t * 18)))
    return leveled(out, 0.8)


def whoosh():
    """Something thrown past your ear: air that rises and falls."""
    count = int(RATE * 0.3)
    air = leveled(band(noise(count, 30), 400, 2200), 1.0)
    return leveled([air[i] * math.sin(math.pi * i / count) ** 2 for i in range(count)], 0.25)


def knock(seconds, pitches, slap, seed):
    """Something hollow or soft being hit: a few ringing pitches under a slap."""
    count = int(RATE * seconds)
    skin = leveled(band(noise(count, seed), 300, 3000), 1.0)
    out = []
    for i in range(count):
        t = i / RATE
        ring = sum(math.sin(math.tau * p * t) * math.exp(-t * (18 + 9 * n)) for n, p in enumerate(pitches))
        fade = min(1.0, (count - i) / (RATE * 0.05))
        out.append(fade * min(1.0, t / 0.002) * (ring + slap * skin[i] * math.exp(-t * 60)))
    return leveled(out, 0.6)


def voice(seconds, pitch, vowels, loud, seed):
    """A gruff throat: buzzing at `pitch`, shaped by a mouth. All three are functions of the time in
    seconds; `vowels` gives the two pitches in hertz that the mouth lets through the most."""
    count = int(RATE * seconds)
    rasp = leveled(low_pass(noise(count, seed), 60), 1.0)
    breath = leveled(band(noise(count, seed + 1), 500, 3500), 1.0)
    phase = 0.0
    rings = [[0.0, 0.0], [0.0, 0.0]]
    out = []
    for i in range(count):
        t = i / RATE
        phase += pitch(t) * (1 + 0.05 * rasp[i]) / RATE
        buzz = (1 - 2 * (phase % 1.0)) * (1 + 0.35 * rasp[i]) + 0.12 * breath[i]
        total = 0.25 * buzz
        for ring, hertz, share in zip(rings, vowels(t), (1.0, 0.6)):
            # A resonator: it rings at one pitch and dies away quickly.
            keep = math.exp(-math.pi * 110 / RATE)
            now = (1 - keep) * 2 * buzz + 2 * keep * math.cos(math.tau * hertz / RATE) * ring[0] - keep * keep * ring[1]
            ring[1], ring[0] = ring[0], now
            total += share * now
        out.append(total)
    out = leveled(out, 1.0)
    for i in range(count):
        t = i / RATE
        out[i] = math.tanh(1.6 * out[i]) * loud(t) * max(min(1.0, t / 0.012, (seconds - t) / 0.05), 0.0)
    return leveled(low_pass(out, 4500), 0.8)


def shout():
    """"Oi!", rising at the end."""
    def slide(t):
        return min(max((t - 0.12) / 0.14, 0.0), 1.0)
    return voice(0.42, lambda t: 150 + 75 * slide(t), lambda t: (480 - 170 * slide(t), 850 + 1250 * slide(t)),
                 lambda t: 1.0 - 0.5 * slide(t - 0.12), 30)


def laugh():
    """"Har har har har haaar", in time with the emote."""
    starts = (0.0, 0.24, 0.48, 0.72, 0.98)

    def since(t):
        return min(t - s for s in starts if s <= t)
    return voice(1.55, lambda t: 175 - 35 * t + 30 * math.exp(-since(t) * 14), lambda t: (700, 1180),
                 lambda t: math.exp(-since(t) * (9 if t < 0.98 else 4)) * min(1.0, since(t) / 0.02), 32)


def raspberry():
    """Lips flapping, slower and slower as the air runs out."""
    count = int(RATE * 1.25)
    air = leveled(band(noise(count, 34), 150, 2600), 1.0)
    wobble = leveled(low_pass(noise(count, 35), 14), 1.0)
    phase = 0.0
    out = []
    for i in range(count):
        t = i / RATE
        phase += (62 - 26 * t + 9 * wobble[i]) / RATE
        flap = math.exp(-(phase % 1.0) * 6)
        out.append((0.75 * air[i] + 0.6 * math.sin(math.tau * 3 * phase)) * flap * min(1.0, t / 0.02, (1.25 - t) / 0.12))
    return leveled(low_pass(out, 3200), 0.75)


def write_wav(path, samples, loop=False):
    values = array.array("h", (round(s * 32767) for s in samples))
    if sys.byteorder == "big":
        values.byteswap()
    data = values.tobytes()
    chunks = struct.pack("<4sIHHIIHH", b"fmt ", 16, 1, 1, RATE, RATE * 2, 2, 16)
    if loop:
        # Godot reads this chunk on import and repeats the sound without further settings.
        chunks += struct.pack("<4sI9I", b"smpl", 60, 0, 0, 1_000_000_000 // RATE, 60, 0, 0, 0, 1, 0)
        chunks += struct.pack("<6I", 0, 0, 0, len(values) - 1, 0, 0)
    chunks += struct.pack("<4sI", b"data", len(data)) + data
    path.write_bytes(struct.pack("<4sI4s", b"RIFF", 4 + len(chunks), b"WAVE") + chunks)


def main():
    SOUNDS.mkdir(parents=True, exist_ok=True)
    write_wav(SOUNDS / "waves.wav", waves(), loop=True)
    write_wav(SOUNDS / "sail.wav", sail())
    write_wav(SOUNDS / "dig_soft.wav", dig_soft())
    write_wav(SOUNDS / "dig_hard.wav", dig_hard())
    write_wav(SOUNDS / "hum.wav", hum(), loop=True)
    write_wav(SOUNDS / "blunderbuss.wav", bang(1.2, 1.0, 1.0, 70, 10))
    write_wav(SOUNDS / "grenade_launcher.wav", lob())
    write_wav(SOUNDS / "burst.wav", bang(2.2, 0.6, 2.0, 42, 14))
    write_wav(SOUNDS / "throw.wav", whoosh())
    write_wav(SOUNDS / "bonk.wav", knock(0.4, [310, 497, 820], 0.4, 32))
    write_wav(SOUNDS / "catch.wav", knock(0.2, [140], 1.0, 34))
    write_wav(SOUNDS / "shout.wav", shout())
    write_wav(SOUNDS / "laugh.wav", laugh())
    write_wav(SOUNDS / "raspberry.wav", raspberry())
    for path in sorted(SOUNDS.glob("*.wav")):
        print(f"{path.name}: {path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
