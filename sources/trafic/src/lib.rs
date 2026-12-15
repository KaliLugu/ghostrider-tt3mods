//! Trafic du mod GhostRider : fait rouler les acteurs `Trafic_*` posés sur l'autoroute.
//!
//! DLL au format 2 (docs/modloader.md, ABI `ttml`), sans CRT. Le modloader appelle
//! `ttml_demarrer`, qui :
//!   1. résout les exports de TT3.exe et contrôle leurs RVA (version du jeu) ;
//!   2. charge l'axe de l'autoroute depuis `donnees/axe.bin` du mod ;
//!   3. lit les options (vitesses par voie, trafic actif au départ) ;
//!   4. s'abonne à l'événement `image` et expose `basculer` / `actif` à Lua.
//! La touche `touche_trafic` est lue par la DLL elle-même à chaque image (fenêtre du jeu active) :
//! le mod n'a pas besoin de la partie Lua en jeu (`demarrer`) du modloader.
//! À chaque image, les acteurs `Trafic_<A|B>_<s>_<voie*10>[_<suffixe>]` de la table globale des
//! acteurs du moteur sont replacés sur l'axe avec `Actor::SetPos` / `Actor::SetRotDeg`, puis leurs
//! matrices monde recalculées (`GraphNodeChunkPool::Update`) : la scène du circuit est « statique ».
//! Suffixes : `F`, `R` (feux visibles, au même endroit que le véhicule) ; `C<avant>_<haut>` (boîte
//! de collision cinématique), `P<avant>_<haut>` (projecteur avant), `Q<arriere>_<haut>` (lumière
//! rouge arrière) : décalages en cm dans le repère du véhicule. Le corps physique des boîtes est
//! replacé par `Physics::Actor::MoveWorldMatrixDirectly`.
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
    fn GetCurrentProcessId() -> u32;
    fn QueryPerformanceCounter(n: *mut i64) -> i32;
    fn QueryPerformanceFrequency(n: *mut i64) -> i32;
    fn VirtualQuery(a: *const u8, info: *mut u8, n: usize) -> usize;
}

