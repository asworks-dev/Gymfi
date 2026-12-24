// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

// Verifies the shipped exercise library. Fails when the asset is missing,
// short, malformed, or points at an animation file that is not bundled.
//
// usage: node tools/catalog-check.mjs

import { readFileSync, existsSync } from 'node:fs';
import { join } from 'node:path';

const file = 'assets/data/exercises.json';
if (!existsSync(file)) {
  console.error(`missing ${file}`);
  process.exit(1);
}

const list = JSON.parse(readFileSync(file, 'utf8'));
const problems = [];
const ids = new Set();
const muscles = new Set([
  'chest', 'shoulders', 'biceps', 'abdomen', 'obliques', 'quads', 'forearm',
  'trapezius', 'back', 'lowerback', 'triceps', 'glutes', 'hamstrings', 'calves',
]);

if (!Array.isArray(list) || list.length < 450) {
  problems.push(`expected at least 450 exercises, found ${list.length}`);
}

for (const e of list) {
  for (const field of ['id', 'name', 'primary', 'equipment', 'difficulty', 'mode']) {
    if (typeof e[field] !== 'string' || e[field].length === 0) {
      problems.push(`${e.id ?? '?'} has no ${field}`);
    }
  }
  if (ids.has(e.id)) problems.push(`duplicate id ${e.id}`);
  ids.add(e.id);
  if (!muscles.has(e.primary)) problems.push(`${e.name} has unknown muscle ${e.primary}`);
  for (const m of e.secondary ?? []) {
    if (!muscles.has(m)) problems.push(`${e.name} has unknown secondary ${m}`);
  }
  if (!['reps', 'time', 'distance'].includes(e.mode)) {
    problems.push(`${e.name} has unknown mode ${e.mode}`);
  }
  if (e.art && !existsSync(join('assets/art', `${e.art}.txt`))) {
    problems.push(`${e.name} points at a missing animation (${e.art})`);
  }
}

const withArt = list.filter((e) => e.art).length;
const withSteps = list.filter((e) => (e.steps ?? []).length > 0).length;

if (problems.length > 0) {
  console.error(problems.slice(0, 20).join('\n'));
  console.error(`${problems.length} problem(s)`);
  process.exit(1);
}

console.log(`catalog check passed — ${list.length} exercises, ${withArt} animations, ${withSteps} with steps`);
