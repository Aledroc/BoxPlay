/**
 * Pure Node.js WAV processor & open-source SFX builder for Black Lotus.
 * Zero external dependencies (no ffmpeg, no python required).
 * Reads verified CC0 / Public Domain WAV sources from scratch/sfx_sources/,
 * normalizes, trims, filters, pitch-shifts, crossfades, and writes clean
 * 16-bit PCM mono RIFF/WAVE files plus complete SOURCES/SOURCE_EDITS manifests.
 */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

const REPO = path.resolve(process.cwd());
const SRC_ROOT = 'C:\\Users\\Aledroc\\.gemini\\antigravity\\brain\\65bff936-28d5-4e79-951c-47063b7bdbcf\\scratch\\sfx_sources';
const SOUNDS = path.join(REPO, 'assets', 'sounds');
const EDITED = path.join(SOUNDS, 'edited');
const MISSION = path.join(SOUNDS, 'mission');

const TARGET_RATE = 22050;

// ---------------------------------------------------------------------------
// RIFF/WAVE Reader (PCM 8/16/24/32-bit + IEEE Float 32-bit -> mono Float32)
// ---------------------------------------------------------------------------
function readWav(filePath) {
  const buf = fs.readFileSync(filePath);
  if (buf.length < 44) throw new Error(`File too small to be WAV: ${filePath}`);
  if (buf.toString('ascii', 0, 4) !== 'RIFF' || buf.toString('ascii', 8, 12) !== 'WAVE') {
    throw new Error(`Invalid RIFF/WAVE header: ${filePath}`);
  }
  let offset = 12;
  let fmt = null;
  let dataStart = -1;
  let dataSize = 0;

  while (offset + 8 <= buf.length) {
    const id = buf.toString('ascii', offset, offset + 4);
    const size = buf.readUInt32LE(offset + 4);
    const chunkStart = offset + 8;
    if (id === 'fmt ') {
      fmt = {
        audioFormat: buf.readUInt16LE(chunkStart),
        channels: buf.readUInt16LE(chunkStart + 2),
        sampleRate: buf.readUInt32LE(chunkStart + 4),
        bitsPerSample: buf.readUInt16LE(chunkStart + 14),
      };
    } else if (id === 'data') {
      dataStart = chunkStart;
      dataSize = Math.min(size, buf.length - chunkStart);
    }
    offset = chunkStart + size + (size % 2);
  }
  if (!fmt || dataStart < 0) throw new Error(`Missing fmt/data chunk in ${filePath}`);
  const { audioFormat, channels, sampleRate, bitsPerSample } = fmt;
  const bytesPerSample = bitsPerSample / 8;
  const frameSize = channels * bytesPerSample;
  const frames = Math.floor(dataSize / frameSize);
  const mono = new Float32Array(frames);

  for (let i = 0; i < frames; i++) {
    let sum = 0;
    for (let ch = 0; ch < channels; ch++) {
      const p = dataStart + i * frameSize + ch * bytesPerSample;
      let s = 0;
      if (audioFormat === 3 && bitsPerSample === 32) {
        s = buf.readFloatLE(p);
      } else if (audioFormat === 1 && bitsPerSample === 16) {
        s = buf.readInt16LE(p) / 32768;
      } else if (audioFormat === 1 && bitsPerSample === 24) {
        let v = buf[p] | (buf[p + 1] << 8) | (buf[p + 2] << 16);
        if (v & 0x800000) v |= 0xff000000;
        s = v / 8388608;
      } else if (audioFormat === 1 && bitsPerSample === 32) {
        s = buf.readInt32LE(p) / 2147483648;
      } else if (audioFormat === 1 && bitsPerSample === 8) {
        s = (buf[p] - 128) / 128;
      } else {
        throw new Error(`Unsupported WAV format=${audioFormat} bits=${bitsPerSample} in ${filePath}`);
      }
      sum += s;
    }
    mono[i] = sum / channels;
  }
  return { samples: mono, sampleRate };
}

