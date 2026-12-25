//! I temi musicali: uno per ogni luogo del gioco e uno per ogni boss.
//!
//! Un tema e' una lista di note (`Song`) scritta da codice e poi suonata da strumenti sintetizzati. Tutti usano lo
//! stesso motivo, quello del Cartografo (`MOTIF`): disteso in piazza, lento nell'acqua, sulle campane, a brandelli
//! nei Calchi; l'altro Cartografo lo suona insieme al suo riflesso capovolto (`mirror`).
//! I loop non hanno giunture: la coda oltre la fine si somma all'inizio.

use crate::dsp::*;
use crate::rng::Rng;
use crate::synth::Stereo;
use std::f32::consts::TAU;
use std::sync::atomic::{AtomicBool, Ordering};

pub const THEMES: &[&str] = &["plaza", "locks", "lights", "bells", "works", "tower", "warden", "double",
    "hall", "forge", "cistern", "serra", "obs", "mine", "vault", "margin", "eraser",
    "port", "wood", "wind", "salt", "wreck", "blank"];

/// (battito, durata in battiti, nota MIDI): quattro battute in Re dorico. Accordi sotto: Dm, C, F, Dm.
pub const MOTIF: &[(f32, f32, f32)] = &[
    (0.0, 1.0, 62.0), (1.0, 0.5, 65.0), (1.5, 0.5, 67.0), (2.0, 1.5, 69.0), (3.5, 0.5, 72.0),
    (4.0, 1.0, 72.0), (5.0, 1.0, 67.0), (6.0, 2.0, 64.0),
    (8.0, 1.0, 65.0), (9.0, 0.5, 67.0), (9.5, 0.5, 69.0), (10.0, 1.5, 72.0), (11.5, 0.5, 74.0),
    (12.0, 1.0, 72.0), (13.0, 1.0, 69.0), (14.0, 2.0, 62.0),
];
/// Il motivo in tre quarti (otto battute), per la piazza.
const WALTZ: &[(f32, f32, f32)] = &[
    (0.0, 2.0, 62.0), (2.0, 1.0, 65.0), (3.0, 1.0, 67.0), (4.0, 2.0, 71.0), (6.0, 2.0, 72.0), (8.0, 1.0, 69.0), (9.0, 3.0, 67.0),
    (12.0, 2.0, 65.0), (14.0, 1.0, 69.0), (15.0, 1.0, 72.0), (16.0, 2.0, 76.0), (18.0, 2.0, 74.0), (20.0, 1.0, 71.0), (21.0, 3.0, 69.0),
];
const DORIAN: [i32; 7] = [0, 2, 3, 5, 7, 9, 10];

// Accordi (note nella regione centrale; il basso prende la prima, abbassata).
const DM: [f32; 3] = [50.0, 53.0, 57.0];
const C: [f32; 3] = [48.0, 52.0, 55.0];
const F: [f32; 3] = [53.0, 57.0, 60.0];
const G: [f32; 3] = [55.0, 59.0, 62.0];
const AM: [f32; 3] = [57.0, 60.0, 64.0];
const BB: [f32; 3] = [46.0, 50.0, 53.0];
const GM: [f32; 3] = [55.0, 58.0, 62.0];
const EB: [f32; 3] = [51.0, 55.0, 58.0];

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Inst {
    /// Corda pizzicata (Karplus-Strong).
    Pluck,
    /// Carillon.
    Box,
    /// Campana grave da torre.
    Bell,
    /// Tappeto morbido.
    Pad,
    /// Flauto con soffio e vibrato.
    Flute,
    /// Organo a canne.
    Organ,
    Bass,
    /// Lead a dente di sega, per i boss.
    Lead,
    /// Goccia: un tono breve che sale.
    Drop,
    Kick,
    Tom,
    Snare,
    Hat,
    Anvil,
    /// Ticchettio di orologio.
    Tick,
}

#[derive(Clone, Copy, Debug)]
pub struct Note {
    pub at: f32,
    pub dur: f32,
    pub midi: f32,
    pub inst: Inst,
    pub vel: f32,
    /// -1 sinistra, +1 destra.
    pub pan: f32,
}

pub struct Song {
    pub bpm: f32,
    pub beats: f32,
    /// Quanto riverbero (0..1).
    pub wet: f32,
    pub notes: Vec<Note>,
}

impl Song {
    fn new(bpm: f32, beats: f32, wet: f32) -> Song {
        Song { bpm, beats, wet, notes: Vec::new() }
    }

    pub fn seconds(&self) -> f32 {
        self.beats * 60.0 / self.bpm
    }

    fn add(&mut self, inst: Inst, at: f32, dur: f32, midi: f32, vel: f32, pan: f32) {
        self.notes.push(Note { at: at.rem_euclid(self.beats), dur, midi, inst, vel, pan });
    }

    /// Una melodia da `at`, con i tempi moltiplicati per `stretch` e le note spostate di `shift` semitoni.
    #[allow(clippy::too_many_arguments)]
    fn line(&mut self, inst: Inst, melody: &[(f32, f32, f32)], at: f32, stretch: f32, shift: f32, vel: f32, pan: f32) {
        for &(b, d, m) in melody {
            self.add(inst, at + b * stretch, d * stretch, m + shift, vel, pan);
        }
    }

    fn chord(&mut self, inst: Inst, notes: &[f32], at: f32, dur: f32, shift: f32, vel: f32) {
        for (i, m) in notes.iter().enumerate() {
            self.add(inst, at, dur, m + shift, vel, (i as f32 - 1.0) * 0.45);
        }
    }
}

/// Riflesso di una nota attorno al La centrale del motivo, riportato sulla scala dorica di Re.
pub fn mirror(midi: f32) -> f32 {
    let m = (2.0 * 67.0 - midi).round() as i32;
    let pc = |x: i32| (x - 62).rem_euclid(12);
    let snapped = if DORIAN.contains(&pc(m)) { m } else { m - 1 };
    snapped as f32
}

pub fn song(name: &str, seed: u64) -> Option<Song> {
    let mut rng = Rng::new(seed ^ 0x7E3A);
    Some(match name {
        "plaza" => plaza(&mut rng),
        "locks" => locks(&mut rng),
        "lights" => lights(&mut rng),
        "bells" => bells(&mut rng),
        "works" => works(&mut rng),
        "tower" => tower(&mut rng),
        "warden" => warden(&mut rng),
        "double" => double(&mut rng),
        "hall" => hall(&mut rng),
        "forge" => forge(&mut rng),
        "cistern" => cistern(&mut rng),
        "serra" => serra(&mut rng),
        "obs" => obs(&mut rng),
        "mine" => mine(&mut rng),
        "vault" => vault(&mut rng),
        "margin" => margin(&mut rng),
        "eraser" => eraser(&mut rng),
        "port" => port(&mut rng),
        "wood" => wood(&mut rng),
        "wind" => wind(&mut rng),
        "salt" => salt(&mut rng),
        "wreck" => wreck(&mut rng),
        "blank" => blank(&mut rng),
        _ => return None,
    })
}

// ---------------------------------------------------------------------------
// I temi
// ---------------------------------------------------------------------------

