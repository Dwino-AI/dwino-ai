// Which LaTeX the Tutor may draw (Requirement 27.11): commands from an allow-list, at most 2 KiB, and parsed within
// 100 ms. Pure Dart apart from the parser of `flutter_math_fork`, which has no Flutter dependency.
import 'package:flutter_math_fork/tex.dart';

const int kMaxLatexBytes = 2048;
const Duration kLatexBudget = Duration(milliseconds: 100);

/// Commands of ordinary school mathematics, chemistry and physics notation. Anything that loads, links, defines or
/// includes (`\href`, `\url`, `\includegraphics`, `\def`, `\input`, `\write`...) is not here.
const Set<String> kAllowedLatexCommands = {
  // structure
  'frac', 'dfrac', 'tfrac', 'sqrt', 'binom', 'left', 'right', 'big', 'Big', 'bigg', 'Bigg', 'begin', 'end', 'text',
  'mathrm', 'mathbf', 'mathit', 'mathbb', 'mathcal', 'boldsymbol', 'operatorname', 'overline', 'underline', 'hat',
  'bar', 'vec', 'dot', 'ddot', 'tilde', 'widehat', 'widetilde', 'overrightarrow', 'overbrace', 'underbrace', 'cancel',
  'phantom', 'quad', 'qquad', 'displaystyle', 'textstyle', 'limits', 'nolimits', 'substack', 'stackrel', 'overset',
  'underset', 'color', 'ce', 'pu',
  // operators
  'sum', 'prod', 'int', 'iint', 'oint', 'lim', 'sup', 'inf', 'max', 'min', 'log', 'ln', 'exp', 'sin', 'cos', 'tan',
  'cot', 'sec', 'csc', 'arcsin', 'arccos', 'arctan', 'sinh', 'cosh', 'tanh', 'det', 'gcd', 'deg', 'dim', 'ker', 'arg',
  'Pr', 'mod', 'bmod', 'pmod',
  // symbols
  'alpha', 'beta', 'gamma', 'delta', 'epsilon', 'varepsilon', 'zeta', 'eta', 'theta', 'vartheta', 'iota', 'kappa',
  'lambda', 'mu', 'nu', 'xi', 'pi', 'varpi', 'rho', 'sigma', 'tau', 'upsilon', 'phi', 'varphi', 'chi', 'psi', 'omega',
  'Gamma', 'Delta', 'Theta', 'Lambda', 'Xi', 'Pi', 'Sigma', 'Upsilon', 'Phi', 'Psi', 'Omega', 'infty', 'partial',
  'nabla', 'cdot', 'cdots', 'ldots', 'dots', 'vdots', 'ddots', 'times', 'div', 'pm', 'mp', 'ast', 'star', 'circ',
  'bullet', 'oplus', 'otimes', 'leq', 'le', 'geq', 'ge', 'neq', 'ne', 'approx', 'equiv', 'sim', 'simeq', 'cong',
  'propto', 'll', 'gg', 'in', 'notin', 'ni', 'subset', 'supset', 'subseteq', 'supseteq', 'cup', 'cap', 'setminus',
  'emptyset', 'varnothing', 'forall', 'exists', 'neg', 'land', 'lor', 'implies', 'iff', 'to', 'rightarrow',
  'leftarrow', 'leftrightarrow', 'Rightarrow', 'Leftarrow', 'Leftrightarrow', 'mapsto', 'uparrow', 'downarrow',
  'rightleftharpoons', 'longrightarrow', 'xrightarrow', 'angle', 'triangle', 'perp', 'parallel', 'degree', 'prime',
  'hbar', 'ell', 'Re', 'Im', 'aleph', 'langle', 'rangle', 'lfloor', 'rfloor', 'lceil', 'rceil', 'lvert', 'rvert',
  'lVert', 'rVert', 'vert', 'Vert', 'mid', 'colon', 'not',
  // spacing and layout
  'hspace', 'vspace', 'space', 'newline', 'cr', 'hline', 'tag',
  // environments are named after \begin, so they appear as plain words and are checked below
};

/// Environments that may follow `\begin{`.
const Set<String> kAllowedLatexEnvironments = {
  'matrix',
  'pmatrix',
  'bmatrix',
  'Bmatrix',
  'vmatrix',
  'Vmatrix',
  'array',
  'cases',
  'aligned',
  'align',
  'gather',
  'gathered',
  'split',
  'equation',
  'smallmatrix',
};

final RegExp _command = RegExp(r'\\([A-Za-z]+)');
final RegExp _environment = RegExp(r'\\(?:begin|end)\s*\{\s*([A-Za-z*]+)\s*\}');

/// Whether [latex] may be drawn. Checks the size, the commands, then parses it; a parse that fails or takes longer
/// than [budget] rejects it, so a pathological expression costs the board one slow parse at most.
bool allowLatex(String latex, {Duration budget = kLatexBudget}) {
  if (latex.isEmpty || latex.length > kMaxLatexBytes) return false;
  for (final m in _command.allMatches(latex)) {
    if (!kAllowedLatexCommands.contains(m.group(1))) return false;
  }
  for (final m in _environment.allMatches(latex)) {
    if (!kAllowedLatexEnvironments.contains(m.group(1))) return false;
  }
  final watch = Stopwatch()..start();
  try {
    TexParser(latex, const TexParserSettings(maxExpand: 200)).parse();
  } on Object {
    return false;
  }
  return watch.elapsed <= budget;
}