// ---------------------------------------------------------------------------
// RIFF/WAVE Writer (16-bit PCM mono)
// ---------------------------------------------------------------------------
function writeWav(filePath, samples, sampleRate = TARGET_RATE) {
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  const dataBytes = samples.length * 2;
  const buf = Buffer.alloc(44 + dataBytes);
  buf.write('RIFF', 0);
  buf.writeUInt32LE(36 + dataBytes, 4);
  buf.write('WAVE', 8);
  buf.write('fmt ', 12);
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20); // PCM
  buf.writeUInt16LE(1, 22); // mono
  buf.writeUInt32LE(sampleRate, 24);
  buf.writeUInt32LE(sampleRate * 2, 28);
  buf.writeUInt16LE(2, 32);
  buf.writeUInt16LE(16, 34);
  buf.write('data', 36);
  buf.writeUInt32LE(dataBytes, 40);
  for (let i = 0; i < samples.length; i++) {
    const v = Math.max(-1, Math.min(1, samples[i]));
    buf.writeInt16LE(Math.round(v * 32767), 44 + i * 2);
  }
  fs.writeFileSync(filePath, buf);
}

// ---------------------------------------------------------------------------
// DSP Helpers
// ---------------------------------------------------------------------------
function resample(samples, srcRate, dstRate) {
  if (srcRate === dstRate) return Float32Array.from(samples);
  const ratio = srcRate / dstRate;
  const outLen = Math.max(1, Math.round(samples.length / ratio));
  const out = new Float32Array(outLen);
  for (let i = 0; i < outLen; i++) {
    const pos = i * ratio;
    const i0 = Math.floor(pos);
    const i1 = Math.min(samples.length - 1, i0 + 1);
    const frac = pos - i0;
    out[i] = samples[i0] * (1 - frac) + samples[i1] * frac;
  }
  return out;
}

function highpass(samples, sampleRate, cutoffHz) {
  if (!cutoffHz || cutoffHz <= 0) return samples;
  const rc = 1 / (2 * Math.PI * cutoffHz);
  const dt = 1 / sampleRate;
  const alpha = rc / (rc + dt);
  const out = new Float32Array(samples.length);
  let prevX = samples[0] || 0;
  let prevY = 0;
  for (let i = 0; i < samples.length; i++) {
    const y = alpha * (prevY + samples[i] - prevX);
    prevX = samples[i];
    prevY = y;
    out[i] = y;
  }
  return out;
}

function lowpass(samples, sampleRate, cutoffHz) {
  if (!cutoffHz || cutoffHz >= sampleRate * 0.49) return samples;
  const rc = 1 / (2 * Math.PI * cutoffHz);
  const dt = 1 / sampleRate;
  const alpha = dt / (rc + dt);
  const out = new Float32Array(samples.length);
  let prevY = samples[0] || 0;
  for (let i = 0; i < samples.length; i++) {
    prevY = prevY + alpha * (samples[i] - prevY);
    out[i] = prevY;
  }
  return out;
}

function trimSilence(samples, threshold = 0.015) {
  let start = 0;
  while (start < samples.length - 1 && Math.abs(samples[start]) < threshold) start++;
  let end = samples.length - 1;
  while (end > start && Math.abs(samples[end]) < threshold * 0.5) end--;
  return samples.subarray(Math.max(0, start - 20), Math.min(samples.length, end + 80));
}

function fade(samples, sampleRate, fadeInMs = 2, fadeOutMs = 25) {
  const out = Float32Array.from(samples);
  const fi = Math.min(out.length, Math.round((fadeInMs / 1000) * sampleRate));
  const fo = Math.min(out.length, Math.round((fadeOutMs / 1000) * sampleRate));
  for (let i = 0; i < fi; i++) out[i] *= i / fi;
  for (let i = 0; i < fo; i++) out[out.length - 1 - i] *= i / fo;
  return out;
}

function normalize(samples, targetPeak = 0.88) {
  let peak = 0;
  for (let i = 0; i < samples.length; i++) {
    const a = Math.abs(samples[i]);
    if (a > peak) peak = a;
  }
  if (peak < 1e-5) return samples;
  const g = targetPeak / peak;
  const out = new Float32Array(samples.length);
  for (let i = 0; i < samples.length; i++) out[i] = samples[i] * g;
  return out;
}

function makeLoop(samples, sampleRate, crossfadeSec = 0.25) {
  const xf = Math.min(Math.floor(samples.length / 3), Math.round(crossfadeSec * sampleRate));
  const len = samples.length - xf;
  const out = new Float32Array(len);
  for (let i = 0; i < len; i++) out[i] = samples[i];
  for (let i = 0; i < xf; i++) {
    const t = i / xf;
    const gIn = Math.sin(t * Math.PI * 0.5);
    const gOut = Math.cos(t * Math.PI * 0.5);
    out[i] = samples[i] * gIn + samples[len + i] * gOut;
  }
  return out;
}

function sha256(filePath) {
  return crypto.createHash('sha256').update(fs.readFileSync(filePath)).digest('hex');
}