#[link(name = "user32", kind = "raw-dylib")]
unsafe extern "system" {
    fn GetAsyncKeyState(vk: i32) -> i16;
    fn GetForegroundWindow() -> isize;
    fn GetWindowThreadProcessId(fenetre: isize, pid: *mut u32) -> u32;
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
const MAX: usize = 2048; // 224 véhicules x 6 acteurs à densité 200 % (v18)

#[derive(Clone, Copy)]
struct Veh {
    actor: usize,
    t0: f32,
    sens: f32, // +1 : sens de la course (s croissant) ; -1 : sens inverse
    s0: f32,
    r: f32, // décalage latéral (m, à droite de l'axe)
    v: f32, // vitesse (m/s)
    avant: f32,   // décalage vers l'avant du véhicule (m)
    haut: f32,    // décalage vers le haut (m)
    tangage: f32, // rotation propre autour de x (deg) pour les lumières ; NAN : rotation du véhicule
    corps: usize, // composant RigidBody (boîte de collision), 0 sinon
    noeuds: [usize; NOEUDS], // noeud de l'acteur puis ses descendants (parent avant enfants)
    nn: usize,
    volumes: u32, // bit j : noeuds[j] est un BoundedVolume (volume de visibilité)
    cache: bool, // écarté par l'option densite : roule 5 km sous la route
}
const NOEUDS: usize = 8;
const VIDE: Veh = Veh { actor: 0, t0: 0.0, sens: 1.0, s0: 0.0, r: 0.0, v: 0.0, avant: 0.0, haut: 0.0, tangage: f32::NAN, corps: 0, noeuds: [0; NOEUDS], nn: 0, volumes: 0, cache: false };
static mut ANCIENNES: [[[f32; 12]; NOEUDS]; MAX] = [[[0.0; 12]; NOEUDS]; MAX];
static mut GN_WORLD: usize = 0; // GraphNode::GetWorldMatrix
static mut VOLUMES_SUIVIS: i32 = -1;

static mut VEHS: [Veh; MAX] = [VIDE; MAX];
static mut NV: usize = 0;
static mut TMP: [Veh; MAX] = [VIDE; MAX];

static mut BASE: usize = 0;
static mut SET_POS: usize = 0;
static mut SET_ROT: usize = 0;
static mut SET_STATIC: usize = 0; // Actor::SetStaticProperty(const bool&)
static mut POOL: usize = 0; // GraphNodeChunkPool::s_oInstance
static mut POOL_UPDATE: usize = 0; // GraphNodeChunkPool::Update(GraphNode*)
static mut DECALAGE: usize = 0; // OriginShift::m_vShift (Vector3)
static mut DEPLACER_CORPS: usize = 0; // Physics::Actor::MoveWorldMatrixDirectly(const Matrix34&)
static mut CORPS_SIGNALES: i32 = -1;
static mut PARENT_SIGNALE: bool = false;
static mut CLOCK: f32 = 0.0;
static mut FRAME: u32 = 0;
static mut LAST_FOUND: i32 = -1;
static mut ACTIF: bool = true;
// touche qui arrête ou relance le trafic (code virtuel Windows, 0 : aucune), et si elle était enfoncée
static mut TOUCHE: i32 = 0x76; // F7
static mut TOUCHE_BAS: bool = false;
// vitesses (m/s) : voie rapide, centrale, lente
static mut V_RAPIDE: f32 = 130.0 / 3.6;
static mut V_CENTRALE: f32 = 110.0 / 3.6;
static mut V_LENTE: f32 = 90.0 / 3.6;
// option densite (%, 0 à 200) : jusqu'à 100, part des véhicules d'origine (Trafic_A, Trafic_B) qui
// roulent ; au-delà, s'y ajoutent les copies (Trafic_C, Trafic_D, sources/densite.pl), une sur deux à 150
static mut DENSITE: u32 = 100;

/// Le véhicule roule-t-il à la densité choisie ?
unsafe fn garde(copie: bool, t: u32) -> bool {
    if copie { t + 100 < DENSITE } else { t < DENSITE }
}

/// Tirage stable (0..99) d'un véhicule : même résultat pour lui, ses feux et sa boîte.
fn tirage(sens: f32, s0: f32, voie: u32) -> u32 {
    let mut h = (s0 as u32).wrapping_mul(2654435761) ^ voie.wrapping_mul(40503) ^ if sens > 0.0 { 0x9e37 } else { 0x7f4a_7c15 };
    h ^= h >> 15;
    h = h.wrapping_mul(0x2c1b_3c6d);
    h ^= h >> 12;
    h % 100
}

// RVA dans TT3.exe (build 675b5155-1e78000) : table globale des acteurs (nombre, pointeur).
const RVA_NB_ACTEURS: usize = 0x1bb3854;
const RVA_ACTEURS: usize = 0x1bb3858;
// RVA attendus des exports : contrôle supplémentaire de la version du jeu.
const RVA_SETPOS: usize = 0x658080;
const RVA_SETROTDEG: usize = 0x658250;
const RVA_SETSTATIC: usize = 0x658690;
// Mise à jour des matrices monde (voir tick) et origine flottante.
const RVA_POOL_UPDATE: usize = 0xbba9c0;
const RVA_POOL: usize = 0x1c07520;
const RVA_DECALAGE: usize = 0x1bd27e8;
// Collision : vtable de GameServices::RigidBody (posée par son constructeur, RVA 0x873d40) et
// table de l'énumération RigidBodyType (champ +0xc8 du composant) ; ActorGroup en +0x48
// (nombre en +4, tableau en +8) ; Physics::Actor : drapeaux en +0x34 (bit 1 : cinématique),
// noeud propriétaire en +0x20. MoveWorldMatrixDirectly = PxRigidActor::setGlobalPose.
const RVA_RIGIDBODY_VTABLE: usize = 0x15273e0;
const RVA_RIGIDBODY_ENUM: usize = 0x1bcbfc0;
const RVA_MOVEWORLDMATRIX: usize = 0x78e260;
// Champs de GraphNodeChunkPool : matrices monde (+0x08), données des noeuds (+0x10, 0x18 octets,
// indice du parent en tête), « mettre à jour aussi les noeuds statiques » (+0x91).
const POOL_MONDE: usize = 0x08;
const POOL_DONNEES: usize = 0x10;
const POOL_STATIQUES: usize = 0x91;
const MAX_PAQUETS: usize = 256;
static mut PAQUETS: [(i32, usize); MAX_PAQUETS] = [(0, 0); MAX_PAQUETS];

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

/// `Trafic_A_02600_065[_<suffixe>]` -> (sens, s0, voie en dm, type, avant (m), haut (m)).
/// Type : 0 sans suffixe, sinon la lettre du suffixe (`F`, `R`, `C`, `P`, `Q`).
unsafe fn analyser(a: usize) -> Option<(f32, f32, u32, u8, f32, f32)> {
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
        b'A' | b'C' => 1.0, // C, D : copies (densite au-delà de 100 %)
        b'B' | b'D' => -1.0,
        _ => return None,
    };
    if b[8] != b'_' { return None; }
    let mut i = 9;
    let s = nombre(b, &mut i)?;
    if b.get(i) != Some(&b'_') { return None; }
    i += 1;
    let l = nombre(b, &mut i)?;
    let (mut genre, mut avant, mut haut) = (0u8, 0u32, 0u32);
    if b.get(i) == Some(&b'_') && i + 1 < n {
        genre = b[i + 1];
        i += 2;
        if let Some(x) = nombre(b, &mut i) { avant = x; }
        if b.get(i) == Some(&b'_') {
            i += 1;
            if let Some(x) = nombre(b, &mut i) { haut = x; }
        }
    }
    Some((sens, s as f32, l, genre, avant as f32 / 100.0, haut as f32 / 100.0))
}

