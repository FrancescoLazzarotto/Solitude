//! Dati del livello (`levels/*.json`) e validatore di raggiungibilita'.
//!
//! Il livello e' modellato come una mappa di altezze 2.5D (celle da 25 cm). Un'area e' raggiungibile se
//! esiste un cammino di celle adiacenti dove il dislivello in salita non supera [`MAX_STEP`]; le
//! discese (cadute da un bordo) sono sempre permesse, i vuoti (nessuna superficie) mai.
//! La progressione e' una chiusura a punto fisso: raggiungere un forziere o la leva da' una "chiave"
//! che cambia il livello (il ponte appare, il cancello si apre) e si ricalcola finche' non cambia piu' nulla.
//!
//! E' un modello volutamente semplice: serve a dimostrare le proprieta' di design (niente scorciatoie
//! impreviste, tutto cio' che deve essere raggiungibile lo e'), non a sostituire la fisica del motore.

use serde::Deserialize;
use std::collections::{BTreeMap, BTreeSet, VecDeque};

pub type V3 = [f32; 3];

/// Dimensione di una cella della griglia, in metri.
pub const CELL: f32 = 0.25;
/// Massimo dislivello in salita tra due celle adiacenti. Il robot non salta e non sale gradini: solo rampe dolci
/// (pendenza <= 0.5, cioe' al massimo 0.18 tra due celle in diagonale). Un gradino piu' alto di cosi' e' un muro.
/// (Scoperto da `tests/walk_test.gd`: con 0.45 il modello ammetteva pedane da 40 cm che il personaggio vero non sale.)
pub const MAX_STEP: f32 = 0.2;
/// Altezza a cui viaggia la fune del rampino.
pub const HOOK_LINE: f32 = 1.1;
/// Massima differenza di quota per poter interagire con un oggetto (come nel gioco).
pub const INTERACT_DY: f32 = 2.5;

fn yes() -> bool {
    true
}

#[derive(Debug, Clone, Deserialize)]
pub struct Solid {
    pub id: String,
    pub min: V3,
    pub max: V3,
    pub mat: String,
    #[serde(default = "yes")]
    pub collide: bool,
}

#[derive(Debug, Clone, Deserialize)]
pub struct Wedge {
    pub id: String,
    pub start: V3,
    pub end: V3,
    pub width: f32,
    pub mat: String,
}

#[derive(Debug, Clone, Deserialize)]
pub struct Shrine {
    pub id: String,
    pub pos: V3,
    pub spawn: V3,
    pub radius: f32,
}

#[derive(Debug, Clone, Deserialize)]
pub struct StoneProp {
    pub pos: V3,
    pub yaw: f32,
    pub radius: f32,
}

#[derive(Debug, Clone, Deserialize)]
pub struct Chest {
    pub id: String,
    pub pos: V3,
    pub yaw: f32,
    pub radius: f32,
    pub grants: Option<String>,
    /// Sigillato finche' non si possiede questa chiave (il guardiano del quartiere e' ancora in piedi).
    pub requires: Option<String>,
}

fn hint_radius() -> f32 {
    2.4
}

/// Sbarramento solido che sparisce quando si possiede la chiave `opened_by`.
#[derive(Debug, Clone, Deserialize)]
pub struct Gate {
    pub id: String,
    pub min: V3,
    pub max: V3,
    pub opened_by: String,
    /// Dove si puo' "esaminare" il cancello chiuso (se manca, niente indizio).
    pub hint: Option<V3>,
    #[serde(default = "hint_radius")]
    pub hint_radius: f32,
}

/// Leva: tirarla dona la chiave `grants`.
#[derive(Debug, Clone, Deserialize)]
pub struct Lever {
    pub id: String,
    pub pos: V3,
    pub radius: f32,
    pub grants: String,
}

/// Ponte invisibile che diventa solido quando si possiede la chiave `requires`.
#[derive(Debug, Clone, Deserialize)]
pub struct Bridge {
    pub id: String,
    pub min: V3,
    pub max: V3,
    pub requires: String,
}

fn guardian() -> String {
    "guardian".to_string()
}

/// Tipi di nemico noti al gioco (`scripts/enemy.gd`).
pub const ENEMY_KINDS: [&str; 27] = ["guardian", "brute", "sentinel", "warden", "skitter", "double", "shield", "bomber", "mender", "dam", "beacon", "ringer", "zero", "blot", "eraser",
    "thorn", "gull", "crab", "drowned", "stag", "vane", "queen", "captain", "blank", "scribe", "jelly", "mimic"];

#[derive(Debug, Clone, Deserialize)]
pub struct EnemySpawn {
    pub pos: V3,
    #[serde(default = "guardian")]
    pub kind: String,
    /// Chiave che si ottiene sconfiggendolo (i boss).
    pub grants: Option<String>,
    /// Chiave che si ottiene sconfiggendo TUTTI i nemici con lo stesso gruppo (le arene).
    pub group: Option<String>,
}

/// Pagina di lore da raccogliere: finisce nel taccuino.
#[derive(Debug, Clone, Deserialize)]
pub struct Note {
    pub id: String,
    pub pos: V3,
    pub radius: f32,
    pub title: String,
    pub text: String,
}

/// Simboli ammessi sulle placche (`stone` mostra anello, triangolo, rombo dall'alto in basso).
pub const GLYPH_KINDS: [&str; 3] = ["ring", "triangle", "diamond"];

/// Placca con un simbolo: da premere nell'ordine giusto (l'ordine e' quello della lista).
#[derive(Debug, Clone, Deserialize)]
pub struct Plate {
    pub id: String,
    pub kind: String,
    pub pos: V3,
    pub radius: f32,
}

/// Enigma dei simboli: premute tutte le placche nell'ordine della lista si ottiene la chiave `grants`.
#[derive(Debug, Clone, Deserialize)]
pub struct Glyphs {
    pub grants: String,
    pub plates: Vec<Plate>,
}

/// Anello per il rampino: con la chiave `requires`, da qualunque punto entro `range` si vola a `land`.
#[derive(Debug, Clone, Deserialize)]
pub struct Hook {
    pub id: String,
    pub pos: V3,
    pub land: V3,
    pub range: f32,
    pub requires: String,
}

/// Specchio girevole dell'enigma del raggio.
#[derive(Debug, Clone, Deserialize)]
pub struct Mirror {
    pub id: String,
    pub pos: V3,
    pub radius: f32,
}

/// Enigma del raggio: chi raggiunge tutti gli specchi puo' orientarli e ottenere la chiave `grants`
/// (che una soluzione esista davvero lo verifica `tests/puzzle_test.gd`, che la gioca).
#[derive(Debug, Clone, Deserialize)]
pub struct Beam {
    pub grants: String,
    pub mirrors: Vec<Mirror>,
}

/// Disegno a un solo tratto: si cammina su ogni casella una volta. Qui conta solo raggiungere la partenza
/// (che una soluzione esista lo controllano `tools/make_city.py` e `tests/margin_test.gd`).
#[derive(Debug, Clone, Deserialize)]
pub struct Stroke {
    pub id: String,
    pub grants: String,
    pub pos: V3,
    pub radius: f32,
}

/// Passaggio tra due luoghi lontani (la pagina dell'Atlante): con la chiave si va da `a` a `b_out` e da `b` a `a_out`.
#[derive(Debug, Clone, Deserialize)]
pub struct Portal {
    pub id: String,
    pub requires: String,
    pub radius: f32,
    pub a: V3,
    pub a_out: V3,
    pub b: V3,
    pub b_out: V3,
}

/// Oggetto di un incarico: compare quando l'incarico comincia. Il validatore pretende solo che sia raggiungibile.
#[derive(Debug, Clone, Deserialize)]
pub struct Item {
    pub id: String,
    pub pos: V3,
    pub radius: f32,
}

/// Campana da suonare nell'ordine giusto (quello della lista).
#[derive(Debug, Clone, Deserialize)]
pub struct Bell {
    pub id: String,
    pub pos: V3,
    pub radius: f32,
}

#[derive(Debug, Clone, Deserialize)]
pub struct Bells {
    pub grants: String,
    pub bells: Vec<Bell>,
}