/// La piazza: un valzer da carillon, con la fisarmonica (organo piano) che fa "zum-pa-pa".
fn plaza(rng: &mut Rng) -> Song {
    let mut s = Song::new(112.0, 72.0, 0.4);
    let chords = [DM, G, F, C, F, AM, G, DM];
    for bar in 0..24 {
        let at = bar as f32 * 3.0;
        let ch = chords[bar % 8];
        s.add(Inst::Bass, at, 1.2, ch[0] - 12.0, 0.55, 0.0);
        for b in [1.0, 2.0] {
            s.chord(Inst::Organ, &ch, at + b, 0.45, 0.0, 0.16);
        }
        if bar >= 8 {
            s.add(Inst::Hat, at + 1.0, 0.1, 60.0, 0.12, 0.3);
            s.add(Inst::Hat, at + 2.0, 0.1, 60.0, 0.09, -0.3);
        }
        if (16..24).contains(&bar) {   // terza strofa: arpeggi al posto della melodia
            for (i, k) in [0usize, 1, 2, 1, 2, 0].iter().enumerate() {
                let up = if i == 5 { 24.0 } else { 12.0 };
                s.add(Inst::Pluck, at + i as f32 * 0.5, 0.6, ch[*k] + up, rng.range(0.3, 0.42), -0.35);
            }
        }
    }
    s.line(Inst::Box, WALTZ, 0.0, 1.0, 12.0, 0.5, 0.2);
    s.line(Inst::Flute, WALTZ, 24.0, 1.0, 0.0, 0.42, -0.1);
    s.line(Inst::Box, WALTZ, 24.0, 1.0, 12.0, 0.26, 0.4);
    s.line(Inst::Flute, &WALTZ[7..], 48.0, 1.0, 0.0, 0.3, 0.2);
    s
}

/// Le Chiuse: arpeggi che scorrono, gocce, e il motivo lentissimo sopra.
fn locks(rng: &mut Rng) -> Song {
    let mut s = Song::new(84.0, 64.0, 0.75);
    let chords = [DM, DM, C, C, F, F, DM, AM];
    for bar in 0..16 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.3);
        s.add(Inst::Bass, at, 3.0, ch[0] - 12.0, 0.4, 0.0);
        for i in 0..8 {
            let k = [0usize, 1, 2, 0, 1, 2, 1, 2][i];
            let oct = if i >= 3 { 24.0 } else { 12.0 };
            s.add(Inst::Pluck, at + i as f32 * 0.5, 0.7, ch[k] + oct, rng.range(0.2, 0.32), (i as f32 / 7.0 - 0.5) * 1.2);
        }
        for _ in 0..2 {
            let m = ch[rng.below(3) as usize] + 36.0;
            s.add(Inst::Drop, at + rng.below(8) as f32 * 0.5 + 0.25, 0.3, m, rng.range(0.15, 0.32), rng.range(-0.8, 0.8));
        }
    }
    s.line(Inst::Flute, MOTIF, 0.0, 2.0, 12.0, 0.34, 0.1);
    s.line(Inst::Box, MOTIF, 32.0, 2.0, 12.0, 0.3, -0.2);
    s
}

/// I Lanternai: un liuto caldo che cammina, in Fa; piccoli colpi leggeri come passi di notte.
fn lights(rng: &mut Rng) -> Song {
    let mut s = Song::new(98.0, 64.0, 0.4);
    let chords = [F, C, DM, BB, F, C, AM, F];
    for bar in 0..16 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        for (b, k) in [(0.0, 0usize), (1.5, 2), (2.0, 1), (3.0, 2), (3.5, 1)] {
            s.add(Inst::Pluck, at + b, 0.9, ch[k] + 12.0, rng.range(0.34, 0.46), 0.3);
        }
        s.add(Inst::Bass, at, 1.4, ch[0] - 12.0, 0.5, 0.0);
        s.add(Inst::Bass, at + 2.5, 1.0, ch[2] - 12.0, 0.36, 0.0);
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.16);
        for b in [1.0, 3.0] {
            s.add(Inst::Tick, at + b, 0.1, 74.0, 0.22, -0.4);
        }
    }
    // Il motivo una terza sopra (in Fa maggiore ha un altro umore): prima il flauto, poi flauto e carillon.
    let third = |m: f32| match m as i32 { 62 => 65.0, 64 => 67.0, 65 => 69.0, 67 => 70.0, 69 => 72.0, 72 => 76.0, _ => 77.0 };
    let mut tune: Vec<(f32, f32, f32)> = MOTIF.iter().map(|&(b, d, m)| (b, d, third(m))).collect();
    let last = tune.len() - 3;
    tune[last].2 = 74.0;   // la chiusa scende per gradi sul Fa
    s.line(Inst::Flute, &tune, 16.0, 1.0, 0.0, 0.4, -0.15);
    s.line(Inst::Flute, &tune, 48.0, 1.0, 0.0, 0.36, -0.15);
    s.line(Inst::Box, &tune, 48.0, 1.0, 12.0, 0.24, 0.35);
    s
}

/// Le Campane: quattro rintocchi (gli stessi intervalli, e lo stesso ordine, dell'enigma) su un pedale d'organo.
fn bells(rng: &mut Rng) -> Song {
    let mut s = Song::new(72.0, 48.0, 0.85);
    let chords = [DM, C, F, DM, GM, DM];
    for bar in 0..12 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 6];
        s.chord(Inst::Organ, &ch, at, 4.0, 0.0, 0.11);
        s.add(Inst::Bass, at, 3.6, ch[0] - 12.0, 0.36, 0.0);
        if bar % 3 == 2 {
            for (i, m) in [57.0, 62.0, 65.0, 69.0].iter().enumerate() {
                s.add(Inst::Bell, at + i as f32, 3.0, *m, 0.5 - 0.05 * i as f32, i as f32 * 0.4 - 0.6);
            }
        } else if rng.chance(0.6) {
            s.add(Inst::Bell, at, 3.5, ch[0], 0.32, rng.range(-0.5, 0.5));
        }
    }
    s.line(Inst::Box, &MOTIF[..8], 0.0, 1.0, 12.0, 0.34, 0.2);
    s.line(Inst::Box, &MOTIF[8..], 4.0, 1.0, 12.0, 0.34, 0.2);
    s.line(Inst::Flute, MOTIF, 24.0, 1.0, 0.0, 0.32, -0.2);
    s
}

