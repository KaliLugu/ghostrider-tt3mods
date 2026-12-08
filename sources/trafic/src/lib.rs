//! Trafic du mod GhostRider : fait rouler les acteurs `Trafic_*` posés sur l'autoroute.
//!
//! DLL au format 2 (docs/modloader.md, ABI `ttml`), sans CRT. Le modloader appelle
//! `ttml_demarrer`, qui :
//!   1. résout les exports de TT3.exe et contrôle leurs RVA (version du jeu) ;
//!   2. charge l'axe de l'autoroute depuis `donnees/axe.bin` du mod ;
//!   3. lit les options (vitesses par voie, trafic actif au départ) ;
//!   4. s'abonne à l'événement `image` et expose `basculer` / `actif` à setup.lua.
//! À chaque image, les acteurs `Trafic_<A|B>_<s>_<voie*10>[_F|_R]` de la table globale des
//! acteurs du moteur sont replacés sur l'axe avec `Actor::SetPos` / `Actor::SetRotDeg`.
//! Aucun octet de TT3.exe n'est modifié.
#![no_std]
#![allow(static_mut_refs)]

use core::ffi::c_void;

#[panic_handler]
fn panic(_: &core::panic::PanicInfo) -> ! {
    loop {}
}

#[link(name = "kernel32", kind = "raw-dylib")]
unsafe extern "system" {
    fn CreateFileA(name: *const u8, access: u32, share: u32, sec: *mut u8, disp: u32, flags: u32, tpl: isize) -> isize;
    fn ReadFile(h: isize, b: *mut u8, n: u32, lus: *mut u32, ov: *mut u8) -> i32;
    fn GetFileSize(h: isize, haut: *mut u32) -> u32;
    fn CloseHandle(h: isize) -> i32;
    fn VirtualAlloc(a: *mut c_void, n: usize, kind: u32, prot: u32) -> *mut u8;
}

// ---------------------------------------------------------------- ABI ttml, format 2
type Evenement = unsafe extern "C" fn(donnee: *mut c_void, utilisateur: *mut c_void);
type Expose = unsafe extern "C" fn(args: *const i64, n: i32) -> i64;

#[repr(C)]
pub struct TtmlApi {
    taille: u32,
    format: u32,
    build: *const u8,
    base: usize,
    dossier: *const u8,
    journal: unsafe extern "C" fn(fmt: *const u8, ...),
    export_: unsafe extern "C" fn(nom: *const u8) -> *mut c_void,
    motif: unsafe extern "C" fn(motif: *const u8, decalage: isize) -> *mut c_void,
    option: unsafe extern "C" fn(nom: *const u8) -> *const u8,
    crochet: unsafe extern "C" fn(cible: *mut c_void, remplacement: *mut c_void, origine: *mut *mut c_void) -> i32,
    crochet_vtable: unsafe extern "C" fn(vt: *mut *mut c_void, index: u32, remplacement: *mut c_void, origine: *mut *mut c_void) -> i32,
    sur: unsafe extern "C" fn(evenement: *const u8, f: Evenement, utilisateur: *mut c_void) -> i32,
    exposer: unsafe extern "C" fn(nom: *const u8, f: Expose) -> i32,
}

#[unsafe(no_mangle)]
pub static ttml_format: u32 = 2;

static mut API: *const TtmlApi = core::ptr::null();

// ---------------------------------------------------------------- journal
/// Une ligne dans le journal du modloader : morceaux de texte, puis un entier facultatif.
fn log(parts: &[&[u8]], n: Option<i64>) {
    let mut b = [0u8; 400];
    let mut k = 0;
    for p in parts {
        for c in *p {
            if k < 360 { b[k] = *c; k += 1; }
        }
    }
    if let Some(v) = n {
        k += ecrire_entier(&mut b[k..], v);
    }
    b[k] = 0;
    unsafe {
        if !API.is_null() {
            ((*API).journal)(b"%s\0".as_ptr(), b.as_ptr());
        }
    }
}

fn ecrire_entier(b: &mut [u8], mut v: i64) -> usize {
    let mut t = [0u8; 24];
    let mut m = 0;
    let neg = v < 0;
    if neg { v = -v; }
    loop { t[m] = b'0' + (v % 10) as u8; m += 1; v /= 10; if v == 0 { break; } }
    if neg { t[m] = b'-'; m += 1; }
    for i in 0..m { b[i] = t[m - 1 - i]; }
    m
}