/// Chiave composta: si ottiene quando si possiedono tutte quelle elencate (i quattro sigilli della torre).
#[derive(Debug, Clone, Deserialize)]
pub struct Combo {
    pub grants: String,
    pub needs: Vec<String>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct Props {
    pub player_start: V3,
    /// Il primo santuario e' quello di partenza (e il ripiego se il salvataggio nomina un id sconosciuto).
    pub shrines: Vec<Shrine>,
    pub stone: StoneProp,
    pub chests: Vec<Chest>,
    pub gates: Vec<Gate>,
    pub levers: Vec<Lever>,
    pub bridges: Vec<Bridge>,
    #[serde(default)]
    pub notes: Vec<Note>,
    #[serde(default)]
    pub glyphs: Option<Glyphs>,
    #[serde(default)]
    pub hooks: Vec<Hook>,
    #[serde(default)]
    pub beam: Option<Beam>,
    /// Altri enigmi del raggio (anche attraverso piu' stanze).
    #[serde(default)]
    pub beams: Vec<Beam>,
    #[serde(default)]
    pub bells: Vec<Bells>,
    #[serde(default)]
    pub combos: Vec<Combo>,
    #[serde(default)]
    pub items: Vec<Item>,
    #[serde(default)]
    pub strokes: Vec<Stroke>,
    /// Enigmi a griglia dell'Arcipelago (massi, lanterne, sentieri): la soluzione la dimostra `tools/puzzles.py`.
    #[serde(default)]
    pub grids: Vec<Stroke>,
    #[serde(default)]
    pub portals: Vec<Portal>,
    pub enemies: Vec<EnemySpawn>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct Level {
    pub name: String,
    pub version: u32,
    pub materials: BTreeMap<String, [f32; 3]>,
    pub solids: Vec<Solid>,
    pub wedges: Vec<Wedge>,
    pub props: Props,
}

impl Props {
    pub fn all_beams(&self) -> impl Iterator<Item = &Beam> {
        self.beam.iter().chain(self.beams.iter())
    }

    /// Disegni a un tratto ed enigmi a griglia: per il validatore sono la stessa cosa (un punto da raggiungere).
    pub fn all_strokes(&self) -> impl Iterator<Item = &Stroke> {
        self.strokes.iter().chain(self.grids.iter())
    }
}

impl Level {
    pub fn from_json(json: &str) -> Result<Level, String> {
        let level: Level = serde_json::from_str(json).map_err(|e| format!("JSON del livello non valido: {e}"))?;
        level.check_structure()?;
        Ok(level)
    }

    /// Controlli strutturali: id unici, materiali esistenti, scatole ben formate.
    pub fn check_structure(&self) -> Result<(), String> {
        let mut ids = BTreeSet::new();
        for s in &self.solids {
            if !ids.insert(s.id.clone()) {
                return Err(format!("id duplicato: {}", s.id));
            }
            if !self.materials.contains_key(&s.mat) {
                return Err(format!("solido '{}': materiale sconosciuto '{}'", s.id, s.mat));
            }
            for k in 0..3 {
                if s.min[k] >= s.max[k] {
                    return Err(format!("solido '{}': min >= max sull'asse {k}", s.id));
                }
            }
        }
        for (n, e) in self.props.enemies.iter().enumerate() {
            if !ENEMY_KINDS.contains(&e.kind.as_str()) {
                return Err(format!("nemico {n}: tipo sconosciuto '{}'", e.kind));
            }
        }
        self.check_props()?;
        for w in &self.wedges {
            if !ids.insert(w.id.clone()) {
                return Err(format!("id duplicato: {}", w.id));
            }
            if !self.materials.contains_key(&w.mat) {
                return Err(format!("rampa '{}': materiale sconosciuto '{}'", w.id, w.mat));
            }
            if w.width <= 0.0 || (w.start[0] == w.end[0] && w.start[2] == w.end[2]) {
                return Err(format!("rampa '{}': geometria degenere", w.id));
            }
        }
        Ok(())
    }

    /// Id unici dentro ogni famiglia di oggetti e chiavi coerenti: ogni chiave richiesta da un cancello o
    /// da un ponte deve poter essere concessa da qualcosa (forziere, leva o nemico), altrimenti il livello
    /// non e' completabile.
    fn check_props(&self) -> Result<(), String> {
        fn unique<'a>(what: &str, ids: impl Iterator<Item = &'a String>) -> Result<(), String> {
            let mut seen = BTreeSet::new();
            for id in ids {
                if !seen.insert(id.as_str()) {
                    return Err(format!("{what}: id duplicato '{id}'"));
                }
            }
            Ok(())
        }
        let p = &self.props;
        if p.shrines.is_empty() {
            return Err("serve almeno un santuario (il primo e' quello di partenza)".into());
        }
        unique("santuari", p.shrines.iter().map(|x| &x.id))?;
        unique("forzieri", p.chests.iter().map(|x| &x.id))?;
        unique("cancelli", p.gates.iter().map(|x| &x.id))?;
        unique("leve", p.levers.iter().map(|x| &x.id))?;
        unique("ponti", p.bridges.iter().map(|x| &x.id))?;
        unique("pagine", p.notes.iter().map(|x| &x.id))?;
        let mut granted: BTreeSet<&str> = BTreeSet::new();
        granted.extend(p.chests.iter().filter_map(|c| c.grants.as_deref()));
        granted.extend(p.levers.iter().map(|l| l.grants.as_str()));
        granted.extend(p.enemies.iter().filter_map(|e| e.grants.as_deref()));
        if let Some(gl) = &p.glyphs {
            if gl.plates.len() < 2 {
                return Err("enigma dei simboli: servono almeno due placche".into());
            }
            unique("placche", gl.plates.iter().map(|x| &x.id))?;
            for pl in &gl.plates {
                if !GLYPH_KINDS.contains(&pl.kind.as_str()) {
                    return Err(format!("placca '{}': simbolo sconosciuto '{}'", pl.id, pl.kind));
                }
            }
            granted.insert(gl.grants.as_str());
        }
        unique("anelli", p.hooks.iter().map(|x| &x.id))?;
        for b in p.all_beams() {
            if b.mirrors.is_empty() {
                return Err("enigma del raggio: serve almeno uno specchio".into());
            }
            granted.insert(b.grants.as_str());
        }
        unique("specchi", p.all_beams().flat_map(|b| b.mirrors.iter().map(|x| &x.id)))?;
        for b in &p.bells {
            if b.bells.len() < 2 {
                return Err("enigma delle campane: ne servono almeno due".into());
            }
            granted.insert(b.grants.as_str());
        }
        unique("oggetti", p.items.iter().map(|x| &x.id))?;
        unique("campane", p.bells.iter().flat_map(|b| b.bells.iter().map(|x| &x.id)))?;
        unique("disegni", p.all_strokes().map(|x| &x.id))?;
        unique("passaggi", p.portals.iter().map(|x| &x.id))?;
        granted.extend(p.all_strokes().map(|x| x.grants.as_str()));
        granted.extend(p.enemies.iter().filter_map(|e| e.group.as_deref()));
        for k in &p.combos {
            if let Some(n) = k.needs.iter().find(|n| !granted.contains(n.as_str())) {
                return Err(format!("chiave composta '{}': '{}' non viene concessa da nessuno", k.grants, n));
            }
        }
        granted.extend(p.combos.iter().map(|k| k.grants.as_str()));
        for c in &p.chests {
            if let Some(r) = c.requires.as_ref().filter(|r| !granted.contains(r.as_str())) {
                return Err(format!("forziere '{}': la chiave '{}' non viene concessa da nessuno", c.id, r));
            }
        }
        for h in &p.hooks {
            if !granted.contains(h.requires.as_str()) {
                return Err(format!("anello '{}': la chiave '{}' non viene concessa da nessuno", h.id, h.requires));
            }
        }
        for t in &p.portals {
            if !granted.contains(t.requires.as_str()) {
                return Err(format!("passaggio '{}': la chiave '{}' non viene concessa da nessuno", t.id, t.requires));
            }
        }
        for g in &p.gates {
            if !granted.contains(g.opened_by.as_str()) {
                return Err(format!("cancello '{}': la chiave '{}' non viene concessa da nessuno", g.id, g.opened_by));
            }
        }
        for b in &p.bridges {
            if !granted.contains(b.requires.as_str()) {
                return Err(format!("ponte '{}': la chiave '{}' non viene concessa da nessuno", b.id, b.requires));
            }
        }
        Ok(())
    }
}

// ---------------------------------------------------------------------------
// Griglia di altezze
// ---------------------------------------------------------------------------

pub struct Grid {
    pub x0: f32,
    pub z0: f32,
    pub w: usize,
    pub h: usize,
    /// Quota della superficie calpestabile per cella; NaN = vuoto (niente su cui stare).
    pub top: Vec<f32>,
    /// Voli col rampino disponibili con queste chiavi: (x, z, raggio, quota, cella di arrivo).
    pub hooks: Vec<(f32, f32, f32, f32, usize)>,
}

impl Grid {
    #[inline]
    pub fn idx(&self, ix: usize, iz: usize) -> usize {
        iz * self.w + ix
    }

    pub fn cell_of(&self, x: f32, z: f32) -> Option<(usize, usize)> {
        let fx = (x - self.x0) / CELL;
        let fz = (z - self.z0) / CELL;
        if fx < 0.0 || fz < 0.0 {
            return None;
        }
        let (ix, iz) = (fx as usize, fz as usize);
        (ix < self.w && iz < self.h).then_some((ix, iz))
    }

    pub fn center(&self, ix: usize, iz: usize) -> (f32, f32) {
        (self.x0 + (ix as f32 + 0.5) * CELL, self.z0 + (iz as f32 + 0.5) * CELL)
    }

    pub fn top_at(&self, x: f32, z: f32) -> Option<f32> {
        let (ix, iz) = self.cell_of(x, z)?;
        let t = self.top[self.idx(ix, iz)];
        (!t.is_nan()).then_some(t)
    }

    /// Dalla cella `i` si puo' agganciare l'anello `h`?
    fn in_hook_range(&self, i: usize, h: &(f32, f32, f32, f32, usize)) -> bool {
        let (x, z) = self.center(i % self.w, i / self.w);
        let d = ((x - h.0).powi(2) + (z - h.1).powi(2)).sqrt();
        d <= h.2 && (self.top[i] - h.3).abs() <= INTERACT_DY && self.hook_line_clear(x, z, h)
    }

    /// La fune corre a [`HOOK_LINE`] metri da terra: muri, cancelli e pilastri piu' alti la fermano (come il raggio nel gioco).
    fn hook_line_clear(&self, x: f32, z: f32, h: &(f32, f32, f32, f32, usize)) -> bool {
        let (dx, dz) = (h.0 - x, h.1 - z);
        let steps = ((dx * dx + dz * dz).sqrt() / (CELL * 0.4)).ceil() as usize;
        (0..=steps).all(|k| {
            let t = k as f32 / steps.max(1) as f32;
            self.top_at(x + dx * t, z + dz * t).is_none_or(|y| y < h.3 + HOOK_LINE)
        })
    }

    #[inline]
    fn walkable(&self, i: usize) -> bool {
        !self.top[i].is_nan()
    }

