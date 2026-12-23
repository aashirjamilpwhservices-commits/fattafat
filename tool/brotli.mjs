// Writes a Brotli level 11 copy (name.br) next to each JS, wasm and font file
// in the given folder. The originals stay as the fallback for browsers that
// don't send "Accept-Encoding: br". Already compressed files are skipped, so
// nothing is compressed twice. Usage: node tool/brotli.mjs build/web/v1.2.0
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { brotliCompressSync, constants } from 'node:zlib';

const dir = process.argv[2];
if (!dir) {
  console.error('Usage: node tool/brotli.mjs <folder>');
  process.exit(1);
}
const wanted = /\.(js|mjs|wasm|ttf|otf|json)$/;
let before = 0;
let after = 0;

function walk(d) {
  for (const name of readdirSync(d)) {
    const path = join(d, name);
    if (statSync(path).isDirectory()) {
      walk(path);
    } else if (wanted.test(name) && !name.endsWith('.br')) {
      const data = readFileSync(path);
      if (data.length < 1024) continue;
      const text = /\.(js|mjs|json)$/.test(name);
      const out = brotliCompressSync(data, {
        params: {
          [constants.BROTLI_PARAM_QUALITY]: 11,
          [constants.BROTLI_PARAM_MODE]: text ? constants.BROTLI_MODE_TEXT : constants.BROTLI_MODE_GENERIC,
          [constants.BROTLI_PARAM_SIZE_HINT]: data.length,
        },
      });
      writeFileSync(path + '.br', out);
      before += data.length;
      after += out.length;
    }
  }
}

walk(dir);
const kb = (n) => `${Math.round(n / 1024)} KB`;
console.log(`Brotli: ${kb(before)} -> ${kb(after)}`);