// ---------------------------------------------------------------- options
/// Option entière (texte décimal transmis par le modloader), ou `defaut`.
unsafe fn option_entier(nom: &[u8], defaut: i64) -> i64 {
    let p = ((*API).option)(nom.as_ptr());
    if p.is_null() { return defaut; }
    let (mut i, mut v, mut neg) = (0usize, 0i64, false);
    if *p == b'-' { neg = true; i = 1; }
    let debut = i;
    while (*p.add(i)).is_ascii_digit() { v = v * 10 + (*p.add(i) - b'0') as i64; i += 1; }
    if i == debut { defaut } else if neg { -v } else { v }
}

// ---------------------------------------------------------------- axe
static mut AXE: &[u8] = &[];

/// Lit `<dossier du mod>/donnees/axe.bin` : u32 nombre de points, puis 6 f32 par point.
unsafe fn charger_axe() -> bool {
    let mut chemin = [0u8; 600];
    let mut k = 0;
    let d = (*API).dossier;
    while *d.add(k) != 0 && k < 500 { chemin[k] = *d.add(k); k += 1; }
    if k > 0 && chemin[k - 1] != b'/' && chemin[k - 1] != b'\\' { chemin[k] = b'\\'; k += 1; }
    for c in b"donnees\\axe.bin\0" { chemin[k] = *c; k += 1; }
    let h = CreateFileA(chemin.as_ptr(), 0x8000_0000, 1, core::ptr::null_mut(), 3, 0x80, 0); // GENERIC_READ, OPEN_EXISTING
    if h == -1 || h == 0 {
        log(&[b"trafic: donnees/axe.bin introuvable"], None);
        return false;
    }
    let n = GetFileSize(h, core::ptr::null_mut());
    let b = if n == u32::MAX { core::ptr::null_mut() } else { VirtualAlloc(core::ptr::null_mut(), n as usize, 0x3000, 4) };
    let mut lus = 0u32;
    let ok = !b.is_null() && ReadFile(h, b, n, &mut lus, core::ptr::null_mut()) != 0 && lus == n;
    CloseHandle(h);
    if !ok { return false; }
    AXE = core::slice::from_raw_parts(b, n as usize);
    if n < 4 || axe_n() < 2 || n as usize != 4 + axe_n() * 24 {
        log(&[b"trafic: donnees/axe.bin de taille incoherente"], None);
        return false;
    }
    true
}

fn axe_n() -> usize {
    unsafe { u32::from_le_bytes([AXE[0], AXE[1], AXE[2], AXE[3]]) as usize }
}
fn axe_f(i: usize, k: usize) -> f32 {
    let o = 4 + i * 24 + k * 4;
    unsafe { f32::from_le_bytes([AXE[o], AXE[o + 1], AXE[o + 2], AXE[o + 3]]) }
}

/// Point de l'axe à l'abscisse `s` (m) : x, y, z, cap (deg), pente, dévers.
fn at(s: f32) -> [f32; 6] {
    let last = axe_n() - 1;
    let s = if s < 0.0 { 0.0 } else if s > last as f32 { last as f32 } else { s };
    let mut i = s as usize;
    if i >= last { i = last - 1; }
    let f = s - i as f32;
    let mut o = [0f32; 6];
    for k in [0usize, 1, 2, 4, 5] {
        let (a, b) = (axe_f(i, k), axe_f(i + 1, k));
        o[k] = a + f * (b - a);
    }
    let (a, b) = (axe_f(i, 3), axe_f(i + 1, 3));
    o[3] = a + f * (fmodf(b - a + 540.0, 360.0) - 180.0);
    o
}

// ---------------------------------------------------------------- trafic
const PI: f32 = 3.14159265;
const DEG: f32 = 180.0 / PI;
const MAX: usize = 512;

#[derive(Clone, Copy)]
struct Veh {
    actor: usize,
    t0: f32,
    sens: f32, // +1 : sens de la course (s croissant) ; -1 : sens inverse
    s0: f32,
    r: f32, // décalage latéral (m, à droite de l'axe)
    v: f32, // vitesse (m/s)
}
const VIDE: Veh = Veh { actor: 0, t0: 0.0, sens: 1.0, s0: 0.0, r: 0.0, v: 0.0 };

static mut VEHS: [Veh; MAX] = [VIDE; MAX];
static mut NV: usize = 0;
static mut TMP: [Veh; MAX] = [VIDE; MAX];