// ---------------------------------------------------------------------------
// Source Catalog (all verified CC0 / Public Domain from OpenGameArt)
// ---------------------------------------------------------------------------
const srcCache = new Map();
function loadSource(relPath) {
  const full = path.join(SRC_ROOT, relPath);
  if (!srcCache.has(full)) {
    srcCache.set(full, { ...readWav(full), sha256: sha256(full), full });
  }
  return srcCache.get(full);
}

const META = {
  pistol22: { file: '22_Pistol.wav', url: 'https://opengameart.org/content/gunshots', license: 'CC0-1.0', title: '22 Pistol gunshot' },
  magnum22: { file: '22_Magnum.wav', url: 'https://opengameart.org/content/gunshots', license: 'CC0-1.0', title: '22 Magnum gunshot' },
  blackpowder: { file: 'Black_Powder.wav', url: 'https://opengameart.org/content/gunshots', license: 'CC0-1.0', title: 'Black Powder blast' },
  unknown_gun: { file: 'Unkown.wav', url: 'https://opengameart.org/content/gunshots', license: 'CC0-1.0', title: 'Firearm gunshot' },
  clipload1: { file: 'reloads/clipload1.wav', url: 'https://opengameart.org/content/gun-reload-sound-effects', license: 'CC0-1.0', title: 'Gun Reload clipload1 (BMacZero)' },
  clipload2: { file: 'reloads/clipload2.wav', url: 'https://opengameart.org/content/gun-reload-sound-effects', license: 'CC0-1.0', title: 'Gun Reload clipload2 (BMacZero)' },
  singlebullet: { file: 'reloads/singlebullet1.wav', url: 'https://opengameart.org/content/gun-reload-sound-effects', license: 'CC0-1.0', title: 'Single bullet reload (BMacZero)' },
  shotguncock: { file: 'shotguncock_0.wav', url: 'https://opengameart.org/content/gun-reload-sound-effects', license: 'CC0-1.0', title: 'Shotgun cock/pump' },
  gunreload1: { file: 'gunreload1.wav', url: 'https://opengameart.org/content/gun-reload-sounds', license: 'CC0-1.0', title: 'Gun reload 1' },
  ar_reload: { file: 'assaultriflereload1_0.wav', url: 'https://opengameart.org/content/gun-reload-sounds', license: 'CC0-1.0', title: 'Assault rifle reload' },
  explosion: { file: 'explosion.wav', url: 'https://opengameart.org/content/explosion-0', license: 'CC0-1.0', title: 'Explosion' },
  muffled_exp: { file: 'NenadSimic_Muffled_Distant_Explosion.wav', url: 'https://opengameart.org/content/muffled-distant-explosion', license: 'CC0-1.0', title: 'Muffled Distant Explosion (NenadSimic)' },
  engine: { file: 'generic_car_startengine.wav', url: 'https://opengameart.org/content/car-engine-start-01', license: 'CC0-1.0', title: 'Car engine loop/start' },
  radio_noise: { file: 'radio_noise_loop.wav', url: 'https://opengameart.org/content/radio-noise-1', license: 'CC0-1.0', title: 'Radio noise loop' },
  static1: { file: 'static1.wav', url: 'https://opengameart.org/content/frequency-static-sound-effects', license: 'CC0-1.0', title: 'Frequency static 1' },
  static2: { file: 'static2.wav', url: 'https://opengameart.org/content/frequency-static-sound-effects', license: 'CC0-1.0', title: 'Frequency static 2' },
  eq_clicks: { file: 'equipment_clicks3.wav', url: 'https://opengameart.org/content/equipment-clicks-iii', license: 'CC0-1.0', title: 'Equipment clicks III' },
  zombie_pain: { file: 'zombie_pain.wav', url: 'https://opengameart.org/content/zombie-pain', license: 'CC0-1.0', title: 'Zombie pain' },
  ghost1: { file: 'qubodup_GhostMoans_extracted/qubodup-GhostMoans/wav/qubodup-GhostMoan01.wav', url: 'https://opengameart.org/content/ghost-monster-voice-moaning-growling', license: 'CC0-1.0', title: 'Ghost/Monster moan 1 (qubodup)' },
  ghost2: { file: 'qubodup_GhostMoans_extracted/qubodup-GhostMoans/wav/qubodup-GhostMoan02.wav', url: 'https://opengameart.org/content/ghost-monster-voice-moaning-growling', license: 'CC0-1.0', title: 'Ghost/Monster moan 2 (qubodup)' },
  ghost3: { file: 'qubodup_GhostMoans_extracted/qubodup-GhostMoans/wav/qubodup-GhostMoan03.wav', url: 'https://opengameart.org/content/ghost-monster-voice-moaning-growling', license: 'CC0-1.0', title: 'Ghost/Monster moan 3 (qubodup)' },
  ghost4: { file: 'qubodup_GhostMoans_extracted/qubodup-GhostMoans/wav/qubodup-GhostMoan04.wav', url: 'https://opengameart.org/content/ghost-monster-voice-moaning-growling', license: 'CC0-1.0', title: 'Ghost/Monster moan 4 (qubodup)' },
  ghost5: { file: 'qubodup_GhostMoans_extracted/qubodup-GhostMoans/wav/qubodup-GhostMoan05.wav', url: 'https://opengameart.org/content/ghost-monster-voice-moaning-growling', license: 'CC0-1.0', title: 'Ghost/Monster moan 5 (qubodup)' },
};
for (let i = 1; i <= 17; i++) {
  META[`monster${i}`] = {
    file: `monster_sfx_pack_2_extracted/monster_sfx_pack_2/monster-${i}.wav`,
    url: 'https://opengameart.org/content/monster-sound-effects-2',
    license: 'CC0-1.0',
    title: `Monster SFX pack 2 #${i}`,
  };
}