/// I Calchi: una macchina. Incudine, tamburi bassi e un ostinato che non smette; il motivo arriva a pezzi.
fn works(rng: &mut Rng) -> Song {
    let mut s = Song::new(108.0, 80.0, 0.3);
    let roots = [50.0, 50.0, 51.0, 50.0, 53.0, 50.0, 51.0, 48.0]; // Re frigio: il Mi bemolle pesa
    for bar in 0..20 {
        let at = bar as f32 * 4.0;
        let root = roots[bar % 8];
        for (b, up) in [(0.0, 0.0), (0.75, 0.0), (1.5, 12.0), (2.0, 0.0), (2.75, 0.0), (3.5, 7.0)] {
            s.add(Inst::Bass, at + b, 0.5, root - 12.0 + up, 0.4, 0.0);
        }
        s.add(Inst::Kick, at, 0.3, 36.0, 0.6, 0.0);
        s.add(Inst::Kick, at + 2.0, 0.3, 36.0, 0.6, 0.0);
        s.add(Inst::Tom, at + 2.75, 0.4, 43.0, 0.42, -0.4);
        s.add(Inst::Tom, at + 3.5, 0.4, 40.0, 0.46, 0.4);
        s.add(Inst::Anvil, at + 1.0, 0.5, 79.0, 0.34, 0.5);
        s.add(Inst::Anvil, at + 3.0, 0.5, 74.0, 0.42, -0.5);
        if bar % 4 == 3 {
            for i in 0..4 {
                s.add(Inst::Anvil, at + 2.0 + i as f32 * 0.5, 0.3, 79.0 + rng.below(3) as f32, 0.24, 0.3);
            }
        }
        if bar >= 4 {
            s.chord(Inst::Organ, if root == 51.0 { &EB } else if root == 48.0 { &C } else if root == 53.0 { &F } else { &DM }, at, 1.6, 0.0, 0.13);
        }
    }
    for (start, part) in [(16.0, 0..5), (32.0, 8..13), (48.0, 0..8), (64.0, 8..16)] {
        s.line(Inst::Organ, &MOTIF[part.clone()], start - MOTIF[part.start].0, 1.0, 0.0, 0.46, 0.0);
    }
    s
}

/// La torre: un orologio, un organo lontano e il motivo capovolto, molto lento.
fn tower(rng: &mut Rng) -> Song {
    let mut s = Song::new(60.0, 40.0, 0.9);
    let chords = [DM, GM, DM, BB, DM];
    for bar in 0..10 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 5];
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.34);
        s.add(Inst::Organ, at, 4.0, ch[0] - 12.0, 0.2, 0.0);
        for b in 0..4 {
            s.add(Inst::Tick, at + b as f32, 0.1, if b % 2 == 0 { 76.0 } else { 71.0 }, 0.2, if b % 2 == 0 { -0.3 } else { 0.3 });
        }
        if rng.chance(0.5) {
            s.add(Inst::Box, at + 2.5, 1.0, ch[rng.below(3) as usize] + 24.0, 0.2, rng.range(-0.7, 0.7));
        }
    }
    let upside: Vec<(f32, f32, f32)> = MOTIF.iter().map(|&(b, d, m)| (b, d, mirror(m))).collect();
    s.line(Inst::Flute, &upside, 4.0, 2.0, 12.0, 0.3, 0.0);
    s
}

// --- La prima meta' del gioco: gli stessi luoghi, vuoti. Meno strumenti, piu' aria; il motivo affiora appena.

/// L'Archivio: organo basso, una penna che ticchetta, il carillon che ripete pezzi di motivo come chi copia.
fn hall(rng: &mut Rng) -> Song {
    let mut s = Song::new(76.0, 56.0, 0.7);
    let chords = [DM, C, F, DM, GM, BB, DM];
    for bar in 0..14 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 7];
        s.chord(Inst::Organ, &ch, at, 4.0, -12.0, 0.13);
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.2);
        for b in [0.5, 1.0, 1.5, 3.0] {
            if rng.chance(0.7) {
                s.add(Inst::Tick, at + b, 0.1, 79.0 + rng.below(4) as f32, 0.13, 0.5);
            }
        }
    }
    s.line(Inst::Box, MOTIF, 0.0, 1.0, 12.0, 0.34, -0.25);
    s.line(Inst::Box, MOTIF, 28.0, 1.0, 12.0, 0.3, 0.25);
    s.line(Inst::Flute, &MOTIF[..8], 28.0, 1.0, 0.0, 0.26, -0.3);
    s
}

/// La Fucina: braci. Un'incudine lontana, un passo lento, l'organo che ricorda il motivo.
fn forge(rng: &mut Rng) -> Song {
    let mut s = Song::new(100.0, 64.0, 0.45);
    let chords = [DM, C, F, DM, DM, GM, BB, AM];
    for bar in 0..16 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        for (b, k) in [(0.0, 0usize), (1.5, 0), (2.5, 2)] {
            s.add(Inst::Bass, at + b, 0.8, ch[k] - 12.0, 0.4, 0.0);
        }
        s.add(Inst::Tom, at, 0.4, 41.0, 0.34, -0.2);
        s.add(Inst::Anvil, at + 2.0, 0.6, if bar % 2 == 0 { 74.0 } else { 69.0 }, 0.2, 0.55);
        if bar % 4 == 3 {
            s.add(Inst::Anvil, at + 3.0, 0.4, 74.0, 0.14, 0.3);
        }
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.24);
        for i in 0..4 {
            s.add(Inst::Pluck, at + 0.5 + i as f32, 0.6, ch[(i + bar) % 3] + 12.0, rng.range(0.16, 0.26), -0.5);
        }
    }
    s.line(Inst::Organ, MOTIF, 0.0, 1.0, 0.0, 0.3, 0.1);
    s.line(Inst::Flute, MOTIF, 32.0, 1.0, 0.0, 0.3, -0.2);
    s
}

/// La Cisterna: senza acqua. Solo gocce, e lunghi vuoti riempiti dall'eco.
fn cistern(rng: &mut Rng) -> Song {
    let mut s = Song::new(66.0, 48.0, 0.95);
    let chords = [DM, DM, C, C, F, F, DM, DM, GM, BB, AM, DM];
    for bar in 0..12 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar];
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.3);
        s.add(Inst::Bass, at, 3.5, ch[0] - 12.0, 0.3, 0.0);
        for _ in 0..4 {
            let m = ch[rng.below(3) as usize] + 24.0 + 12.0 * rng.below(2) as f32;
            s.add(Inst::Drop, at + rng.below(16) as f32 * 0.25, 0.3, m, rng.range(0.2, 0.42), rng.range(-0.9, 0.9));
        }
        if rng.chance(0.4) {
            s.add(Inst::Pluck, at + 2.0, 1.5, ch[2] + 12.0, 0.26, rng.range(-0.6, 0.6));
        }
    }
    s.line(Inst::Box, MOTIF, 0.0, 2.0, 12.0, 0.24, 0.15);
    s
}

/// La Serra: un valzer lento in cui tutto cresce; e' il valzer della piazza prima che qualcuno lo copiasse.
fn serra(rng: &mut Rng) -> Song {
    let mut s = Song::new(92.0, 60.0, 0.5);
    let chords = [DM, G, F, C, F, AM, G, DM, F, C];
    for bar in 0..20 {
        let at = bar as f32 * 3.0;
        let ch = chords[bar % 10];
        s.add(Inst::Bass, at, 2.4, ch[0] - 12.0, 0.36, 0.0);
        for i in 0..6 {
            let k = [0usize, 1, 2, 2, 1, 2][i];
            s.add(Inst::Pluck, at + i as f32 * 0.5, 0.9, ch[k] + if i >= 3 { 24.0 } else { 12.0 }, rng.range(0.22, 0.34), 0.35 - 0.14 * i as f32);
        }
        s.chord(Inst::Pad, &ch, at, 3.0, 0.0, 0.14);
    }
    s.line(Inst::Flute, WALTZ, 0.0, 1.0, 0.0, 0.38, -0.1);
    s.line(Inst::Flute, WALTZ, 30.0, 1.0, 12.0, 0.26, 0.15);
    s
}