static mut BASE: usize = 0;
static mut SET_POS: usize = 0;
static mut SET_ROT: usize = 0;
static mut GET_LM: usize = 0;
static mut FORCE_WM: usize = 0;
static mut CLOCK: f32 = 0.0;
static mut FRAME: u32 = 0;
static mut LAST_FOUND: i32 = -1;
static mut ACTIF: bool = true;
// vitesses (m/s) : voie rapide, centrale, lente
static mut V_RAPIDE: f32 = 130.0 / 3.6;
static mut V_CENTRALE: f32 = 110.0 / 3.6;
static mut V_LENTE: f32 = 90.0 / 3.6;

#[repr(C, align(16))]
struct Mat([f32; 12]);

// RVA dans TT3.exe (build 675b5155-1e78000) : table globale des acteurs (nombre, pointeur).
const RVA_NB_ACTEURS: usize = 0x1bb3854;
const RVA_ACTEURS: usize = 0x1bb3858;
// RVA attendus des exports : contrôle supplémentaire de la version du jeu.
const RVA_SETPOS: usize = 0x658080;
const RVA_SETROTDEG: usize = 0x658250;

unsafe fn rd<T: Copy>(a: usize) -> T {
    core::ptr::read_unaligned(a as *const T)
}

/// Nom de l'acteur (chaîne du moteur : tampon en ligne si capacité <= 15, sinon pointeur), à +0x28.
unsafe fn nom(a: usize) -> *const u8 {
    let cap: u64 = rd(a + 0x40);
    if cap > 0xf { rd::<usize>(a + 0x28) as *const u8 } else { (a + 0x28) as *const u8 }
}

fn nombre(p: &[u8], i: &mut usize) -> Option<u32> {
    let d = *i;
    let mut v = 0u32;
    while *i < p.len() && p[*i].is_ascii_digit() {
        v = v * 10 + (p[*i] - b'0') as u32;
        *i += 1;
    }
    if *i > d { Some(v) } else { None }
}

/// `Trafic_A_02600_065` ou `..._F` / `..._R` -> (sens, s0, voie en dm).
unsafe fn analyser(a: usize) -> Option<(f32, f32, u32)> {
    let p = nom(a);
    let mut buf = [0u8; 40];
    let mut n = 0;
    while n < 39 {
        let c = *p.add(n);
        if c == 0 { break; }
        buf[n] = c;
        n += 1;
    }
    let b = &buf[..n];
    if n < 16 || &b[..7] != b"Trafic_" { return None; }
    let sens = match b[7] {
        b'A' => 1.0,
        b'B' => -1.0,
        _ => return None,
    };
    if b[8] != b'_' { return None; }
    let mut i = 9;
    let s = nombre(b, &mut i)?;
    if b.get(i) != Some(&b'_') { return None; }
    i += 1;
    let l = nombre(b, &mut i)?;
    Some((sens, s as f32, l))
}

unsafe fn rechercher() {
    let nb: i32 = rd(BASE + RVA_NB_ACTEURS);
    let tab: usize = rd(BASE + RVA_ACTEURS);
    let mut n = 0;
    if tab != 0 && nb > 0 {
        for i in 0..nb as usize {
            let a: usize = rd(tab + i * 8);
            if a == 0 { continue; }
            let p = nom(a);
            if *p != b'T' || *p.add(1) != b'r' || *p.add(5) != b'c' { continue; }
            if let Some((sens, s0, voie)) = analyser(a) {
                if n >= MAX { break; }
                let mut t0 = CLOCK;
                for k in 0..NV {
                    if VEHS[k].actor == a { t0 = VEHS[k].t0; }
                }
                let v = match voie {
                    0..=45 => V_RAPIDE,
                    46..=80 => V_CENTRALE,
                    _ => V_LENTE,
                };
                TMP[n] = Veh { actor: a, t0, sens, s0, r: -sens * (voie as f32 / 10.0), v };
                n += 1;
            }
        }
    }
    VEHS = TMP;
    NV = n;
    if n as i32 != LAST_FOUND {
        LAST_FOUND = n as i32;
        log(&[b"trafic: acteurs du trafic trouves = "], Some(n as i64));
    }
}