    /// Si puo' passare da `a` a `b`? (adiacenti) Salita limitata, discesa libera, mai nel vuoto.
    #[inline]
    fn can_step(&self, a: usize, b: usize) -> bool {
        self.walkable(a) && self.walkable(b) && self.top[b] - self.top[a] <= MAX_STEP + 1e-4
    }
}

fn wedge_height(w: &Wedge, x: f32, z: f32) -> Option<f32> {
    let hx = w.end[0] - w.start[0];
    let hz = w.end[2] - w.start[2];
    let len = (hx * hx + hz * hz).sqrt();
    let (dx, dz) = (hx / len, hz / len);
    let (px, pz) = (x - w.start[0], z - w.start[2]);
    let t = (px * dx + pz * dz) / len;
    let lateral = (px * -dz + pz * dx).abs();
    if (0.0..=1.0).contains(&t) && lateral <= w.width * 0.5 {
        Some(w.start[1] + t * (w.end[1] - w.start[1]))
    } else {
        None
    }
}

fn raise(slot: &mut f32, y: f32) {
    // f32::max ignora NaN: la prima superficie trovata sostituisce il "vuoto".
    *slot = slot.max(y);
}

/// Costruisce la griglia per un dato insieme di chiavi (`lantern`, `lever`, ...).
pub fn build_grid(level: &Level, keys: &BTreeSet<String>) -> Grid {
    let (mut minx, mut maxx, mut minz, mut maxz) = (f32::MAX, f32::MIN, f32::MAX, f32::MIN);
    for s in &level.solids {
        minx = minx.min(s.min[0]);
        maxx = maxx.max(s.max[0]);
        minz = minz.min(s.min[2]);
        maxz = maxz.max(s.max[2]);
    }
    let x0 = (minx / CELL).floor() * CELL;
    let z0 = (minz / CELL).floor() * CELL;
    let w = ((maxx - x0) / CELL).ceil() as usize + 1;
    let h = ((maxz - z0) / CELL).ceil() as usize + 1;
    let mut grid = Grid { x0, z0, w, h, top: vec![f32::NAN; w * h], hooks: Vec::new() };

    let bridges: Vec<&Bridge> = level.props.bridges.iter().filter(|b| keys.contains(&b.requires)).collect();
    let closed_gates: Vec<&Gate> = level.props.gates.iter().filter(|g| !keys.contains(&g.opened_by)).collect();

    // Ogni scatola riempie solo le celle che copre (con centinaia di solidi e' decine di volte piu' veloce che provarli tutti).
    let mut fill = |min: V3, max: V3, height: &dyn Fn(f32, f32) -> Option<f32>| {
        let cell = |v: f32, o: f32, n: usize| (((v - o) / CELL).floor().max(0.0) as usize).min(n.saturating_sub(1));
        let (ax, bx) = (cell(min[0], x0, w), cell(max[0], x0, w));
        for iz in cell(min[2], z0, h)..=cell(max[2], z0, h) {
            for ix in ax..=bx {
                let (x, z) = grid.center(ix, iz);
                if x >= min[0] && x <= max[0] && z >= min[2] && z <= max[2] {
                    if let Some(y) = height(x, z) {
                        let i = grid.idx(ix, iz);
                        raise(&mut grid.top[i], y);
                    }
                }
            }
        }
    };
    for s in level.solids.iter().filter(|s| s.collide) {
        fill(s.min, s.max, &|_, _| Some(s.max[1]));
    }
    for wd in &level.wedges {
        let r = wd.width;
        let lo = [wd.start[0].min(wd.end[0]) - r, 0.0, wd.start[2].min(wd.end[2]) - r];
        let hi = [wd.start[0].max(wd.end[0]) + r, 0.0, wd.start[2].max(wd.end[2]) + r];
        fill(lo, hi, &|x, z| wedge_height(wd, x, z));
    }
    for b in &bridges {
        fill(b.min, b.max, &|_, _| Some(b.max[1]));
    }
    for g in &closed_gates {
        fill(g.min, g.max, &|_, _| Some(g.max[1]));
    }
    for k in level.props.hooks.iter().filter(|k| keys.contains(&k.requires)) {
        if let Some((ix, iz)) = grid.cell_of(k.land[0], k.land[2]) {
            let land = grid.idx(ix, iz);
            if grid.walkable(land) {
                grid.hooks.push((k.pos[0], k.pos[2], k.range, k.pos[1], land));
            }
        }
    }
    // Un passaggio e' un volo cortissimo: ci si mette sopra e si arriva dall'altra parte.
    for t in level.props.portals.iter().filter(|t| keys.contains(&t.requires)) {
        for (from, to) in [(t.a, t.b_out), (t.b, t.a_out)] {
            if let Some(land) = grid.cell_of(to[0], to[2]).map(|(ix, iz)| grid.idx(ix, iz)).filter(|&i| grid.walkable(i)) {
                grid.hooks.push((from[0], from[2], t.radius, from[1], land));
            }
        }
    }
    grid
}

/// Celle raggiungibili partendo dal punto `(x, z)`. Vuoto se il punto non e' su una superficie.
pub fn reach_from(grid: &Grid, x: f32, z: f32) -> Vec<bool> {
    let mut seen = vec![false; grid.w * grid.h];
    let Some((sx, sz)) = grid.cell_of(x, z) else { return seen };
    let start = grid.idx(sx, sz);
    if !grid.walkable(start) {
        return seen;
    }
    seen[start] = true;
    let mut queue = VecDeque::from([(sx, sz)]);
    while let Some((cx, cz)) = queue.pop_front() {
        let a = grid.idx(cx, cz);
        for h in &grid.hooks {
            if !seen[h.4] && grid.in_hook_range(a, h) {
                seen[h.4] = true;
                queue.push_back((h.4 % grid.w, h.4 / grid.w));
            }
        }
        for dz in -1i32..=1 {
            for dx in -1i32..=1 {
                if dx == 0 && dz == 0 {
                    continue;
                }
                let (nx, nz) = (cx as i32 + dx, cz as i32 + dz);
                if nx < 0 || nz < 0 || nx as usize >= grid.w || nz as usize >= grid.h {
                    continue;
                }
                let (nx, nz) = (nx as usize, nz as usize);
                let b = grid.idx(nx, nz);
                if seen[b] || !grid.can_step(a, b) {
                    continue;
                }
                // Niente scorciatoie "tagliando gli angoli" attraverso due ostacoli in diagonale.
                if dx != 0 && dz != 0 {
                    let n1 = grid.idx((cx as i32 + dx) as usize, cz);
                    let n2 = grid.idx(cx, (cz as i32 + dz) as usize);
                    if !grid.can_step(a, n1) || !grid.can_step(a, n2) {
                        continue;
                    }
                }
                seen[b] = true;
                queue.push_back((nx, nz));
            }
        }
    }
    seen
}

/// Un oggetto interattivo e' "raggiunto" se una cella raggiunta sta entro `radius` (in orizzontale)
/// e a quota compatibile: la stessa regola con cui il gioco sceglie l'interattivo piu' vicino.
pub fn item_reached(grid: &Grid, reach: &[bool], pos: V3, radius: f32) -> bool {
    let span = (radius / CELL).ceil() as i32 + 1;
    let Some((cx, cz)) = grid.cell_of(pos[0], pos[2]) else { return false };
    for dz in -span..=span {
        for dx in -span..=span {
            let (ix, iz) = (cx as i32 + dx, cz as i32 + dz);
            if ix < 0 || iz < 0 || ix as usize >= grid.w || iz as usize >= grid.h {
                continue;
            }
            let (ix, iz) = (ix as usize, iz as usize);
            let i = grid.idx(ix, iz);
            if !reach[i] {
                continue;
            }
            let (x, z) = grid.center(ix, iz);
            let d = ((x - pos[0]).powi(2) + (z - pos[2]).powi(2)).sqrt();
            if d <= radius && (grid.top[i] - pos[1]).abs() <= INTERACT_DY {
                return true;
            }
        }
    }
    false
}

// ---------------------------------------------------------------------------
// Analisi della progressione
// ---------------------------------------------------------------------------

#[derive(Debug, Clone)]
pub struct Stage {
    /// Chiavi possedute all'inizio di questa fase.
    pub keys: BTreeSet<String>,
    /// Oggetti raggiungibili in questa fase (`shrine:<id>`, `stone`, `gate_hint:<id>`, `chest:<id>`, `lever:<id>`, `note:<id>`, `enemy:<n>`).
    pub items: BTreeSet<String>,
    pub reachable_cells: usize,
}

#[derive(Debug, Clone)]
pub struct Analysis {
    pub stages: Vec<Stage>,
}

impl Analysis {
    pub fn final_stage(&self) -> &Stage {
        self.stages.last().expect("almeno una fase")
    }