/// L'Osservatorio: carillon altissimo come stelle, e il motivo cosi' lento che quasi non lo si riconosce.
fn obs(rng: &mut Rng) -> Song {
    let mut s = Song::new(70.0, 48.0, 0.95);
    let chords = [DM, DM, C, C, F, F, DM, DM, BB, C, AM, DM];
    for bar in 0..12 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar];
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.36);
        for i in 0..8 {
            if rng.chance(0.55) {
                let m = ch[rng.below(3) as usize] + 24.0 + 12.0 * rng.below(2) as f32;
                s.add(Inst::Box, at + i as f32 * 0.5, 0.5, m, rng.range(0.1, 0.24), rng.range(-0.9, 0.9));
            }
        }
        s.add(Inst::Bass, at, 3.6, ch[0] - 12.0, 0.26, 0.0);
    }
    s.line(Inst::Flute, MOTIF, 0.0, 2.0, 0.0, 0.34, 0.0);
    s
}

/// Le Gallerie: passi nel buio, colpi sordi di piccone, corde basse.
fn mine(rng: &mut Rng) -> Song {
    let mut s = Song::new(80.0, 64.0, 0.7);
    let chords = [DM, C, F, DM, DM, EB, DM, C];
    for bar in 0..16 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.26);
        for b in [0.0, 1.0, 2.0, 3.0] {
            s.add(Inst::Bass, at + b, 0.6, ch[0] - 12.0, if b == 0.0 { 0.42 } else { 0.24 }, 0.0);
        }
        s.add(Inst::Tom, at + 1.5, 0.5, 45.0, 0.26, -0.5);
        s.add(Inst::Tom, at + 3.5, 0.5, 40.0, 0.24, 0.5);
        if rng.chance(0.5) {
            s.add(Inst::Anvil, at + 3.0, 0.4, 81.0, 0.1, rng.range(-0.8, 0.8));
        }
        for i in 0..3 {
            s.add(Inst::Pluck, at + 0.5 + i as f32 * 1.0, 0.8, ch[i % 3], rng.range(0.26, 0.38), 0.3);
        }
        s.add(Inst::Drop, at + rng.below(8) as f32 * 0.5, 0.3, ch[1] + 36.0, 0.18, rng.range(-0.8, 0.8));
    }
    s.line(Inst::Box, MOTIF, 0.0, 1.0, 12.0, 0.3, -0.2);
    s.line(Inst::Flute, MOTIF, 32.0, 1.0, 0.0, 0.3, 0.2);
    s
}

/// La Camera dei Segni: tre rintocchi (anello, triangolo, rombo) e poi silenzio d'organo.
fn vault(rng: &mut Rng) -> Song {
    let mut s = Song::new(64.0, 44.0, 0.9);
    let chords = [DM, C, F, DM, GM, DM, C, F, DM, AM, DM];
    for bar in 0..11 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar];
        s.chord(Inst::Organ, &ch, at, 4.0, 0.0, 0.12);
        s.chord(Inst::Pad, &ch, at, 4.0, 12.0, 0.14);
        s.add(Inst::Bass, at, 3.6, ch[0] - 12.0, 0.3, 0.0);
        if bar % 2 == 1 {
            for (i, m) in ch.iter().enumerate() {
                s.add(Inst::Bell, at + i as f32, 3.0, m + 12.0, 0.34, (i as f32 - 1.0) * 0.6);
            }
        } else if rng.chance(0.5) {
            s.add(Inst::Box, at + 2.0, 1.0, ch[2] + 24.0, 0.2, 0.4);
        }
    }
    s.line(Inst::Flute, MOTIF, 0.0, 1.0, 0.0, 0.26, -0.1);
    s
}

/// Il Margine: quasi niente. Una corda alla volta, il motivo a frammenti con le note che mancano.
fn margin(rng: &mut Rng) -> Song {
    let mut s = Song::new(88.0, 64.0, 0.8);
    let chords = [DM, C, F, DM, F, C, GM, DM];
    for bar in 0..16 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        s.chord(Inst::Pad, &ch, at, 4.0, 12.0, 0.2);
        s.add(Inst::Bass, at, 2.6, ch[0] - 12.0, 0.26, 0.0);
        for i in 0..6 {
            if rng.chance(0.62) {
                s.add(Inst::Pluck, at + i as f32 * 0.5, 1.2, ch[rng.below(3) as usize] + 24.0, rng.range(0.2, 0.34), rng.range(-0.7, 0.7));
            }
        }
        if bar % 2 == 0 {
            s.add(Inst::Tick, at + 3.0, 0.1, 81.0, 0.14, 0.5);   // il pennino che batte sul bordo del calamaio
        }
    }
    for (i, &(b, d, m)) in MOTIF.iter().enumerate() {
        if i % 4 != 2 {
            s.add(Inst::Box, b, d, m + 12.0, 0.32, -0.2);
        }
        s.add(Inst::Flute, 32.0 + b, d, m, 0.32, 0.15);
    }
    s
}

/// La Gomma: un tempo che perde pezzi. Ogni quattro battute una battuta viene cancellata a meta'.
fn eraser(_rng: &mut Rng) -> Song {
    let mut s = Song::new(138.0, 104.0, 0.3);
    drums(&mut s, 26, 6);
    let chords = [DM, EB, DM, C, DM, EB, F, AM];
    for bar in 0..26 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        for i in 0..8 {
            s.add(Inst::Bass, at + i as f32 * 0.5, 0.4, ch[0] - 12.0 + if i % 3 == 2 { 12.0 } else { 0.0 }, 0.4, 0.0);
        }
        for b in [0.0, 0.75, 2.5] {
            s.chord(Inst::Organ, &ch, at + b, 0.35, 0.0, 0.24);
        }
    }
    s.line(Inst::Lead, MOTIF, 32.0, 1.0, 0.0, 0.42, 0.1);
    s.line(Inst::Lead, MOTIF, 64.0, 1.0, 12.0, 0.34, -0.1);
    s.line(Inst::Bell, &[(0.0, 4.0, 50.0), (4.0, 4.0, 51.0), (8.0, 4.0, 50.0)], 84.0, 1.0, 0.0, 0.45, 0.0);
    // La cancellatura: tolta la seconda meta' di una battuta ogni quattro (resta la coda del riverbero e il basso).
    s.notes.retain(|n| n.inst == Inst::Bass || !((n.at / 4.0) as usize % 4 == 3 && n.at % 4.0 >= 2.0));
    s
}

