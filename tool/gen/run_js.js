// Runs JavaScript snippets in a sandbox and prints what each one logged.
// Input (stdin): a JSON list of code strings. Output: a JSON list where each
// entry is the logged text, "Error" for a thrown error, or null for a timeout.
const vm = require('vm');

let input = '';
process.stdin.on('data', (d) => (input += d));
process.stdin.on('end', () => {
  const codes = JSON.parse(input);
  const out = codes.map((code) => {
    const lines = [];
    const fmt = (v) =>
      typeof v === 'string' ? v : Array.isArray(v) ? JSON.stringify(v) : String(v);
    const ctx = {
      console: { log: (...a) => lines.push(a.map(fmt).join(' ')) },
      Math, JSON, parseInt, parseFloat, Number, String, Boolean, Array, Object, Set, Map, isNaN,
    };
    try {
      vm.runInNewContext(code, ctx, { timeout: 50 });
      return lines.join('\n').trimEnd();
    } catch (e) {
      if (e && e.code === 'ERR_SCRIPT_EXECUTION_TIMEOUT') return null;
      return 'Error';
    }
  });
  process.stdout.write(JSON.stringify(out));
});