    /// In quale fase (indice) l'oggetto diventa raggiungibile per la prima volta?
    pub fn first_stage_with(&self, item: &str) -> Option<usize> {
        self.stages.iter().position(|s| s.items.contains(item))
    }
}

fn items_in(level: &Level, grid: &Grid, reach: &[bool]) -> BTreeSet<String> {
    let p = &level.props;
    let mut items = BTreeSet::new();
    for sh in &p.shrines {
        if item_reached(grid, reach, sh.pos, sh.radius) {
            items.insert(format!("shrine:{}", sh.id));
        }
    }
    if item_reached(grid, reach, p.stone.pos, p.stone.radius) {
        items.insert("stone".to_string());
    }
    for g in &p.gates {
        if let Some(h) = g.hint {
            if item_reached(grid, reach, h, g.hint_radius) {
                items.insert(format!("gate_hint:{}", g.id));
            }
        }
    }
    for c in &p.chests {
        if item_reached(grid, reach, c.pos, c.radius) {
            items.insert(format!("chest:{}", c.id));
        }
    }
    for lv in &p.levers {
        if item_reached(grid, reach, lv.pos, lv.radius) {
            items.insert(format!("lever:{}", lv.id));
        }
    }
    for n in &p.notes {
        if item_reached(grid, reach, n.pos, n.radius) {
            items.insert(format!("note:{}", n.id));
        }
    }
    if let Some(gl) = &p.glyphs {
        for pl in &gl.plates {
            if item_reached(grid, reach, pl.pos, pl.radius) {
                items.insert(format!("plate:{}", pl.id));
            }
        }
    }
    for m in p.all_beams().flat_map(|b| b.mirrors.iter()) {
        if item_reached(grid, reach, m.pos, m.radius) {
            items.insert(format!("mirror:{}", m.id));
        }
    }
    for st in p.all_strokes() {
        if item_reached(grid, reach, st.pos, st.radius) {
            items.insert(format!("stroke:{}", st.id));
        }
    }
    for it in &p.items {
        if item_reached(grid, reach, it.pos, it.radius) {
            items.insert(format!("item:{}", it.id));
        }
    }
    for b in p.bells.iter().flat_map(|b| b.bells.iter()) {
        if item_reached(grid, reach, b.pos, b.radius) {
            items.insert(format!("bell:{}", b.id));
        }
    }
    for (n, e) in p.enemies.iter().enumerate() {
        if let Some((ix, iz)) = grid.cell_of(e.pos[0], e.pos[2]) {
            if reach[grid.idx(ix, iz)] {
                items.insert(format!("enemy:{n}"));
            }
        }
    }
    items
}

/// Simula la progressione del giocatore: parte senza chiavi e prende tutto cio' che raggiunge.
pub fn analyze(level: &Level) -> Analysis {
    let mut keys: BTreeSet<String> = BTreeSet::new();
    let mut stages = Vec::new();
    loop {
        let grid = build_grid(level, &keys);
        let ps = level.props.player_start;
        let reach = reach_from(&grid, ps[0], ps[2]);
        let items = items_in(level, &grid, &reach);
        let cells = reach.iter().filter(|r| **r).count();
        let mut gained = BTreeSet::new();
        for c in &level.props.chests {
            let sealed = c.requires.as_ref().is_some_and(|r| !keys.contains(r));
            if let (Some(k), true, false) = (&c.grants, items.contains(&format!("chest:{}", c.id)), sealed) {
                gained.insert(k.clone());
            }
        }
        for lv in &level.props.levers {
            if items.contains(&format!("lever:{}", lv.id)) {
                gained.insert(lv.grants.clone());
            }
        }
        if let Some(gl) = &level.props.glyphs {
            if gl.plates.iter().all(|pl| items.contains(&format!("plate:{}", pl.id))) {
                gained.insert(gl.grants.clone());
            }
        }
        for b in level.props.all_beams() {
            if b.mirrors.iter().all(|m| items.contains(&format!("mirror:{}", m.id))) {
                gained.insert(b.grants.clone());
            }
        }
        for b in &level.props.bells {
            if b.bells.iter().all(|x| items.contains(&format!("bell:{}", x.id))) {
                gained.insert(b.grants.clone());
            }
        }
        for st in level.props.all_strokes().filter(|st| items.contains(&format!("stroke:{}", st.id))) {
            gained.insert(st.grants.clone());
        }
        for g in level.props.enemies.iter().filter_map(|e| e.group.as_ref()) {
            if level.props.enemies.iter().enumerate().all(|(n, e)| e.group.as_ref() != Some(g) || items.contains(&format!("enemy:{n}"))) {
                gained.insert(g.clone());
            }
        }
        for k in &level.props.combos {
            if k.needs.iter().all(|n| keys.contains(n) || gained.contains(n)) {
                gained.insert(k.grants.clone());
            }
        }
        // Si assume che il giocatore sappia sconfiggere chi raggiunge (la difficolta' e' un altro discorso).
        for (n, e) in level.props.enemies.iter().enumerate() {
            if let (Some(k), true) = (&e.grants, items.contains(&format!("enemy:{n}"))) {
                gained.insert(k.clone());
            }
        }
        stages.push(Stage { keys: keys.clone(), items, reachable_cells: cells });
        let before = keys.len();
        keys.extend(gained);
        if keys.len() == before {
            break;
        }
    }
    Analysis { stages }
}

/// Celle da cui si e' "intrappolati": raggiungibili dalla partenza con queste chiavi, ma da cui NON si puo'
/// arrivare a nessun santuario camminando (le cadute sono a senso unico). Un livello senza trappole: lista vuota.
/// Ritorna le posizioni (x, quota, z) del centro delle celle intrappolate.
pub fn trapped_cells(level: &Level, keys: &BTreeSet<String>) -> Vec<V3> {
    let grid = build_grid(level, keys);
    let ps = level.props.player_start;
    let fwd = reach_from(&grid, ps[0], ps[2]);
    let n = grid.w * grid.h;
    // Celle "al santuario": entro il raggio di un santuario e a quota compatibile.
    let mut safe = vec![false; n];
    let mut queue: VecDeque<usize> = VecDeque::new();
    for iz in 0..grid.h {
        for ix in 0..grid.w {
            let i = grid.idx(ix, iz);
            if !grid.walkable(i) {
                continue;
            }
            let (cx, cz) = grid.center(ix, iz);
            for sh in &level.props.shrines {
                let d = ((cx - sh.pos[0]).powi(2) + (cz - sh.pos[2]).powi(2)).sqrt();
                if d <= sh.radius && (grid.top[i] - sh.pos[1]).abs() <= INTERACT_DY {
                    safe[i] = true;
                    queue.push_back(i);
                    break;
                }
            }
        }
    }
    // Ricerca all'indietro: da `b` si puo' tornare indietro verso ogni `a` con can_step(a, b).
    let mut hook_done = vec![false; grid.hooks.len()];
    while let Some(b) = queue.pop_front() {
        // Se l'arrivo di un anello e' al sicuro, lo e' anche ogni cella da cui lo si aggancia.
        for (n, h) in grid.hooks.iter().enumerate() {
            if h.4 == b && !hook_done[n] {
                hook_done[n] = true;
                for i in 0..safe.len() {
                    if !safe[i] && grid.walkable(i) && grid.in_hook_range(i, h) {
                        safe[i] = true;
                        queue.push_back(i);
                    }
                }
            }
        }
        let (bx, bz) = ((b % grid.w) as i32, (b / grid.w) as i32);
        for dz in -1i32..=1 {
            for dx in -1i32..=1 {
                if dx == 0 && dz == 0 {
                    continue;
                }
                let (ax, az) = (bx + dx, bz + dz);
                if ax < 0 || az < 0 || ax as usize >= grid.w || az as usize >= grid.h {
                    continue;
                }
                let a = grid.idx(ax as usize, az as usize);
                if safe[a] || !grid.can_step(a, b) {
                    continue;
                }
                if dx != 0 && dz != 0 {
                    // Stessa regola degli angoli di `reach_from` (visto da `a` verso `b`).
                    let n1 = grid.idx(bx as usize, az as usize);
                    let n2 = grid.idx(ax as usize, bz as usize);
                    if !grid.can_step(a, n1) || !grid.can_step(a, n2) {
                        continue;
                    }
                }
                safe[a] = true;
                queue.push_back(a);
            }
        }
    }
    let mut out = Vec::new();
    for iz in 0..grid.h {
        for ix in 0..grid.w {
            let i = grid.idx(ix, iz);
            if fwd[i] && !safe[i] {
                let (cx, cz) = grid.center(ix, iz);
                out.push([cx, grid.top[i], cz]);
            }
        }
    }
    out
}

/// Dal punto `from` si puo' arrivare vicino a `to` (raggio `radius`) con queste chiavi?
pub fn can_reach(level: &Level, keys: &[&str], from: V3, to: V3, radius: f32) -> bool {
    let keys: BTreeSet<String> = keys.iter().map(|k| k.to_string()).collect();
    let grid = build_grid(level, &keys);
    let reach = reach_from(&grid, from[0], from[2]);
    item_reached(&grid, &reach, to, radius)
}

#[cfg(test)]
mod tests {
    use super::*;

    const SLICE: &str = include_str!("../../../levels/slice.json");

    fn slice() -> Level {
        Level::from_json(SLICE).expect("slice.json valido")
    }

    #[test]
    fn slice_json_parses_and_is_well_formed() {
        let l = slice();
        assert_eq!(l.name, "slice");
        assert!(l.solids.len() > 15 && l.wedges.len() >= 7);
        let chests: Vec<&str> = l.props.chests.iter().map(|c| c.id.as_str()).collect();
        assert_eq!(chests, ["lantern", "heart", "cog", "sigil", "well", "flask", "edge", "ember", "bloom", "seedpod", "lens", "star", "bombs", "hook", "vein", "cache", "core", "city_vault", "city_paper", "city_seal_water", "city_vial", "city_seal_light", "city_spring", "city_duo", "city_seal_bells", "city_powder", "city_seal_works", "city_atlas", "city_inkwell", "city_folio", "city_quill",
            "isle_port", "isle_wood", "isle_acorn", "isle_wind", "isle_feather", "isle_salt", "isle_pearl", "isle_duo_salt", "isle_wreck", "isle_rum", "isle_duo_wreck", "isle_page"]);
        assert_eq!(l.props.enemies.len(), 114);
        let kinds: Vec<&str> = l.props.enemies.iter().map(|e| e.kind.as_str()).collect();
        // I primi 5 non cambiano mai posizione nell'array: i test li indirizzano per indice.
        assert_eq!(kinds.iter().filter(|k| **k == "double").count(), 1);
        assert_eq!(
            kinds[..40],
            ["guardian", "guardian", "guardian", "sentinel", "brute", "sentinel", "sentinel", "guardian", "guardian", "warden", "sentinel", "sentinel", "guardian", "brute", "guardian", "guardian", "sentinel", "skitter", "brute", "skitter", "skitter", "skitter", "skitter", "skitter", "sentinel", "brute", "guardian", "sentinel", "sentinel", "guardian", "guardian", "brute", "skitter", "skitter", "skitter", "guardian", "skitter", "brute", "guardian", "skitter"]
        );
        assert_eq!(l.props.shrines.len(), 22);
        assert_eq!(l.props.notes.len(), 46);
        assert_eq!(l.props.enemies[9].grants.as_deref(), Some("warden"), "il boss concede la chiave");
    }

    #[test]
    fn unknown_enemy_kind_is_rejected() {
        let mut l = slice();
        l.props.enemies[0].kind = "drago".into();
        assert!(l.check_structure().unwrap_err().contains("tipo sconosciuto"));
    }

    #[test]
    fn malformed_levels_are_rejected() {
        assert!(Level::from_json("{").is_err());
        let mut l = slice();
        l.solids[1].id = l.solids[0].id.clone();
        assert!(l.check_structure().unwrap_err().contains("duplicato"));
        let mut l = slice();
        l.solids[0].mat = "inesistente".into();
        assert!(l.check_structure().unwrap_err().contains("materiale"));
        let mut l = slice();
        l.solids[0].max[1] = l.solids[0].min[1];
        assert!(l.check_structure().unwrap_err().contains("min >= max"));
    }

