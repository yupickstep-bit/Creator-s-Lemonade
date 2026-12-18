#!/usr/bin/env node
// Exports your saves from the old Electron build of Creator's Lemonade so the Godot version can import them.
//
// Usage (close the old game first):
//   cd tools
//   npm install
//   node export_electron_save.js
//
// It reads the old game's browser storage (Chromium keeps it in a LevelDB folder at
// %APPDATA%\Forgeborn Depths\Local Storage\leveldb), picks out every "fd-..." entry (save slots,
// progress and Vault, codex, best floors, life stats) and writes them as import.json into the
// Godot game's data folder. Then open the Godot game and press "Import old saves" on the title screen.
//
// Options:
//   --src <folder>   the leveldb folder, if it isn't in the usual place
//   --out <file>     where to write import.json (default: the Godot game's user data folder)

const fs = require('fs'), path = require('path'), os = require('os');
const { ClassicLevel } = require('classic-level');

const args = process.argv.slice(2);
const opt = (name) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : null; };
const appData = process.env.APPDATA || (process.platform === 'darwin' ? path.join(os.homedir(), 'Library', 'Application Support') : path.join(os.homedir(), '.config'));
const src = opt('--src') || path.join(appData, 'Forgeborn Depths', 'Local Storage', 'leveldb');
// Godot's user:// folder for this project on each platform
const godotUser = process.platform === 'win32' ? path.join(appData, 'Godot', 'app_userdata', "Creator's Lemonade")
  : process.platform === 'darwin' ? path.join(os.homedir(), 'Library', 'Application Support', 'Godot', 'app_userdata', "Creator's Lemonade")
  : path.join(os.homedir(), '.local', 'share', 'godot', 'app_userdata', "Creator's Lemonade");
const out = opt('--out') || path.join(godotUser, 'import.json');

// Chromium's localStorage rows: key = "_" + origin + "\0" + (0x01 + latin1 text | 0x00 + UTF-16LE text),
// value = 0x01 + latin1 text, or 0x00 + UTF-16LE text.
function decodeStr(buf) {
  if (!buf.length) return '';
  const t = buf[0], body = buf.subarray(1);
  return t === 0 ? body.toString('utf16le') : body.toString('latin1');
}

async function main() {
  if (!fs.existsSync(src)) {
    console.error('Could not find the old save folder:\n  ' + src + '\nUse --src to point at it.');
    process.exit(1);
  }
  // copy first: the old game locks the folder while it runs, and we never touch the original
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'fd-export-'));
  for (const f of fs.readdirSync(src)) if (f !== 'LOCK') fs.copyFileSync(path.join(src, f), path.join(tmp, f));
  const db = new ClassicLevel(tmp, { keyEncoding: 'buffer', valueEncoding: 'buffer', createIfMissing: false });
  const found = {};
  for await (const [k, v] of db.iterator()) {
    if (k[0] !== 0x5f) continue;               // '_' marks a localStorage row
    const z = k.indexOf(0);
    if (z < 0) continue;
    const key = decodeStr(k.subarray(z + 1));
    if (!key.startsWith('fd-')) continue;
    const text = decodeStr(v);
    try { found[key] = JSON.parse(text); } catch (_) { found[key] = text; }
  }
  await db.close();
  fs.rmSync(tmp, { recursive: true, force: true });

  const keys = Object.keys(found);
  if (!keys.length) { console.error('No Creator\'s Lemonade saves were found in that folder.'); process.exit(1); }
  fs.mkdirSync(path.dirname(out), { recursive: true });
  fs.writeFileSync(out, JSON.stringify({ from: 'electron', exported: new Date().toISOString(), keys: found }));
  const slots = keys.filter(k => /^fd-slot-\d+$/.test(k)).sort();
  console.log('Exported ' + keys.length + ' entries (' + (slots.length ? slots.join(', ') : 'no run saves') + ').');
  console.log('Wrote ' + out);
  console.log('Now open the Godot game and choose "Import old saves" on the title screen.');
}
main().catch(e => { console.error(e); process.exit(1); });
