"""Numeric JEE and NEET reels: physics, chemistry and maths drills whose right
answer is computed from the formula. Wrong answers come from the usual
slips (a missing half, a squared term forgotten, a wrong sign or unit)."""
import math
from fractions import Fraction

from common import dedupe, item, num, rng

LABEL = {'physics': 'Physics', 'chemistry': 'Chemistry', 'maths': 'Maths'}


def u(x, unit):
    return f'{num(x)} {unit}'.strip()


# ------------------------------------------------------------------ physics
def p_suvat_v(r):
    u0, a, t = r.randint(0, 20), r.randint(1, 6), r.randint(2, 10)
    v = u0 + a * t
    return ('physics', 'kinematics', 1, f'A body starts at {u0} m/s and accelerates at {a} m/s² for {t} s. What is its final speed?',
            u(v, 'm/s'), [u(a * t, 'm/s'), u(u0 + a * t * t, 'm/s'), u(u0 * t + a, 'm/s')], 'v = u + at.')


def p_suvat_s(r):
    u0, a, t = r.randint(0, 10), r.randint(1, 6) * 2, r.randint(2, 8)
    s = u0 * t + a * t * t // 2
    return ('physics', 'kinematics', 2, f'Starting at {u0} m/s with acceleration {a} m/s², how far does a body go in {t} s?',
            u(s, 'm'), [u(u0 * t + a * t * t, 'm'), u(u0 * t + a * t // 2, 'm'), u(a * t * t // 2, 'm') if u0 else u(a * t, 'm')],
            's = ut + ½at².')


def p_suvat_v2(r):
    u0, a, s = r.randint(0, 10), r.randint(1, 5) * 2, r.randint(2, 12) * 5
    v2 = u0 * u0 + 2 * a * s
    return ('physics', 'kinematics', 2, f'A car moving at {u0} m/s accelerates at {a} m/s² over {s} m. What is v²?',
            u(v2, 'm²/s²'), [u(u0 * u0 + a * s, 'm²/s²'), u(u0 + 2 * a * s, 'm²/s²'), u(2 * a * s, 'm²/s²') if u0 else u(4 * a * s, 'm²/s²')],
            'v² = u² + 2as.')


def p_freefall(r):
    h = r.choice([5, 20, 45, 80, 125, 180, 245, 320])
    t = math.sqrt(2 * h / 10)
    return ('physics', 'kinematics', 1, f'A stone is dropped from {h} m. How long does it take to reach the ground? (g = 10 m/s²)',
            u(t, 's'), [u(h / 10, 's'), u(2 * t, 's'), u(math.sqrt(h / 10), 's')], 't = √(2h/g).')


def p_projectile_range(r):
    v = r.choice([10, 20, 30, 40, 50])
    th = r.choice([15, 30, 45, 60, 75])
    R = v * v * math.sin(math.radians(2 * th)) / 10
    return ('physics', 'projectile', 2, f'A ball is thrown at {v} m/s at {th}° to the ground. What is its range? (g = 10 m/s²)',
            u(R, 'm'), [u(v * v / 10, 'm') if th != 45 else u(v * v / 20, 'm'), u(R / 2, 'm'), u(2 * R, 'm')],
            'R = u² sin 2θ / g.')


def p_projectile_h(r):
    v = r.choice([10, 20, 30, 40])
    th = r.choice([30, 45, 60, 90])
    H = (v * math.sin(math.radians(th))) ** 2 / 20
    return ('physics', 'projectile', 2, f'A ball is launched at {v} m/s at {th}°. What is its maximum height? (g = 10 m/s²)',
            u(H, 'm'), [u(H * 2, 'm'), u(v * v / 20, 'm') if th != 90 else u(v * v / 10, 'm'), u(H / 2, 'm')],
            'H = u² sin²θ / 2g.')


def p_newton(r):
    m, a = r.randint(2, 20), r.randint(1, 9)
    return ('physics', 'laws of motion', 1, f'What net force gives a {m} kg mass an acceleration of {a} m/s²?',
            u(m * a, 'N'), [u(m + a, 'N'), u(m / a, 'N'), u(m * a * 10, 'N')], 'F = ma.')


def p_friction(r):
    m, mu = r.randint(2, 20), r.choice([0.1, 0.2, 0.25, 0.3, 0.4, 0.5])
    f = mu * m * 10
    return ('physics', 'laws of motion', 2, f'A {m} kg block rests on a floor with μ = {mu}. What is the maximum friction force? (g = 10 m/s²)',
            u(f, 'N'), [u(mu * m, 'N'), u(m * 10, 'N'), u(f / 2, 'N')], 'f = μmg.')


def p_lift(r):
    m, a = r.randint(40, 80), r.randint(1, 4)
    up = r.random() < 0.5
    N = m * (10 + a) if up else m * (10 - a)
    d = 'up' if up else 'down'
    return ('physics', 'laws of motion', 2, f'A {m} kg person stands in a lift accelerating {d} at {a} m/s². What does the scale read? (g = 10 m/s²)',
            u(N, 'N'), [u(m * 10, 'N'), u(m * (10 - a) if up else m * (10 + a), 'N'), u(m * a, 'N')], 'N = m(g ± a).')


def p_ke(r):
    m, v = r.randint(1, 20), r.randint(1, 12)
    return ('physics', 'work and energy', 1, f'What is the kinetic energy of a {m} kg body moving at {v} m/s?',
            u(m * v * v / 2, 'J'), [u(m * v * v, 'J'), u(m * v / 2, 'J'), u(m * v, 'J')], 'KE = ½mv².')


def p_pe(r):
    m, h = r.randint(1, 20), r.randint(2, 30)
    return ('physics', 'work and energy', 1, f'What is the potential energy of a {m} kg mass raised {h} m? (g = 10 m/s²)',
            u(m * 10 * h, 'J'), [u(m * h, 'J'), u(m * 10 * h / 2, 'J'), u(10 * h, 'J')], 'PE = mgh.')


def p_power(r):
    m, h, t = r.randint(10, 100), r.randint(2, 20), r.choice([2, 4, 5, 10, 20])
    P = m * 10 * h / t
    return ('physics', 'work and energy', 2, f'A motor lifts {m} kg through {h} m in {t} s. What is its power? (g = 10 m/s²)',
            u(P, 'W'), [u(m * h / t, 'W'), u(m * 10 * h * t, 'W'), u(m * 10 * h, 'W')], 'P = mgh / t.')


def p_spring(r):
    k, x = r.choice([100, 200, 400, 500, 800, 1000]), r.choice([0.05, 0.1, 0.2, 0.25])
    return ('physics', 'work and energy', 2, f'A spring of k = {k} N/m is stretched by {x} m. What energy is stored?',
            u(k * x * x / 2, 'J'), [u(k * x * x, 'J'), u(k * x / 2, 'J'), u(k * x, 'J')], 'E = ½kx².')


def p_momentum(r):
    m1, v1, m2 = r.randint(1, 10), r.randint(2, 12), r.randint(1, 10)
    v = Fraction(m1 * v1, m1 + m2)
    return ('physics', 'momentum', 2, f'A {m1} kg body at {v1} m/s hits a {m2} kg body at rest and they stick together. What is their common speed?',
            u(float(v), 'm/s'), [u(v1 / 2, 'm/s'), u(m1 * v1 / m2, 'm/s'), u(v1, 'm/s')], 'm₁v₁ = (m₁ + m₂)v.')


def p_recoil(r):
    M, m, v = r.randint(2, 10), r.choice([0.01, 0.02, 0.05, 0.1]), r.choice([100, 200, 300, 400, 500])
    V = m * v / M
    return ('physics', 'momentum', 2, f'A {M} kg gun fires a {m} kg bullet at {v} m/s. What is the recoil speed of the gun?',
            u(V, 'm/s'), [u(M * v / 1000, 'm/s'), u(V * 10, 'm/s'), u(m * v, 'm/s')], 'MV = mv.')


def p_circular(r):
    m, v, rad = r.randint(1, 10), r.randint(2, 12), r.randint(1, 8)
    F = m * v * v / rad
    return ('physics', 'circular motion', 2, f'A {m} kg mass moves at {v} m/s in a circle of radius {rad} m. What centripetal force acts on it?',
            u(F, 'N'), [u(m * v / rad, 'N'), u(m * v * v * rad, 'N'), u(F / 2, 'N')], 'F = mv²/r.')


def p_g_height(r):
    k = r.choice([1, 2, 3])
    ratio = Fraction(1, (1 + k) ** 2)
    return ('physics', 'gravitation', 3, f'At a height of {k}R above Earth (R = Earth’s radius), what fraction of surface g remains?',
            f'{ratio}', [f'{Fraction(1, 1 + k)}', f'{Fraction(1, k * k + 1)}', f'{Fraction(1, 2 * (k + 1))}'], 'g ∝ 1/(R + h)².')


def p_pendulum(r):
    L = r.choice([0.25, 1, 2.25, 4, 6.25, 9])
    T = 2 * math.pi * math.sqrt(L / 10)
    return ('physics', 'oscillations', 2, f'What is the period of a simple pendulum {L} m long? (g = 10 m/s²)',
            u(T, 's'), [u(2 * math.pi * L / 10, 's'), u(math.pi * math.sqrt(L / 10), 's'), u(2 * math.pi * math.sqrt(10 / L), 's')],
            'T = 2π√(L/g).')


def p_wave(r):
    f, lam = r.choice([50, 100, 170, 256, 340, 500]), r.choice([0.5, 1, 2, 1.5, 0.2])
    return ('physics', 'waves', 1, f'A wave has frequency {f} Hz and wavelength {lam} m. What is its speed?',
            u(f * lam, 'm/s'), [u(f / lam, 'm/s'), u(lam / f, 'm/s'), u(f * lam * 2, 'm/s')], 'v = fλ.')


def p_ohm(r):
    V, R = r.choice([3, 6, 9, 12, 24, 220]), r.choice([2, 3, 4, 6, 10, 20, 55])
    return ('physics', 'current electricity', 1, f'A {R} Ω resistor is connected to {V} V. What current flows?',
            u(V / R, 'A'), [u(V * R, 'A'), u(R / V, 'A'), u(V / R / 2, 'A')], 'I = V/R.')


def p_series_parallel(r):
    a, b = r.choice([2, 3, 4, 6, 12]), r.choice([3, 4, 6, 12])
    par = r.random() < 0.6
    val = a * b / (a + b) if par else a + b
    how = 'parallel' if par else 'series'
    return ('physics', 'current electricity', 1, f'What is the total resistance of {a} Ω and {b} Ω in {how}?',
            u(val, 'Ω'), [u(a + b if par else a * b / (a + b), 'Ω'), u(a * b, 'Ω'), u(abs(a - b) or a / 2, 'Ω')],
            '1/R = 1/R₁ + 1/R₂ in parallel; R = R₁ + R₂ in series.')


def p_power_elec(r):
    V, I = r.choice([6, 12, 110, 220, 230]), r.choice([0.5, 1, 2, 5, 10])
    return ('physics', 'current electricity', 1, f'A device draws {I} A at {V} V. What power does it use?',
            u(V * I, 'W'), [u(V / I, 'W'), u(V * I * I, 'W'), u(I * I / V, 'W')], 'P = VI.')


def p_cell(r):
    E, ri, R = r.choice([1.5, 2, 3, 6, 12]), r.choice([0.5, 1, 2]), r.choice([1, 2, 4, 5, 10])
    return ('physics', 'current electricity', 2, f'A cell of emf {E} V and internal resistance {ri} Ω drives a {R} Ω resistor. What current flows?',
            u(E / (R + ri), 'A'), [u(E / R, 'A'), u(E / ri, 'A'), u(E * (R + ri), 'A')], 'I = E / (R + r).')


def p_capacitor(r):
    C, V = r.choice([2, 4, 5, 10, 20, 50]), r.choice([2, 5, 10, 12, 100])
    E = C * V * V / 2
    return ('physics', 'electrostatics', 2, f'A {C} μF capacitor is charged to {V} V. How much energy does it store?',
            u(E, 'μJ'), [u(C * V * V, 'μJ'), u(C * V / 2, 'μJ'), u(C * V, 'μJ')], 'E = ½CV².')


def p_cap_series(r):
    a, b = r.choice([2, 3, 4, 6, 12]), r.choice([3, 4, 6, 12])
    ser = r.random() < 0.6
    val = a * b / (a + b) if ser else a + b
    how = 'series' if ser else 'parallel'
    return ('physics', 'electrostatics', 2, f'What is the total capacitance of {a} μF and {b} μF in {how}?',
            u(val, 'μF'), [u(a + b if ser else a * b / (a + b), 'μF'), u(a * b, 'μF'), u(abs(a - b) or a / 2, 'μF')],
            'Capacitors add in parallel; reciprocals add in series.')


def p_coulomb(r):
    k = r.choice([2, 3, 4])
    return ('physics', 'electrostatics', 2, f'If the distance between two charges is made {k} times larger, the force becomes what?',
            f'1/{k * k} of before', [f'1/{k} of before', f'{k * k} times', f'{k} times'], 'F ∝ 1/r².')


def p_lens(r):
    f, uo = r.choice([10, 15, 20, 25]), r.choice([30, 40, 50, 60])
    v = Fraction(f * uo, uo - f)
    return ('physics', 'optics', 2, f'An object is {uo} cm in front of a convex lens of focal length {f} cm. Where is the image?',
            f'{num(float(v))} cm on the other side', [f'{num(float(Fraction(f * uo, uo + f)))} cm on the other side',
            f'{num(float(v))} cm on the same side', f'{uo - f} cm on the other side'], '1/v − 1/u = 1/f (u negative).')


def p_mirror(r):
    R = r.choice([10, 20, 30, 40, 50, 60])
    return ('physics', 'optics', 1, f'What is the focal length of a spherical mirror with radius of curvature {R} cm?',
            u(R / 2, 'cm'), [u(R, 'cm'), u(R * 2, 'cm'), u(R / 4, 'cm')], 'f = R/2.')


def p_lens_power(r):
    f = r.choice([10, 20, 25, 40, 50, 100, -25, -50])
    return ('physics', 'optics', 1, f'What is the power of a lens of focal length {f} cm?',
            f'{num(100 / f)} D', [f'{num(f / 100)} D', f'{num(-100 / f)} D', f'{num(10 / f)} D'], 'P = 1/f, with f in metres.')


def p_refraction(r):
    n = r.choice([1.25, 1.5, 2, 2.4])
    return ('physics', 'optics', 1, f'Light enters a medium of refractive index {n}. What is its speed there? (c = 3 × 10⁸ m/s)',
            f'{num(3 / n)} × 10⁸ m/s', [f'{num(3 * n)} × 10⁸ m/s', '3 × 10⁸ m/s', f'{num(n / 3)} × 10⁸ m/s'], 'v = c/n.')


def p_photo(r):
    E, phi = r.choice([3, 4, 5, 6, 8]), r.choice([1.5, 2, 2.5, 3])
    if E <= phi:
        E = phi + 2
    return ('physics', 'modern physics', 2, f'Photons of {E} eV fall on a metal with work function {phi} eV. What is the maximum kinetic energy of the electrons?',
            u(E - phi, 'eV'), [u(E + phi, 'eV'), u(E, 'eV'), u(phi, 'eV')], 'KE = hν − φ.')


def p_halflife(r):
    n = r.choice([1, 2, 3, 4, 5])
    t = r.choice([2, 5, 10, 20])
    return ('physics', 'modern physics', 2, f'A sample has a half-life of {t} days. What fraction is left after {t * n} days?',
            f'1/{2 ** n}', [f'1/{2 * n}', f'1/{2 ** (n + 1)}', f'1/{n + 1}'], 'After n half-lives, (½)ⁿ is left.')


def p_bohr(r):
    n = r.choice([1, 2, 3, 4])
    Z = r.choice([1, 2, 3])
    E = -13.6 * Z * Z / (n * n)
    atom = {1: 'hydrogen', 2: 'He⁺', 3: 'Li²⁺'}[Z]
    return ('physics', 'modern physics', 3, f'What is the energy of the n = {n} level of {atom}?',
            u(E, 'eV'), [u(-13.6 / (n * n), 'eV') if Z > 1 else u(-13.6 / n, 'eV'), u(-13.6 * Z / n, 'eV'), u(-E, 'eV')],
            'Eₙ = −13.6 Z²/n² eV.')


def p_heat(r):
    m, dT = r.choice([0.5, 1, 2, 5]), r.choice([10, 20, 25, 50])
    Q = m * 4200 * dT
    return ('physics', 'thermal physics', 1, f'How much heat raises {m} kg of water by {dT} °C? (c = 4200 J/kg K)',
            u(Q, 'J'), [u(m * 4200, 'J'), u(4200 * dT, 'J') if m != 1 else u(Q * 2, 'J'), u(m * dT, 'J')], 'Q = mcΔT.')


def p_carnot(r):
    Th, Tc = r.choice([400, 500, 600, 800, 1000]), r.choice([200, 250, 300])
    eta = 1 - Tc / Th
    return ('physics', 'thermodynamics', 2, f'What is the efficiency of a Carnot engine between {Th} K and {Tc} K?',
            f'{num(eta * 100)}%', [f'{num(Tc / Th * 100)}%', f'{num((1 - Tc / Th) * 50)}%', '100%'], 'η = 1 − T_c/T_h.')


def p_transformer(r):
    Np, Ns, Vp = r.choice([100, 200, 500]), r.choice([50, 1000, 2000, 25]), r.choice([110, 220, 240])
    Vs = Vp * Ns / Np
    return ('physics', 'electromagnetic induction', 2, f'A transformer has {Np} primary and {Ns} secondary turns. With {Vp} V input, what is the output?',
            u(Vs, 'V'), [u(Vp * Np / Ns, 'V'), u(Vp, 'V'), u(Vs * 2, 'V')], 'Vₛ/Vₚ = Nₛ/Nₚ.')


def p_debroglie(r):
    V = r.choice([1, 4, 25, 100, 400, 900])
    lam = 12.27 / math.sqrt(V)
    return ('physics', 'modern physics', 3, f'What is the de Broglie wavelength of an electron accelerated through {V} V?',
            f'{num(lam)} Å', [f'{num(12.27 / V)} Å', f'{num(lam * 2)} Å', f'{num(12.27 * math.sqrt(V))} Å'], 'λ = 12.27/√V Å.')


PHYSICS = [p_suvat_v, p_suvat_s, p_suvat_v2, p_freefall, p_projectile_range, p_projectile_h, p_newton, p_friction,
           p_lift, p_ke, p_pe, p_power, p_spring, p_momentum, p_recoil, p_circular, p_g_height, p_pendulum, p_wave,
           p_ohm, p_series_parallel, p_power_elec, p_cell, p_capacitor, p_cap_series, p_coulomb, p_lens, p_mirror,
           p_lens_power, p_refraction, p_photo, p_halflife, p_bohr, p_heat, p_carnot, p_transformer, p_debroglie]


# ---------------------------------------------------------------- chemistry
MASS = {'H': 1, 'C': 12, 'N': 14, 'O': 16, 'Na': 23, 'Mg': 24, 'Al': 27, 'S': 32, 'Cl': 35.5,
        'K': 39, 'Ca': 40, 'Fe': 56, 'Cu': 63.5, 'Zn': 65}
COMPOUNDS = {
    'H₂O': {'H': 2, 'O': 1}, 'CO₂': {'C': 1, 'O': 2}, 'NH₃': {'N': 1, 'H': 3}, 'CH₄': {'C': 1, 'H': 4},
    'NaCl': {'Na': 1, 'Cl': 1}, 'NaOH': {'Na': 1, 'O': 1, 'H': 1}, 'HCl': {'H': 1, 'Cl': 1},
    'H₂SO₄': {'H': 2, 'S': 1, 'O': 4}, 'CaCO₃': {'Ca': 1, 'C': 1, 'O': 3}, 'C₆H₁₂O₆': {'C': 6, 'H': 12, 'O': 6},
    'KCl': {'K': 1, 'Cl': 1}, 'MgO': {'Mg': 1, 'O': 1}, 'HNO₃': {'H': 1, 'N': 1, 'O': 3},
    'C₂H₅OH': {'C': 2, 'H': 6, 'O': 1}, 'Al₂O₃': {'Al': 2, 'O': 3}, 'CuSO₄': {'Cu': 1, 'S': 1, 'O': 4},
    'Fe₂O₃': {'Fe': 2, 'O': 3}, 'Na₂CO₃': {'Na': 2, 'C': 1, 'O': 3}, 'KOH': {'K': 1, 'O': 1, 'H': 1},
    'CaO': {'Ca': 1, 'O': 1}, 'ZnO': {'Zn': 1, 'O': 1}, 'C₂H₆': {'C': 2, 'H': 6}, 'SO₂': {'S': 1, 'O': 2},
    'CH₃COOH': {'C': 2, 'H': 4, 'O': 2}, 'O₂': {'O': 2}, 'N₂': {'N': 2}, 'Cl₂': {'Cl': 2},
}


def molar(f):
    return sum(MASS[e] * n for e, n in COMPOUNDS[f].items())


def c_molar_mass(r):
    f = r.choice(list(COMPOUNDS))
    M = molar(f)
    els = COMPOUNDS[f]
    wrong_sum = sum(MASS[e] for e in els)  # counts each element once
    return ('chemistry', 'mole concept', 1, f'What is the molar mass of {f}?',
            u(M, 'g/mol'), [u(wrong_sum, 'g/mol') if wrong_sum != M else u(M + 16, 'g/mol'), u(M + 2, 'g/mol'), u(M * 2, 'g/mol')],
            'Add the atomic masses of every atom in the formula.')


def c_moles(r):
    f = r.choice(list(COMPOUNDS))
    M = molar(f)
    k = r.choice([0.1, 0.2, 0.25, 0.4, 0.5, 0.75, 1, 1.5, 2, 2.5, 3, 4, 5])
    g = M * k
    return ('chemistry', 'mole concept', 1, f'How many moles are in {num(g)} g of {f}?',
            u(k, 'mol'), [u(g * M, 'mol') if g * M < 1e5 else u(k * 2, 'mol'), u(k * 2, 'mol'), u(k / 2, 'mol')], 'n = mass / molar mass.')


def c_molecules(r):
    k = r.choice([0.1, 0.2, 0.25, 0.4, 0.5, 0.75, 1.5, 2, 2.5, 3, 4, 5])
    return ('chemistry', 'mole concept', 2, f'How many molecules are in {k} mol of a gas?',
            f'{num(6.022 * k)} × 10²³', [f'{num(6.022 / k)} × 10²³', '6.022 × 10²³', f'{num(6.022 * k * 2)} × 10²³'], 'N = n × Nₐ.')


def c_molarity(r):
    f = r.choice(['NaOH', 'NaCl', 'KOH', 'HCl', 'C₆H₁₂O₆', 'KCl'])
    M = molar(f)
    k, V = r.choice([0.05, 0.1, 0.2, 0.25, 0.5, 1, 2]), r.choice([100, 200, 250, 400, 500, 1000, 2000])
    g = M * k
    mol = Fraction(1000 * k).limit_denominator() / V if False else k * 1000 / V
    return ('chemistry', 'solutions', 2, f'{num(g)} g of {f} is dissolved to make {V} mL of solution. What is its molarity?',
            u(mol, 'M'), [u(k, 'M') if V != 1000 else u(k * 2, 'M'), u(mol * 2, 'M'), u(g / V, 'M')], 'M = moles / litres of solution.')


def c_dilution(r):
    M1, V1, V2 = r.choice([0.2, 0.5, 1, 2, 5, 10]), r.choice([5, 10, 20, 25, 50, 100]), r.choice([100, 200, 250, 400, 500, 1000])
    return ('chemistry', 'solutions', 2, f'{V1} mL of {M1} M acid is diluted to {V2} mL. What is the new concentration?',
            u(M1 * V1 / V2, 'M'), [u(M1 * V2 / V1, 'M'), u(M1, 'M'), u(M1 * V1 / V2 * 2, 'M')], 'M₁V₁ = M₂V₂.')


def c_ph_acid(r):
    n = r.choice([1, 2, 3, 4, 5])
    return ('chemistry', 'equilibrium', 1, f'What is the pH of a 10⁻{n} M HCl solution?',
            str(n), [str(14 - n), str(n + 1), str(-n)], 'pH = −log[H⁺]; HCl dissociates fully.')


def c_ph_base(r):
    n = r.choice([1, 2, 3, 4, 5])
    return ('chemistry', 'equilibrium', 2, f'What is the pH of a 10⁻{n} M NaOH solution at 25 °C?',
            str(14 - n), [str(n), str(14 + n), str(7 + n)], 'pOH = n, so pH = 14 − n.')


def c_gas(r):
    n, T = r.choice([0.25, 0.5, 1, 1.5, 2, 3, 4]), r.choice([273, 300, 350, 400, 546, 819])
    V = 22.4 * n * T / 273
    return ('chemistry', 'gases', 2, f'What volume does {n} mol of an ideal gas take at {T} K and 1 atm? (Use 22.4 L/mol at 273 K)',
            u(V, 'L'), [u(22.4 * n, 'L') if T != 273 else u(22.4 * n * 2, 'L'), u(V / 2, 'L'), u(22.4 / n, 'L')], 'V ∝ nT at fixed pressure.')


def c_halflife(r):
    t, n = r.choice([2, 5, 8, 10, 12, 15, 20, 25, 30, 40, 45, 60]), r.choice([1, 2, 3, 4])
    pct = 100 / 2 ** n
    return ('chemistry', 'kinetics', 2, f'A first-order reaction has a half-life of {t} min. What percentage remains after {t * n} min?',
            f'{num(pct)}%', [f'{num(100 - pct)}%', f'{num(100 / (n + 1))}%', f'{num(pct * 2)}%' if pct < 50 else '0%'], 'Each half-life halves what is left.')


def c_rate_k(r):
    t = r.choice([5, 10, 20, 25, 30, 40, 50, 69.3, 100, 138.6, 200, 693])
    return ('chemistry', 'kinetics', 3, f'A first-order reaction has a half-life of {t} s. What is its rate constant?',
            u(0.693 / t, 's⁻¹'), [u(t / 0.693, 's⁻¹'), u(1 / t, 's⁻¹'), u(0.693 * t, 's⁻¹')], 'k = 0.693 / t½.')


def c_percent(r):
    f = r.choice([c for c in COMPOUNDS if len(COMPOUNDS[c]) > 1])
    els = list(COMPOUNDS[f])
    e = r.choice(els)
    pct = MASS[e] * COMPOUNDS[f][e] / molar(f) * 100
    return ('chemistry', 'mole concept', 2, f'What is the mass percentage of {e} in {f}?',
            f'{num(pct)}%', [f'{num(MASS[e] / molar(f) * 100)}%' if COMPOUNDS[f][e] > 1 else f'{num(100 - pct)}%',
            f'{num(100 / len(els))}%', f'{num(pct / 2)}%'], 'mass of element ÷ molar mass × 100.')


def c_ecell(r):
    pairs = [('Zn', -0.76, 'Cu', 0.34), ('Mg', -2.37, 'Cu', 0.34), ('Zn', -0.76, 'Ag', 0.80),
             ('Fe', -0.44, 'Cu', 0.34), ('Cu', 0.34, 'Ag', 0.80), ('Mg', -2.37, 'Zn', -0.76), ('Al', -1.66, 'Cu', 0.34)]
    a, ea, b, eb = r.choice(pairs)
    E = eb - ea
    return ('chemistry', 'electrochemistry', 2, f'E°({a}) = {ea} V and E°({b}) = {eb} V. What is E°cell for a {a}–{b} cell?',
            u(round(E, 2), 'V'), [u(round(ea + eb, 2), 'V'), u(round(-E, 2), 'V'), u(round(abs(ea), 2), 'V')], 'E°cell = E°cathode − E°anode.')


def c_charge(r):
    ion, z = r.choice([('Cu²⁺', 2), ('Ag⁺', 1), ('Al³⁺', 3), ('Zn²⁺', 2), ('Na⁺', 1)])
    k = r.choice([0.1, 0.25, 0.5, 1, 1.5, 2, 3])
    return ('chemistry', 'electrochemistry', 2, f'How many faradays deposit {k} mol of metal from {ion}?',
            f'{num(k * z)} F', [f'{num(k)} F' if z != 1 else f'{num(k * 2)} F', f'{num(k * z * 2)} F', f'{num(k / z)} F'], 'Each mole of Mⁿ⁺ needs n faradays.')


def c_vant_hoff(r):
    salt, i = r.choice([('NaCl', 2), ('KCl', 2), ('CaCl₂', 3), ('MgCl₂', 3), ('Al₂(SO₄)₃', 5), ('K₂SO₄', 3), ('glucose', 1), ('urea', 1)])
    return ('chemistry', 'solutions', 2, f'Assuming full dissociation, what is the van ’t Hoff factor of {salt}?',
            str(i), [str(i + 1), str(max(1, i - 1)) if i > 1 else '2', str(i * 2)], 'i = number of particles each unit gives.')


def c_bp(r):
    m, Kb = r.choice([0.1, 0.2, 0.25, 0.5, 1, 1.5, 2]), r.choice([0.52, 1.86, 2.53, 5.12])
    i = r.choice([1, 2, 3])
    return ('chemistry', 'solutions', 3, f'A solution has molality {m} with i = {i} and K = {Kb} K kg/mol. What is the change in boiling or freezing point?',
            u(round(i * Kb * m, 2), 'K'), [u(round(Kb * m, 2), 'K') if i != 1 else u(round(2 * Kb * m, 2), 'K'), u(round(Kb / m, 2), 'K'), u(round(i * Kb, 2), 'K') if m != 1 else u(round(i * Kb * 2, 2), 'K')],
            'ΔT = iKm.')


def c_spin(r):
    n = r.choice([0, 1, 2, 3, 4, 5])
    mu = math.sqrt(n * (n + 2))
    return ('chemistry', 'coordination compounds', 3, f'What is the spin-only magnetic moment of an ion with {n} unpaired electrons?',
            f'{num(mu)} BM', [f'{num(math.sqrt(n * (n + 1)))} BM' if n else '1 BM', f'{num(n)} BM' if n else '2 BM', f'{num(math.sqrt(n + 2))} BM'],
            'μ = √(n(n + 2)) BM.')


def c_grams(r):
    f = r.choice(list(COMPOUNDS))
    M = molar(f)
    k = r.choice([0.1, 0.2, 0.25, 0.5, 1.5, 2, 2.5, 3, 4, 5, 10])
    return ('chemistry', 'mole concept', 1, f'What is the mass of {k} mol of {f}?',
            u(M * k, 'g'), [u(M / k, 'g'), u(M, 'g'), u(M * k * 2, 'g')], 'mass = moles × molar mass.')


def c_combustion(r):
    g = r.choice([4, 8, 16, 24, 32, 48, 64, 80])
    target = r.choice(['CO₂', 'H₂O'])
    mol = g / 16
    out = mol * 44 if target == 'CO₂' else mol * 2 * 18
    return ('chemistry', 'stoichiometry', 2, f'CH₄ + 2O₂ → CO₂ + 2H₂O. What mass of {target} forms when {g} g of methane burns completely?',
            u(out, 'g'), [u(mol * 18 if target == 'CO₂' else mol * 18, 'g') if target == 'CO₂' else u(mol * 18, 'g'), u(out * 2, 'g'), u(g, 'g')],
            'Use moles: 16 g CH₄ gives 44 g CO₂ and 36 g H₂O.')


def c_atoms(r):
    el = r.choice(['C', 'O', 'Na', 'Mg', 'Al', 'S', 'Ca', 'Fe', 'Cu', 'Zn', 'K', 'N'])
    k = r.choice([0.5, 1, 2, 3, 0.25])
    g = MASS[el] * k
    return ('chemistry', 'mole concept', 2, f'How many atoms are in {num(g)} g of {el}?',
            f'{num(6.022 * k)} × 10²³', [f'{num(6.022 / k)} × 10²³', f'{num(6.022 * g)} × 10²³', '6.022 × 10²³' if k != 1 else '3.011 × 10²³'],
            'atoms = (mass / atomic mass) × Nₐ.')


def c_ph_dilute(r):
    n, f = r.choice([1, 2, 3]), r.choice([10, 100, 1000])
    k = {10: 1, 100: 2, 1000: 3}[f]
    return ('chemistry', 'equilibrium', 3, f'A strong acid of pH {n} is diluted {f} times with water. What is the new pH (ignoring water’s own H⁺)?',
            str(n + k), [str(n), str(n * f) if n * f < 14 else str(n + k + 1), str(max(0, n - k)) if n - k >= 0 else str(n + k + 1)],
            'Each tenfold dilution raises pH by 1.')


CHEMISTRY = [c_molar_mass, c_moles, c_molecules, c_molarity, c_dilution, c_ph_acid, c_ph_base, c_gas, c_halflife,
             c_rate_k, c_percent, c_ecell, c_charge, c_vant_hoff, c_bp, c_spin, c_grams, c_combustion, c_atoms,
             c_ph_dilute]


# -------------------------------------------------------------------- maths
def m_ap_term(r):
    a, d, n = r.randint(-5, 20), r.randint(-4, 9) or 2, r.randint(5, 40)
    return ('maths', 'sequences', 1, f'What is term {n} of the AP {a}, {a + d}, {a + 2 * d}, …?',
            str(a + (n - 1) * d), [str(a + n * d), str(a * n), str(a + (n - 2) * d)], 'Tₙ = a + (n − 1)d.')


def m_ap_sum(r):
    a, d, n = r.randint(1, 10), r.randint(1, 6), r.randint(5, 30)
    S = n * (2 * a + (n - 1) * d) // 2
    return ('maths', 'sequences', 2, f'What is the sum of the first {n} terms of the AP {a}, {a + d}, {a + 2 * d}, …?',
            str(S), [str(n * (a + (n - 1) * d)), str(n * (2 * a + n * d) // 2), str(S + a)], 'Sₙ = n/2 [2a + (n − 1)d].')


def m_gp_sum(r):
    a, q, n = r.randint(1, 5), r.choice([2, 3]), r.randint(3, 8)
    S = a * (q ** n - 1) // (q - 1)
    return ('maths', 'sequences', 2, f'What is the sum of the first {n} terms of the GP {a}, {a * q}, {a * q * q}, …?',
            str(S), [str(a * q ** n), str(a * q ** (n - 1)), str(S - a)], 'Sₙ = a(rⁿ − 1)/(r − 1).')


def m_quadratic(r):
    p, q = r.randint(-9, 9), r.randint(-9, 9)
    b, c = -(p + q), p * q
    kind = r.choice(['sum', 'product'])
    eq = f'x² {"+" if b >= 0 else "−"} {abs(b)}x {"+" if c >= 0 else "−"} {abs(c)} = 0'
    right = p + q if kind == 'sum' else p * q
    wrongs = [-(p + q), p * q if kind == 'sum' else p + q, -(p * q) if kind == 'product' else (p + q) * 2]
    return ('maths', 'quadratic equations', 1, f'What is the {kind} of the roots of {eq}?',
            str(right), [str(w) for w in wrongs], 'Sum = −b/a, product = c/a.')


def m_disc(r):
    a, b, c = r.randint(1, 5), r.randint(-10, 10), r.randint(-10, 10)
    D = b * b - 4 * a * c
    nature = 'Two distinct real roots' if D > 0 else 'Two equal real roots' if D == 0 else 'No real roots'
    others = [x for x in ['Two distinct real roots', 'Two equal real roots', 'No real roots', 'Infinitely many roots'] if x != nature]
    return ('maths', 'quadratic equations', 2, f'What are the roots of {a}x² + ({b})x + ({c}) = 0 like?',
            nature, others, f'D = b² − 4ac = {D}.')


def m_derivative(r):
    a, n, x = r.randint(1, 6), r.randint(2, 5), r.randint(1, 4)
    k = r.randint(1, 9)
    val = a * n * x ** (n - 1) + k
    return ('maths', 'differentiation', 2, f'If f(x) = {a if a > 1 else ""}x^{n} + {k}x, what is f′({x})?',
            str(val), [str(a * n * x ** (n - 1)), str(a * x ** n + k * x), str(a * n * x ** n + k)], 'd/dx xⁿ = nxⁿ⁻¹.')


def m_integral(r):
    a, n, b = r.randint(1, 6), r.randint(1, 3), r.randint(1, 3)
    val = Fraction(a * b ** (n + 1), n + 1)
    return ('maths', 'integration', 2, f'What is ∫₀^{b} {a if a > 1 else ""}x^{n} dx?',
            str(val), [str(Fraction(a * b ** n, n)), str(a * b ** (n + 1)), str(Fraction(a * n * b ** (n - 1)))], '∫ xⁿ dx = xⁿ⁺¹/(n + 1).')


def m_ncr(r):
    n, k = r.randint(5, 12), r.randint(2, 4)
    return ('maths', 'permutations and combinations', 1, f'What is ⁽{n}⁾C₍{k}₎, the number of ways to choose {k} from {n}?',
            str(math.comb(n, k)), [str(math.perm(n, k)), str(n * k), str(math.comb(n, k - 1))], 'ⁿCᵣ = n!/(r!(n − r)!).')


def m_npr(r):
    n, k = r.randint(4, 9), r.randint(2, 3)
    return ('maths', 'permutations and combinations', 1, f'In how many ways can {k} of {n} people line up for a photo?',
            str(math.perm(n, k)), [str(math.comb(n, k)), str(n ** k), str(math.factorial(n))], 'ⁿPᵣ = n!/(n − r)!.')


def m_dice(r):
    s = r.randint(2, 12)
    ways = sum(1 for a in range(1, 7) for b in range(1, 7) if a + b == s)
    p = Fraction(ways, 36)
    return ('maths', 'probability', 2, f'Two fair dice are thrown. What is the probability that the total is {s}?',
            str(p), [str(Fraction(ways + 1, 36)), str(Fraction(1, 11)), str(Fraction(ways, 12)) if ways < 12 else '1/2'], f'{ways} of 36 outcomes give {s}.')


def m_coins(r):
    n, k = r.randint(2, 5), r.randint(1, 3)
    if k > n:
        k = n
    p = Fraction(math.comb(n, k), 2 ** n)
    return ('maths', 'probability', 2, f'{n} fair coins are tossed. What is the probability of exactly {k} heads?',
            str(p), [str(Fraction(k, n)), str(Fraction(1, 2 ** n)), str(Fraction(math.comb(n, k), 2 ** (n + 1)))], f'ⁿCₖ / 2ⁿ.')


def m_det(r):
    a, b, c, d = (r.randint(-6, 9) for _ in range(4))
    return ('maths', 'matrices', 1, f'What is the determinant of [[{a}, {b}], [{c}, {d}]]?',
            str(a * d - b * c), [str(a * d + b * c), str(a * b - c * d), str(b * c - a * d)], 'ad − bc.')


def m_det3(r):
    m = [[r.randint(-3, 4) for _ in range(3)] for _ in range(3)]
    det = (m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
           + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0]))
    return ('maths', 'matrices', 3, f'What is the determinant of {m}?',
            str(det), [str(-det) if det else '1', str(det + m[0][0]), str(det * 2) if det else '2'], 'Expand along the first row.')


def m_distance(r):
    x1, y1 = r.randint(-5, 5), r.randint(-5, 5)
    dx, dy = r.choice([(3, 4), (6, 8), (5, 12), (8, 15), (1, 1), (2, 3)])
    d = math.hypot(dx, dy)
    return ('maths', 'coordinate geometry', 1, f'What is the distance between ({x1}, {y1}) and ({x1 + dx}, {y1 + dy})?',
            num(d) if d == int(d) else f'√{dx * dx + dy * dy}', [str(dx + dy), str(dx * dy), f'√{dx * dx + dy * dy + 1}'], '√((Δx)² + (Δy)²).')


def m_circle(r):
    h, k, rad = r.randint(-5, 5), r.randint(-5, 5), r.randint(1, 7)
    D, E, F = -2 * h, -2 * k, h * h + k * k - rad * rad
    eq = f'x² + y² {"+" if D >= 0 else "−"} {abs(D)}x {"+" if E >= 0 else "−"} {abs(E)}y {"+" if F >= 0 else "−"} {abs(F)} = 0'
    return ('maths', 'conic sections', 2, f'What is the radius of the circle {eq}?',
            str(rad), [str(rad * rad), str(rad + 1), str(abs(F)) if abs(F) != rad else str(rad + 2)], 'r = √(g² + f² − c).')


def m_modulus(r):
    a, b = r.choice([(3, 4), (5, 12), (6, 8), (8, 15), (7, 24), (1, 1), (2, 2)])
    mod = math.hypot(a, b)
    return ('maths', 'complex numbers', 1, f'What is the modulus of {a} + {b}i?',
            num(mod) if mod == int(mod) else f'√{a * a + b * b}', [str(a + b), str(a * a + b * b), str(abs(a - b))], '|a + bi| = √(a² + b²).')


def m_log(r):
    b, n = r.choice([2, 3, 5, 10]), r.randint(2, 5)
    return ('maths', 'basics', 1, f'What is log₍{b}₎ {b ** n}?',
            str(n), [str(n + 1), str(b * n), str(b ** n // b)], f'{b}^{n} = {b ** n}.')


def m_limit(r):
    a = r.randint(1, 9)
    k = r.choice([2, 3])
    val = k * a ** (k - 1)
    return ('maths', 'limits', 2, f'What is lim (x→{a}) (x^{k} − {a ** k}) / (x − {a})?',
            str(val), [str(a ** k), str(k * a), '0'], 'It is the derivative of x^k at x = a.')


def m_binomial(r):
    n, k = r.randint(4, 9), r.randint(1, 3)
    return ('maths', 'binomial theorem', 2, f'What is the coefficient of x^{k} in (1 + x)^{n}?',
            str(math.comb(n, k)), [str(math.comb(n, k + 1)), str(n * k), str(math.perm(n, k))], 'Term = ⁿCₖ xᵏ.')


def m_trig(r):
    ang, fn = r.choice([(0, 'sin'), (30, 'sin'), (45, 'sin'), (60, 'sin'), (90, 'sin'), (0, 'cos'), (30, 'cos'),
                        (60, 'cos'), (90, 'cos'), (45, 'tan'), (60, 'tan'), (30, 'tan'), (120, 'cos'), (150, 'sin')])
    table = {('sin', 0): '0', ('sin', 30): '1/2', ('sin', 45): '1/√2', ('sin', 60): '√3/2', ('sin', 90): '1',
             ('cos', 0): '1', ('cos', 30): '√3/2', ('cos', 60): '1/2', ('cos', 90): '0', ('tan', 45): '1',
             ('tan', 60): '√3', ('tan', 30): '1/√3', ('cos', 120): '−1/2', ('sin', 150): '1/2'}
    right = table[(fn, ang)]
    pool = ['0', '1/2', '1/√2', '√3/2', '1', '√3', '1/√3', '−1/2', '−1']
    return ('maths', 'trigonometry', 1, f'What is {fn} {ang}°?', right, [p for p in pool if p != right][:6], 'A standard angle value.')


MATHS = [m_ap_term, m_ap_sum, m_gp_sum, m_quadratic, m_disc, m_derivative, m_integral, m_ncr, m_npr, m_dice,
         m_coins, m_det, m_det3, m_distance, m_circle, m_modulus, m_log, m_limit, m_binomial, m_trig]


def build(subject, families, target, seed, level_shift=0):
    r = rng(seed)
    out = []
    keys = set()
    tries = 0
    while len(out) < target and tries < target * 60:
        fam = families[tries % len(families)]
        tries += 1
        section, sub, level, prompt, right, wrongs, why = fam(r)
        if prompt in keys:
            continue
        r.shuffle(wrongs)
        lvl = max(1, min(3, level + level_shift))
        it = item(subject, lvl, LABEL[section], prompt, right, wrongs, why, f'{section}:{sub}')
        if it:
            keys.add(prompt)
            out.append(it)
    return dedupe(out)


def generate_jee():
    return (build('jee', PHYSICS, 1000, 31) + build('jee', CHEMISTRY, 900, 32)
            + build('jee', MATHS, 1000, 33))


def generate_neet():
    # NEET leans easier; the same drills one level down.
    return build('neet', PHYSICS, 950, 41, level_shift=-1) + build('neet', CHEMISTRY, 850, 42, level_shift=-1)


if __name__ == '__main__':
    from common import write
    print('jee', write('jee', generate_jee()))
    print('neet', write('neet', generate_neet()))