    #[test]
    fn heights_match_the_game_geometry() {
        // Gli stessi valori che tests/game_test.gd verifica con i raycast della fisica.
        let l = slice();
        let g = build_grid(&l, &BTreeSet::new());
        let near = |x: f32, z: f32, y: f32| {
            let t = g.top_at(x, z).unwrap_or(f32::NAN);
            assert!((t - y).abs() < 0.13, "({x},{z}): atteso {y}, trovato {t}");
        };
        near(5.0, 4.0, 0.0);
        near(0.0, -5.0, 0.5);
        near(0.0, -6.0, 1.0);
        near(0.0, -10.0, 2.0);
        near(0.0, -17.0, 2.0);
        near(7.5, -17.0, 1.0);
        near(8.0, -12.0, 0.0);
        assert!(g.top_at(0.0, -13.5).is_none(), "il vuoto non ha superficie senza lanterna");
        let with = build_grid(&l, &["lantern".to_string()].into());
        assert!((with.top_at(0.0, -13.5).unwrap() - 2.0).abs() < 1e-4, "con la lanterna c'e' il ponte");
    }

    #[test]
    fn progression_has_six_stages_up_to_the_core_and_seven_in_the_city() {
        let a = analyze(&slice());
        let set = |ks: &[&str]| ks.iter().map(|k| k.to_string()).collect::<BTreeSet<String>>();
        assert_eq!(a.stages.len(), 20, "niente, lanterna, +leva+ingranaggio, +custode/sigillo/ponte, +brace/segni, +nucleo, poi la citta'");
        assert!(a.stages[0].keys.is_empty());
        assert_eq!(a.stages[1].keys, set(&["lantern"]));
        assert_eq!(a.stages[2].keys, set(&["lantern", "lever", "cog"]));   // il sigillo sta nella sala: arriva con il custode
        assert_eq!(a.stages[3].keys, set(&["lantern", "lever", "cog", "sigil", "warden", "forge", "bombs"]));
        assert_eq!(a.stages[4].keys, set(&["lantern", "lever", "cog", "sigil", "warden", "forge", "bombs", "ember", "glyphs", "hook"]));   // brace e tre segni arrivano nella fase 3
        assert_eq!(a.stages[5].keys, set(&["lantern", "lever", "cog", "sigil", "warden", "forge", "bombs", "ember", "glyphs", "hook", "lens", "core", "beam"]));
    }

    #[test]
    fn items_unlock_in_the_intended_order() {
        let a = analyze(&slice());
        for always in ["shrine:shrine", "stone", "gate_hint:shortcut", "chest:lantern", "enemy:0", "enemy:1", "enemy:2", "enemy:3"] {
            assert_eq!(a.first_stage_with(always), Some(0), "{always} deve essere raggiungibile subito");
        }
        assert_eq!(a.first_stage_with("chest:heart"), Some(1), "il cuore richiede la lanterna");
        assert_eq!(a.first_stage_with("lever:shortcut"), Some(1), "la leva richiede la lanterna");
        assert_eq!(a.first_stage_with("enemy:4"), Some(1), "il bruto sta sulla terrazza: richiede la lanterna");
        // Seconda area: l'ingranaggio sta in fondo al corridoio (serve la lanterna per arrivarci), la porta
        // dell'archivio si apre con lui e solo allora si entra nella sala.
        assert_eq!(a.first_stage_with("chest:cog"), Some(1), "l'ingranaggio sta nel corridoio: richiede la lanterna");
        assert_eq!(a.first_stage_with("gate_hint:archive"), Some(1));
        for hall in ["shrine:hall", "note:hall", "enemy:5", "enemy:6", "enemy:7", "enemy:8", "enemy:9", "gate_hint:sanctum"] {
            assert_eq!(a.first_stage_with(hall), Some(2), "{hall}: la sala si apre solo con l'ingranaggio");
        }
        // La Cisterna (opzionale): il sigillo e' in fondo alla sala dell'archivio, il cancello nel cortile si apre con lui.
        assert_eq!(a.first_stage_with("chest:sigil"), Some(2), "il sigillo sta nella sala");
        assert_eq!(a.first_stage_with("gate_hint:cistern"), Some(0), "il cancello si vede dall'inizio");
        for cist in ["shrine:cistern", "chest:well", "chest:flask", "note:cistern", "note:dais", "enemy:10", "enemy:11", "enemy:12", "enemy:13"] {
            assert_eq!(a.first_stage_with(cist), Some(3), "{cist}: la cisterna si apre solo con il sigillo");
        }
        assert_eq!(a.first_stage_with("chest:core"), Some(4), "il nucleo e' dietro il custode E il sigillo di brace");
        assert_eq!(a.first_stage_with("note:sanctum"), Some(4), "la pagina del sacrario e' dietro le due porte");
        // La Fonderia: si entra dalla sala (fase 2), la leva sta nella prima stanza, il ponte appare con la leva.
        for f in ["shrine:forge", "lever:forge", "note:forge1", "enemy:14", "enemy:15", "enemy:16", "gate_hint:seal"] {
            assert_eq!(a.first_stage_with(f), Some(2), "{f}: si raggiunge appena entrati nella sala");
        }
        for f in ["chest:ember", "note:forge2", "enemy:17", "enemy:18"] {
            assert_eq!(a.first_stage_with(f), Some(3), "{f}: oltre il fossato, serve il ponte della leva");
        }
        // Nessun oggetto e' irraggiungibile alla fine: tutto cio' che il livello contiene si puo' raggiungere.
        let l = slice();
        let fin = &a.final_stage().items;
        for c in &l.props.chests {
            assert!(fin.contains(&format!("chest:{}", c.id)), "forziere {} irraggiungibile", c.id);
        }
        for sh in &l.props.shrines {
            assert!(fin.contains(&format!("shrine:{}", sh.id)), "santuario {} irraggiungibile", sh.id);
        }
        for lv in &l.props.levers {
            assert!(fin.contains(&format!("lever:{}", lv.id)), "leva {} irraggiungibile", lv.id);
        }
        for n in &l.props.notes {
            assert!(fin.contains(&format!("note:{}", n.id)), "pagina {} irraggiungibile", n.id);
        }
        for it in &l.props.items {
            assert!(fin.contains(&format!("item:{}", it.id)), "oggetto {} irraggiungibile", it.id);
        }
        for n in 0..l.props.enemies.len() {
            assert!(fin.contains(&format!("enemy:{n}")), "nemico {n} irraggiungibile");
        }
        assert!(fin.contains("stone"));
    }

    #[test]
    fn heart_chest_and_lever_are_unreachable_without_the_lantern() {
        let l = slice();
        let start = l.props.player_start;
        let heart = l.props.chests.iter().find(|c| c.id == "heart").unwrap();
        assert!(!can_reach(&l, &[], start, heart.pos, heart.radius));
        assert!(can_reach(&l, &["lantern"], start, heart.pos, heart.radius));
        assert!(!can_reach(&l, &[], start, l.props.levers[0].pos, l.props.levers[0].radius));
        // Ipotesi: leva gia' tirata, nessuna lanterna. Il cancello aperto e' una SECONDA entrata alla
        // terrazza (corridoio -> rampa 2), ma nella progressione reale la leva si raggiunge solo con la
        // lanterna (vedi items_unlock_in_the_intended_order), quindi non e' un'aggirabilita'.
        assert!(can_reach(&l, &["lever"], start, heart.pos, heart.radius));
    }

    #[test]
    fn corridor_is_sealed_from_the_courtyard_until_the_lever() {
        let l = slice();
        let start = l.props.player_start;
        let corridor = [8.0, 0.0, -14.0];
        assert!(!can_reach(&l, &[], start, corridor, 1.0));
        // Con la sola lanterna si arriva nel corridoio dall'alto (terrazza -> rampa 2), non dal cancello.
        assert!(can_reach(&l, &["lantern"], start, corridor, 1.0));
        // Il cancello chiuso blocca il passaggio verso il cortile dal lato del corridoio.
        assert!(!can_reach(&l, &[], corridor, start, 1.0), "dal corridoio non si torna al cortile a cancello chiuso");
    }

    #[test]
    fn the_gate_shortcut_loops_back_to_the_shrine_without_the_bridge() {
        let l = slice();
        let terrace_c = [0.0, 2.0, -17.5];
        let shrine = l.props.shrines[0].pos;
        let shrine_r = l.props.shrines[0].radius;
        // Ipotesi: leva tirata, ponte non attivo. Dalla terrazza si scende dalla rampa 2, si attraversa il
        // cancello aperto e si arriva al santuario: la scorciatoia funziona da sola.
        assert!(can_reach(&l, &["lever"], terrace_c, shrine, shrine_r));
        // Senza la leva e senza il ponte la terrazza e' un'isola rispetto al cortile (si scende solo nel corridoio).
        assert!(!can_reach(&l, &[], terrace_c, shrine, shrine_r));
        // Con il ponte (lanterna) si torna indietro anche senza leva.
        assert!(can_reach(&l, &["lantern"], terrace_c, shrine, shrine_r));
    }

    #[test]
    fn the_archive_door_needs_the_cog_and_the_hall_is_a_one_way_loop_until_the_lever() {
        let l = slice();
        let start = l.props.player_start;
        let hall = l.props.shrines.iter().find(|s| s.id == "hall").expect("santuario della sala");
        let reach = |keys: &[&str], from: V3, to: V3, r: f32| can_reach(&l, keys, from, to, r);
        // Senza l'ingranaggio la sala non si raggiunge, neanche con tutto il resto.
        assert!(!reach(&["lantern", "lever"], start, hall.pos, hall.radius));
        // Con l'ingranaggio si': dalla terrazza (lanterna) via corridoio...
        assert!(reach(&["lantern", "cog"], start, hall.pos, hall.radius));
        // ...e, con la leva, anche direttamente dal cortile attraverso la scorciatoia (senza ponte).
        assert!(reach(&["lever", "cog"], start, hall.pos, hall.radius), "la scorciatoia del cancello porta alla sala");
        // L'ingranaggio da solo non basta: dal cortile non si arriva al corridoio (cancello chiuso, niente ponte).
        assert!(!reach(&["cog"], start, hall.pos, hall.radius));
        // Dalla sala si torna al santuario di partenza solo se la scorciatoia e' aperta (o col ponte).
        let home = l.props.shrines[0].clone();
        assert!(!reach(&["cog"], hall.spawn, home.pos, home.radius), "la sala non riporta indietro senza leva ne' ponte");
        assert!(reach(&["cog", "lever"], hall.spawn, home.pos, home.radius), "con la leva la sala riporta al cortile");
        assert!(reach(&["cog", "lantern"], hall.spawn, home.pos, home.radius), "col ponte si risale e si torna");
    }

