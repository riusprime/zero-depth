"""Render the Zero Depth score from VSCO 2 CE performances, offline only."""
import argparse
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy import signal
import soundfile as sf

RATE = 44100
OUT = Path("assets/audio/music")
CACHE = Path("build/score")
# MIDI ranges in the source recordings. The keys and harp use C4 for middle C,
# while the rest of the library calls it C3.
PAN = dict(keys=-.12, harp=.24, cello=.18, viola=-.14, strings=-.34,
           horn=-.22, flute=.09, reed=-.04, short=.26, bow=-.32, pluck=.1, hit=0)
SUSTAIN = {"cello", "viola", "strings", "horn", "flute", "reed"}


def midi(name):
    pitch = "C D EF G A B".index(name[0]) + (1 if '#' in name else 0)
    return 12 * (1 + int(name[-1])) + pitch


def instruments():
    bank = {}
    for path in sorted(CACHE.glob("*.wav")):
        part, note = path.stem.split('_')
        pitch = int(note) if part == 'hit' else midi(note[:-1]) + (0 if part in ('keys', 'harp') else 12)
        bank.setdefault(part, {}).setdefault(pitch, []).append(path)
    return bank


BANK = instruments()


def filter_audio(x, freq, kind, rate=RATE):
    return signal.sosfilt(signal.butter(2, freq, kind, fs=rate, output="sos"), x, axis=0).astype("f")