/// Il Porto: un valzer lento da molo, tre quarti ondeggianti; la fisarmonica sotto, il flauto che ricorda la piazza (ma vera).
fn port(rng: &mut Rng) -> Song {
    let mut s = Song::new(96.0, 72.0, 0.35);
    let chords = [F, C, DM, AM, BB, F, C, DM];
    for bar in 0..24 {
        let at = bar as f32 * 3.0;
        let ch = chords[bar % 8];
        s.add(Inst::Bass, at, 1.6, ch[0] - 12.0, 0.5, 0.0);
        s.chord(Inst::Organ, &ch, at + 1.0, 1.6, 0.0, 0.13);
        for (i, k) in [0usize, 2, 1].iter().enumerate() {
            s.add(Inst::Pluck, at + i as f32, 0.9, ch[*k] + 12.0, rng.range(0.24, 0.36), 0.3);
        }
        // Due frasi: una nota dell'accordo che sale e si ferma, poi la risposta.
        if bar >= 8 && bar % 4 != 3 {
            let who = if bar < 16 { Inst::Flute } else { Inst::Box };
            s.add(who, at, 1.9, ch[(bar + 1) % 3] + 12.0, 0.36, -0.15);
            s.add(who, at + 2.0, 0.9, ch[(bar + 2) % 3] + 12.0, 0.28, -0.15);
        }
        if rng.chance(0.3) {
            s.add(Inst::Drop, at + 2.5, 0.3, ch[1] + 36.0, 0.14, rng.range(-0.8, 0.8));
        }
    }
    s
}

/// Il Bosco: legni piccoli e irregolari, un flauto vicino e uno lontano che gli risponde una battuta dopo.
fn wood(rng: &mut Rng) -> Song {
    let mut s = Song::new(104.0, 64.0, 0.55);
    let chords = [DM, F, G, DM, AM, F, G, DM];
    for bar in 0..16 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.2);
        s.add(Inst::Bass, at, 1.8, ch[0] - 12.0, 0.36, 0.0);
        for i in [0, 3, 5, 6] {
            s.add(Inst::Pluck, at + i as f32 * 0.5, 0.6, ch[(i + bar) % 3] + 12.0, rng.range(0.26, 0.38), if i % 2 == 0 { -0.4 } else { 0.4 });
        }
        for b in [1.0, 2.5] {
            s.add(Inst::Tick, at + b, 0.1, 74.0, 0.16, rng.range(-0.6, 0.6));
        }
        if bar % 4 < 2 {
            let m = [ch[2], ch[1], ch[2]];
            for (i, k) in m.iter().enumerate() {
                s.add(Inst::Flute, at + i as f32, if i == 2 { 1.9 } else { 0.8 }, k + 12.0, 0.36, -0.3);
            }
        } else {
            s.add(Inst::Flute, at + 1.0, 2.4, ch[2] + 24.0, 0.18, 0.6);
        }
    }
    s
}

/// Il Crinale: arpeggi larghi che salgono come raffiche, e in mezzo si sente il vuoto.
fn wind(rng: &mut Rng) -> Song {
    let mut s = Song::new(116.0, 80.0, 0.8);
    let chords = [DM, C, F, G, DM, AM, F, C, G, DM];
    for bar in 0..20 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 10];
        s.chord(Inst::Pad, &ch, at, 4.0, 12.0, 0.26);
        s.add(Inst::Bass, at, 3.6, ch[0] - 12.0, 0.34, 0.0);
        if bar % 2 == 0 {   // la raffica: otto note che corrono da sinistra a destra
            for i in 0..8 {
                s.add(Inst::Pluck, at + i as f32 * 0.25, 0.9, ch[i % 3] + 12.0 * (i / 3) as f32 + 12.0, rng.range(0.18, 0.3), i as f32 / 4.0 - 0.9);
            }
        } else {
            s.add(Inst::Flute, at + 0.5, 2.8, ch[2] + 12.0, 0.3, 0.2);
        }
    }
    s
}

/// Le Saline: pochissime note di vetro, un'altalena di due accordi, il caldo.
fn salt(rng: &mut Rng) -> Song {
    let mut s = Song::new(78.0, 56.0, 0.85);
    let chords = [AM, DM, AM, F, AM, DM, C];
    for bar in 0..14 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 7];
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.26);
        s.add(Inst::Bass, at, 3.0, ch[0] - 12.0, 0.3, 0.0);
        for i in 0..4 {
            if rng.chance(0.7) {
                s.add(Inst::Box, at + i as f32 + 0.5, 0.8, ch[rng.below(3) as usize] + 24.0, rng.range(0.16, 0.28), rng.range(-0.7, 0.7));
            }
        }
        s.add(Inst::Hat, at + 2.0, 0.1, 60.0, 0.07, 0.4);
        if bar % 3 == 1 {
            s.add(Inst::Flute, at, 3.4, ch[1] + 12.0, 0.26, -0.2);
        }
    }
    s
}

/// I Relitti: organo sommerso, campana di bordo ogni quattro battute, il motivo rallentato come sott'acqua.
fn wreck(rng: &mut Rng) -> Song {
    let mut s = Song::new(68.0, 48.0, 0.95);
    let chords = [DM, DM, F, GM, DM, C];
    for bar in 0..12 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 6];
        s.chord(Inst::Organ, &ch, at, 3.8, 0.0, 0.17);
        s.add(Inst::Bass, at, 3.8, ch[0] - 12.0, 0.4, 0.0);
        s.add(Inst::Bass, at + 2.0, 1.6, ch[2] - 12.0, 0.24, 0.0);
        if bar % 4 == 0 {
            s.add(Inst::Bell, at, 4.0, 62.0, 0.34, 0.4);
        }
        for _ in 0..3 {
            s.add(Inst::Drop, at + rng.below(8) as f32 * 0.5, 0.3, ch[rng.below(3) as usize] + 36.0, rng.range(0.1, 0.22), rng.range(-0.9, 0.9));
        }
        if bar % 2 == 1 {
            s.add(Inst::Box, at + 1.0, 2.5, ch[1] + 12.0, 0.26, -0.3);
        }
    }
    s
}

/// Il Bianco: il ritmo dei boss, ma il tema arriva una nota alla volta e solo alla fine e' intero.
fn blank(_rng: &mut Rng) -> Song {
    let mut s = Song::new(132.0, 96.0, 0.4);
    drums(&mut s, 24, 8);
    let chords = [DM, C, F, DM, BB, F, GM, AM];
    for bar in 0..24 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        for i in 0..8 {
            s.add(Inst::Bass, at + i as f32 * 0.5, 0.42, ch[0] - 12.0 + if i % 4 == 3 { 12.0 } else { 0.0 }, 0.42, 0.0);
        }
        s.chord(Inst::Pad, &ch, at, 4.0, 12.0, 0.16);
        if bar % 2 == 1 {
            for b in [0.5, 1.5, 2.5] {
                s.chord(Inst::Organ, &ch, at + b, 0.3, 0.0, 0.18);
            }
        }
    }
    for (turn, keep) in [(0usize, 4usize), (1, 9), (2, MOTIF.len())] {
        for &(b, d, m) in MOTIF.iter().take(keep) {
            s.add(if turn == 0 { Inst::Box } else { Inst::Lead }, turn as f32 * 32.0 + b, d, m + 12.0, 0.36, 0.1);
        }
    }
    s
}