function resolveAvailable(preferredKeys) {
  for (const k of preferredKeys) {
    const m = META[k];
    if (m && fs.existsSync(path.join(SRC_ROOT, m.file)) && fs.statSync(path.join(SRC_ROOT, m.file)).size > 256) {
      return k;
    }
  }
  throw new Error(`No available source for keys: ${preferredKeys.join(', ')}`);
}

function processCue(spec) {
  const key = resolveAvailable(Array.isArray(spec.src) ? spec.src : [spec.src]);
  const meta = META[key];
  const src = loadSource(meta.file);
  let samples = src.samples;
  if (spec.trim !== false) samples = trimSilence(samples, spec.trimThresh ?? 0.012);
  if (spec.startSec) {
    const s = Math.min(samples.length - 1, Math.round(spec.startSec * src.sampleRate));
    samples = samples.subarray(s);
  }
  if (spec.durSec) {
    const len = Math.min(samples.length, Math.max(1, Math.round(spec.durSec * src.sampleRate)));
    samples = samples.subarray(0, len);
  }
  const rate = spec.rate ?? 1.0;
  samples = resample(samples, src.sampleRate * rate, TARGET_RATE);
  if (spec.hp) samples = highpass(samples, TARGET_RATE, spec.hp);
  if (spec.lp) samples = lowpass(samples, TARGET_RATE, spec.lp);
  if (spec.loop) {
    samples = makeLoop(samples, TARGET_RATE, spec.crossfadeSec ?? 0.25);
  } else {
    samples = fade(samples, TARGET_RATE, spec.fadeInMs ?? 2, spec.fadeOutMs ?? 25);
  }
  samples = normalize(samples, spec.peak ?? 0.88);
  return { samples, meta, sha256: src.sha256 };
}