unsafe fn rechercher() {
    let nb: i32 = rd(BASE + RVA_NB_ACTEURS);
    let tab: usize = rd(BASE + RVA_ACTEURS);
    let mut n = 0;
    let mut rendus_mobiles = 0;
    let mut corps = 0;
    let mut volumes = 0i32;
    if tab != 0 && nb > 0 {
        for i in 0..nb as usize {
            let a: usize = rd(tab + i * 8);
            if a == 0 { continue; }
            let p = nom(a);
            if *p != b'T' || *p.add(1) != b'r' || *p.add(5) != b'c' { continue; }
            if let Some((sens, s0, voie, genre, avant, haut)) = analyser(a) {
                if n >= MAX { break; }
                // Acteur « Static » (bit 6 de +0x88, Actor::GetStatic) : le moteur garde ses volumes
                // de visibilité à la place d'origine, et le véhicule disparaît quand il s'en est
                // éloigné. Actor::SetStaticProperty(false) le passe en mobile, enfants compris.
                if SET_STATIC != 0 && (rd::<u8>(a + 0x88) >> 6) & 1 != 0 {
                    let set_static: extern "C" fn(usize, *const bool) = core::mem::transmute(SET_STATIC);
                    let non = false;
                    set_static(a, &non);
                    rendus_mobiles += 1;
                }
                // Position fonction de la seule horloge globale : un acteur recréé par le moteur
                // reste aligné sur sa voiture et ses feux (_F, _R), qui sont des acteurs distincts.
                let t0 = 0.0;
                let v = match voie {
                    0..=45 => V_RAPIDE,
                    46..=80 => V_CENTRALE,
                    _ => V_LENTE,
                };
                // projecteur : -Z local tourné de -82 deg autour de x -> vers l'avant (-y du
                // véhicule), 8 deg sous l'horizontale ; lumière arrière : vers l'arrière, 30 deg
                // sous l'horizontale (ordre Rz.Ry.Rx, comme les phares de placer.pl)
                let (avant, tangage) = match genre {
                    b'P' => (avant, -82.0),
                    b'Q' => (-avant, 60.0),
                    b'C' => (avant, f32::NAN),
                    _ => (0.0, f32::NAN),
                };
                let rb = if genre == b'C' { corps_rigide(a) } else { 0 };
                if rb != 0 { corps += 1; }
                let mut ve = Veh { actor: a, t0, sens, s0, r: -sens * (voie as f32 / 10.0), v, avant, haut, tangage, corps: rb, cache: !garde(matches!(*p.add(7), b'C' | b'D'), tirage(sens, s0, voie)), ..VIDE };
                // noeuds déjà repérés pour cet acteur (contrôles mémoire coûteux : une fois par acteur)
                let racine: usize = rd(a + 0x70);
                let mut connu = false;
                for k in 0..NV {
                    let p = &VEHS[k];
                    if p.actor == a && p.nn > 0 && p.noeuds[0] == racine {
                        ve.noeuds = p.noeuds;
                        ve.nn = p.nn;
                        ve.volumes = p.volumes;
                        connu = true;
                        break;
                    }
                }
                if !connu { collecter_noeuds(&mut ve); }
                volumes += ve.volumes.count_ones() as i32;
                TMP[n] = ve;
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
    if rendus_mobiles > 0 {
        log(&[b"trafic: acteurs passes de statiques a mobiles = "], Some(rendus_mobiles));
    }
    if corps != CORPS_SIGNALES {
        CORPS_SIGNALES = corps;
        log(&[b"trafic: boites de collision trouvees = "], Some(corps as i64));
    }
    if volumes != VOLUMES_SUIVIS {
        VOLUMES_SUIVIS = volumes;
        log(&[b"trafic: volumes de visibilite suivis = "], Some(volumes as i64));
    }
}

// ---------------------------------------------------------------- volumes de visibilité
// Les acteurs `Trafic_*` sont « Static » dans le PLM : le moteur range leurs noeuds à part et ne
// recalcule jamais leur volume de visibilité (sphère et boîte monde du `BoundedVolume`, dans son
// `VolumePool`). Le véhicule est dessiné là où on le met, mais il est éliminé du rendu selon sa
// place d'origine : il disparaît quand on s'en approche loin de cette place. La DLL déplace donc
// aussi ces volumes, de la même transformation que le noeud.
// GraphNode : parent +0x20, premier enfant +0x28, frère suivant +0x30, indice +0x50.
// BoundedVolume : VolumePool en +0x58, indice dans le pool en +0x64. VolumePool : boîtes monde
// (+0x08, 15 floats : 3 axes, centre, demi-tailles), sphères monde (+0x28, centre + rayon),
// nombre (+0x54), noeuds (+0x58), début des statiques (+0x70).

/// Mémoire lisible (VirtualQuery) : évite de lire au hasard dans un noeud qui n'a pas ces champs.
unsafe fn lisible(a: usize, n: usize) -> bool {
    if a < 0x10000 { return false; }
    let mut info = [0u8; 48];
    if VirtualQuery(a as *const u8, info.as_mut_ptr(), 48) == 0 { return false; }
    let base: usize = rd(info.as_ptr() as usize);
    let taille: usize = rd(info.as_ptr() as usize + 24);
    let etat: u32 = rd(info.as_ptr() as usize + 32);
    let prot: u32 = rd(info.as_ptr() as usize + 36);
    etat == 0x1000 && prot & 0xee != 0 && prot & 0x101 == 0 && a + n <= base + taille
}

/// Le noeud est-il un BoundedVolume (le pool désigné le connaît à son indice) ?
unsafe fn est_volume(nd: usize) -> bool {
    if !lisible(nd + 0x58, 0x10) { return false; }
    let pool: usize = rd(nd + 0x58);
    let i: i32 = rd(nd + 0x64);
    if !lisible(pool, 0x78) || i < 0 || i >= rd::<i32>(pool + 0x54) { return false; }
    let noeuds: usize = rd(pool + 0x58);
    lisible(noeuds + i as usize * 8, 8) && rd::<usize>(noeuds + i as usize * 8) == nd
        && lisible(rd::<usize>(pool + 0x08) + i as usize * 0x3c, 0x3c)
        && lisible(rd::<usize>(pool + 0x28) + i as usize * 0x10, 0x10)
}

/// Noeud de l'acteur et ses descendants (préordre : parent avant enfants), volumes repérés.
unsafe fn collecter_noeuds(v: &mut Veh) {
    let racine: usize = rd(v.actor + 0x70);
    if racine == 0 || !lisible(racine, 0x68) { return; }
    let mut pile = [0usize; 16];
    let mut np = 1;
    pile[0] = racine;
    while np > 0 && v.nn < NOEUDS {
        np -= 1;
        let nd = pile[np];
        if !lisible(nd, 0x68) { continue; }
        if est_volume(nd) { v.volumes |= 1 << v.nn; }
        v.noeuds[v.nn] = nd;
        v.nn += 1;
        let mut e: usize = rd(nd + 0x28);
        while e != 0 && np < 16 && lisible(e, 0x68) {
            pile[np] = e;
            np += 1;
            e = rd(e + 0x30);
        }
    }
}

/// Déplace la sphère et la boîte monde du volume `nd` de la transformation `ancienne` -> `nouvelle`.
unsafe fn deplacer_volume(nd: usize, ancienne: &[f32; 12], nouvelle: &[f32; 12]) {
    let pool: usize = rd(nd + 0x58);
    let i: i32 = rd(nd + 0x64);
    if pool == 0 || i < 0 || i >= rd::<i32>(pool + 0x54) { return; }
    if rd::<usize>(rd::<usize>(pool + 0x58) + i as usize * 8) != nd { return; }
    // point monde -> repère du noeud (ancienne, rigide) -> monde (nouvelle)
    let point = |p: [f32; 3]| -> [f32; 3] {
        let d = [p[0] - ancienne[3], p[1] - ancienne[7], p[2] - ancienne[11]];
        let l = [0, 1, 2].map(|k| ancienne[k] * d[0] + ancienne[4 + k] * d[1] + ancienne[8 + k] * d[2]);
        [0, 1, 2].map(|r| nouvelle[r * 4] * l[0] + nouvelle[r * 4 + 1] * l[1] + nouvelle[r * 4 + 2] * l[2] + nouvelle[r * 4 + 3])
    };
    let vecteur = |p: [f32; 3]| -> [f32; 3] {
        let l = [0, 1, 2].map(|k| ancienne[k] * p[0] + ancienne[4 + k] * p[1] + ancienne[8 + k] * p[2]);
        [0, 1, 2].map(|r| nouvelle[r * 4] * l[0] + nouvelle[r * 4 + 1] * l[1] + nouvelle[r * 4 + 2] * l[2])
    };
    let sph = (rd::<usize>(pool + 0x28) + i as usize * 0x10) as *mut f32;
    let c = point([*sph, *sph.add(1), *sph.add(2)]);
    for k in 0..3 { *sph.add(k) = c[k]; }
    let bo = (rd::<usize>(pool + 0x08) + i as usize * 0x3c) as *mut f32;
    for ax in 0..3 {
        let a = vecteur([*bo.add(ax * 3), *bo.add(ax * 3 + 1), *bo.add(ax * 3 + 2)]);
        for k in 0..3 { *bo.add(ax * 3 + k) = a[k]; }
    }
    let c = point([*bo.add(9), *bo.add(10), *bo.add(11)]);
    for k in 0..3 { *bo.add(9 + k) = c[k]; }
}

unsafe fn matrice(f: usize, nd: usize) -> [f32; 12] {
    let g: extern "C" fn(usize) -> *const f32 = core::mem::transmute(f);
    let p = g(nd);
    let mut m = [0f32; 12];
    for k in 0..12 { m[k] = *p.add(k); }
    m
}

/// Journal de contrôle (quelques images) : noeuds du premier véhicule, drapeaux, volumes.
unsafe fn diagnostic(v: &Veh, pos: &[f32; 3]) {
    let mut b = [0u8; 380];
    let mut k = 0;
    let mot = |b: &mut [u8; 380], k: &mut usize, t: &[u8], x: i64| {
        for c in t { if *k < 360 { b[*k] = *c; *k += 1; } }
        if *k < 340 { *k += ecrire_entier(&mut b[*k..], x); }
    };
    mot(&mut b, &mut k, b"trafic: diag image ", FRAME as i64);
    mot(&mut b, &mut k, b" culling ", rd::<i32>(BASE + 0x1b07010) as i64);
    mot(&mut b, &mut k, b" pos(dm) ", (pos[0] * 10.0) as i64);
    mot(&mut b, &mut k, b" ", (pos[1] * 10.0) as i64);
    mot(&mut b, &mut k, b" noeuds ", v.nn as i64);
    b[k] = 0;
    log(&[&b[..k]], None);
    for j in 0..v.nn {
        let nd = v.noeuds[j];
        let w = matrice(GN_WORLD, nd);
        let fl: u16 = rd(rd::<usize>(BASE + 0x1c07530) + rd::<i32>(nd + 0x50) as usize * 0x18 + 4);
        k = 0;
        mot(&mut b, &mut k, b"trafic:   noeud ", j as i64);
        mot(&mut b, &mut k, b" vtable ", (rd::<usize>(nd) as i64) - BASE as i64);
        mot(&mut b, &mut k, b" drapeaux ", fl as i64);
        mot(&mut b, &mut k, b" monde(dm) ", (w[3] * 10.0) as i64);
        mot(&mut b, &mut k, b" ", (w[7] * 10.0) as i64);
        if v.volumes >> j & 1 != 0 {
            let pool: usize = rd(nd + 0x58);
            let i: i32 = rd(nd + 0x64);
            let s = (rd::<usize>(pool + 0x28) + i as usize * 0x10) as *const f32;
            let bo = (rd::<usize>(pool + 0x08) + i as usize * 0x3c) as *const f32;
            mot(&mut b, &mut k, b" | volume ", i as i64);
            mot(&mut b, &mut k, b" sur ", rd::<i32>(pool + 0x54) as i64);
            mot(&mut b, &mut k, b" statiques des ", rd::<i32>(pool + 0x70) as i64);
            mot(&mut b, &mut k, b" sphere(dm) ", (*s * 10.0) as i64);
            mot(&mut b, &mut k, b" ", (*s.add(1) * 10.0) as i64);
            mot(&mut b, &mut k, b" r ", (*s.add(3) * 10.0) as i64);
            mot(&mut b, &mut k, b" boite(dm) ", (*bo.add(9) * 10.0) as i64);
            mot(&mut b, &mut k, b" ", (*bo.add(10) * 10.0) as i64);
        }
        b[k] = 0;
        log(&[&b[..k]], None);
    }
}

/// Composant `RigidBody` (exactement cette classe) de l'acteur `a`, ou 0. Composants : tableau en
/// +0x68, nombre en +0x64 (`Actor::GetComponentIntern`).
unsafe fn corps_rigide(a: usize) -> usize {
    let nc: i32 = rd(a + 0x64);
    let tab: usize = rd(a + 0x68);
    if tab == 0 || nc <= 0 || nc > 64 { return 0; }
    for i in 0..nc as usize {
        let c: usize = rd(tab + i * 8);
        if c != 0 && rd::<usize>(c) == BASE + RVA_RIGIDBODY_VTABLE && rd::<usize>(c + 0xc8) == BASE + RVA_RIGIDBODY_ENUM {
            return c;
        }
    }
    0
}

/// Bascule le trafic quand `TOUCHE` vient d'être enfoncée et que la fenêtre active est celle du jeu.
unsafe fn lire_touche() {
    if TOUCHE <= 0 || TOUCHE > 0xff { return; }
    let bas = GetAsyncKeyState(TOUCHE) as u16 & 0x8000 != 0;
    let appui = bas && !TOUCHE_BAS;
    TOUCHE_BAS = bas;
    if !appui { return; }
    let mut pid = 0u32;
    GetWindowThreadProcessId(GetForegroundWindow(), &mut pid);
    if pid != GetCurrentProcessId() { return; }
    ACTIF = !ACTIF;
    log(&[b"trafic: ", if ACTIF { &b"en marche"[..] } else { &b"arrete"[..] }], None);
}

unsafe fn tick(dt: f32) {
    lire_touche();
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
    let monde: usize = rd(POOL + POOL_MONDE);
    let donnees: usize = rd(POOL + POOL_DONNEES);
    if monde == 0 || donnees == 0 { return; }
    let paquets = &mut *core::ptr::addr_of_mut!(PAQUETS); // statique : plus de 4 Ko sur la pile demanderait __chkstk (pas de CRT)
    let mut np = 0usize;
    // bout de la route pour le trafic : 138 m avant la fin de l'axe (Zones.pm, $FIN ; 12 150 m jusqu'à la v17)
    let fin = axe_n() as f32 - 1.0 - 139.0;
    for k in 0..NV {
        let v = VEHS[k];
        let d = v.v * (CLOCK - v.t0);
        let s = if v.sens > 0.0 {
            2500.0 + fmodf(v.s0 - 2500.0 + d, fin - 2500.0)
        } else {
            fin - fmodf(fin - v.s0 + d, fin - 250.0)
        };
        let [x, y, z, c, p, e] = at(s);
        let cr = c / DEG;
        let (sn, cs) = (sinf(cr), cosf(cr));
        let mut pos = [x + v.r * sn, y - v.r * cs, z + v.r * e];
        if v.cache { pos[2] -= 5000.0; }
        let (pi, ro) = (atanf(p) * DEG, atanf(e) * DEG);
        let mut rot = if v.sens > 0.0 { [-pi, ro, c + 90.0] } else { [pi, -ro, c - 90.0] };
        if v.avant != 0.0 || v.haut != 0.0 {
            // avant du véhicule : -y du modèle tourné de rot[2] -> (sin, -cos)
            let a = rot[2] / DEG;
            pos[0] += v.avant * sinf(a);
            pos[1] -= v.avant * cosf(a);
            pos[2] += v.haut;
        }
        if v.tangage == v.tangage { rot = [v.tangage, 0.0, rot[2]]; } // pas NAN : lumière
        // matrices monde avant déplacement, pour déplacer les volumes de visibilité de la même façon
        for j in 0..v.nn { if v.volumes >> j & 1 != 0 { ANCIENNES[k][j] = matrice(GN_WORLD, v.noeuds[j]); } }
        let node: usize = rd(v.actor + 0x70);
        if node == 0 { continue; }
        let idx: i32 = rd(node + 0x50);
        if idx < 0 { continue; }
        // coordonnées du moteur = coordonnées absolues (axe) - décalage total de l'origine,
        // puis passage dans le repère du parent : local = P^-1 (monde - T_p)
        let d: [f32; 3] = rd(DECALAGE);
        let mut local = [pos[0] - d[0], pos[1] - d[1], pos[2] - d[2]];
        let parent: i32 = rd(donnees + idx as usize * 0x18);
        if parent >= 0 {
            let im: i32 = rd(donnees + parent as usize * 0x18 + 0x14);
            let m: [f32; 12] = rd(monde + im as usize * 0x30);
            local = dans_parent(&m, local);
        }
        set_pos(v.actor, &local);
        set_rot(v.actor, &rot);
        // la scène du circuit est « statique » : le moteur ne recalcule ses matrices monde
        // qu'au décalage de l'origine. On recalcule nous-mêmes chaque paquet de 128 noeuds touché.
        let paquet = idx >> 7;
        let mut deja = false;
        for i in 0..np { if paquets[i].0 == paquet { deja = true; break; } }
        if !deja && np < MAX_PAQUETS { paquets[np] = (paquet, node); np += 1; }
    }
    if np > 0 {
        let update: extern "C" fn(usize, usize) = core::mem::transmute(POOL_UPDATE);
        let statiques = (POOL + POOL_STATIQUES) as *mut u8;
        let avant = *statiques;
        *statiques = 1; // inclure les noeuds statiques, comme lors d'un décalage de l'origine
        for i in 0..np { update(POOL, paquets[i].1); }
        *statiques = avant;
    }
    // volumes de visibilité : même transformation que la matrice monde recalculée
    for k in 0..NV {
        let v = VEHS[k];
        if v.nn == 0 || rd::<usize>(v.actor + 0x70) != v.noeuds[0] { continue; }
        for j in 0..v.nn {
            if v.volumes >> j & 1 == 0 { continue; }
            let nouvelle = matrice(GN_WORLD, v.noeuds[j]);
            deplacer_volume(v.noeuds[j], &ANCIENNES[k][j], &nouvelle);
        }
        if k == 0 && matches!(FRAME, 120 | 1200 | 3600 | 7200 | 14400) {
            let w = matrice(GN_WORLD, v.noeuds[0]);
            diagnostic(&v, &[w[3], w[7], w[11]]);
        }
    }
    // boîtes de collision : corps physique replacé sur la matrice monde de son noeud, comme
    // Physics::Actor::UpdateWorldMatrixFromOwner
    if DEPLACER_CORPS != 0 {
        let deplacer: extern "C" fn(usize, usize) = core::mem::transmute(DEPLACER_CORPS);
        for k in 0..NV {
            let rb = VEHS[k].corps;
            if rb == 0 { continue; }
            let groupe: usize = rd(rb + 0x48);
            if groupe == 0 { continue; }
            let nb: i32 = rd(groupe + 4);
            let tab: usize = rd(groupe + 8);
            if tab == 0 || nb <= 0 || nb > 8 { continue; }
            for i in 0..nb as usize {
                let pa: usize = rd(tab + i * 8);
                if pa == 0 || (rd::<u32>(pa + 0x34) >> 1) & 1 == 0 { continue; } // cinématique seulement
                let node: usize = rd(pa + 0x20);
                if node == 0 { continue; }
                let idx: i32 = rd(node + 0x50);
                if idx < 0 { continue; }
                deplacer(pa, monde + idx as usize * 0x30);
            }
        }
    }
}

/// `P^-1 (w - T_p)` pour une matrice 3x4 du moteur (lignes ; translation en colonne 3).
/// Signale une fois au journal un parent tourné : `SetRotDeg` reste alors en repère local.
unsafe fn dans_parent(m: &[f32; 12], w: [f32; 3]) -> [f32; 3] {
    let (a, b, c) = (m[0], m[1], m[2]);
    let (e, f, g) = (m[4], m[5], m[6]);
    let (h, i, j) = (m[8], m[9], m[10]);
    let r = [w[0] - m[3], w[1] - m[7], w[2] - m[11]];
    let det = a * (f * j - g * i) - b * (e * j - g * h) + c * (e * i - f * h);
    let ecart = absf(a - 1.0) + absf(b) + absf(c) + absf(e) + absf(f - 1.0) + absf(g) + absf(h) + absf(i) + absf(j - 1.0);
    if ecart > 1e-3 && !PARENT_SIGNALE {
        PARENT_SIGNALE = true;
        log(&[b"trafic: parent tourne ou mis a l'echelle (orientation non corrigee), ecart x1000 = "], Some((ecart * 1000.0) as i64));
    }
    if absf(det) < 1e-6 { return r; }
    let k = 1.0 / det;
    [
        k * ((f * j - g * i) * r[0] + (c * i - b * j) * r[1] + (b * g - c * f) * r[2]),
        k * ((g * h - e * j) * r[0] + (a * j - c * h) * r[1] + (c * e - a * g) * r[2]),
        k * ((e * i - f * h) * r[0] + (b * h - a * i) * r[1] + (a * f - b * e) * r[2]),
    ]
}

// ---------------------------------------------------------------- liaison avec le modloader
static mut QPC_PREC: i64 = 0;
static mut QPC_FREQ: i64 = 0;

/// Durée mesurée à l'horloge de Windows : `image` arrive à chaque `GameStateManager::Update`,
/// plusieurs fois par image (≈500 Hz vu en jeu par `autoroute`), et la durée transmise
/// (`GetUnmodifiedTime`) faisait rouler le trafic environ 2,3 fois trop vite. Travail limité
/// à 60 Hz, comme `autoroute`.
unsafe extern "C" fn sur_image(_donnee: *mut c_void, _u: *mut c_void) {
    let mut t = 0i64;
    QueryPerformanceCounter(&mut t);
    if QPC_FREQ == 0 { QueryPerformanceFrequency(&mut QPC_FREQ); }
    if QPC_FREQ <= 0 { return; }
    if QPC_PREC != 0 && t - QPC_PREC < QPC_FREQ / 60 { return; }
    let dt = if QPC_PREC == 0 { 0.0 } else { (t - QPC_PREC) as f32 / QPC_FREQ as f32 };
    QPC_PREC = t;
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
    SET_STATIC = exporte(b"?SetStaticProperty@Actor@GameServices@PlayAll@@AEAAXAEB_N@Z\0");
    if SET_STATIC != 0 && SET_STATIC - BASE != RVA_SETSTATIC {
        SET_STATIC = 0;
    }
    if SET_STATIC == 0 {
        log(&[b"trafic: Actor::SetStaticProperty introuvable, vehicules laisses statiques"], None);
    }
    // export de données (s_oInstance, m_vShift) : repli sur le RVA, la version est déjà contrôlée
    let pu = exporte(b"?Update@GraphNodeChunkPool@Graphics@PlayAll@@QEAAXPEAVGraphNode@23@@Z\0");
    let pool = exporte(b"?s_oInstance@GraphNodeChunkPool@Graphics@PlayAll@@0V123@A\0");
    let dec = exporte(b"?m_vShift@OriginShift@Core@PlayAll@@0VVector3@Math@3@A\0");
    if (pu != 0 && pu - BASE != RVA_POOL_UPDATE) || (pool != 0 && pool - BASE != RVA_POOL)
        || (dec != 0 && dec - BASE != RVA_DECALAGE)
    {
        log(&[b"trafic: version de TT3.exe inconnue (GraphNodeChunkPool ou OriginShift deplaces)"], None);
        return 2;
    }
    POOL_UPDATE = BASE + RVA_POOL_UPDATE;
    GN_WORLD = exporte(b"?GetWorldMatrix@GraphNode@Graphics@PlayAll@@QEBAAEBVMatrix34@Math@3@XZ\0");
    if GN_WORLD == 0 {
        log(&[b"trafic: GraphNode::GetWorldMatrix introuvable"], None);
        return 2;
    }
    POOL = BASE + RVA_POOL;
    DECALAGE = BASE + RVA_DECALAGE;
    let mv = exporte(b"?MoveWorldMatrixDirectly@Actor@Physics@PlayAll@@UEAAXAEBVMatrix34@Math@3@@Z\0");
    if mv != 0 && mv - BASE == RVA_MOVEWORLDMATRIX {
        DEPLACER_CORPS = mv;
    } else {
        log(&[b"trafic: Physics::Actor::MoveWorldMatrixDirectly introuvable, pas de collision avec le trafic"], None);
    }
    if !charger_axe() {
        return 3;
    }
    V_LENTE = option_entier(b"vitesse_lente\0", 90) as f32 / 3.6;
    DENSITE = option_entier(b"densite\0", 100).clamp(0, 200) as u32;
    V_CENTRALE = option_entier(b"vitesse_centrale\0", 110) as f32 / 3.6;
    V_RAPIDE = option_entier(b"vitesse_rapide\0", 130) as f32 / 3.6;
    ACTIF = option_entier(b"trafic_au_depart\0", 1) != 0;
    TOUCHE = option_entier(b"touche_trafic\0", 0x76) as i32;

    if ((*api).sur)(b"image\0".as_ptr(), sur_image, core::ptr::null_mut()) != 0
        || ((*api).exposer)(b"basculer\0".as_ptr(), basculer) != 0
        || ((*api).exposer)(b"actif\0".as_ptr(), actif) != 0
    {
        log(&[b"trafic: abonnement refuse par le modloader"], None);
        return 4;
    }
    log(&[b"trafic: pret ; points de l'axe = "], Some(axe_n() as i64));
    log(&[b"trafic: densite (%) = "], Some(DENSITE as i64));
    0
}

#[unsafe(no_mangle)]
pub unsafe extern "system" fn DllMain(_h: *mut u8, _raison: u32, _r: *mut u8) -> i32 {
    1
}

// ---------------------------------------------------------------- maths (pas de libm : no_std)
fn absf(x: f32) -> f32 {
    if x < 0.0 { -x } else { x }
}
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