@lru_cache(None)
def sample(path):
    x, rate = sf.read(path, dtype="float32", always_2d=True)
    x = filter_audio(x.mean(axis=1), 36, "highpass", rate)
    if path.name.startswith("keys"):
        x = filter_audio(x, 2350, "lowpass", rate)
    # Match the strongest 100 ms of each recording. Preserve attacks and decay.
    power = np.square(x[:len(x)//(rate//10)*(rate//10)]).reshape(-1, rate//10).mean(1)
    return x / np.sqrt(power.max()), rate


class Session:
    def __init__(self, title, bpm, meter, bars, hall, battle=False):
        self.title, self.meter, self.hall, self.battle = title, meter, hall, battle
        self.rng = np.random.default_rng(sum(map(ord, title)))
        self.n = round(bars * meter * RATE * 60 / bpm)
        self.beat = self.n / (bars * meter)
        self.mix = np.zeros((self.n, 2), "f")
        self.send = np.zeros(self.n, "f")

    def voice(self, part, beat, pitch, length, level, pan=None):
        keys = BANK[part]
        root = min(keys, key=lambda p: abs(pitch-p))
        takes = keys[root]
        path = takes[int(self.rng.integers(len(takes)))]
        raw, sr = sample(path)
        # Vary timing and intonation subtly across desks.
        step = sr / RATE * 2 ** ((pitch-root+self.rng.normal(0, .018))/12)
        count = min(int(length*self.beat), int((len(raw)-2)/step))
        idx = np.arange(count, dtype='f') * step
        whole = idx.astype('i')
        x = raw[whole] + (idx-whole.astype('f')) * (raw[whole+1]-raw[whole])
        long = part in SUSTAIN
        attack = (.16 if self.battle else .46) if long else .002
        release = (.51 if self.battle else 1.12) if long else .68
        a = min(count//3, round(attack*RATE))
        b = min(count//2, round(release*RATE))
        x[:a] *= np.sin(np.linspace(0, np.pi/2, a))**2
        x[-b:] *= np.cos(np.linspace(0, np.pi/2, b))**2
        x *= level * self.rng.uniform(.91, 1.06)
        place = (PAN[part] if pan is None else pan) + self.rng.normal(0, .045)
        gains = np.sqrt([1-place, 1+place])
        time = beat*self.beat + RATE * (self.rng.normal(0, .012 if self.battle else .023) - attack*.3)
        start = round(time) % self.n
        wet = .31 if part in ('hit', 'short', 'bow') else (.95 if long else .78)
        # Wrap every note, including releases and early pickups, at the loop boundary.
        for offset, fragment in ((start, x[:self.n-start]), (0, x[self.n-start:])):
            dest = slice(offset, offset+len(fragment))
            for side in range(2):
                self.mix[dest, side] += fragment * float(gains[side])
            self.send[dest] += fragment * wet

    def bounce(self):
        # Stereo early reflections and a diffuse, dark late tail. Convolution and
        # filters include the previous cycle so no silence or reverb reset at wrap.
        t = np.arange(int(RATE*self.hall))/RATE
        for side in range(2):
            ir = self.rng.normal(size=len(t))*np.exp(-6.9*t/self.hall)*np.clip((t-.03)*17, 0, 1)
            ir = filter_audio(ir, 4200, "lowpass")
            ir = filter_audio(ir, 150, "highpass")
            ir *= (.44 if self.battle else .76)/np.linalg.norm(ir)
            for i, delay in enumerate([.027, .048, .074, .131, .216]):
                ir[int((delay+self.rng.uniform(-.005, .005))*RATE)] += .22/(1+i*.36)
            wet = signal.oaconvolve(self.send, ir)
            self.mix[:, side] += wet[:self.n]
            self.mix[:len(wet)-self.n, side] += wet[self.n:]
        x = np.concatenate((self.mix[-RATE:], self.mix))
        x = filter_audio(filter_audio(x, 34, "highpass"), 13600, "lowpass")[RATE:]
        x *= .115/np.sqrt(np.mean(x*x))
        x = .89*np.tanh(x/.89)
        path = OUT / (self.title+'.ogg')
        OUT.mkdir(exist_ok=True, parents=True)
        with sf.SoundFile(path, "w", RATE, 2, subtype="VORBIS", compression_level=.53) as f:
            for start in range(0, len(x), 16384):
                f.write(x[start:start+16384])
        decoded, sr = sf.read(path, dtype="float32")
        assert decoded.shape == x.shape and sr == RATE
        peak = np.max(abs(decoded))
        seam = np.max(abs(decoded[-1]-decoded[0]))
        assert peak < 1 and seam < .09, (self.title, peak, seam)
        print(f"{self.title:15} {len(x)/RATE:6.1f}s  peak {peak:.3f}  seam {seam:.4f}", flush=True)


# Voicings written low to high. Each line is a separate eight-bar phrase.
# Lead tokens are position:pitch:duration in eighths of a bar. Space between them lets the room ring.
CHORDS = {
    #                 bass  cello  inner voices  colour
    "d": (38, 45, 53, 57, 64), "D": (38, 50, 57, 62, 65),
    "g": (31, 43, 53, 58, 62), "G": (31, 43, 52, 59, 62),
    "b": (34, 46, 53, 57, 62), "B": (34, 41, 50, 55, 60),
    "f": (41, 48, 53, 57, 64), "F": (33, 45, 53, 60, 65),
    "c": (36, 43, 52, 55, 62), "C": (36, 48, 53, 55, 60),
    "a": (33, 45, 52, 55, 60), "A": (33, 45, 52, 57, 61),
    "s": (33, 40, 52, 57, 62), "e": (39, 46, 51, 55, 62),
    "E": (40, 47, 55, 59, 62), "h": (35, 42, 54, 57, 62),
    "x": (38, 45, 52, 57, 62), "p": (38, 45, 51, 58, 62),
    "r": (38, 45, 54, 57, 64), "m": (36, 43, 51, 55, 62),
}

# The answering phrase in the final arena quotes the opening piano line.
HOME = "2:69:3 5:76:2 7:77:3 12:74:5 22:72:2 24:67:4 29:64:3"
LANDSCAPES = {
    # key shift, bpm, beats/bar, reverb tail, chords, lead, three eight-bar lines
    "menu": (0, 57, 4, 5.2, "d b f c g D B s / b c F d g B C A / D f b c G g s x", "keys", [
        HOME+" 33:70:3 37:69:2 39:65:5 47:62:4 54:64:2 57:69:6",
        "0:77:4 6:74:3 11:76:4 16:72:6 22:69:3 28:65:3 33:67:5 40:70:4 45:67:2 48:65:5 56:64:4 62:61:2",
        "0:62:6 6:69:2 8:76:3 12:77:2 14:72:4 20:70:5 27:67:5 34:71:4 40:70:6 48:69:6 55:64:3 59:62:5"]),
    "ruins": (3, 54, 4, 4.8, "g D c b g a x d / f c b D G g C s / g b d f c B a x", "flute", [
        "5:62:5 11:65:2 13:69:6 22:67:6 33:58:4 40:60:5 46:64:2 48:62:9",
        "1:65:6 8:67:4 13:72:3 16:70:6 24:69:7 35:67:3 40:65:4 46:62:5 53:60:3 56:57:4",
        "4:62:2 6:65:2 8:70:6 17:69:5 23:65:7 36:64:4 40:62:7 51:60:4 56:62:6"]),
    "night_rocks": (-3, 51, 4, 6.1, "x p D m e g s x / g m b p d a e C / x e g D m e s x", "reed", [
        "3:57:7 12:58:3 17:57:4 24:55:6 39:51:6 47:52:5 56:50:6",
        "2:53:6 10:55:4 15:58:6 25:63:5 32:62:6 40:60:4 51:58:4 57:55:5",
        "6:57:5 15:58:6 24:57:6 34:55:4 40:51:6 49:52:3 54:57:3 57:50:6"]),
    "red_canyon": (2, 67, 5, 3.5, "D e D C g p s A / b g m e p D e A / d C g e b p s D", "cello", [
        "0:57:5 6:62:2 8:63:6 15:62:5 21:57:2 24:55:5 32:53:3 35:55:5 40:51:5 48:52:5 55:49:5",
        "2:53:3 5:58:5 12:55:6 20:51:4 24:55:5 32:58:4 37:63:2 39:62:6 49:58:6 57:57:6",
        "2:62:5 9:60:5 15:58:6 23:55:2 25:51:5 33:50:6 41:51:5 48:52:3 51:57:5 56:50:6"]),
    "frozen_shore": (5, 48, 3, 6.3, "b c d x f c G g / D a b f E G s A / b B c F g D C x", "strings", [
        "1:65:7 9:67:7 17:69:10 33:72:8 42:67:6 51:71:5 56:70:7",
        "3:69:6 12:67:4 16:65:9 25:64:6 36:62:5 41:67:7 49:64:6 56:61:7",
        "0:62:9 12:65:4 17:67:7 24:69:8 32:70:6 39:69:6 49:65:7 57:64:7"]),
    "starfall": (-2, 62, 4, 5.6, "E h G r E G a h / G D E c G E s A / h E G D g c a x", "harp", [
        "0:71:3 3:78:3 7:81:4 12:78:4 18:79:4 22:74:4 28:76:4 34:71:3 39:67:5 46:71:2 48:72:6 56:74:6",
        "3:79:4 9:77:3 12:74:4 17:76:6 24:72:5 30:67:3 34:74:5 41:71:5 49:69:4 54:64:2 57:73:6",
        "0:74:6 7:71:4 13:76:4 19:79:6 27:77:5 33:70:5 38:74:4 43:72:4 49:69:5 56:64:5"]),
}

def melody(session, bar, phrase, part, shift, gain):
    for token in phrase.split():
        pos, pitch, duration = map(int, token.split(':'))
        start = (bar + pos/8)*session.meter
        length = duration/8*session.meter
        session.voice(part, start, pitch+shift, length, gain*(1 if pos%8 == 0 else .87))


def landscape(title):
    shift, bpm, meter, hall, chart, lead, lines = LANDSCAPES[title]
    s = Session(title, bpm, meter, 24, hall)
    for i, chord in enumerate(chart.replace('/', '').split()):
        bass, low, inner, upper, top = [n+shift for n in CHORDS[chord]]
        t = i*meter
        arc = [1, .84, .93, .8, 1.08, .95, .82, .64][i%8]
        level = arc * [1, 1.16, .91][i//8]
        s.voice("cello", t-.08, bass, meter*1.14, .44*level)
        if i%8 not in (3, 7):
            s.voice("viola", t+.16, inner, meter*.98, .24*level)
        if i in (0, 4, 8, 10, 12, 14, 17, 18, 20, 22):
            s.voice("strings", t+.39, upper+12, meter*.91, .095*level)
        if title == "menu":
            s.voice("keys", t, low, 4.9, .63*level)
            s.voice("keys", t+.095, inner, 3.5, .42*level)
            if i%4 != 3:
                s.voice("harp", t+1.52, upper, 3.7, .35)
                s.voice("harp", t+2, top, 3.3, .45)
            if i in (3, 6, 11, 19, 23):
                s.voice("harp", t+2.55, top+12, 3, .29, -.48)
        elif title == "ruins":
            for j, p in enumerate([low, inner, upper, top, upper, inner]):
                if j < (6, 3, 4, 1)[i%4]:
                    s.voice("harp", t+j*.52, p, 3.1, (.76-.066*j)*level)
            if i%4 == 2:
                s.voice("reed", t+1, upper, 3.25, .25, -.36)
        elif title == "night_rocks":
            s.voice("horn", t+.6, low, 4, .26*arc)
            if i%4 != 1:
                s.voice("keys", t+.49, bass+12, 4.6, .77, -.32)
                s.voice("keys", t+1.05, top, 3.8, .51)
            if i%4 == 3:
                s.voice("harp", t+2, upper+12, 4, .32)
                s.voice("hit", t-.9, 5, 5, .08)
        elif title == "red_canyon":
            for j, p in enumerate([low, upper, top, inner, upper]):
                s.voice("pluck" if j in (0, 3) else "harp", t+[0, 1, 1.5, 3, 3.5][j],
                        p, 2, [.52, .33, .42, .41, .32][j]*level, -.35)
            if i%8 < 6:
                s.voice("hit", t, i%2, 1.9, .53*level)
                s.voice("hit", t+3, 1-i%2, 1.6, .32)
            if 8 <= i < 16:
                s.voice("flute", t+.18, top+12, 3.8, .21)
        elif title == "frozen_shore":
            s.voice("keys", t, low, 4.3, .59*level)
            if i%4 != 2:
                s.voice("keys", t+1.55, top+12, 3.4, .66)
                s.voice("harp", t+2, upper+12, 3.6, .46, .46)
            if 7 <= i < 15:
                s.voice("reed", t+.38, upper, 2.95, .22)
        elif title == "starfall":
            s.voice("horn", t-.3, low, 4.5, .23)
            for j, p in enumerate([low, upper, inner, top, inner, upper]):
                if i%4 != 3 or j < 2:
                    s.voice("keys", t+j*2/3, p, 2.8, [.64, .37, .31, .55, .28, .31][j]*level)
            if i%8 in (2, 3, 5, 6):
                s.voice("flute", t+.35, top, 3.5, .2, -.28)
    for i, line in enumerate(lines):
        gain = dict(keys=1.25, harp=1.14, strings=.36, cello=.7, reed=.49, flute=.45)[lead]
        melody(s, 8*i, line, lead, shift, gain)
    s.bounce()

# Meter, orchestration, accented subdivisions and counter-rhythms change by region.
FIGHTS = {
    # bpm, meter, shift, ostinato accents, chart, themes
    "iron": (107, 4, 0, (0, 3, 6),
             "D D b g D C e A / g b d c g e s A / g b d f c B a x / D D b g D C e A",
             ["0:50:5 6:57:2 8:62:6 16:58:3 20:53:3 24:55:7 32:57:4 38:53:3 42:55:6 48:51:6 56:52:7",
              "2:62:4 8:65:7 16:64:3 20:65:2 22:67:7 32:62:6 40:63:7 49:62:5 56:61:6"]),
    "tempest": (116, 5, -2, (0, 2, 5, 8),
                "g e B A g e s D / b C D g b m s A / g b d f c B a x / g e B A g e s D",
                ["0:55:6 8:58:5 14:55:2 16:53:5 24:57:7 32:55:7 40:51:5 48:52:6 56:50:7",
                 "1:65:4 8:67:5 14:65:3 17:62:6 24:58:6 32:62:5 38:65:2 40:63:6 48:62:7 56:61:7"]),
    "eclipse": (102, 3, 3, (0, 3, 4),
                "E d E c g E s A / D b g a f c e A / g b d f c B a x / b c F d g B C A / E d E c g e s A",
                ["0:52:5 8:53:4 12:57:3 16:59:7 24:55:6 32:58:4 38:55:2 40:59:7 48:57:6 56:61:6",
                 "0:69:5 8:70:6 16:67:3 21:65:3 24:64:6 32:65:7 40:67:6 48:63:6 56:61:7"]),
    "final": (119, 4, 0, (0, 2, 3, 6),
              "D p b A g m e A / d b f c g D B s / g b d f c B a x / b c F d g B C A / D p b A g m e A",
              ["0:50:6 8:51:6 16:53:4 21:50:2 24:49:7 32:55:5 39:58:4 44:55:3 48:51:6 56:52:6",
               HOME+" 33:70:3 37:69:2 39:65:5 47:62:4 54:64:2 57:69:6"]),
}


def battle(title):
    tempo, beats, shift, accents, chart, lines = FIGHTS[title]
    progression = chart.replace('/', '').split()
    s = Session(title, tempo, beats, len(progression), 3.6, True)
    for i, chord in enumerate(progression):
        t = i*beats
        bass, low, inner, upper, top = [n+shift for n in CHORDS[chord]]
        section = i//8
        bridge = section == 2 and i%8 < 4
        last = i >= len(progression)-8
        power = .58 if bridge else (1.13 if last else .92)
        s.voice("cello", t, bass, beats*1.1, .6*power)
        s.voice("viola", t, inner, beats*1.12, .31)
        if section%2 or last or title == "tempest":
            s.voice("strings", t-.1, upper+12, beats, .27)
        if last or title == "final":
            s.voice("horn", t+.1, low, beats, .48*power, .3)
        if i%8 == 0:
            s.voice("hit", t, 4, 7, .36*power, -.42)
        if i%8 == 7:
            s.voice("hit", t+beats*.38, 6, beats*.68, .69, .26)
        for j in range(beats*2):
            pos = t + j*.5
            strong = j in accents
            if strong and not bridge:
                s.voice("hit", pos, (j+i)%2, 2, (1.24 if j == 0 else .7)*power)
                if j or last:
                    s.voice("hit", pos+.035, 2+(i+j)%2, 1.55, .52*power, .27)
            if j == 0 or (strong and not bridge):
                s.voice("short", pos, bass, .96, .91*power)
                s.voice("bow", pos+.02, inner, .81, .61*power)
            elif not bridge and (i%4 != 3 or j < beats):
                s.voice("short", pos, low if j%2 else bass, .62, .43*power)
            if (section%2 or last) and j%2:
                s.voice("bow", pos, upper if j%4 == 1 else top, .73, .36)
            if title == "eclipse" or bridge:
                s.voice("harp", pos, [inner, upper, top, upper][j%4]+12, 2.45, .58)
        if title in ("iron", "final") and i%4 == 0:
            s.voice("hit", t+.025, 7, 2, .14, .44)
        if title == "tempest" and i%2 == 1:
            s.voice("keys", t+2.55, top+12, 3.2, .72)
        if title == "final" and section%2:
            s.voice("keys", t, inner, 4, .84)
    for i in range(len(progression)//8):
        if i%2 == 0:
            theme = lines[0] if not i or i == len(progression)//8-1 else LANDSCAPES["ruins"][6][2]
            melody(s, 8*i, theme, "horn", shift, .87)
            if i:
                melody(s, 8*i, theme, "strings", shift+12, .48)
        else:
            theme = lines[1] if i == 1 or len(progression) == 32 else LANDSCAPES["menu"][6][1]
            melody(s, 8*i, theme, "strings", shift, .64)
            melody(s, 8*i, theme, "keys" if title == "final" else "flute", shift, .67)
    s.bounce()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("tracks", nargs="*", default=[*LANDSCAPES, *FIGHTS])
    for name in parser.parse_args().tracks:
        (landscape if name in LANDSCAPES else battle)(name)
