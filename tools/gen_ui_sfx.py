"""Sonidos de interfaz sintetizados: clics cortos, suaves y "mullidos".
Uso: python3 tools/gen_ui_sfx.py  (escribe assets/audio/sfx/ui_*.wav)"""
import numpy as np, wave, os
SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")
rng = np.random.default_rng(7)

def t(sec): return np.arange(int(SR * sec)) / SR

def env(n, attack=0.002, decay=0.04):
    x = np.arange(n) / SR
    a = np.clip(x / attack, 0, 1)
    return a * np.exp(-x / decay)

def tone(f0, f1, sec, decay, harm=(1.0,), attack=0.0015):
    x = t(sec)
    f = f0 * (f1 / f0) ** (x / sec)        # barrido exponencial
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = sum(a * np.sin(ph * (i + 1)) for i, a in enumerate(harm))
    return s * env(len(x), attack, decay)

def click(sec=0.006, cutoff=0.35, amp=0.5):
    n = int(SR * sec)
    w = rng.standard_normal(n)
    # paso bajo sencillo: el clic suena a tecla, no a siseo
    y = np.zeros(n); a = cutoff
    for i in range(n):
        y[i] = (y[i - 1] if i else 0) + a * (w[i] - (y[i - 1] if i else 0))
    return y * np.exp(-np.arange(n) / (SR * sec / 4)) * amp

def mix(*parts):
    n = max(len(p) for _, p in parts)
    out = np.zeros(n)
    for off, p in parts:
        o = int(off * SR)
        out[o:o + len(p)] += p[: n - o]
    return out

def save(name, y, gain=0.8, tail=0.02):
    y = np.concatenate([y, np.zeros(int(SR * tail))])
    y = y / max(1e-9, np.max(np.abs(y))) * gain
    fade = np.linspace(1, 0, int(SR * 0.004)); y[-len(fade):] *= fade
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())

# pasar por encima: tic agudo y muy corto, como una tecla de reloj
save("ui_hover", mix((0, click(0.004, 0.5, 0.6)), (0, tone(3200, 2900, 0.03, 0.008, (1, 0.2)))), 0.55)
# seleccionar: clic de tecla + "pop" redondo que baja un poco
save("ui_select", mix((0, click(0.006, 0.3, 0.9)), (0.001, tone(1050, 720, 0.09, 0.03, (1, 0.35, 0.1)))), 0.85)
# volver: pop más grave que baja
save("ui_back", mix((0, click(0.006, 0.25, 0.8)), (0.001, tone(620, 380, 0.1, 0.035, (1, 0.3)))), 0.8)
# interruptor: dos clics, el segundo más agudo (encender) o más grave (apagar)
save("ui_toggle_on", mix((0, click(0.004, 0.4, 0.7)), (0, tone(900, 900, 0.04, 0.01)), (0.045, click(0.004, 0.45, 0.7)), (0.045, tone(1400, 1350, 0.06, 0.018, (1, 0.25)))), 0.75)
save("ui_toggle_off", mix((0, click(0.004, 0.4, 0.7)), (0, tone(1200, 1200, 0.04, 0.01)), (0.045, click(0.004, 0.35, 0.7)), (0.045, tone(760, 720, 0.06, 0.018, (1, 0.25)))), 0.75)
# pestañas y selectores: tic de madera
save("ui_tab", mix((0, click(0.005, 0.35, 0.8)), (0, tone(1600, 1500, 0.05, 0.012, (1, 0.5, 0.25)))), 0.7)
# botón desactivado: golpe sordo
save("ui_deny", mix((0, click(0.008, 0.12, 0.9)), (0, tone(220, 180, 0.09, 0.03, (1, 0.5)))), 0.7)
# reloj con poco tiempo: "tic" seco y "tac" algo más grave, de madera
save("clock_tick", mix((0, click(0.003, 0.45, 1.0)), (0, tone(4600, 4300, 0.03, 0.006, (1, 0.45, 0.2)))), 0.8)
save("clock_tock", mix((0, click(0.003, 0.35, 1.0)), (0, tone(3600, 3400, 0.035, 0.007, (1, 0.45, 0.2)))), 0.8)
# el logo cae en la pantalla de título: golpe grave, ruido que se apaga y cola
def rumble(sec, cutoff, decay):
    return click(sec, cutoff, 1.0) * np.exp(-t(sec)[:int(SR * sec)] / decay)
save("boom", mix((0, tone(150, 32, 1.1, 0.32, (1, 0.4, 0.15))), (0, rumble(1.3, 0.09, 0.5) * 3.0), (0, click(0.05, 0.6, 0.8))), 0.95, 0.05)
print("ok")