// ---------------------------------------------------------------------------
// Cue Recipes
// ---------------------------------------------------------------------------
const RECIPES = {
  // --- Weapons: Rifles ---
  'Weapon.m16a1.Fire.wav': { src: ['unknown_gun', 'magnum22'], durSec: 0.34, rate: 1.05, hp: 70, lp: 9500, peak: 0.9 },
  'Weapon.ak47.Fire.wav': { src: ['blackpowder', 'unknown_gun'], durSec: 0.38, rate: 0.92, hp: 55, lp: 8200, peak: 0.9 },
  'Weapon.xm177.Fire.wav': { src: ['unknown_gun', 'magnum22'], durSec: 0.30, rate: 1.18, hp: 100, lp: 9800, peak: 0.88 },
  'Weapon.m14.Fire.wav': { src: ['magnum22', 'blackpowder'], durSec: 0.42, rate: 0.88, hp: 50, lp: 8500, peak: 0.9 },
  'Weapon.m1_carbine.Fire.wav': { src: ['pistol22', 'magnum22'], durSec: 0.28, rate: 1.08, hp: 85, lp: 9000, peak: 0.86 },
  'Weapon.m21.Fire.wav': { src: ['magnum22', 'blackpowder'], durSec: 0.50, rate: 0.82, hp: 45, lp: 8000, peak: 0.9 },
  // --- Weapons: SMGs / LMGs ---
  'Weapon.m3_grease_gun.Fire.wav': { src: ['pistol22', 'unknown_gun'], durSec: 0.24, rate: 0.82, hp: 60, lp: 5800, peak: 0.85 },
  'Weapon.m60.Fire.wav': { src: ['blackpowder', 'unknown_gun'], durSec: 0.40, rate: 0.80, hp: 48, lp: 7400, peak: 0.92 },
  'Weapon.UZI.Fire.wav': { src: ['pistol22', 'unknown_gun'], durSec: 0.20, rate: 1.22, hp: 105, lp: 9000, peak: 0.84 },
  // --- Weapons: Shotguns ---
  'Weapon.ithaca_37.Fire.wav': { src: ['blackpowder', 'explosion'], durSec: 0.55, rate: 0.78, hp: 42, lp: 7200, peak: 0.94 },
  'Weapon.tunnel_rat.Fire.wav': { src: ['blackpowder', 'magnum22'], durSec: 0.42, rate: 0.95, hp: 65, lp: 8200, peak: 0.9 },
  'Weapon.ShotGun.Fire.wav': { src: ['blackpowder', 'explosion'], durSec: 0.58, rate: 0.75, hp: 40, lp: 7500, peak: 0.94 },
  // --- Weapons: Pistols / Revolvers ---
  'Weapon.m1911.Fire.wav': { src: ['pistol22', 'magnum22'], durSec: 0.28, rate: 0.96, hp: 85, lp: 8800, peak: 0.88 },
  'Weapon.sw_model_10.Fire.wav': { src: ['magnum22', 'pistol22'], durSec: 0.34, rate: 0.90, hp: 70, lp: 8500, peak: 0.9 },
  'Weapon.Pistol.Fire.wav': { src: ['pistol22', 'magnum22'], durSec: 0.30, rate: 1.0, hp: 80, lp: 8800, peak: 0.88 },
  // --- Weapons: Launchers / Heavy ---
  'Weapon.blooper_m79.Fire.wav': { src: ['muffled_exp', 'blackpowder'], durSec: 0.48, rate: 0.85, hp: 40, lp: 3800, peak: 0.9 },
  'Weapon.m79_thumper.Fire.wav': { src: ['muffled_exp', 'blackpowder'], durSec: 0.52, rate: 0.92, hp: 45, lp: 4600, peak: 0.9 },
  'Weapon.m67_recoilless.Fire.wav': { src: ['explosion', 'muffled_exp', 'blackpowder'], durSec: 0.85, rate: 0.82, hp: 38, lp: 6500, peak: 0.93 },
  'Weapon.m72_law.Fire.wav': { src: ['explosion', 'muffled_exp', 'blackpowder'], durSec: 0.75, rate: 1.05, hp: 50, lp: 7000, peak: 0.92 },
  'Weapon.Rocket.Fire.wav': { src: ['explosion', 'muffled_exp', 'blackpowder'], durSec: 0.80, rate: 0.90, hp: 40, lp: 6800, peak: 0.92 },
  'Shot.Rocket.Fire.wav': { src: ['muffled_exp', 'blackpowder'], durSec: 0.65, rate: 1.02, hp: 48, lp: 6200, peak: 0.88 },
  'Weapon.Railgun.Fire.wav': { src: ['static1', 'magnum22', 'unknown_gun'], durSec: 0.42, rate: 1.35, hp: 180, lp: 9800, peak: 0.9 },
  // --- Weapons: Special / Tactical / Throwables ---
  'Weapon.flamethrower_m2a1.Fire.wav': { src: ['radio_noise', 'static1'], durSec: 0.32, rate: 0.55, hp: 110, lp: 2800, peak: 0.72 },
  'Weapon.flare_gun.Fire.wav': { src: ['magnum22', 'pistol22'], durSec: 0.46, rate: 1.15, hp: 220, lp: 5800, peak: 0.8 },
  'Weapon.crossbow.Fire.wav': { src: ['clipload1', 'singlebullet'], durSec: 0.18, rate: 0.88, hp: 160, lp: 4500, peak: 0.78 },
  'Weapon.m26.Fire.wav': { src: ['clipload2', 'singlebullet'], durSec: 0.16, rate: 1.05, hp: 190, lp: 5000, peak: 0.78 },
  'Weapon.m18_smoke.Fire.wav': { src: ['clipload2', 'singlebullet'], durSec: 0.18, rate: 0.94, hp: 140, lp: 4200, peak: 0.75 },
  'Weapon.m34_wp.Fire.wav': { src: ['clipload1', 'singlebullet'], durSec: 0.16, rate: 1.12, hp: 210, lp: 5200, peak: 0.78 },
  'Weapon.claymore.Fire.wav': { src: ['shotguncock', 'clipload1'], durSec: 0.24, rate: 0.92, hp: 150, lp: 4600, peak: 0.82 },
  'Weapon.dynamite.Fire.wav': { src: ['singlebullet', 'clipload2'], durSec: 0.22, rate: 0.82, hp: 120, lp: 3800, peak: 0.8 },
  // --- Reloads & Dry Fire ---
  'Weapon.Empty.Click.wav': { src: ['eq_clicks', 'clipload2'], durSec: 0.08, rate: 1.25, hp: 600, lp: 7500, peak: 0.75 },
  'Weapon.Reload.Start.wav': { src: ['clipload1'], durSec: 0.18, rate: 1.0, hp: 220, lp: 7500, peak: 0.82 },
  'Weapon.Reload.Finish.wav': { src: ['clipload2'], durSec: 0.22, rate: 1.0, hp: 220, lp: 7500, peak: 0.84 },
  'Weapon.Reload.rifle.Start.wav': { src: ['ar_reload', 'clipload1'], durSec: 0.24, rate: 1.0, hp: 200, lp: 7200, peak: 0.82 },
  'Weapon.Reload.rifle.Finish.wav': { src: ['shotguncock', 'clipload2'], durSec: 0.26, rate: 1.12, hp: 220, lp: 7500, peak: 0.84 },
  'Weapon.Reload.heavy.Start.wav': { src: ['gunreload1', 'clipload1'], durSec: 0.28, rate: 0.82, hp: 140, lp: 5800, peak: 0.84 },
  'Weapon.Reload.heavy.Finish.wav': { src: ['shotguncock', 'clipload2'], durSec: 0.30, rate: 0.78, hp: 140, lp: 5800, peak: 0.86 },
  'Weapon.Reload.sidearm.Start.wav': { src: ['clipload1'], durSec: 0.16, rate: 1.15, hp: 260, lp: 7800, peak: 0.8 },
  'Weapon.Reload.sidearm.Finish.wav': { src: ['clipload2'], durSec: 0.18, rate: 1.18, hp: 280, lp: 7800, peak: 0.82 },
  'Weapon.Reload.throwable.Start.wav': { src: ['singlebullet'], durSec: 0.18, rate: 1.05, hp: 220, lp: 6500, peak: 0.78 },
  'Weapon.Reload.throwable.Finish.wav': { src: ['clipload2'], durSec: 0.18, rate: 0.96, hp: 240, lp: 6500, peak: 0.8 },
  // --- Explosions, Impacts & Objects ---
  'Effect.Explosion.wav': { src: ['explosion', 'muffled_exp', 'blackpowder'], durSec: 1.6, rate: 1.0, hp: 32, lp: 8500, peak: 0.95 },
  'Object.Mine.Detonate.wav': { src: ['explosion', 'muffled_exp', 'blackpowder'], durSec: 1.25, rate: 0.92, hp: 35, lp: 7800, peak: 0.94 },
  'Weapon.Mine.Place.wav': { src: ['shotguncock', 'clipload1'], durSec: 0.25, rate: 0.85, hp: 130, lp: 5200, peak: 0.82 },
  'Object.Barrel.Place.wav': { src: ['monster10', 'shotguncock'], durSec: 0.28, rate: 0.72, hp: 80, lp: 3200, peak: 0.86 },
  'Object.Pickup.wav': { src: ['singlebullet', 'clipload1'], durSec: 0.18, rate: 1.18, hp: 300, lp: 7500, peak: 0.78 },
  'Shot.Grenade.Bounce.wav': { src: ['singlebullet', 'clipload2'], durSec: 0.14, rate: 1.25, hp: 280, lp: 5600, peak: 0.74 },
  'Shot.HitWall.1.wav': { src: ['clipload2', 'singlebullet'], durSec: 0.12, rate: 0.95, hp: 180, lp: 5400, peak: 0.76 },
  'Shot.HitWall.2.wav': { src: ['clipload1', 'singlebullet'], durSec: 0.11, rate: 1.18, hp: 220, lp: 6200, peak: 0.76 },
  'Shot.HitWall.3.wav': { src: ['singlebullet', 'clipload2'], durSec: 0.13, rate: 0.82, hp: 150, lp: 4800, peak: 0.74 },
  // --- Creatures, Zombies & Player ---
  'Creature.Zombie.Ambience.1.wav': { src: ['ghost1', 'monster1'], durSec: 1.4, rate: 0.92, hp: 90, lp: 4200, peak: 0.76 },
  'Creature.Zombie.Ambience.2.wav': { src: ['ghost2', 'monster2'], durSec: 1.6, rate: 0.88, hp: 90, lp: 4200, peak: 0.76 },
  'Creature.Zombie.Ambience.3.wav': { src: ['ghost3', 'monster3'], durSec: 1.5, rate: 0.95, hp: 90, lp: 4200, peak: 0.76 },
  'Creature.Zombie.Ambience.4.wav': { src: ['ghost4', 'monster4'], durSec: 1.4, rate: 0.85, hp: 90, lp: 4200, peak: 0.76 },
  'Creature.Zombie.Attack.wav': { src: ['monster5', 'monster6'], durSec: 0.55, rate: 1.0, hp: 85, lp: 5600, peak: 0.88 },
  'Creature.Zombie.Hit.wav': { src: ['zombie_pain', 'monster7'], durSec: 0.38, rate: 1.05, hp: 110, lp: 4800, peak: 0.82 },
  'Creature.Acid.Cast.wav': { src: ['monster8', 'monster9'], durSec: 0.42, rate: 0.90, hp: 140, lp: 3800, peak: 0.8 },
  'Creature.Spitter.Cast.wav': { src: ['monster9', 'monster11'], durSec: 0.32, rate: 1.15, hp: 180, lp: 4400, peak: 0.8 },
  'Creature.Devil.Cast.wav': { src: ['monster12', 'monster13'], durSec: 0.52, rate: 0.82, hp: 70, lp: 4200, peak: 0.88 },
  'Creature.Screamer.Cast.wav': { src: ['ghost5', 'monster14'], durSec: 1.1, rate: 1.25, hp: 200, lp: 6800, peak: 0.86 },
  'Creature.Crawl.wav': { src: ['monster15', 'monster10'], durSec: 0.28, rate: 0.78, hp: 90, lp: 1800, peak: 0.62 },
  'Creature.Limb.Lost.wav': { src: ['monster16', 'monster17'], durSec: 0.36, rate: 0.85, hp: 100, lp: 2800, peak: 0.8 },
  'Creature.HitFloor.wav': { src: ['monster17', 'monster10'], durSec: 0.32, rate: 0.75, hp: 75, lp: 2600, peak: 0.82 },
  'Creature.Footstep.Dry.wav': { src: ['monster10', 'clipload2'], durSec: 0.14, rate: 0.90, hp: 110, lp: 2000, peak: 0.58 },
  'Creature.Footstep.Wet.wav': { src: ['monster15', 'clipload1'], durSec: 0.14, rate: 0.75, hp: 120, lp: 1600, peak: 0.54 },
  'Creature.Player.Scream.1.wav': { src: ['monster1', 'ghost1'], durSec: 0.65, rate: 1.22, hp: 120, lp: 6800, peak: 0.86 },
  'Creature.Player.Scream.2.wav': { src: ['monster2', 'ghost5'], durSec: 0.55, rate: 1.32, hp: 130, lp: 7000, peak: 0.84 },
  // --- Stratagems & UI ---
  'Stratagem.Radio.wav': { src: ['static1', 'radio_noise'], durSec: 0.22, rate: 1.0, hp: 450, lp: 3800, peak: 0.68 },
  'Stratagem.Beacon.wav': { src: ['clipload2', 'singlebullet'], durSec: 0.20, rate: 1.28, hp: 320, lp: 6200, peak: 0.8 },
  'Stratagem.Arrival.wav': { src: ['muffled_exp', 'explosion', 'blackpowder'], durSec: 1.1, rate: 0.85, hp: 42, lp: 3200, peak: 0.86 },
  'Stratagem.Drop.Air.wav': { src: ['muffled_exp', 'blackpowder'], durSec: 0.9, rate: 0.95, hp: 45, lp: 4000, peak: 0.84 },
  'Stratagem.Drop.Heavy.wav': { src: ['muffled_exp', 'blackpowder'], durSec: 0.6, rate: 0.70, hp: 38, lp: 2600, peak: 0.9 },
  'CLICK.wav': { src: ['eq_clicks', 'clipload2'], durSec: 0.08, rate: 1.05, hp: 420, lp: 6800, peak: 0.72 },
};