    #[test]
    fn the_sanctum_door_is_sealed_until_the_warden_falls() {
        let l = slice();
        let core = l.props.chests.iter().find(|c| c.id == "core").unwrap();
        let hall_spawn = l.props.shrines.iter().find(|s| s.id == "hall").unwrap().spawn;
        let all_but_warden = ["lantern", "lever", "cog", "ember"];
        assert!(!can_reach(&l, &all_but_warden, hall_spawn, core.pos, core.radius));
        assert!(can_reach(&l, &["lantern", "lever", "cog", "ember", "warden"], hall_spawn, core.pos, core.radius));
        // Il sigillo di brace chiude la rampa anche a chi ha battuto il Custode.
        assert!(!can_reach(&l, &["lantern", "lever", "cog", "warden"], hall_spawn, core.pos, core.radius));
        // Il custode si raggiunge dallo spawn del santuario senza passare da altre porte.
        let boss = l.props.enemies.iter().find(|e| e.kind == "warden").unwrap();
        assert!(can_reach(&l, &all_but_warden, hall_spawn, boss.pos, 1.0));
    }

    #[test]
    fn the_cistern_is_sealed_until_the_sigil_and_the_sigil_is_in_the_hall() {
        let l = slice();
        let start = l.props.player_start;
        let flask = l.props.chests.iter().find(|c| c.id == "flask").unwrap();
        let cist = l.props.shrines.iter().find(|s| s.id == "cistern").unwrap();
        let sigil = l.props.chests.iter().find(|c| c.id == "sigil").unwrap();
        let every = ["lantern", "lever", "cog", "warden", "core"];
        assert!(!can_reach(&l, &every, start, flask.pos, flask.radius), "senza il sigillo il cancello resta chiuso, anche con tutto il resto");
        assert!(can_reach(&l, &["sigil"], start, flask.pos, flask.radius), "il sigillo basta, dal cortile");
        assert!(can_reach(&l, &["sigil"], cist.spawn, start, 1.0), "dalla cisterna si torna al cortile");
        // Il sigillo non e' raggiungibile prima dell'archivio.
        assert!(!can_reach(&l, &["lantern", "lever"], start, sigil.pos, sigil.radius));
        assert!(can_reach(&l, &["lantern", "cog"], start, sigil.pos, sigil.radius));
    }

    #[test]
    fn the_greenhouse_is_sealed_until_the_ember_and_has_no_trap() {
        let l = slice();
        let a = analyze(&l);
        assert_eq!(a.first_stage_with("gate_hint:serra"), Some(0), "il cancello di brina si vede dall'inizio");
        for f in ["chest:bloom", "chest:seedpod", "note:serra1", "note:serra2", "enemy:22", "enemy:23", "enemy:24", "enemy:25", "enemy:26"] {
            assert_eq!(a.first_stage_with(f), Some(4), "{f}: la serra si apre solo con la brace");
        }
        let start = l.props.player_start;
        let bloom = l.props.chests.iter().find(|c| c.id == "bloom").unwrap();
        let base = ["lantern", "lever", "cog", "sigil", "warden", "forge", "glyphs", "core"];
        assert!(!can_reach(&l, &base, start, bloom.pos, bloom.radius), "senza la brace il cancello resta chiuso, anche con tutto il resto");
        assert!(can_reach(&l, &["ember"], start, bloom.pos, bloom.radius), "la brace basta, dal cortile");
        assert!(can_reach(&l, &["ember"], bloom.pos, start, 1.0), "dalla serra si torna al cortile");
        let mut no_ramp = slice();
        no_ramp.wedges.retain(|w| w.id != "ramp_6");
        assert!(!can_reach(&no_ramp, &["ember"], start, bloom.pos, 0.6), "senza rampa la pedana della serra e' un muro");
        let mut broken = slice();
        broken.props.gates.retain(|g| g.id != "serra");
        assert_eq!(analyze(&broken).first_stage_with("chest:bloom"), Some(0), "senza cancello la serra e' aperta dall'inizio");
    }

    #[test]
    fn the_observatory_needs_the_lens_from_the_greenhouse_and_the_sigil_for_the_cistern() {
        let l = slice();
        let a = analyze(&l);
        assert_eq!(a.first_stage_with("chest:lens"), Some(4), "la lente sta nella serra: serve la brace");
        assert_eq!(a.first_stage_with("gate_hint:obs"), Some(3), "il cancello sta nella cisterna: serve il sigillo per vederlo");
        for f in ["shrine:obs", "chest:star", "note:obs1", "note:obs2", "enemy:27", "enemy:30", "enemy:34"] {
            assert_eq!(a.first_stage_with(f), Some(5), "{f}: l'osservatorio si apre solo con la lente");
        }
        let start = l.props.player_start;
        let star = l.props.chests.iter().find(|c| c.id == "star").unwrap();
        let obs = l.props.shrines.iter().find(|s| s.id == "obs").unwrap();
        let base = ["lantern", "lever", "cog", "sigil", "warden", "forge", "glyphs", "ember", "core"];
        assert!(!can_reach(&l, &base, start, star.pos, star.radius), "senza la lente il cancello resta chiuso, anche con tutto il resto");
        assert!(!can_reach(&l, &["lens"], start, star.pos, star.radius), "senza il sigillo non si arriva neanche al cancello");
        assert!(can_reach(&l, &["sigil", "lens"], start, star.pos, star.radius), "sigillo e lente bastano, dal cortile");
        assert!(can_reach(&l, &["sigil", "lens"], obs.spawn, start, 1.0), "dall'osservatorio si torna al cortile");
        let mut no_ramp = slice();
        no_ramp.wedges.retain(|w| w.id != "ramp_7");
        assert!(!can_reach(&no_ramp, &["sigil", "lens"], start, star.pos, 0.6), "senza rampa la pedana dell'osservatorio e' un muro");
        let mut broken = slice();
        broken.props.gates.retain(|g| g.id != "obs");
        assert_eq!(analyze(&broken).first_stage_with("chest:star"), Some(3), "senza cancello l'osservatorio e' aperto con la cisterna");
    }

    #[test]
    fn the_glyph_vault_needs_all_three_plates_in_three_zones() {
        let l = slice();
        let a = analyze(&l);
        assert_eq!(a.first_stage_with("plate:ring"), Some(0), "l'anello sta nel cortile");
        assert_eq!(a.first_stage_with("plate:triangle"), Some(2), "il triangolo sta nella sala dell'archivio");
        assert_eq!(a.first_stage_with("plate:diamond"), Some(3), "il rombo sta nella cisterna");
        assert_eq!(a.first_stage_with("chest:edge"), Some(4), "la camera si apre solo quando l'enigma e' risolto");
        assert_eq!(a.first_stage_with("gate_hint:vault"), Some(0));
        let start = l.props.player_start;
        let edge = l.props.chests.iter().find(|c| c.id == "edge").unwrap();
        let every = ["lantern", "lever", "cog", "sigil", "warden", "core"];
        assert!(!can_reach(&l, &every, start, edge.pos, edge.radius), "senza la chiave dei segni la camera e' sigillata");
        assert!(can_reach(&l, &["glyphs"], start, edge.pos, edge.radius), "con la chiave si entra dal cortile");
    }

    #[test]
    fn validator_catches_a_missing_vault_gate_and_bad_glyphs() {
        let mut broken = slice();
        broken.props.gates.retain(|g| g.id != "vault");
        assert_eq!(analyze(&broken).first_stage_with("chest:edge"), Some(0));
        let mut l = slice();
        l.props.glyphs.as_mut().unwrap().plates[0].kind = "stella".into();
        assert!(l.check_structure().unwrap_err().contains("simbolo sconosciuto"));
        let mut l = slice();
        l.props.glyphs.as_mut().unwrap().plates.truncate(1);
        assert!(l.check_structure().unwrap_err().contains("almeno due placche"));
        let mut l = slice();
        l.props.glyphs.as_mut().unwrap().plates[1].id = "ring".into();
        assert!(l.check_structure().unwrap_err().contains("placche"));
        // Una placca irraggiungibile (in aria) impedisce di ottenere la chiave: il livello non e' completabile.
        let mut l = slice();
        l.props.glyphs.as_mut().unwrap().plates[2].pos = [-22.0, 0.0, 140.0];
        assert!(!analyze(&l).final_stage().keys.contains("glyphs"));
    }

    #[test]
    fn a_dais_needs_a_ramp_because_the_robot_cannot_climb_steps() {
        // Le pedane (40 cm) si salgono solo con una rampa: senza, le ricompense sopra sono irraggiungibili.
        let l = slice();
        let flask = l.props.chests.iter().find(|c| c.id == "flask").unwrap();
        let edge = l.props.chests.iter().find(|c| c.id == "edge").unwrap();
        let all = ["lantern", "lever", "cog", "sigil", "warden", "glyphs", "core"];
        let start = l.props.player_start;
        assert!(can_reach(&l, &all, start, flask.pos, 0.6));
        assert!(can_reach(&l, &all, start, edge.pos, 0.6));
        let mut no_ramp = slice();
        no_ramp.wedges.retain(|w| w.id != "ramp_4" && w.id != "ramp_5");
        assert!(!can_reach(&no_ramp, &all, start, flask.pos, 0.6), "senza rampa la pedana della cisterna e' un muro");
        assert!(!can_reach(&no_ramp, &all, start, edge.pos, 0.6), "e quella della camera dei segni");
    }

    #[test]
    fn nobody_can_get_trapped_in_a_pocket_with_any_set_of_keys() {
        // Per ogni insieme di chiavi della progressione, da ogni cella raggiungibile si arriva a un santuario a piedi.
        // (Senza questa proprieta' ci sarebbero posti dove un salto o una caduta ti lasciano senza uscita.)
        let l = slice();
        let a = analyze(&l);
        for (n, stage) in a.stages.iter().enumerate() {
            let t = trapped_cells(&l, &stage.keys);
            assert!(t.is_empty(), "fase {n}: {} celle senza uscita, ad es. {:?}", t.len(), &t[..t.len().min(4)]);
        }
        // Sanity: se nessun santuario fosse raggiungibile (raggio quasi nullo), tutto il livello risulterebbe "senza uscita".
        let mut broken = slice();
        for sh in &mut broken.props.shrines {
            sh.radius = 0.01;
        }
        assert!(!trapped_cells(&broken, &a.final_stage().keys).is_empty(), "la funzione sa dire di si");
    }