fn drums(s: &mut Song, bars: usize, fill_every: usize) {
    for bar in 0..bars {
        let at = bar as f32 * 4.0;
        for b in [0.0, 1.5, 2.0] {
            s.add(Inst::Kick, at + b, 0.3, 36.0, 0.58, 0.0);
        }
        for b in [1.0, 3.0] {
            s.add(Inst::Snare, at + b, 0.3, 50.0, 0.42, 0.05);
        }
        for i in 0..8 {
            s.add(Inst::Hat, at + i as f32 * 0.5, 0.1, 60.0, if i % 2 == 0 { 0.16 } else { 0.1 }, 0.35);
        }
        if bar % fill_every == fill_every - 1 {
            for i in 0..4 {
                s.add(Inst::Tom, at + 3.0 + i as f32 * 0.25, 0.3, 50.0 - 3.0 * i as f32, 0.55, i as f32 * 0.3 - 0.45);
            }
        }
    }
}

/// Il Custode: una marcia pesante, accordi d'organo a colpi, il motivo come un ordine da eseguire.
fn warden(_rng: &mut Rng) -> Song {
    let mut s = Song::new(126.0, 96.0, 0.3);
    drums(&mut s, 24, 4);
    let chords = [DM, DM, BB, C, DM, DM, GM, AM];
    for bar in 0..24 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        for i in 0..8 {
            let up = if i % 4 == 3 { 12.0 } else { 0.0 };
            s.add(Inst::Bass, at + i as f32 * 0.5, 0.42, ch[0] - 12.0 + up, 0.38, 0.0);
        }
        s.chord(Inst::Organ, &ch, at, 0.5, 0.0, 0.26);
        s.chord(Inst::Organ, &ch, at + 1.5, 0.4, 0.0, 0.2);
        s.chord(Inst::Organ, &ch, at + 2.5, 1.2, 0.0, 0.2);
    }
    s.line(Inst::Lead, MOTIF, 32.0, 1.0, 0.0, 0.45, 0.0);
    s.line(Inst::Lead, MOTIF, 48.0, 1.0, 12.0, 0.39, 0.15);
    s.line(Inst::Organ, MOTIF, 48.0, 1.0, 0.0, 0.2, -0.2);
    s.line(Inst::Bell, &[(0.0, 4.0, 50.0), (8.0, 4.0, 46.0)], 64.0, 1.0, 0.0, 0.5, 0.0);
    s.line(Inst::Lead, MOTIF, 80.0, 1.0, 0.0, 0.45, 0.0);
    s
}

/// L'altro Cartografo: a sinistra il motivo, a destra il suo riflesso, prima insieme e poi a inseguirsi.
fn double(rng: &mut Rng) -> Song {
    let mut s = Song::new(144.0, 112.0, 0.35);
    drums(&mut s, 28, 7);
    let chords = [DM, C, F, DM, DM, GM, AM, DM];
    for bar in 0..28 {
        let at = bar as f32 * 4.0;
        let ch = chords[bar % 8];
        for (b, k, up) in [(0.0, 0usize, 0.0), (0.5, 0, 12.0), (1.5, 0, 0.0), (2.0, 2, 0.0), (3.0, 0, 12.0), (3.5, 1, 0.0)] {
            s.add(Inst::Bass, at + b, 0.4, ch[k] - 12.0 + up, 0.36, 0.0);
        }
        s.chord(Inst::Pad, &ch, at, 4.0, 0.0, 0.14);
        if bar % 2 == 1 {
            for i in 0..8 {
                s.add(Inst::Pluck, at + i as f32 * 0.5, 0.4, ch[i % 3] + 24.0, rng.range(0.2, 0.3), if i % 2 == 0 { -0.7 } else { 0.7 });
            }
        }
    }
    let upside: Vec<(f32, f32, f32)> = MOTIF.iter().map(|&(b, d, m)| (b, d, mirror(m))).collect();
    // 1) il motivo da solo; 2) motivo e riflesso insieme; 3) il riflesso insegue di due battiti; 4) solo il riflesso.
    s.line(Inst::Lead, MOTIF, 16.0, 1.0, 0.0, 0.45, -0.5);
    s.line(Inst::Lead, MOTIF, 32.0, 1.0, 0.0, 0.39, -0.6);
    s.line(Inst::Lead, &upside, 32.0, 1.0, 12.0, 0.36, 0.6);
    s.line(Inst::Lead, MOTIF, 64.0, 1.0, 0.0, 0.39, -0.6);
    s.line(Inst::Lead, &upside, 66.0, 1.0, 12.0, 0.36, 0.6);
    s.line(Inst::Lead, &upside, 88.0, 1.0, 0.0, 0.45, 0.5);
    s
}

// ---------------------------------------------------------------------------
// Strumenti
// ---------------------------------------------------------------------------

/// Inviluppo attacco / tenuta / rilascio, in secondi.
fn asr(t: f32, attack: f32, hold: f32, release: f32) -> f32 {
    let a = smooth(t / attack);
    if t <= hold {
        a
    } else {
        a * (1.0 - smooth((t - hold) / release))
    }
}