// ---------------------------------------------------------------------------
// Execute Build
// ---------------------------------------------------------------------------
const editsManifest = {};
const rootManifest = {};

for (const [name, spec] of Object.entries(RECIPES)) {
  const { samples, meta, sha256: hash } = processCue(spec);
  const editedPath = path.join(EDITED, name);
  writeWav(editedPath, samples, TARGET_RATE);
  editsManifest[name] = {
    source_title: meta.title,
    source_file: path.basename(meta.file),
    source_url: meta.url,
    license: meta.license,
    source_sha256: hash,
    rate_scale: spec.rate ?? 1.0,
    duration_sec: Number((samples.length / TARGET_RATE).toFixed(3)),
  };
  // Mirror to root assets/sounds/<name> if a legacy root file exists so no old Flash WAV can ever leak
  const rootPath = path.join(SOUNDS, name);
  if (fs.existsSync(rootPath)) {
    writeWav(rootPath, samples, TARGET_RATE);
    rootManifest[name] = editsManifest[name];
  }
}

// Root-only: jeep_engine_loop.wav (seamless crossfaded loop for VehicleAudio)
{
  const engineRes = processCue({ src: ['engine'], trim: false, durSec: 2.6, rate: 0.9, hp: 40, lp: 4800, loop: true, crossfadeSec: 0.25, peak: 0.84 });
  writeWav(path.join(SOUNDS, 'jeep_engine_loop.wav'), engineRes.samples, TARGET_RATE);
  rootManifest['jeep_engine_loop.wav'] = {
    source_title: engineRes.meta.title,
    source_file: path.basename(engineRes.meta.file),
    source_url: engineRes.meta.url,
    license: engineRes.meta.license,
    source_sha256: engineRes.sha256,
    loop: true,
    duration_sec: Number((engineRes.samples.length / TARGET_RATE).toFixed(3)),
  };
}

