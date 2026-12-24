// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

// Builds assets/data/exercises.json from GymMane 2.7.0's Dart catalog.
//
// The reference catalog is a const Dart list; importing it would drag in its
// localization layer, so this script reads the literal entries instead. It
// keeps only the fields the GymFi picker and detail sheet show, and adds the
// logging mode the reference works out at runtime.
//
// usage: node tools/build-catalog.mjs <path-to-exercise_catalog.dart>

import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';

const source = process.argv[2];
if (!source) {
  console.error('usage: node tools/build-catalog.mjs <exercise_catalog.dart>');
  process.exit(2);
}

const src = readFileSync(source, 'utf8');

function readSingle(text, key) {
  const at = new RegExp(`\\b${key}:`).exec(text);
  if (!at) return '';
  let i = at.index + at[0].length;
  while (i < text.length && text[i] !== "'" && text[i] !== '"') i += 1;
  if (i >= text.length) return '';
  const quote = text[i];
  let buf = '';
  i += 1;
  while (i < text.length) {
    const ch = text[i];
    if (ch === '\\') {
      buf += text[i + 1] === 'n' ? ' ' : text[i + 1];
      i += 2;
      continue;
    }
    if (ch === quote) break;
    buf += ch;
    i += 1;
  }
  return buf;
}

function readList(text, key) {
  const start = text.indexOf(`${key}: [`);
  if (start < 0) return [];
  let i = start + key.length + 3;
  const out = [];
  while (i < text.length) {
    const ch = text[i];
    if (ch === ']') break;
    if (ch === "'" || ch === '"') {
      const quote = ch;
      let j = i + 1;
      let buf = '';
      while (j < text.length) {
        if (text[j] === '\\') {
          buf += text[j + 1] === 'n' ? ' ' : text[j + 1];
          j += 2;
          continue;
        }
        if (text[j] === quote) break;
        buf += text[j];
        j += 1;
      }
      out.push(buf.replace(/\s+/g, ' ').trim());
      i = j + 1;
      continue;
    }
    i += 1;
  }
  return out.filter(Boolean);
}

const TIME_WORDS =
  /\b(plank|hold|hang|running|run|jog|incline walk|walking|walk|sprint|swim|jump rope|stretch|carry|bike|cycling|cycle|treadmill|elliptical|rowing machine|stair|sled)\b/i;

const chunks = src.split(/\n {2}Exercise\(/).slice(1);
const exercises = [];
for (const raw of chunks) {
  const body = raw.split(/\n {2}\),/)[0];
  const id = readSingle(body, 'id');
  const name = readSingle(body, 'name');
  const primary = readSingle(body, 'primary');
  if (!id || !name || !primary) {
    console.error(`skipped an entry near: ${body.slice(0, 80)}`);
    process.exit(1);
  }
  const kind = readSingle(body, 'kind');
  const declared = readSingle(body, 'mode');
  const mode =
    declared === 'cardio' || declared === 'time'
      ? 'time'
      : kind === 'cardio' || TIME_WORDS.test(name)
        ? 'time'
        : 'reps';
  exercises.push({
    id,
    name,
    primary,
    secondary: readList(body, 'secondary'),
    equipment: readSingle(body, 'equipment') || 'Bodyweight',
    difficulty: readSingle(body, 'difficulty') || 'Beginner',
    art: readSingle(body, 'art'),
    mode,
    steps: readList(body, 'steps'),
  });
}

const out = resolve(process.argv[3] ?? 'assets/data/exercises.json');
mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, JSON.stringify(exercises), 'utf8');
console.log(`${exercises.length} exercises written to ${out}`);
