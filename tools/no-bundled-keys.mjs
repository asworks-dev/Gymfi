// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import { readFileSync } from 'node:fs';

// Guards the public source tree against shipping a compiled-in API key.
// No live key is stored in this file or in lib/config/keys.dart.
const source = readFileSync(new URL('../lib/config/keys.dart', import.meta.url), 'utf8');
const defaults = [...source.matchAll(/defaultValue:\s*'([^']*)'/g)];
if (defaults.some((match) => match[1].trim().length > 0)) {
  console.error('bundled key found in a defaultValue');
  process.exit(1);
}
const hardcoded = [...source.matchAll(/['"][A-Za-z0-9_-]{28,}['"]/g)].filter(
  (match) => !/^['"](USDA_API_KEY|SPOONACULAR_API_KEY)['"]$/.test(match[0]),
);
if (hardcoded.length > 0) {
  console.error('long literal found in keys.dart');
  process.exit(1);
}
console.log('no bundled keys');