    #[test]
    fn the_galleries_need_bombs_then_the_hook_then_the_light() {
        let l = slice();
        let a = analyze(&l);
        assert_eq!(a.first_stage_with("chest:bombs"), Some(2), "le bombe stanno nella prima stanza della fonderia");
        for f in ["shrine:mine", "chest:hook", "note:mine1", "chest:cache"] {
            assert_eq!(a.first_stage_with(f), Some(3), "{f}: dietro un muro crepato, servono le bombe");
        }
        for f in ["mirror:m1", "mirror:m2", "mirror:m3", "mirror:m4"] {
            assert_eq!(a.first_stage_with(f), Some(4), "{f}: oltre la voragine, serve il rampino");
        }
        for f in ["chest:vein", "note:mine2"] {
            assert_eq!(a.first_stage_with(f), Some(5), "{f}: dietro la porta di luce");
        }
        let start = l.props.player_start;
        let vein = l.props.chests.iter().find(|c| c.id == "vein").unwrap();
        let m1 = &l.props.beam.as_ref().unwrap().mirrors[0];
        assert!(!can_reach(&l, &["lever", "hook"], start, m1.pos, m1.radius), "senza bombe non si entra");
        assert!(!can_reach(&l, &["lever", "bombs"], start, m1.pos, m1.radius), "senza rampino la voragine ferma");
        assert!(can_reach(&l, &["lever", "bombs", "hook"], start, m1.pos, m1.radius));
        assert!(!can_reach(&l, &["lever", "bombs", "hook"], start, vein.pos, vein.radius), "senza raggio la porta resta chiusa");
        assert!(can_reach(&l, &["lever", "bombs", "hook", "beam"], start, vein.pos, vein.radius));
        // Mutazione: togliendo l'anello del ritorno, l'altra sponda diventa una trappola e il validatore lo dice.
        let mut one_way = slice();
        one_way.props.hooks.retain(|h| h.id != "west");
        assert!(!trapped_cells(&one_way, &a.final_stage().keys).is_empty());
        let mut l = slice();
        l.props.hooks[0].requires = "liana".into();
        assert!(l.check_structure().unwrap_err().contains("anello"));
    }

    #[test]
    fn the_forge_needs_the_lever_before_the_bridge_appears() {
        let l = slice();
        let hall = l.props.shrines.iter().find(|s| s.id == "hall").unwrap();
        let ember = l.props.chests.iter().find(|c| c.id == "ember").unwrap();
        let lever = l.props.levers.iter().find(|v| v.id == "forge").unwrap();
        let base = ["lantern", "lever", "cog"];
        assert!(can_reach(&l, &base, hall.spawn, lever.pos, lever.radius), "la leva sta nella prima stanza");
        assert!(!can_reach(&l, &base, hall.spawn, ember.pos, ember.radius), "senza il ponte il fossato blocca");
        assert!(can_reach(&l, &["lantern", "lever", "cog", "forge"], hall.spawn, ember.pos, ember.radius), "col ponte si passa");
        let mut no_bridge = slice();
        no_bridge.props.bridges.retain(|b| b.id != "forge");
        assert!(!can_reach(&no_bridge, &["lantern", "lever", "cog", "forge"], hall.spawn, ember.pos, ember.radius), "senza il ponte la brace e' irraggiungibile");
        // Dal fondo della Fonderia si torna alla sala, non c'e' bisogno del ponte (e' un'andata e ritorno su un lato solo).
        let back = l.props.shrines.iter().find(|s| s.id == "forge").unwrap();
        assert!(can_reach(&l, &base, back.spawn, hall.pos, hall.radius), "dal santuario della fonderia si torna alla sala");
    }

    #[test]
    fn validator_catches_a_missing_cistern_gate() {
        let mut broken = slice();
        broken.props.gates.retain(|g| g.id != "cistern");
        let a = analyze(&broken);
        assert_eq!(a.first_stage_with("chest:flask"), Some(0), "senza il cancello la cisterna e' aperta fin dall'inizio");
        let ok = analyze(&slice());
        assert_eq!(ok.first_stage_with("chest:flask"), Some(3));
    }

    #[test]
    fn validator_catches_a_missing_archive_door() {
        // Mutazione: senza la porta dell'archivio la sala sarebbe raggiungibile gia' con la sola lanterna.
        let mut broken = slice();
        broken.props.gates.retain(|g| g.id != "archive");
        let a = analyze(&broken);
        assert_eq!(a.first_stage_with("enemy:9"), Some(1), "senza la porta il custode e' raggiungibile subito dopo la lanterna");
        assert_eq!(a.first_stage_with("shrine:hall"), Some(1));
        let ok = analyze(&slice());
        assert_eq!(ok.first_stage_with("enemy:9"), Some(2));
    }

    #[test]
    fn validator_catches_a_missing_sanctum_door() {
        let mut broken = slice();
        broken.props.gates.retain(|g| g.id != "sanctum");
        let a = analyze(&broken);
        assert_eq!(a.first_stage_with("chest:core"), Some(4), "senza la porta interna il nucleo richiede solo la brace");
        let core = broken.props.chests.iter().find(|c| c.id == "core").unwrap();
        let hall_spawn = broken.props.shrines.iter().find(|s| s.id == "hall").unwrap().spawn;
        assert!(can_reach(&broken, &["lantern", "lever", "cog", "ember"], hall_spawn, core.pos, core.radius), "senza porta interna basta la brace");
        let mut no_seal = slice();
        no_seal.props.gates.retain(|g| g.id != "seal");
        assert!(can_reach(&no_seal, &["lantern", "lever", "cog", "warden"], hall_spawn, core.pos, core.radius), "senza il sigillo basta il Custode");
    }

    #[test]
    fn keys_nobody_grants_are_rejected() {
        let mut l = slice();
        l.props.gates[0].opened_by = "chiave_inesistente".into();
        let e = l.check_structure().unwrap_err();
        assert!(e.contains("non viene concessa da nessuno"), "{e}");
        let mut l = slice();
        l.props.bridges[0].requires = "altra_chiave_inesistente".into();
        assert!(l.check_structure().unwrap_err().contains("ponte"));
        // Se la chiave del custode non la concede piu' nessuno, la porta interna resta chiusa per sempre.
        let mut l = slice();
        l.props.enemies[9].grants = None;
        assert!(l.check_structure().unwrap_err().contains("warden"));
    }

    #[test]
    fn duplicate_ids_are_rejected() {
        let mut l = slice();
        l.props.chests[1].id = l.props.chests[0].id.clone();
        assert!(l.check_structure().unwrap_err().contains("duplicato"));
        let mut l = slice();
        l.props.notes[1].id = l.props.notes[0].id.clone();
        assert!(l.check_structure().unwrap_err().contains("duplicato"));
        let mut l = slice();
        l.props.shrines.clear();
        assert!(l.check_structure().unwrap_err().contains("santuario"));
    }

    #[test]
    fn validator_catches_a_missing_fence() {
        // Test di mutazione: se si toglie la staccionata, dall'altopiano ci si lascia cadere nel corridoio
        // e si aggira tutto. Il validatore deve accorgersene.
        let original = slice();
        let start = original.props.player_start;
        let corridor = [8.0, 0.0, -14.0];
        assert!(!can_reach(&original, &[], start, corridor, 1.0), "originale: sigillato");
        let mut broken = slice();
        broken.solids.retain(|s| s.id != "fence");
        assert!(can_reach(&broken, &[], start, corridor, 1.0), "senza staccionata il corridoio e' aggirabile");
        let a = analyze(&broken);
        assert_eq!(a.first_stage_with("lever:shortcut"), Some(0), "senza staccionata la leva e' raggiungibile subito");
    }

    #[test]
    fn validator_catches_an_always_on_bridge() {
        // Mutazione: il ponte "richiede" la chiave "" e simuliamo di averla, cioe' un ponte sempre attivo.
        let mut broken = slice();
        broken.props.bridges[0].requires = String::new();
        let keys: BTreeSet<String> = [String::new()].into();
        let g = build_grid(&broken, &keys);
        assert!(g.top_at(0.0, -13.5).is_some());
        // Se il ponte fosse sempre attivo, il cuore sarebbe raggiungibile senza lanterna.
        let heart = broken.props.chests.iter().find(|c| c.id == "heart").unwrap().clone();
        assert!(can_reach(&broken, &[""], broken.props.player_start, heart.pos, heart.radius));
    }

    #[test]
    fn a_tall_wall_always_blocks() {
        let l = slice();
        let g = build_grid(&l, &BTreeSet::new());
        let r = reach_from(&g, 0.0, 7.5);
        // Le celle dei muri alti non sono raggiungibili: salirci richiederebbe 5 m di salita.
        let (ix, iz) = g.cell_of(-10.25, 0.0).unwrap();
        assert!(!r[g.idx(ix, iz)]);
        // Fuori dalla mappa non e' raggiungibile nulla.
        assert!(g.cell_of(-100.0, 0.0).is_none());
    }

    #[test]
    fn island_terraces_are_climbed_only_by_their_ramps() {
        let l = slice();
        let mut flat = slice();
        flat.wedges.retain(|w| !w.id.starts_with("city_vramp"));
        let keys = BTreeSet::new();
        let (g, h) = (build_grid(&l, &keys), build_grid(&flat, &keys));
        let mut seen = 0;
        for w in l.wedges.iter().filter(|w| w.id.starts_with("city_vramp")) {
            let d = [w.end[0] - w.start[0], w.end[2] - w.start[2]];
            let len = (d[0] * d[0] + d[1] * d[1]).sqrt();
            let foot = [w.start[0] - d[0] / len * 0.4, w.start[2] - d[1] / len * 0.4];
            let top = [w.end[0] + d[0] / len * 0.6, w.end[2] + d[1] / len * 0.6];
            let up = |g: &Grid| {
                let r = reach_from(g, foot[0], foot[1]);
                let (x, z) = g.cell_of(top[0], top[1]).unwrap();
                r[g.idx(x, z)]
            };
            assert!(up(&g), "{}: la rampa non si sale", w.id);
            assert!(!up(&h), "{}: si sale anche senza rampa", w.id);
            seen += 1;
        }
        assert!(seen >= 8);
    }