fn play(n: &Note, secs_per_beat: f32, rng: &mut Rng) -> Vec<f32> {
    let hold = n.dur * secs_per_beat;
    let hz = midi_hz(n.midi);
    let buf = |s: f32| vec![0.0f32; secs(s)];
    match n.inst {
        Inst::Box => fm_bell(hz, 1.6, 0.8, 4.0, 0.9),
        Inst::Bell => {
            let mut out = buf(3.8);
            for (k, (ratio, amp, tau)) in [(0.5, 0.5, 1.8), (1.0, 0.8, 1.3), (1.19, 0.35, 0.9), (1.5, 0.3, 0.8), (2.0, 0.45, 0.7), (2.74, 0.2, 0.4)].iter().enumerate() {
                for (i, s) in out.iter_mut().enumerate() {
                    let t = i as f32 / SR;
                    *s += (TAU * hz * ratio * t + k as f32).sin() * amp * decay(t, *tau) * 0.4;
                }
            }
            out
        }
        Inst::Pluck => {
            // Karplus-Strong: un guizzo di rumore che gira in una linea di ritardo lunga un periodo.
            let period = SR / hz;
            let len = period.floor() as usize;
            let frac = period - len as f32;
            let mut line: Vec<f32> = (0..len + 1).map(|_| rng.signed()).collect();
            for k in 1..line.len() {
                line[k] = 0.55 * line[k] + 0.45 * line[k - 1];
            }
            let mut out = buf(1.5);
            let total = out.len();
            let damp = 0.996 - (hz / 44_100.0) * 0.6;
            let mut pos = 0usize;
            let mut last = 0.0;
            for (i, s) in out.iter_mut().enumerate() {
                let a = line[pos];
                let b = line[(pos + 1) % line.len()];
                let y = a + (b - a) * (1.0 - frac);
                line[pos] = (0.5 * (y + last)) * damp;
                last = y;
                pos = (pos + 1) % line.len();
                *s = y * (1.0 - smooth((i as f32 / total as f32 - 0.7) / 0.3)) * 0.9;
            }
            out
        }
        Inst::Pad => {
            let release = 1.2;
            let mut out = buf(hold + release);
            let (mut a, mut b) = (Osc::new(rng.f32()), Osc::new(rng.f32()));
            let mut f = Svf::new(700.0, 0.7);
            for (i, s) in out.iter_mut().enumerate() {
                let t = i as f32 / SR;
                if i % 32 == 0 {
                    f.set((hz * 3.0).clamp(400.0, 1800.0) * (0.85 + 0.15 * (TAU * 0.2 * t).sin()), 0.7);
                }
                *s = f.process((a.saw(hz * 1.003) + b.saw(hz * 0.997)) * 0.5).low * asr(t, 0.6, hold, release) * 0.6;
            }
            out
        }
        Inst::Flute => {
            let release = 0.18;
            let mut out = buf(hold * 0.96 + release);
            let mut o = Osc::new(0.0);
            let mut air = Svf::new(hz * 2.0, 2.0);
            for (i, s) in out.iter_mut().enumerate() {
                let t = i as f32 / SR;
                let vib = 1.0 + 0.0045 * smooth((t - 0.25) / 0.4) * (TAU * 5.2 * t).sin();
                let p = o.sine(hz * vib);
                let breath = air.process(rng.signed()).band * (0.05 + 0.12 * decay(t, 0.05));
                *s = (p + 0.18 * p * p * p.signum() + breath) * asr(t, 0.05, hold * 0.96, release) * 0.6;
            }
            out
        }
        Inst::Organ => {
            let release = 0.12;
            let mut out = buf(hold * 0.95 + release);
            for (k, amp) in [(1.0, 0.6), (2.0, 0.35), (3.0, 0.16), (4.0, 0.14), (6.0, 0.05)] {
                let ph = rng.f32() * TAU;
                for (i, s) in out.iter_mut().enumerate() {
                    *s += (TAU * hz * k * (i as f32 / SR) + ph).sin() * amp;
                }
            }
            for (i, s) in out.iter_mut().enumerate() {
                *s *= asr(i as f32 / SR, 0.025, hold * 0.95, release) * 0.6;
            }
            out
        }
        Inst::Bass => {
            let release = 0.1;
            let mut out = buf(hold + release);
            let (mut o, mut sub) = (Osc::new(0.0), Osc::new(0.0));
            let mut f = Svf::new(600.0, 1.0);
            for (i, s) in out.iter_mut().enumerate() {
                let t = i as f32 / SR;
                if i % 16 == 0 {
                    f.set(180.0 + 900.0 * decay(t, 0.12), 1.0);
                }
                *s = (f.process(o.saw(hz)).low * 0.6 + sub.sine(hz) * 0.6) * asr(t, 0.008, hold, release) * (0.5 + 0.5 * decay(t, 0.5));
            }
            out
        }
        Inst::Lead => {
            let release = 0.12;
            let mut out = buf(hold * 0.95 + release);
            let (mut a, mut b) = (Osc::new(0.0), Osc::new(0.31));
            let mut f = Svf::new(2000.0, 1.3);
            for (i, s) in out.iter_mut().enumerate() {
                let t = i as f32 / SR;
                if i % 16 == 0 {
                    f.set(1200.0 + 2200.0 * decay(t, 0.2), 1.3);
                }
                let vib = 1.0 + 0.004 * smooth((t - 0.2) / 0.3) * (TAU * 5.8 * t).sin();
                *s = f.process(a.saw(hz * vib * 1.004) * 0.5 + b.square(hz * vib * 0.996) * 0.35).low * asr(t, 0.012, hold * 0.95, release) * 0.8;
            }
            out
        }
        Inst::Drop => {
            let mut out = buf(0.35);
            let mut ph = 0.0f32;
            for (i, s) in out.iter_mut().enumerate() {
                let t = i as f32 / SR;
                ph += hz * (0.7 + 0.5 * smooth(t / 0.06)) / SR;
                *s = (ph * TAU).sin() * decay(t, 0.07) * smooth(t / 0.003);
            }
            out
        }
        Inst::Kick | Inst::Tom => {
            let (tau, sweep) = if n.inst == Inst::Kick { (0.13, 110.0) } else { (0.2, 60.0) };
            let base = if n.inst == Inst::Kick { 46.0 } else { hz };
            let mut out = buf(0.6);
            let mut ph = 0.0f32;
            for (i, s) in out.iter_mut().enumerate() {
                let t = i as f32 / SR;
                ph += (base + sweep * decay(t, 0.03)) / SR;
                *s = (ph * TAU).sin() * decay(t, tau) + rng.signed() * decay(t, 0.003) * 0.25;
            }
            out
        }
        Inst::Snare => {
            let mut out = buf(0.3);
            let mut f = Svf::new(2300.0, 0.8);
            for (i, s) in out.iter_mut().enumerate() {
                let t = i as f32 / SR;
                *s = f.process(rng.signed()).band * decay(t, 0.08) * 1.4 + (TAU * 185.0 * t).sin() * decay(t, 0.05) * 0.5;
            }
            out
        }
        Inst::Hat => {
            let mut out = buf(0.1);
            let mut f = Svf::new(8500.0, 1.0);
            for (i, s) in out.iter_mut().enumerate() {
                *s = f.process(rng.signed()).high * decay(i as f32 / SR, 0.022);
            }
            out
        }
        Inst::Anvil => {
            let mut out = buf(0.9);
            for (i, s) in out.iter_mut().enumerate() {
                let t = i as f32 / SR;
                *s = ((TAU * hz * t).sin() * decay(t, 0.22) + (TAU * hz * 2.76 * t).sin() * decay(t, 0.12) * 0.6 + (TAU * hz * 5.4 * t).sin() * decay(t, 0.05) * 0.4) * 0.5
                    + rng.signed() * decay(t, 0.004) * 0.4;
            }
            out
        }
        Inst::Tick => {
            let mut out = buf(0.06);
            for (i, s) in out.iter_mut().enumerate() {
                let t = i as f32 / SR;
                *s = (TAU * hz * 2.0 * t).sin() * decay(t, 0.008) + rng.signed() * decay(t, 0.002) * 0.5;
            }
            out
        }
    }
}

/// Quanto di ogni strumento va al riverbero (bassi e casse restano asciutti).
fn send_of(inst: Inst) -> f32 {
    match inst {
        Inst::Bass | Inst::Kick => 0.0,
        Inst::Hat | Inst::Snare | Inst::Tom => 0.15,
        Inst::Lead | Inst::Organ | Inst::Pad => 0.35,
        _ => 0.6,
    }
}

/// Volume efficace di un tema (uguale per tutti: cambiando stanza la musica non salta di livello).
pub const TARGET_RMS: f32 = 0.115;