// Root-only: World.End.wav
{
  const weRes = processCue({ src: ['muffled_exp', 'explosion', 'blackpowder'], durSec: 1.8, rate: 0.78, hp: 35, lp: 4500, peak: 0.88 });
  writeWav(path.join(SOUNDS, 'World.End.wav'), weRes.samples, TARGET_RATE);
  rootManifest['World.End.wav'] = {
    source_title: weRes.meta.title,
    source_file: path.basename(weRes.meta.file),
    source_url: weRes.meta.url,
    license: weRes.meta.license,
    source_sha256: weRes.sha256,
    duration_sec: Number((weRes.samples.length / TARGET_RATE).toFixed(3)),
  };
}

// Mission cues (preserve departure.wav and approach/landing/boarding entries)
const missionManifestPath = path.join(MISSION, 'SOURCES.json');
const missionManifest = fs.existsSync(missionManifestPath)
  ? JSON.parse(fs.readFileSync(missionManifestPath, 'utf8'))
  : {};
const MISSION_RECIPES = {
  'task_open.wav': { src: ['static1', 'radio_noise'], durSec: 0.32, rate: 1.0, hp: 380, lp: 4200, peak: 0.7 },
  'task_progress.wav': { src: ['eq_clicks', 'clipload2'], durSec: 0.14, rate: 1.15, hp: 420, lp: 6400, peak: 0.72 },
  'task_complete.wav': { src: ['singlebullet', 'clipload1'], durSec: 0.34, rate: 1.25, hp: 280, lp: 7200, peak: 0.8 },
  'task_failure.wav': { src: ['clipload1', 'eq_clicks'], durSec: 0.42, rate: 0.72, hp: 140, lp: 3400, peak: 0.78 },
};
for (const [name, spec] of Object.entries(MISSION_RECIPES)) {
  const { samples, meta, sha256: hash } = processCue(spec);
  writeWav(path.join(MISSION, name), samples, TARGET_RATE);
  missionManifest[name] = {
    source_title: meta.title,
    source_file: path.basename(meta.file),
    source_url: meta.url,
    license: meta.license,
    source_sha256: hash,
    duration_sec: Number((samples.length / TARGET_RATE).toFixed(3)),
  };
}

fs.writeFileSync(path.join(EDITED, 'SOURCE_EDITS.json'), JSON.stringify(editsManifest, null, 2));
fs.writeFileSync(path.join(SOUNDS, 'SOURCES.json'), JSON.stringify(rootManifest, null, 2));
fs.writeFileSync(missionManifestPath, JSON.stringify(missionManifest, null, 2));

console.log(`Built ${Object.keys(editsManifest).length} edited WAVs, ${Object.keys(rootManifest).length} root WAVs, ${Object.keys(MISSION_RECIPES).length} mission WAVs.`);
