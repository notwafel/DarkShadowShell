const src = require('fs').readFileSync(require('path').join(__dirname, '..', 'quickshell', 'rice-apps', 'CalcApp.qml'), 'utf8')
// pull the maths out of the QML and run it in node, the same text the app uses
function grab(name) {
  const m = src.match(new RegExp('function ' + name + '\\(([^)]*)\\) \\{'))
  let i = m.index + m[0].length - 1, depth = 0, j = i
  for (; j < src.length; j++) { if (src[j] === '{') depth++; else if (src[j] === '}') { depth--; if (!depth) break } }
  return src.slice(m.index, j + 1)
}
const prec = eval(src.match(/readonly property var prec: (\([^)]*\))/)[1])
const funcs = {
  sqrt: Math.sqrt, sin: Math.sin, cos: Math.cos, tan: Math.tan, log: x => Math.log10(x), ln: Math.log,
  fact: x => { let r = 1; for (let k = 2; k <= Math.floor(x); k++) r *= k; return r }
}
const body = grab('evaluate') + '\n' + grab('tokenize') + '\n' + grab('show')
const ctx = { prec, funcs, tokenize: null, show: null }
const f = new Function('prec', 'funcs', body + '\nreturn {evaluate, show}')
const { evaluate, show } = f(prec, funcs)
const cases = [['2+3', 5], ['2+3*4', 14], ['(2+3)*4', 20], ['-5+2', -3], ['2^3^2', 512], ['sqrt(16)', 4], ['10/4', 2.5],
               ['2*-3', -6], ['5!', 120], ['3+2!', 5], ['pi', Math.PI], ['sin(0)', 0], ['log(1000)', 3], ['1/3', 1/3], ['2-3-4', -5], ["-2^2", 4]]
let bad = 0
for (const [e, want] of cases) {
  const got = evaluate(e)
  if (Math.abs(got - want) > 1e-9) { console.log('FAIL', e, '=', got, 'want', want); bad++ }
}
for (const e of ['2/0', '2+', '(2+3']) {
  try { evaluate(e); console.log('FAIL: no error for', e); bad++ } catch (x) { }
}
if (show(1/3) !== '0.333333333333') { console.log('FAIL show 1/3:', show(1/3)); bad++ }
if (show(2.5) !== '2.5') { console.log('FAIL show 2.5:', show(2.5)); bad++ }
console.log(bad ? bad + ' failures' : 'calc: ok (' + cases.length + ' cases)')
process.exit(bad ? 1 : 0)