pub fn render_theme(name: &str, seed: u64, cancel: &AtomicBool) -> Option<Stereo> {
    let song = song(name, seed)?;
    let spb = 60.0 / song.bpm;
    let loop_n = secs(song.seconds());
    let total = loop_n + secs(6.0);
    // Le stesse note tornano spesso: si suonano una volta sola (tranne le corde, che devono variare).
    let mut played: std::collections::HashMap<(u8, i32, i32), Vec<f32>> = std::collections::HashMap::new();
    let (mut l, mut r, mut send) = (vec![0.0f32; total], vec![0.0f32; total], vec![0.0f32; total]);
    for (i, n) in song.notes.iter().enumerate() {
        if cancel.load(Ordering::Relaxed) {
            return None;
        }
        let mut rng = Rng::new(seed ^ (i as u64 + 1).wrapping_mul(0x9E37_79B9_7F4A_7C15));
        // Un filo di imprecisione umana (la batteria resta a tempo).
        let late = if matches!(n.inst, Inst::Kick | Inst::Snare | Inst::Hat | Inst::Bass | Inst::Tick) { 0.0 } else { rng.f32() * 0.008 };
        let mut fresh = || {
            let mut b = play(n, spb, &mut rng);
            fade_edges(&mut b, 0.0008, 0.01);
            b
        };
        let own;
        let b: &Vec<f32> = if n.inst == Inst::Pluck {
            own = fresh();
            &own
        } else {
            played.entry((n.inst as u8, (n.midi * 10.0) as i32, (n.dur * 100.0) as i32)).or_insert_with(fresh)
        };
        let at = secs(n.at * spb + late);
        let (gl, gr) = (((1.0 - n.pan) * 0.5).sqrt(), ((1.0 + n.pan) * 0.5).sqrt());
        let sv = send_of(n.inst) * n.vel;
        for (k, v) in b.iter().enumerate() {
            let j = at + k;
            if j >= total {
                break;
            }
            l[j] += v * gl * n.vel;
            r[j] += v * gr * n.vel;
            send[j] += v * sv;
        }
    }
    let mut rv = Reverb::new(0.8 + 0.12 * song.wet, 0.5);
    for i in 0..total {
        if i & 0x3FFF == 0 && cancel.load(Ordering::Relaxed) {
            return None;
        }
        let (a, b) = rv.process(send[i]);
        l[i] += a * song.wet * 1.3;
        r[i] += b * song.wet * 1.3;
    }
    let mut out = Stereo { l: vec![0.0; loop_n], r: vec![0.0; loop_n] };
    for i in 0..total {
        out.l[i % loop_n] += l[i];
        out.r[i % loop_n] += r[i];
    }
    remove_dc(&mut out.l);
    remove_dc(&mut out.r);
    let level = ((rms(&out.l).powi(2) + rms(&out.r).powi(2)) * 0.5).sqrt().max(1e-6);
    let g = TARGET_RMS / level;
    for v in out.l.iter_mut().chain(out.r.iter_mut()) {
        // Lineare fino a 0.6, poi si piega dolcemente: i picchi non arrivano mai a 1.
        let x = *v * g;
        let a = x.abs();
        *v = if a <= 0.6 { x } else { x.signum() * (0.6 + 0.35 * ((a - 0.6) / 0.35).tanh()) };
    }
    Some(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn render(name: &str) -> Stereo {
        render_theme(name, 11, &AtomicBool::new(false)).unwrap()
    }

    #[test]
    fn every_theme_is_clean_even_and_loops() {
        for name in THEMES {
            let s = song(name, 11).unwrap();
            assert!((35.0..52.0).contains(&s.seconds()), "{name}: {} s", s.seconds());
            let m = render(name);
            assert_eq!(m.l.len(), secs(s.seconds()));
            assert!(m.l.iter().chain(m.r.iter()).all(|v| v.is_finite() && v.abs() < 0.96), "{name}: campioni fuori scala");
            let level = ((rms(&m.l).powi(2) + rms(&m.r).powi(2)) * 0.5).sqrt();
            assert!((level - TARGET_RMS).abs() < 0.02, "{name}: volume {level}");
            let step = m.l.windows(2).map(|w| (w[1] - w[0]).abs()).fold(0.0f32, f32::max);
            assert!((m.l[0] - m.l[m.l.len() - 1]).abs() <= step + 1e-4, "{name}: giuntura udibile");
            // Mai piu' di mezzo secondo di silenzio: il loop non "cade".
            let win = secs(0.5);
            assert!(m.l.chunks(win).zip(m.r.chunks(win)).all(|(a, b)| rms(a).max(rms(b)) > 0.004), "{name}: un buco di silenzio");
        }
    }

    #[test]
    fn themes_differ_and_are_deterministic() {
        assert!(song("inesistente", 1).is_none());
        assert_eq!(render("locks").l, render("locks").l);
        let speeds: std::collections::BTreeSet<u32> = THEMES.iter().map(|n| song(n, 1).unwrap().bpm as u32).collect();
        assert_eq!(speeds.len(), THEMES.len(), "ogni tema ha il suo passo");
    }

    #[test]
    fn melodies_stay_in_key() {
        // Strumenti melodici: solo note della scala del tema (Re dorico, piu' le tinte volute: Si bemolle, Mi bemolle nei Calchi).
        for name in THEMES {
            for n in &song(name, 3).unwrap().notes {
                if matches!(n.inst, Inst::Kick | Inst::Tom | Inst::Snare | Inst::Hat | Inst::Anvil | Inst::Tick) {
                    continue;
                }
                let pc = (n.midi as i32 - 62).rem_euclid(12);
                let allowed = DORIAN.contains(&pc) || pc == 8 || (matches!(*name, "works" | "mine" | "eraser") && pc == 1);
                assert!(allowed, "{name}: nota {} fuori scala ({:?})", n.midi, n.inst);
                assert!((21.0..=103.0).contains(&n.midi), "{name}: nota {} fuori registro", n.midi);
            }
        }
    }

    #[test]
    fn strong_beats_rarely_clash_with_the_harmony() {
        // Sui battiti forti la melodia non deve stare a un semitono da una nota dell'accordo che suona nello stesso momento.
        for name in THEMES {
            let s = song(name, 3).unwrap();
            let chordal = |i: Inst| matches!(i, Inst::Pad | Inst::Organ | Inst::Bass);
            let (mut strong, mut clash) = (0, 0);
            for m in s.notes.iter().filter(|n| matches!(n.inst, Inst::Flute | Inst::Box | Inst::Lead) && n.dur >= 1.0) {
                strong += 1;
                let hit = s.notes.iter().any(|c| chordal(c.inst) && c.at <= m.at + 0.01 && c.at + c.dur > m.at + 0.01 && matches!((c.midi as i32 - m.midi as i32).rem_euclid(12), 1 | 11));
                clash += hit as i32;
            }
            assert!(strong == 0 || clash * 6 <= strong, "{name}: {clash} urti su {strong} note lunghe");
        }
    }

    #[test]
    fn the_mirror_inverts_the_motif_inside_the_scale() {
        assert!(mirror(62.0) > mirror(69.0), "cio' che saliva scende");
        for &(_, _, m) in MOTIF {
            assert!(DORIAN.contains(&((mirror(m) as i32 - 62).rem_euclid(12))));
        }
    }

    #[test]
    fn a_theme_can_be_cancelled() {
        assert!(render_theme("plaza", 1, &AtomicBool::new(true)).is_none());
    }
}
