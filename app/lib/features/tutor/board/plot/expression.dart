// Allow-list parser for plot expressions (Requirement 24.4, 27.12). Pure Dart.
//
// Grammar: numbers, the variable `x`, the constants `pi` and `e`, the operators + - * / ^ (and `**`), parentheses,
// implicit multiplication (`2x`, `3(x+1)`, `(x+1)(x-1)`) and the functions listed in [PlotFunctions.names].
// Nothing else parses: no assignment, no other identifiers, no strings.
import 'dart:math' as math;

/// Longest accepted expression, in characters.
const int kMaxExpressionLength = 256;

/// Limits on the syntax tree, so a hostile expression cannot cost more than a bounded amount of work.
const int _maxDepth = 64;
const int _maxNodes = 400;

typedef _Fn = double Function(double x);

/// A parsed expression of one variable.
final class PlotExpression {
  final String source;
  final double Function(double x) _eval;
  const PlotExpression._(this.source, this._eval);

  /// Value at [x]; NaN or infinite where the expression is undefined.
  double call(double x) => _eval(x);

  /// An expression made of a function, such as the difference of two plotted functions.
  factory PlotExpression.fromFunction(String source, double Function(double x) f) => PlotExpression._(source, f);

  /// Parses [source], or returns null when it is empty, too long or outside the grammar.
  static PlotExpression? parse(String source) {
    if (source.trim().isEmpty || source.length > kMaxExpressionLength) return null;
    try {
      final parser = _Parser(_tokenize(source));
      final fn = parser.parseAll();
      return PlotExpression._(source, fn);
    } on FormatException {
      return null;
    }
  }
}

abstract final class PlotFunctions {
  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;
  static double _cosh(double x) => (math.exp(x) + math.exp(-x)) / 2;
  static double _tanh(double x) {
    if (x > 20) return 1;
    if (x < -20) return -1;
    final a = math.exp(2 * x);
    return (a - 1) / (a + 1);
  }

  static final Map<String, _Fn> _table = {
    'sin': math.sin,
    'cos': math.cos,
    'tan': math.tan,
    'asin': math.asin,
    'acos': math.acos,
    'atan': math.atan,
    'sinh': _sinh,
    'cosh': _cosh,
    'tanh': _tanh,
    'sqrt': math.sqrt,
    'cbrt': (x) => x.isNegative ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble(),
    'abs': (x) => x.abs(),
    'ln': math.log,
    'log': (x) => math.log(x) / math.ln10,
    'log2': (x) => math.log(x) / math.ln2,
    'exp': math.exp,
    'floor': (x) => x.floorToDouble(),
    'ceil': (x) => x.ceilToDouble(),
    'round': (x) => x.roundToDouble(),
    'sign': (x) => x.isNaN ? x : x.sign,
  };

  static Iterable<String> get names => _table.keys;
}

// --- Tokens ----------------------------------------------------------------------------------------------

enum _T { number, ident, plus, minus, star, slash, caret, lparen, rparen, end }

final class _Token {
  final _T type;
  final String text;
  const _Token(this.type, [this.text = '']);
}

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;
bool _isAlpha(int c) => (c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a) || c == 0x5f;

List<_Token> _tokenize(String s) {
  final out = <_Token>[];
  var i = 0;
  while (i < s.length) {
    final c = s.codeUnitAt(i);
    if (c == 0x20 || c == 0x09 || c == 0x0a) {
      i++;
    } else if (_isDigit(c) || (c == 0x2e && i + 1 < s.length && _isDigit(s.codeUnitAt(i + 1)))) {
      final start = i;
      while (i < s.length && _isDigit(s.codeUnitAt(i))) {
        i++;
      }
      if (i < s.length && s.codeUnitAt(i) == 0x2e) {
        i++;
        while (i < s.length && _isDigit(s.codeUnitAt(i))) {
          i++;
        }
      }
      // An exponent only when digits follow, so `2e` stays 2 times the constant e.
      if (i < s.length && (s.codeUnitAt(i) == 0x65 || s.codeUnitAt(i) == 0x45)) {
        var j = i + 1;
        if (j < s.length && (s.codeUnitAt(j) == 0x2b || s.codeUnitAt(j) == 0x2d)) j++;
        if (j < s.length && _isDigit(s.codeUnitAt(j))) {
          while (j < s.length && _isDigit(s.codeUnitAt(j))) {
            j++;
          }
          i = j;
        }
      }
      out.add(_Token(_T.number, s.substring(start, i)));
    } else if (_isAlpha(c)) {
      final start = i;
      while (i < s.length && (_isAlpha(s.codeUnitAt(i)) || _isDigit(s.codeUnitAt(i)))) {
        i++;
      }
      out.add(_Token(_T.ident, s.substring(start, i)));
    } else {
      switch (String.fromCharCode(c)) {
        case '+':
          out.add(const _Token(_T.plus));
        case '-' || '\u2212':
          out.add(const _Token(_T.minus));
        case '*' || '\u00d7' || '\u00b7':
          if (c == 0x2a && i + 1 < s.length && s.codeUnitAt(i + 1) == 0x2a) {
            out.add(const _Token(_T.caret));
            i++;
          } else {
            out.add(const _Token(_T.star));
          }
        case '/' || '\u00f7':
          out.add(const _Token(_T.slash));
        case '^':
          out.add(const _Token(_T.caret));
        case '(':
          out.add(const _Token(_T.lparen));
        case ')':
          out.add(const _Token(_T.rparen));
        default:
          throw const FormatException('character not allowed');
      }
      i++;
    }
  }
  out.add(const _Token(_T.end));
  return out;
}