unsafe fn tick(dt: f32) {
    if !ACTIF { return; }
    // horloge plafonnée (chargements, pauses)
    if dt > 0.0 { CLOCK += if dt > 0.25 { 0.25 } else { dt }; }
    FRAME = FRAME.wrapping_add(1);

    let nb: i32 = rd(BASE + RVA_NB_ACTEURS);
    let tab: usize = rd(BASE + RVA_ACTEURS);
    let mut perime = FRAME % 60 == 1;
    // l'indice propre à l'acteur (+0x18) doit encore désigner sa case dans la table
    if !perime && tab != 0 {
        for k in 0..NV {
            let a = VEHS[k].actor;
            let i: i32 = rd(a + 0x18);
            if i < 0 || i >= nb || rd::<usize>(tab + i as usize * 8) != a {
                perime = true;
                break;
            }
        }
    }
    if perime { rechercher(); }

    let set_pos: extern "C" fn(usize, *const [f32; 3]) = core::mem::transmute(SET_POS);
    let set_rot: extern "C" fn(usize, *const [f32; 3]) = core::mem::transmute(SET_ROT);
    for k in 0..NV {
        let v = VEHS[k];
        let d = v.v * (CLOCK - v.t0);
        let s = if v.sens > 0.0 {
            2500.0 + fmodf(v.s0 - 2500.0 + d, 9650.0)
        } else {
            12150.0 - fmodf(12150.0 - v.s0 + d, 11900.0)
        };
        let [x, y, z, c, p, e] = at(s);
        let cr = c / DEG;
        let (sn, cs) = (sinf(cr), cosf(cr));
        let pos = [x + v.r * sn, y - v.r * cs, z + v.r * e];
        let (pi, ro) = (atanf(p) * DEG, atanf(e) * DEG);
        let rot = if v.sens > 0.0 { [-pi, ro, c + 90.0] } else { [pi, -ro, c - 90.0] };
        set_pos(v.actor, &pos);
        set_rot(v.actor, &rot);
        // la matrice monde des noeuds « statiques » n'est recalculée que rarement : on l'écrit
        // nous-mêmes (parent supposé sans transformation : monde = local)
        if GET_LM != 0 && FORCE_WM != 0 {
            let lm: extern "C" fn(usize) -> *const f32 = core::mem::transmute(GET_LM);
            let m = lm(v.actor);
            let node: usize = rd(v.actor + 0x70);
            if !m.is_null() && node != 0 {
                let mut buf = Mat([0.0; 12]);
                for i in 0..12 { buf.0[i] = *m.add(i); }
                let fw: extern "C" fn(usize, *const Mat) = core::mem::transmute(FORCE_WM);
                fw(node, &buf);
            }
        }
    }
}

// ---------------------------------------------------------------- liaison avec le modloader
unsafe extern "C" fn sur_image(donnee: *mut c_void, _u: *mut c_void) {
    let dt = if donnee.is_null() { 0.0 } else { *(donnee as *const f32) };
    tick(dt);
}

/// `ttm.natif["trafic"].basculer()` : arrête ou relance le trafic, renvoie 1 s'il roule.
unsafe extern "C" fn basculer(_a: *const i64, _n: i32) -> i64 {
    ACTIF = !ACTIF;
    ACTIF as i64
}

/// `ttm.natif["trafic"].actif()` : 1 si le trafic roule.
unsafe extern "C" fn actif(_a: *const i64, _n: i32) -> i64 {
    ACTIF as i64
}

