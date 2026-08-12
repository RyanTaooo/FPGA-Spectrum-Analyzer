import numpy as np
import math

# --- parameters (must match the Verilog) ---
N     = 32          # samples per bin computation
FRAC  = 12          # fractional bits (Q?.12 fixed-point)
SCALE = 1 << FRAC   # 4096

# choose a target bin k. Goertzel measures frequency k of N.
k = 4
coeff_float = 2.0 * math.cos(2.0 * math.pi * k / N)
coeff_fixed = round(coeff_float * SCALE)

# --- input: a sine exactly at bin k, amplitude 0.5 ---
n = np.arange(N)
x_float = 0.5 * np.sin(2.0 * math.pi * k * n / N)
x_fixed = np.round(x_float * SCALE).astype(np.int64)

# --- floating-point Goertzel (the "truth") ---
def goertzel_float(x, coeff):
    s1 = s2 = 0.0
    for xn in x:
        s0 = xn + coeff*s1 - s2
        s2 = s1; s1 = s0
    mag2 = s1*s1 + s2*s2 - coeff*s1*s2
    return mag2

# --- fixed-point Goertzel (bit-exact model of the Verilog) ---
def goertzel_fixed(x, coeff_fx):
    s1 = 0; s2 = 0
    for xn in x:
        # s0 = xn + (coeff*s1)>>FRAC - s2  (all Q.FRAC integers)
        prod = (coeff_fx * s1) >> FRAC
        s0 = xn + prod - s2
        s2 = s1; s1 = s0
    # mag2 = s1^2 + s2^2 - (coeff*s1*s2)>>FRAC   (result is Q.(2*FRAC) scaled... track it)
    term = (coeff_fx * s1) >> FRAC
    term = (term * s2)           # this mixes scales; keep consistent below
    mag2 = s1*s1 + s2*s2 - term
    return mag2, s1, s2

mag2_float = goertzel_float(x_float, coeff_float)
mag2_fx, s1, s2 = goertzel_fixed(x_fixed, coeff_fixed)

# express fixed mag2 back in float units: it's scaled by SCALE^2
mag2_fx_asfloat = mag2_fx / (SCALE*SCALE)

print(f"N={N} FRAC={FRAC} k={k}")
print(f"coeff_float={coeff_float:.6f}  coeff_fixed={coeff_fixed}")
print(f"final states: s1={s1}  s2={s2}")
print(f"mag2 float  = {mag2_float:.4f}")
print(f"mag2 fixed  = {mag2_fx}  (= {mag2_fx_asfloat:.4f} in float units)")
print(f"relative error vs float = {abs(mag2_fx_asfloat-mag2_float)/mag2_float*100:.2f}%")

# also compare against numpy FFT magnitude at bin k for sanity
X = np.fft.rfft(x_float)
print(f"numpy |X[{k}]|^2 (scaled) for reference = {abs(X[k])**2:.4f}")

# emit the exact integer intermediates so we can check Verilog bit-exactly
print("EXPECT_S1", s1)
print("EXPECT_S2", s2)
print("EXPECT_MAG2", mag2_fx)
