"""Original chiptune SFX + music for Velocity Rush (procedurally synthesised, CC0)."""
import numpy as np, wave, os, sys
ROOT = sys.argv[1]
SR = 22050

def save(name, sig):
    sig = np.clip(sig, -1, 1)
    data = (sig * 32000 * 0.9).astype(np.int16)
    with wave.open(os.path.join(ROOT, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())

def t(d): return np.arange(int(SR * d)) / SR
def sq(f, d, duty=0.5):
    ph = np.cumsum(np.broadcast_to(f, t(d).shape) / SR) % 1.0
    return np.where(ph < duty, 1.0, -1.0)
def tri(f, d):
    ph = np.cumsum(np.broadcast_to(f, t(d).shape) / SR) % 1.0
    return 4 * np.abs(ph - 0.5) - 1
def env(n, a=0.005, r=0.5):
    e = np.ones(n); na = max(1, int(a * SR)); e[:na] = np.linspace(0, 1, na)
    e *= np.linspace(1, 0, n) ** r if r else 1
    return e
def noise(d):
    rng = np.random.default_rng(1); return rng.uniform(-1, 1, int(SR * d))
def seq(notes, dur, wave_fn=sq, vol=0.5, duty=0.5):
    out = []
    for f in notes:
        s = wave_fn(f, dur, duty) if wave_fn is sq else wave_fn(f, dur)
        out.append(s * env(len(s), r=1.0) * vol)
    return np.concatenate(out)

def E(x, a=0.005, r=1.0):
    return x * env(len(x), a, r)

def sfx():
    o = 'assets/audio/sfx/'
    save(o + 'ui_hover.wav', E(sq(1320, 0.04, 0.25)) * 0.25)
    save(o + 'ui_click.wav', E(np.concatenate([sq(880, 0.03, .5), sq(1760, 0.05, .5)])) * 0.35)
    save(o + 'ui_back.wav', E(np.concatenate([sq(988, 0.04), sq(659, 0.07)])) * 0.3)
    save(o + 'ui_confirm.wav', seq([523, 659, 784, 1047], 0.06, vol=0.35, duty=0.25))
    save(o + 'ui_error.wav', E(np.concatenate([sq(220, 0.09), sq(165, 0.16)]), r=0.7) * 0.35)
    ring = np.concatenate([sq(1568, 0.05, .25), E(sq(2093, 0.18, .25), r=1.5)]) * 0.3
    save(o + 'ring_collect.wav', ring)
    save(o + 'countdown_beep.wav', E(sq(660, 0.15, .5), r=0.6) * 0.35)
    save(o + 'countdown_go.wav', E(sq(1320, 0.4, .5), r=0.8) * 0.35)
    save(o + 'chat_send.wav', seq([784, 1175], 0.05, vol=0.3, duty=0.125))
    save(o + 'chat_receive.wav', seq([1175, 988, 1319], 0.05, vol=0.3, duty=0.125))
    save(o + 'player_join.wav', seq([392, 523, 659, 784], 0.05, vol=0.3))
    save(o + 'player_ready.wav', seq([659, 988], 0.07, vol=0.3, duty=0.25))
    sweep = np.linspace(200, 1800, int(0.35 * SR))
    whoosh = E(noise(0.35)[:len(sweep)] * 0.5 + sq(sweep, 0.35, .5)[:len(sweep)] * 0.15, a=0.1, r=1.2)
    save(o + 'transition_whoosh.wav', whoosh * 0.6)

def music(name, bpm, prog, lead_pat, bars_per_chord=1):
    beat = 60 / bpm; step = beat / 2  # eighth notes
    N = lambda m: 440 * 2 ** ((m - 69) / 12)
    lead, bass, drums = [], [], []
    for ci, (root, third, fifth) in enumerate(prog):
        for b in range(bars_per_chord):
            for s in range(8):
                # bass: root octave pumping
                m = root - 24 + (12 if s % 2 else 0)
                x = tri(N(m), step); bass.append(x * env(len(x), r=0.4) * 0.45)
                # lead pattern indexes into chord tones (+octave)
                p = lead_pat[(ci * bars_per_chord + b) % len(lead_pat)][s]
                if p is None:
                    lead.append(np.zeros(int(step * SR)))
                else:
                    tones = [root, third, fifth, root + 12, third + 12]
                    x = sq(N(tones[p] + 12), step, 0.25); lead.append(x * env(len(x), r=0.8) * 0.22)
                # drums
                n = int(step * SR)
                if s % 4 == 0:
                    kf = np.linspace(150, 40, n); k = np.sin(2 * np.pi * np.cumsum(kf) / SR) * env(n, r=2) * 0.6
                elif s % 4 == 2:
                    k = noise(step) * env(n, r=3) * 0.35
                else:
                    k = noise(step) * env(n, r=8) * 0.12
                drums.append(k)
    L, B, D = map(np.concatenate, (lead, bass, drums))
    mix = L + B + D
    mix = mix / max(1e-6, np.max(np.abs(mix))) * 0.8
    save('assets/audio/music/' + name, mix)

if __name__ == '__main__':
    os.chdir(ROOT)
    sfx()
    pat = [[0, None, 2, 3, None, 2, 4, 3], [3, 2, None, 0, 2, None, 1, 2], [0, 1, 2, 3, 4, 3, 2, 1], [4, None, 3, None, 2, 1, 0, None]]
    # C - Am - F - G  (I vi IV V)  menu: relaxed tempo
    music('menu_theme.wav', 128, [(60, 64, 67), (57, 60, 64), (53, 57, 60), (55, 59, 62)] * 2, pat)
    # race: faster, A minor driving progression
    pat2 = [[0, 2, 3, 2, 4, 2, 3, 2], [0, 0, 2, 3, None, 3, 4, None], [3, 2, 0, 2, 3, 4, 3, 1], [0, None, 0, 2, 3, None, 4, 4]]
    music('race_theme.wav', 160, [(57, 60, 64), (53, 57, 60), (55, 59, 62), (52, 56, 59)] * 2, pat2)
    print('audio ok')