unsafe fn exporte(nom: &[u8]) -> usize {
    ((*API).export_)(nom.as_ptr()) as usize
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ttml_demarrer(api: *const TtmlApi) -> i32 {
    if api.is_null() || ((*api).taille as usize) < core::mem::size_of::<TtmlApi>() {
        return 1;
    }
    API = api;
    BASE = (*api).base;
    let sp = exporte(b"?SetPos@Actor@GameServices@PlayAll@@QEAAXAEBVVector3@Math@3@@Z\0");
    let sr = exporte(b"?SetRotDeg@Actor@GameServices@PlayAll@@QEAAXAEBVVector3@Math@3@@Z\0");
    if sp == 0 || sr == 0 || sp - BASE != RVA_SETPOS || sr - BASE != RVA_SETROTDEG {
        log(&[b"trafic: version de TT3.exe inconnue (exports absents ou deplaces)"], None);
        return 2;
    }
    SET_POS = sp;
    SET_ROT = sr;
    GET_LM = exporte(b"?GetLocalMatrix@Actor@GameServices@PlayAll@@QEBAAEBVMatrix34@Math@3@XZ\0");
    FORCE_WM = exporte(b"?ForceWorldMatrix@GraphNode@Graphics@PlayAll@@QEAAXAEBVMatrix34@Math@3@@Z\0");
    if !charger_axe() {
        return 3;
    }
    V_LENTE = option_entier(b"vitesse_lente\0", 90) as f32 / 3.6;
    V_CENTRALE = option_entier(b"vitesse_centrale\0", 110) as f32 / 3.6;
    V_RAPIDE = option_entier(b"vitesse_rapide\0", 130) as f32 / 3.6;
    ACTIF = option_entier(b"trafic_au_depart\0", 1) != 0;

    if ((*api).sur)(b"image\0".as_ptr(), sur_image, core::ptr::null_mut()) != 0
        || ((*api).exposer)(b"basculer\0".as_ptr(), basculer) != 0
        || ((*api).exposer)(b"actif\0".as_ptr(), actif) != 0
    {
        log(&[b"trafic: abonnement refuse par le modloader"], None);
        return 4;
    }
    log(&[b"trafic: pret ; points de l'axe = "], Some(axe_n() as i64));
    0
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn DllMain(_h: *mut u8, _raison: u32, _r: *mut u8) -> i32 {
    1
}

// ---------------------------------------------------------------- maths (pas de libm : no_std)
fn fmodf(x: f32, m: f32) -> f32 {
    x - (x / m) as i64 as f32 * m
}
fn sinf(x: f32) -> f32 {
    // réduction dans [-pi, pi], puis série de Taylor (erreur < 1e-6)
    let mut x = fmodf(x, 2.0 * PI);
    if x > PI { x -= 2.0 * PI } else if x < -PI { x += 2.0 * PI }
    let x2 = x * x;
    x * (1.0 + x2 * (-1.0 / 6.0 + x2 * (1.0 / 120.0 + x2 * (-1.0 / 5040.0 + x2 * (1.0 / 362880.0 + x2 * (-1.0 / 39916800.0))))))
}
fn cosf(x: f32) -> f32 {
    sinf(x + PI / 2.0)
}
fn atanf(x: f32) -> f32 {
    // |x| <= 1 : série ; sinon pi/2 - atan(1/x)
    fn serie(x: f32) -> f32 {
        // atan(x) = 2 atan(x / (1 + sqrt(1 + x^2))), deux fois, pour accélérer la convergence
        let mut r = x;
        for _ in 0..2 {
            let q = r * r;
            let mut s = 1.0 + q;
            for _ in 0..4 { s = 0.5 * (s + (1.0 + q) / s); } // racine par Newton
            r = r / (1.0 + s);
        }
        let r2 = r * r;
        4.0 * r * (1.0 - r2 / 3.0 + r2 * r2 / 5.0 - r2 * r2 * r2 / 7.0)
    }
    if x > 1.0 { PI / 2.0 - serie(1.0 / x) } else if x < -1.0 { -PI / 2.0 - serie(1.0 / x) } else { serie(x) }
}

// ---------------------------------------------------------------- intrinsèques (pas de CRT)
#[unsafe(no_mangle)]
pub static _fltused: i32 = 0;

#[unsafe(no_mangle)]
pub unsafe extern "C" fn memcpy(d: *mut u8, s: *const u8, n: usize) -> *mut u8 {
    core::arch::asm!("rep movsb", inout("rcx") n => _, inout("rdi") d => _, inout("rsi") s => _, options(nostack, preserves_flags));
    d
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn memmove(d: *mut u8, s: *const u8, n: usize) -> *mut u8 {
    if (d as usize) <= (s as usize) || (d as usize) >= (s as usize) + n {
        return memcpy(d, s, n);
    }
    let mut i = n;
    while i > 0 {
        i -= 1;
        core::ptr::write_volatile(d.add(i), core::ptr::read_volatile(s.add(i)));
    }
    d
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn memset(d: *mut u8, c: i32, n: usize) -> *mut u8 {
    core::arch::asm!("rep stosb", inout("rcx") n => _, inout("rdi") d => _, in("al") c as u8, options(nostack, preserves_flags));
    d
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn memcmp(a: *const u8, b: *const u8, n: usize) -> i32 {
    let mut i = 0;
    while i < n {
        let (x, y) = (core::ptr::read_volatile(a.add(i)), core::ptr::read_volatile(b.add(i)));
        if x != y {
            return x as i32 - y as i32;
        }
        i += 1;
    }
    0
}
