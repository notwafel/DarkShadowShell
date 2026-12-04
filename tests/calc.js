// tests/calc.js: the Calculator's maths — the parser in CalcApp.qml, run by node (see tests/calc.sh)
const fs = require('fs')
const path = require('path')
const src = fs.readFileSync(path.join(__dirname, '..', 'quickshell', 'rice-apps', 'CalcApp.qml'), 'utf8')

// a function from the QML, by its braces
function grab(name) {
  const m = src.match(new RegExp('function ' + name + '\\(([^)]*)\\) \\{'))
  if (!m) throw new Error('no function ' + name)
  let i = m.index + m[0].length - 1, depth = 0, j = i
  for (; j < src.length; j++) { if (src[j] === '{') depth++; else if (src[j] === '}') { depth--; if (!depth) break } }
  return src.slice(m.index, j + 1)
}
function prop(name) {
  const m = src.match(new RegExp('readonly property var ' + name + ': '))
  if (!m) throw new Error('no property ' + name)
  let i = m.index + m[0].length, depth = 0, j = i
  for (; j < src.length; j++) { if (src[j] === '(') depth++; else if (src[j] === ')') { depth--; if (!depth) break } }
  return eval(src.slice(i, j + 1))
}

const prec = prop('prec')
const funcs = { sqrt: Math.sqrt, sin: Math.sin, cos: Math.cos, tan: Math.tan, log: x => Math.log10(x), ln: Math.log,
                fact: x => { let r = 1; for (let k = 2; k <= Math.floor(x); k++) r *= k; return r } }
// toBase reads the mode's base (a property in the app): here it is the one the test asks for
const calcFns = (base) => new Function('prec', 'funcs', 'base',
  grab('hasOwn') + '\n' + grab('evaluate') + '\n' + grab('tokenize') + '\n' + grab('show') + '\n' + grab('toBase') +
  '\nreturn {evaluate, show, toBase}')(prec, funcs, base)
const { evaluate, show } = calcFns(10)
const hex = calcFns(16), bin = calcFns(2)

let bad = 0, checks = 0
const t = (name, got, want) => {
  checks++
  const ok = typeof want === 'number' ? Math.abs(got - want) < 1e-9 : got === want
  if (!ok) { console.log('FAIL', name, '=', got, 'want', want); bad++ }
}
const throws = (e) => { try { evaluate(e); return false } catch (x) { return true } }

// whole expressions
for (const [e, w] of [['2+3', 5], ['2+3*4', 14], ['(2+3)*4', 20], ['-5+2', -3], ['2^3^2', 512], ['sqrt(16)', 4], ['10/4', 2.5],
                      ['2*-3', -6], ['5!', 120], ['3+2!', 5], ['pi', Math.PI], ['sin(0)', 0], ['log(1000)', 3], ['1/3', 1 / 3],
                      ['2-3-4', -5], ['-2^2', 4], ['', NaN], ['2+', NaN]]) {
  if (Number.isNaN(w)) t(e || 'empty', throws(e), true)
  else t(e, evaluate(e), w)
}
t('empty', throws(''), true)
t('lone +', throws('+'), true)
t('2/0', throws('2/0'), true)
t('open bracket', throws('(2+3'), true)
t('0.1+0.2', show(evaluate('0.1+0.2')), '0.3')
t('show 1/3', show(1 / 3), '0.333333333333')
t('show 2.5', show(2.5), '2.5')
t('hex of -10', hex.toBase(-10), '-A')
t('bin of 10', bin.toBase(10), '1010')

console.log(bad ? bad + ' failures' : 'calc: ok (' + checks + ' cases)')
process.exit(bad ? 1 : 0)