    #[test]
    fn props_sit_on_walkable_surfaces() {
        let l = slice();
        let all: BTreeSet<String> = ["lantern", "lever", "cog", "sigil", "warden", "forge", "ember", "glyphs", "lens", "core", "bombs", "hook", "beam", "w1", "w2", "w3", "light", "bells", "arena1", "arena2", "tower", "double", "mb_water", "mb_light", "mb_bells", "st1", "st2", "st3", "arena3", "margin", "eraser", "quill", "atlas", "wd1", "wdx", "vt1", "vt2", "sl1", "sl2", "sl_a", "wr1", "wr2", "mb_stag", "mb_vane", "names", "st4", "blank"].iter().map(|k| k.to_string()).collect();
        let g = build_grid(&l, &all);
        let on_floor = |name: &str, p: V3| {
            let t = g.top_at(p[0], p[2]).unwrap_or_else(|| panic!("{name}: nessuna superficie sotto"));
            assert!((t - p[1]).abs() < 0.3, "{name}: sta a y={} ma il pavimento e' a {t}", p[1]);
        };
        on_floor("player_start", l.props.player_start);
        for sh in &l.props.shrines {
            on_floor(&format!("santuario {}", sh.id), sh.pos);
            on_floor(&format!("spawn {}", sh.id), sh.spawn);
        }
        for n in &l.props.notes {
            on_floor(&format!("pagina {}", n.id), n.pos);
        }
        for it in &l.props.items {
            on_floor(&format!("oggetto {}", it.id), it.pos);
        }
        on_floor("stone", l.props.stone.pos);
        on_floor("lever", l.props.levers[0].pos);
        for c in &l.props.chests {
            on_floor(&format!("chest {}", c.id), c.pos);
        }
        for pl in &l.props.glyphs.as_ref().unwrap().plates {
            on_floor(&format!("placca {}", pl.id), pl.pos);
        }
        for (n, e) in l.props.enemies.iter().enumerate() {
            on_floor(&format!("enemy {n}"), e.pos);
        }
    }

    #[test]
    fn the_margin_is_optional_and_opens_one_drawing_at_a_time() {
        let l = slice();
        let a = analyze(&l);
        let at = |i: &str| a.first_stage_with(i);
        assert_eq!((at("stroke:st1"), at("stroke:st2"), at("stroke:st3")), (Some(6), Some(7), Some(8)));
        assert_eq!(at("chest:city_quill"), Some(10), "la penna e' oltre la Gomma");
        let start = l.props.player_start;
        let quill = l.props.chests.iter().find(|c| c.id == "city_quill").unwrap();
        let base = ["core", "arena2", "st1", "st2", "bombs"];
        assert!(!can_reach(&l, &base, start, quill.pos, quill.radius));
        assert!(can_reach(&l, &["core", "arena2", "st1", "st2", "bombs", "margin", "eraser"], start, quill.pos, quill.radius));
        // Senza il Margine il gioco si finisce lo stesso.
        let mut without = slice();
        without.props.strokes.retain(|s| s.id == "st4");
        without.props.combos.retain(|k| k.grants != "margin");
        without.props.bridges.retain(|b| !b.id.starts_with("city_ink_"));
        assert!(without.check_structure().is_ok());
        assert!(analyze(&without).final_stage().keys.contains("atlas"));
    }

    /// Terzo atto (tools/make_isles.py): la pagina dell'Atlante porta all'Arcipelago, quattro nomi aprono la via del Bianco.
    #[test]
    fn the_archipelago_opens_with_the_atlas_and_four_names_lead_to_the_blank() {
        let l = slice();
        let a = analyze(&l);
        let at = |i: &str| a.first_stage_with(i).unwrap_or_else(|| panic!("{i} mai raggiunto"));
        let atlas = at("chest:city_atlas");
        assert_eq!(at("shrine:isle_port"), atlas + 1, "il Porto si apre con l'Atlante");
        for f in ["stroke:wd1", "stroke:vt1", "stroke:sl1", "shrine:isle_wreck", "stroke:px"] {
            assert_eq!(at(f), atlas + 1, "{f}: le quattro terre si aprono insieme");
        }
        let last = ["wood", "wind", "salt", "wreck"].map(|n| at(&format!("chest:isle_{n}"))).into_iter().max().unwrap();
        assert!(at("stroke:st4") > last, "la scogliera vuole i quattro nomi");
        assert!(at("chest:isle_page") > at("stroke:st4"));
        assert_eq!(at("chest:isle_page"), a.stages.len() - 2, "il tavolo del Primo e' l'ultima cosa del gioco");
        // Il passaggio: solo con l'Atlante, e nei due versi.
        let port = l.props.shrines.iter().find(|s| s.id == "isle_port").unwrap();
        let start = l.props.player_start;
        let keys = ["core", "tower", "double"];
        assert!(!can_reach(&l, &keys, start, port.pos, port.radius));
        assert!(can_reach(&l, &["core", "tower", "double", "atlas"], start, port.pos, port.radius));
        assert!(can_reach(&l, &["core", "tower", "double", "atlas"], port.spawn, start, 1.0));
        // Ogni terra si finisce da sola, in qualunque ordine.
        let chest = |i: &str| l.props.chests.iter().find(|c| c.id == i).unwrap();
        for (keys, id) in [(vec!["wd1", "wdx"], "isle_wood"), (vec!["vt1", "vt2"], "isle_wind"), (vec!["sl1", "sl2", "sl_a"], "isle_salt"), (vec!["wr1", "wr2"], "isle_wreck")] {
            assert!(can_reach(&l, &keys, port.spawn, chest(id).pos, 1.6), "{id}");
            assert!(!can_reach(&l, &keys[..keys.len() - 1], port.spawn, chest(id).pos, 1.6), "{id} senza l'ultima chiave");
        }
        let mut broken = slice();
        broken.props.portals[0].requires = "boh".into();
        assert!(broken.check_structure().unwrap_err().contains("passaggio"));
    }

    /// Le lastre doppie vogliono la Sagoma: la si trova prima, e nessuna apre qualcosa che serva a finire il gioco.
    #[test]
    fn the_paper_double_comes_before_its_plates_and_the_plates_are_optional() {
        let l = slice();
        let a = analyze(&l);
        let at = |i: &str| a.first_stage_with(i).unwrap_or_else(|| panic!("{i} mai raggiunto"));
        for (plate, chest) in [("duo_lights", "city_duo"), ("duo_salt", "isle_duo_salt"), ("duo_wreck", "isle_duo_wreck")] {
            assert!(at("chest:city_paper") <= at(&format!("stroke:{plate}")), "{plate}");
            assert_eq!(l.props.chests.iter().find(|c| c.id == chest).unwrap().requires.as_deref(), Some(plate));
            assert!(l.props.gates.iter().all(|g| g.opened_by != plate) && l.props.bridges.iter().all(|b| b.requires != plate), "{plate} non deve bloccare la strada");
        }
    }

    /// Fasi della Citta' Copiata (dopo il nucleo): vedi tools/make_city.py.
    #[test]
    fn the_city_opens_with_the_core_and_its_four_quarters_open_the_tower() {
        let l = slice();
        let a = analyze(&l);
        let at = |i: &str| a.first_stage_with(i);
        assert_eq!(at("gate_hint:city"), Some(0), "la porta si vede dal cortile fin dall'inizio");
        for f in ["shrine:city_plaza", "bell:night", "bell:baker", "bell:scribe", "bell:fountain", "mirror:c1", "mirror:c7", "lever:city_w1", "gate_hint:city_tower"] {
            assert_eq!(at(f), Some(5), "{f}: la citta' si apre col nucleo");
        }
        // Le Chiuse: ogni leva riempie la vasca di un'altra stanza, quindi si visitano tre stanze in giro.
        assert_eq!((at("lever:city_w2"), at("lever:city_w3"), at("chest:city_seal_water")), (Some(6), Some(7), Some(8)));
        assert_eq!(at("chest:city_atlas"), Some(11), "l'atlante e' dietro la torre e il suo guardiano");
        let start = l.props.player_start;
        let find = |id: &str| l.props.chests.iter().find(|c| c.id == id).unwrap();
        let plaza = l.props.shrines.iter().find(|s| s.id == "city_plaza").unwrap();
        assert!(!can_reach(&l, &["lantern", "lever", "cog", "bombs", "hook", "glyphs"], start, plaza.pos, plaza.radius), "senza nucleo non si entra");
        assert!(can_reach(&l, &["core"], start, plaza.pos, plaza.radius));
        assert!(can_reach(&l, &["core"], plaza.spawn, start, 1.0), "e si torna al cortile a piedi");
        let seals = ["core", "hook", "bombs", "s_water", "s_light", "s_bells", "s_works"];
        assert!(!can_reach(&l, &seals, start, [7.0, 0.0, 32.0], 1.0), "i sigilli aprono la torre solo insieme (chiave 'tower')");
        assert!(can_reach(&l, &["core", "tower", "double"], start, find("city_atlas").pos, 2.0));
        // Nei Calchi si entra dall'arena, o abbattendo il muro crepato delle Campane.
        assert!(!can_reach(&l, &["core", "hook"], start, [4.6, 0.0, 71.6], 0.6), "arena chiusa: di li' non si passa");
        assert!(can_reach(&l, &["core", "hook", "arena1"], start, [4.6, 0.0, 71.6], 0.6));
        assert!(can_reach(&l, &["core", "bombs"], start, [4.6, 0.0, 71.6], 0.6), "il muro crepato e' un'altra strada");
        // Un sigillo in meno e la torre non si apre mai.
        let mut broken = slice();
        broken.props.bells.clear();
        assert!(broken.check_structure().unwrap_err().contains("non viene concessa"), "campane mancanti: il livello e' rifiutato");
        let mut broken = slice();
        broken.props.levers.iter_mut().find(|v| v.id == "city_w2").unwrap().pos = [0.0, 0.0, 200.0];
        assert!(!analyze(&broken).final_stage().keys.contains("atlas"), "una leva irraggiungibile blocca il finale, e si vede");
    }

}