// --- Parser ----------------------------------------------------------------------------------------------

final class _Parser {
  final List<_Token> _tokens;
  int _pos = 0;
  int _depth = 0;
  int _nodes = 0;
  _Parser(this._tokens);

  _Token get _peek => _tokens[_pos];

  _Fn parseAll() {
    final fn = _expr();
    if (_peek.type != _T.end) throw const FormatException('unexpected token');
    return fn;
  }

  T _node<T>(T value) {
    if (++_nodes > _maxNodes) throw const FormatException('too complex');
    return value;
  }

  _Fn _expr() {
    var left = _term();
    while (_peek.type == _T.plus || _peek.type == _T.minus) {
      final add = _tokens[_pos++].type == _T.plus;
      final a = left, b = _term();
      left = _node(add ? (x) => a(x) + b(x) : (x) => a(x) - b(x));
    }
    return left;
  }

  bool get _startsPrimary =>
      _peek.type == _T.number || _peek.type == _T.ident || _peek.type == _T.lparen;

  _Fn _term() {
    var left = _unary();
    while (true) {
      final t = _peek.type;
      if (t == _T.star || t == _T.slash) {
        _pos++;
        final a = left, b = _unary();
        left = _node(t == _T.star ? (x) => a(x) * b(x) : (x) => a(x) / b(x));
      } else if (_startsPrimary) {
        // Implicit multiplication: 2x, 3(x+1), (x+1)(x-1).
        final a = left, b = _unary();
        left = _node((x) => a(x) * b(x));
      } else {
        return left;
      }
    }
  }

  _Fn _unary() {
    if (_peek.type == _T.minus || _peek.type == _T.plus) {
      final negate = _tokens[_pos++].type == _T.minus;
      if (++_depth > _maxDepth) throw const FormatException('too deep');
      final inner = _unary();
      _depth--;
      return negate ? _node((x) => -inner(x)) : inner;
    }
    return _power();
  }

  _Fn _power() {
    final base = _primary();
    if (_peek.type == _T.caret) {
      _pos++;
      if (++_depth > _maxDepth) throw const FormatException('too deep');
      final exponent = _unary(); // right associative: 2^3^2 = 2^(3^2), and 2^-1 works
      _depth--;
      return _node((x) => math.pow(base(x), exponent(x)).toDouble());
    }
    return base;
  }

  _Fn _primary() {
    final t = _tokens[_pos++];
    switch (t.type) {
      case _T.number:
        final v = double.tryParse(t.text);
        if (v == null || !v.isFinite) throw const FormatException('bad number');
        return _node((_) => v);
      case _T.lparen:
        if (++_depth > _maxDepth) throw const FormatException('too deep');
        final inner = _expr();
        _depth--;
        if (_tokens[_pos++].type != _T.rparen) throw const FormatException('missing )');
        return inner;
      case _T.ident:
        final name = t.text.toLowerCase();
        if (_peek.type == _T.lparen && PlotFunctions._table.containsKey(name)) {
          _pos++;
          if (++_depth > _maxDepth) throw const FormatException('too deep');
          final arg = _expr();
          _depth--;
          if (_tokens[_pos++].type != _T.rparen) throw const FormatException('missing )');
          final f = PlotFunctions._table[name]!;
          return _node((x) => f(arg(x)));
        }
        switch (name) {
          case 'x':
            return _node((x) => x);
          case 'pi':
            return _node((_) => math.pi);
          case 'e':
            return _node((_) => math.e);
        }
        throw const FormatException('unknown name');
      default:
        throw const FormatException('unexpected token');
    }
  }
}
