import 'package:acanthis/acanthis.dart';

/// Parses a subset of real Acanthis Dart schema expressions into live
/// `Schema<Object?, Object?>` instances inside the browser Wasm playground.
class AcanthisDslParseException implements Exception {
  const AcanthisDslParseException(this.message, this.offset);
  final String message;
  final int offset;

  @override
  String toString() => message;
}

class ParsedDslResult {
  ParsedDslResult(this.schema, this.generators, this.choices, this.hints);
  final Schema<Object?, Object?> schema;
  final Map<Schema<Object?, Object?>, AcanthisMockGenerator> generators;
  final Map<Schema<Object?, Object?>, List<String>> choices;
  final Map<Schema<Object?, Object?>, List<String>> hints;
}

ParsedDslResult parseAcanthisDsl(String source) {
  final tokens = _tokenize(source);
  final parser = _DslParser(tokens);
  final schema = parser.parseDocument();
  return ParsedDslResult(
    schema,
    parser.generators,
    parser.choices,
    parser.hints,
  );
}

int _editDistance(String a, String b) {
  final m = a.length;
  final n = b.length;
  final dp = List.generate(m + 1, (i) => List<int>.filled(n + 1, 0));
  for (var i = 0; i <= m; i++) {
    dp[i][0] = i;
  }
  for (var j = 0; j <= n; j++) {
    dp[0][j] = j;
  }
  for (var i = 1; i <= m; i++) {
    for (var j = 1; j <= n; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var best = dp[i - 1][j] + 1;
      if (dp[i][j - 1] + 1 < best) best = dp[i][j - 1] + 1;
      if (dp[i - 1][j - 1] + cost < best) best = dp[i - 1][j - 1] + cost;
      dp[i][j] = best;
    }
  }
  return dp[m][n];
}

String _didYouMean(String input, List<String> candidates, {String prefix = ''}) {
  final lower = input.toLowerCase();
  String? best;
  var bestScore = 3;
  for (final cand in candidates) {
    final cLower = cand.toLowerCase();
    if (cLower.startsWith(lower) && lower.length >= 2) {
      return ' Did you mean "$prefix$cand()"?';
    }
    final d = _editDistance(lower, cLower);
    if (d < bestScore) {
      bestScore = d;
      best = cand;
    }
  }
  return best != null ? ' Did you mean "$prefix$best()"?' : '';
}

const _factoryNames = [
  'object', 'string', 'integer', 'number', 'doubleType', 'boolean',
  'stringBool', 'uri', 'duration', 'date', 'bigInt', 'bytes',
  'list', 'set', 'record', 'tuple', 'union', 'discriminatedUnion',
  'literal', 'template', 'nullable', 'isoDate', 'isoDateTime', 'isoTime',
];

const _stringMethodNames = [
  'trim', 'toLowerCase', 'toUpperCase', 'coerce', 'min', 'max', 'length',
  'notEmpty', 'email', 'url', 'uri', 'uuid', 'guid', 'ulid', 'cuid', 'cuid2',
  'nanoid', 'jwt', 'base64', 'hexColor', 'card', 'iban', 'isoDate',
  'isoDateTime', 'isoTime', 'contains', 'startsWith', 'endsWith', 'exact',
  'contained', 'pattern', 'upperCase', 'lowerCase', 'mixedCase', 'letters',
  'digits', 'alphanumeric', 'warn', 'refine', 'nullable', 'withDefault',
];

const _objectMethodNames = [
  'optionals', 'unknownKeys', 'namingConvention', 'atLeastOneOf',
  'exactlyOneOf', 'mutuallyExclusive', 'requiredTogether', 'requiredWith',
  'prohibitedWith', 'partial', 'nullable',
];

enum _TokKind {
  ident,
  string,
  number,
  lParen,
  rParen,
  lBrace,
  rBrace,
  lBracket,
  rBracket,
  dot,
  comma,
  colon,
  semi,
  equals,
  arrow,
  lt,
  gt,
  gte,
  lte,
  eqEq,
  bangEq,
  bang,
  eof,
}

class _Tok {
  const _Tok(this.kind, this.text, this.offset, {this.isRaw = false});
  final _TokKind kind;
  final String text;
  final int offset;
  final bool isRaw;
}

List<_Tok> _tokenize(String src) {
  final out = <_Tok>[];
  var i = 0;
  final n = src.length;

  while (i < n) {
    final c = src.codeUnitAt(i);
    // Whitespace
    if (c == 32 || c == 9 || c == 10 || c == 13) {
      i++;
      continue;
    }
    // Line comment //
    if (c == 47 && i + 1 < n && src.codeUnitAt(i + 1) == 47) {
      i += 2;
      while (i < n && src.codeUnitAt(i) != 10) {
        i++;
      }
      continue;
    }
    // Block comment /* ... */
    if (c == 47 && i + 1 < n && src.codeUnitAt(i + 1) == 42) {
      i += 2;
      while (i + 1 < n &&
          !(src.codeUnitAt(i) == 42 && src.codeUnitAt(i + 1) == 47)) {
        i++;
      }
      i += 2;
      continue;
    }
    // Raw string r'...' or r"..."
    if (c == 114 &&
        i + 1 < n &&
        (src.codeUnitAt(i + 1) == 39 || src.codeUnitAt(i + 1) == 34)) {
      final start = i;
      final quote = src.codeUnitAt(i + 1);
      i += 2;
      final buf = StringBuffer();
      while (i < n && src.codeUnitAt(i) != quote) {
        buf.writeCharCode(src.codeUnitAt(i++));
      }
      if (i >= n) {
        throw AcanthisDslParseException('Unterminated raw string', start);
      }
      i++;
      out.add(_Tok(_TokKind.string, buf.toString(), start, isRaw: true));
      continue;
    }
    // Normal string '...' or "..."
    if (c == 39 || c == 34) {
      final start = i;
      final quote = c;
      i++;
      final buf = StringBuffer();
      while (i < n && src.codeUnitAt(i) != quote) {
        final ch = src.codeUnitAt(i++);
        if (ch == 92 && i < n) {
          final esc = src.codeUnitAt(i++);
          switch (esc) {
            case 110:
              buf.write('\n');
            case 116:
              buf.write('\t');
            case 114:
              buf.write('\r');
            default:
              buf.writeCharCode(esc);
          }
        } else {
          buf.writeCharCode(ch);
        }
      }
      if (i >= n) {
        throw AcanthisDslParseException('Unterminated string literal', start);
      }
      i++;
      out.add(_Tok(_TokKind.string, buf.toString(), start));
      continue;
    }
    // Numbers (including leading minus when followed by digit)
    if ((c >= 48 && c <= 57) ||
        (c == 45 &&
            i + 1 < n &&
            src.codeUnitAt(i + 1) >= 48 &&
            src.codeUnitAt(i + 1) <= 57)) {
      final start = i;
      if (c == 45) i++;
      while (i < n && src.codeUnitAt(i) >= 48 && src.codeUnitAt(i) <= 57) {
        i++;
      }
      if (i + 1 < n &&
          src.codeUnitAt(i) == 46 &&
          src.codeUnitAt(i + 1) >= 48 &&
          src.codeUnitAt(i + 1) <= 57) {
        i++;
        while (i < n && src.codeUnitAt(i) >= 48 && src.codeUnitAt(i) <= 57) {
          i++;
        }
      }
      out.add(_Tok(_TokKind.number, src.substring(start, i), start));
      continue;
    }
    // Identifiers
    if ((c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95 || c == 36) {
      final start = i;
      while (i < n) {
        final ch = src.codeUnitAt(i);
        if ((ch >= 65 && ch <= 90) ||
            (ch >= 97 && ch <= 122) ||
            (ch >= 48 && ch <= 57) ||
            ch == 95 ||
            ch == 36) {
          i++;
        } else {
          break;
        }
      }
      out.add(_Tok(_TokKind.ident, src.substring(start, i), start));
      continue;
    }
    // Multi-char operators
    if (c == 61 && i + 1 < n && src.codeUnitAt(i + 1) == 62) {
      out.add(_Tok(_TokKind.arrow, '=>', i));
      i += 2;
      continue;
    }
    if (c == 61 && i + 1 < n && src.codeUnitAt(i + 1) == 61) {
      out.add(_Tok(_TokKind.eqEq, '==', i));
      i += 2;
      continue;
    }
    if (c == 33 && i + 1 < n && src.codeUnitAt(i + 1) == 61) {
      out.add(_Tok(_TokKind.bangEq, '!=', i));
      i += 2;
      continue;
    }
    if (c == 62 && i + 1 < n && src.codeUnitAt(i + 1) == 61) {
      out.add(_Tok(_TokKind.gte, '>=', i));
      i += 2;
      continue;
    }
    if (c == 60 && i + 1 < n && src.codeUnitAt(i + 1) == 61) {
      out.add(_Tok(_TokKind.lte, '<=', i));
      i += 2;
      continue;
    }
    // Single-char punctuation
    final kind = switch (c) {
      40 => _TokKind.lParen,
      41 => _TokKind.rParen,
      123 => _TokKind.lBrace,
      125 => _TokKind.rBrace,
      91 => _TokKind.lBracket,
      93 => _TokKind.rBracket,
      46 => _TokKind.dot,
      44 => _TokKind.comma,
      58 => _TokKind.colon,
      59 => _TokKind.semi,
      61 => _TokKind.equals,
      60 => _TokKind.lt,
      62 => _TokKind.gt,
      33 => _TokKind.bang,
      _ => throw AcanthisDslParseException(
          'Unexpected character "${src[i]}"',
          i,
        ),
    };
    out.add(_Tok(kind, src[i], i));
    i++;
  }
  out.add(_Tok(_TokKind.eof, '', n));
  return out;
}

class _CallArgs {
  final List<Object?> positional = [];
  final Map<String, Object?> named = {};
}

class _SimplePredicate {
  const _SimplePredicate(this.check, {this.minLengthHint});
  final bool Function(Object? value) check;
  final int? minLengthHint;
}

class _DslParser {
  _DslParser(this.tokens);

  final List<_Tok> tokens;
  final Map<Schema<Object?, Object?>, AcanthisMockGenerator> generators = {};
  final Map<Schema<Object?, Object?>, List<String>> choices = {};
  final Map<Schema<Object?, Object?>, List<String>> hints = {};
  final Map<String, Schema<Object?, Object?>> bindings = {};
  var _pos = 0;

  T _carry<T extends Schema<Object?, Object?>>(
    Schema<Object?, Object?> prev,
    T next, {
    String? hint,
  }) {
    final g = generators[prev];
    if (g != null && !generators.containsKey(next)) {
      generators[next] = g;
    }
    final c = choices[prev];
    if (c != null && !choices.containsKey(next)) {
      choices[next] = c;
    }
    final prevHints = hints[prev];
    if (prevHints != null || hint != null) {
      hints[next] = [
        ...?prevHints,
        if (hint != null) hint,
      ];
    }
    return next;
  }

  _Tok get _cur => tokens[_pos];
  _Tok _peek(int ahead) =>
      _pos + ahead < tokens.length ? tokens[_pos + ahead] : tokens.last;

  bool _match(_TokKind kind) {
    if (_cur.kind == kind) {
      _pos++;
      return true;
    }
    return false;
  }

  _Tok _expect(_TokKind kind, String what) {
    if (_cur.kind != kind) {
      throw AcanthisDslParseException(
        'Expected $what, got "${_cur.text.isEmpty ? "end of input" : _cur.text}"',
        _cur.offset,
      );
    }
    return tokens[_pos++];
  }

  void _skipTypeArgs() {
    if (_cur.kind != _TokKind.lt) return;
    // Look ahead to confirm matching '>' without hitting ';' or '='
    var depth = 0;
    var j = _pos;
    while (j < tokens.length) {
      final k = tokens[j].kind;
      if (k == _TokKind.lt) {
        depth++;
      } else if (k == _TokKind.gt) {
        depth--;
        if (depth == 0) {
          _pos = j + 1;
          return;
        }
      } else if (k == _TokKind.semi || k == _TokKind.eof) {
        return;
      }
      j++;
    }
  }

  Schema<Object?, Object?> parseDocument() {
    Schema<Object?, Object?>? lastSchema;
    while (_cur.kind != _TokKind.eof) {
      // Optional `final name = <expr>;` or `var name = <expr>;`
      if (_cur.kind == _TokKind.ident &&
          (_cur.text == 'final' || _cur.text == 'var' || _cur.text == 'const') &&
          _peek(1).kind == _TokKind.ident &&
          _peek(2).kind == _TokKind.equals) {
        _pos++;
        final name = _expect(_TokKind.ident, 'variable name').text;
        _expect(_TokKind.equals, '"="');
        final val = _parseExpr();
        _match(_TokKind.semi);
        if (val is Schema<Object?, Object?>) {
          bindings[name] = val;
          lastSchema = val;
        }
      } else {
        final val = _parseExpr();
        _match(_TokKind.semi);
        if (val is Schema<Object?, Object?>) {
          lastSchema = val;
        } else {
          throw AcanthisDslParseException(
            'Expected an Acanthis schema expression',
            _cur.offset,
          );
        }
      }
    }
    if (lastSchema == null) {
      throw const AcanthisDslParseException('Enter an Acanthis schema', 0);
    }
    return lastSchema;
  }

  Object? _parseExpr() {
    var value = _parsePrimary();
    while (_cur.kind == _TokKind.dot) {
      _pos++;
      final member = _expect(_TokKind.ident, 'method or property name');
      _skipTypeArgs();
      if (_cur.kind == _TokKind.lParen) {
        final args = _parseArgs();
        value = _applyMethod(value, member.text, args, member.offset);
      } else {
        value = _applyProperty(value, member.text, member.offset);
      }
    }
    return value;
  }

  Object? _parsePrimary() {
    final tok = _cur;
    switch (tok.kind) {
      case _TokKind.string:
        _pos++;
        return tok.text;
      case _TokKind.number:
        _pos++;
        return tok.text.contains('.')
            ? double.parse(tok.text)
            : int.parse(tok.text);
      case _TokKind.lBracket:
        return _parseList();
      case _TokKind.lBrace:
        return _parseMapOrSet();
      case _TokKind.lParen:
        return _parseLambdaOrGroup();
      case _TokKind.ident:
        if (tok.text == 'true') {
          _pos++;
          return true;
        }
        if (tok.text == 'false') {
          _pos++;
          return false;
        }
        if (tok.text == 'null') {
          _pos++;
          return null;
        }
        if (tok.text == 'const') {
          _pos++;
          return _parsePrimary();
        }
        _pos++;
        // Static / enum namespaces: Acanthis.*, AcanthisUnknownKeys.*, etc.
        if (tok.text == 'Acanthis' && _cur.kind == _TokKind.dot) {
          _pos++;
          final fn = _expect(_TokKind.ident, 'Acanthis factory');
          _skipTypeArgs();
          final args = _parseArgs();
          return _callTopLevel(fn.text, args, fn.offset);
        }
        if (tok.text == 'AcanthisUnknownKeys' ||
            tok.text == 'AcanthisNamingConvention' ||
            tok.text == 'AcanthisIssueSeverity' ||
            tok.text == 'UuidVersion' ||
            tok.text == 'AcanthisRegexes') {
          return _NamespaceRef(tok.text);
        }
        _skipTypeArgs();
        if (_cur.kind == _TokKind.lParen) {
          final args = _parseArgs();
          return _callTopLevel(tok.text, args, tok.offset);
        }
        if (bindings.containsKey(tok.text)) {
          return bindings[tok.text]!;
        }
        throw AcanthisDslParseException(
          'Unknown identifier "${tok.text}"',
          tok.offset,
        );
      default:
        throw AcanthisDslParseException(
          'Unexpected token "${tok.text}"',
          tok.offset,
        );
    }
  }

  Object? _parseLambdaOrGroup() {
    // Supports simple predicates like `(v) => v.length >= 12` or `(v) => !v.contains(' ')`
    final saved = _pos;
    _pos++; // '('
    if (_cur.kind == _TokKind.ident &&
        _peek(1).kind == _TokKind.rParen &&
        _peek(2).kind == _TokKind.arrow) {
      final param = _cur.text;
      _pos += 3; // ident ')' '=>'
      return _parseSimpleLambdaBody(param);
    }
    _pos = saved;
    _pos++;
    final inner = _parseExpr();
    _expect(_TokKind.rParen, '")"');
    return inner;
  }

  _SimplePredicate _parseSimpleLambdaBody(String param) {
    final negated = _match(_TokKind.bang);
    final target = _expect(_TokKind.ident, 'lambda parameter "$param"');
    if (target.text != param) {
      throw AcanthisDslParseException(
        'Lambda can only inspect "$param"',
        target.offset,
      );
    }
    if (_match(_TokKind.dot)) {
      final member = _expect(_TokKind.ident, 'property or method').text;
      if (_cur.kind == _TokKind.lParen) {
        final args = _parseArgs();
        if (member == 'contains' && args.positional.length == 1) {
          final needle = args.positional.first.toString();
          return _SimplePredicate((v) {
            final res = v is String && v.contains(needle);
            return negated ? !res : res;
          });
        }
        if (member == 'startsWith' && args.positional.length == 1) {
          final prefix = args.positional.first.toString();
          return _SimplePredicate((v) {
            final res = v is String && v.startsWith(prefix);
            return negated ? !res : res;
          });
        }
        if (member == 'endsWith' && args.positional.length == 1) {
          final suffix = args.positional.first.toString();
          return _SimplePredicate((v) {
            final res = v is String && v.endsWith(suffix);
            return negated ? !res : res;
          });
        }
        throw AcanthisDslParseException(
          'Unsupported lambda method ".$member()" in browser playground',
          _cur.offset,
        );
      }
      if (member == 'length') {
        final op = _cur.kind;
        _pos++;
        final rhs = _parsePrimary();
        if (rhs is! num) {
          throw AcanthisDslParseException('Expected number', _cur.offset);
        }
        final limit = rhs.toInt();
        return _SimplePredicate(
          (v) {
            final len = v is String
                ? v.length
                : (v is Iterable ? v.length : (v is Map ? v.length : 0));
            final res = switch (op) {
              _TokKind.gte => len >= limit,
              _TokKind.gt => len > limit,
              _TokKind.lte => len <= limit,
              _TokKind.lt => len < limit,
              _TokKind.eqEq => len == limit,
              _TokKind.bangEq => len != limit,
              _ => throw AcanthisDslParseException(
                  'Unsupported operator in lambda',
                  _cur.offset,
                ),
            };
            return negated ? !res : res;
          },
          minLengthHint: op == _TokKind.gte ? limit : null,
        );
      }
      if (member == 'isEven' || member == 'isOdd') {
        return _SimplePredicate((v) {
          final res = v is int && (member == 'isEven' ? v.isEven : v.isOdd);
          return negated ? !res : res;
        });
      }
      if (member == 'isNotEmpty' || member == 'isEmpty') {
        return _SimplePredicate((v) {
          final empty = v is String
              ? v.isEmpty
              : (v is Iterable ? v.isEmpty : (v is Map ? v.isEmpty : false));
          final res = member == 'isEmpty' ? empty : !empty;
          return negated ? !res : res;
        });
      }
      throw AcanthisDslParseException(
        'Unsupported lambda property ".$member"',
        _cur.offset,
      );
    }
    // Direct comparison: (v) => v >= 10
    final op = _cur.kind;
    _pos++;
    final rhs = _parsePrimary();
    return _SimplePredicate((v) {
      final res = switch (op) {
        _TokKind.eqEq => v == rhs,
        _TokKind.bangEq => v != rhs,
        _TokKind.gte => v is num && rhs is num && v >= rhs,
        _TokKind.gt => v is num && rhs is num && v > rhs,
        _TokKind.lte => v is num && rhs is num && v <= rhs,
        _TokKind.lt => v is num && rhs is num && v < rhs,
        _ => throw AcanthisDslParseException(
            'Unsupported comparison in lambda',
            _cur.offset,
          ),
      };
      return negated ? !res : res;
    });
  }

  List<Object?> _parseList() {
    _expect(_TokKind.lBracket, '"["');
    final items = <Object?>[];
    while (_cur.kind != _TokKind.rBracket && _cur.kind != _TokKind.eof) {
      items.add(_parseExpr());
      if (!_match(_TokKind.comma)) break;
    }
    _expect(_TokKind.rBracket, '"]"');
    return items;
  }

  Object _parseMapOrSet() {
    _expect(_TokKind.lBrace, '"{"');
    if (_cur.kind == _TokKind.rBrace) {
      _pos++;
      return <Object?, Object?>{};
    }
    final first = _parseExpr();
    if (_match(_TokKind.colon)) {
      final map = <Object?, Object?>{};
      map[first] = _parseExpr();
      while (_match(_TokKind.comma)) {
        if (_cur.kind == _TokKind.rBrace) break;
        final k = _parseExpr();
        _expect(_TokKind.colon, '":"');
        map[k] = _parseExpr();
      }
      _expect(_TokKind.rBrace, '"}"');
      return map;
    }
    final setItems = <Object?>{first};
    while (_match(_TokKind.comma)) {
      if (_cur.kind == _TokKind.rBrace) break;
      setItems.add(_parseExpr());
    }
    _expect(_TokKind.rBrace, '"}"');
    return setItems;
  }

  _CallArgs _parseArgs() {
    _expect(_TokKind.lParen, '"("');
    final args = _CallArgs();
    while (_cur.kind != _TokKind.rParen && _cur.kind != _TokKind.eof) {
      if (_cur.kind == _TokKind.ident && _peek(1).kind == _TokKind.colon) {
        final key = _cur.text;
        _pos += 2;
        args.named[key] = _parseExpr();
      } else {
        args.positional.add(_parseExpr());
      }
      if (!_match(_TokKind.comma)) break;
    }
    _expect(_TokKind.rParen, '")"');
    return args;
  }

  Object? _applyProperty(Object? target, String prop, int offset) {
    if (target is _NamespaceRef) {
      switch (target.name) {
        case 'AcanthisUnknownKeys':
          return switch (prop) {
            'strip' => AcanthisUnknownKeys.strip,
            'preserve' => AcanthisUnknownKeys.preserve,
            'reject' => AcanthisUnknownKeys.reject,
            _ => throw AcanthisDslParseException(
                'Unknown AcanthisUnknownKeys.$prop',
                offset,
              ),
          };
        case 'AcanthisNamingConvention':
          return switch (prop) {
            'snakeCase' => AcanthisNamingConvention.snakeCase,
            'kebabCase' => AcanthisNamingConvention.kebabCase,
            'pascalCase' => AcanthisNamingConvention.pascalCase,
            'camelCase' => AcanthisNamingConvention.camelCase,
            _ => throw AcanthisDslParseException(
                'Unknown AcanthisNamingConvention.$prop',
                offset,
              ),
          };
        case 'AcanthisIssueSeverity':
          return switch (prop) {
            'error' => AcanthisIssueSeverity.error,
            'warning' => AcanthisIssueSeverity.warning,
            'info' => AcanthisIssueSeverity.info,
            _ => throw AcanthisDslParseException(
                'Unknown AcanthisIssueSeverity.$prop',
                offset,
              ),
          };
        case 'UuidVersion':
          return switch (prop) {
            'v1' => UuidVersion.v1,
            'v2' => UuidVersion.v2,
            'v3' => UuidVersion.v3,
            'v4' => UuidVersion.v4,
            'v5' => UuidVersion.v5,
            'v6' => UuidVersion.v6,
            'v7' => UuidVersion.v7,
            'v8' => UuidVersion.v8,
            _ => throw AcanthisDslParseException(
                'Unknown UuidVersion.$prop',
                offset,
              ),
          };
        case 'AcanthisRegexes':
          return switch (prop) {
            'html5Email' => AcanthisRegexes.html5Email,
            'rfc5322Email' => AcanthisRegexes.rfc5322Email,
            _ => throw AcanthisDslParseException(
                'Unknown AcanthisRegexes.$prop',
                offset,
              ),
          };
      }
    }
    throw AcanthisDslParseException('Unknown property ".$prop"', offset);
  }

  Object? _callTopLevel(String name, _CallArgs args, int offset) {
    switch (name) {
      case 'RegExp':
        final pattern = _reqString(args, 0, 'pattern', offset);
        final caseSensitive = args.named['caseSensitive'] as bool? ?? true;
        return RegExp(pattern, caseSensitive: caseSensitive);
      case 'Duration':
        return Duration(
          days: (args.named['days'] as num?)?.toInt() ?? 0,
          hours: (args.named['hours'] as num?)?.toInt() ?? 0,
          minutes: (args.named['minutes'] as num?)?.toInt() ?? 0,
          seconds: (args.named['seconds'] as num?)?.toInt() ?? 0,
          milliseconds: (args.named['milliseconds'] as num?)?.toInt() ?? 0,
        );
      case 'DateTime':
        final y = _reqInt(args, 0, 'year', offset);
        final mo = args.positional.length > 1
            ? (args.positional[1] as num).toInt()
            : 1;
        final d = args.positional.length > 2
            ? (args.positional[2] as num).toInt()
            : 1;
        return DateTime.utc(y, mo, d);
      case 'string':
        return string();
      case 'email':
        return email(pattern: args.named['pattern'] as RegExp?);
      case 'url':
        final s = url(
          hostname: args.named['hostname'] as RegExp?,
          protocol: args.named['protocol'] as RegExp?,
        );
        generators[s] = (r) => 'https://app-${10 + r.nextInt(90)}.acanthis.dev';
        return s;
      case 'uuid':
        return uuid(version: args.named['version'] as UuidVersion?);
      case 'uuidv4':
        return uuidv4();
      case 'uuidv7':
        return uuidv7();
      case 'guid':
        return guid();
      case 'nanoid':
        final s = nanoid();
        generators[s] = (_) => 'V1StGXR8_Z5jdHi6B-myT';
        return s;
      case 'iban':
        final s = iban();
        generators[s] = (r) => const [
              'DE89370400440532013000',
              'GB82WEST12345698765432',
            ][r.nextInt(2)];
        return s;
      case 'card':
        final s = card();
        generators[s] = (r) => const [
              '4242 4242 4242 4242',
              '4532-0151-1283-0366',
            ][r.nextInt(2)];
        return s;
      case 'isoDate':
        final s = isoDate();
        generators[s] = (r) =>
            '2026-${(1 + r.nextInt(12)).toString().padLeft(2, '0')}-${(1 + r.nextInt(28)).toString().padLeft(2, '0')}';
        return s;
      case 'isoDateTime':
        final off = args.named['offset'] as bool? ?? false;
        final loc = args.named['local'] as bool? ?? false;
        final prec = (args.named['precision'] as num?)?.toInt();
        final s = isoDateTime(precision: prec, offset: off, local: loc);
        generators[s] = (r) {
          final h = r.nextInt(24).toString().padLeft(2, '0');
          final m = r.nextInt(60).toString().padLeft(2, '0');
          final frac = prec != null && prec > 0 ? '.${'1' * prec}' : '';
          final time = prec == -1 ? '$h:$m' : '$h:$m:00$frac';
          final zone = off ? '+02:00' : (loc ? '' : 'Z');
          return '2026-06-15T$time$zone';
        };
        return s;
      case 'isoTime':
        final prec = (args.named['precision'] as num?)?.toInt();
        final s = isoTime(precision: prec);
        generators[s] = (r) {
          final h = r.nextInt(24).toString().padLeft(2, '0');
          final m = r.nextInt(60).toString().padLeft(2, '0');
          if (prec == -1) return '$h:$m';
          final frac = prec != null && prec > 0 ? '.${'1' * prec}' : '';
          return '$h:$m:00$frac';
        };
        return s;
      case 'number':
        return number();
      case 'integer':
        return integer();
      case 'doubleType':
        return doubleType();
      case 'boolean':
        return boolean();
      case 'stringBool':
        final truthyArg = args.named['truthy'] as Iterable?;
        final falsyArg = args.named['falsy'] as Iterable?;
        return stringBool(
          truthy: truthyArg?.map((e) => e.toString()) ??
              AcanthisStringBool.defaultTruthy,
          falsy: falsyArg?.map((e) => e.toString()) ??
              AcanthisStringBool.defaultFalsy,
          caseSensitive: args.named['caseSensitive'] as bool? ?? false,
        );
      case 'date':
        return date();
      case 'uri':
        return uri();
      case 'duration':
        return duration();
      case 'bigInt':
        return bigInt();
      case 'bytes':
        return bytes();
      case 'literal':
        if (args.positional.isEmpty) {
          throw AcanthisDslParseException('literal() requires a value', offset);
        }
        return literal(args.positional.first);
      case 'object':
        final map = _reqMap(args, 0, 'fields', offset);
        final fields = <String, Schema<Object?, Object?>>{};
        for (final entry in map.entries) {
          if (entry.key is! String || entry.value is! Schema<Object?, Object?>) {
            throw AcanthisDslParseException(
              'object() fields must map String keys to schemas',
              offset,
            );
          }
          fields[entry.key as String] = entry.value as Schema<Object?, Object?>;
        }
        return object(fields);
      case 'record':
        return record(
          _reqSchema(args, 0, 'key', offset),
          _reqSchema(args, 1, 'value', offset),
        );
      case 'list':
        return list(_reqSchema(args, 0, 'element', offset));
      case 'set':
        return set(_reqSchema(args, 0, 'element', offset));
      case 'tuple':
        final elems = _reqList(args, 0, 'elements', offset)
            .cast<Schema<Object?, Object?>>();
        return tuple(elems);
      case 'tuple2':
        return tuple2(
          _reqSchema(args, 0, 'first', offset),
          _reqSchema(args, 1, 'second', offset),
        );
      case 'tuple3':
        return tuple3(
          _reqSchema(args, 0, 'first', offset),
          _reqSchema(args, 1, 'second', offset),
          _reqSchema(args, 2, 'third', offset),
        );
      case 'union':
        return union<Object?>(_reqList(args, 0, 'elements', offset));
      case 'discriminatedUnion':
        final key = _reqString(args, 0, 'discriminator', offset);
        final rawBranches = _reqMap(args, 1, 'branches', offset);
        final branches = <Object, Schema<Object?, Object?>>{};
        for (final entry in rawBranches.entries) {
          if (entry.key == null || entry.value is! Schema<Object?, Object?>) {
            throw AcanthisDslParseException(
              'discriminatedUnion() branches must map tag values to schemas',
              offset,
            );
          }
          branches[entry.key!] = entry.value as Schema<Object?, Object?>;
        }
        return discriminatedUnion<Object?>(key, branches);
      case 'template':
        return template(_reqList(args, 0, 'parts', offset));
      case 'nullable':
        return nullable(
          _reqSchema(args, 0, 'element', offset),
          defaultValue: args.named['defaultValue'],
        );
      default:
        throw AcanthisDslParseException(
          'Unknown factory "$name()".${_didYouMean(name, _factoryNames)}',
          offset,
        );
    }
  }

  Object? _applyMethod(
    Object? target,
    String method,
    _CallArgs args,
    int offset,
  ) {
    // Common schema composition modifiers
    if (target is Schema<Object?, Object?>) {
      if (method == 'nullable') return _carry(target, target.nullable());
      if (method == 'list') return target.list();
      if (method == 'set') return target.set();
      if (method == 'withDefault') {
        final v = args.positional.firstOrNull;
        if (target is AcanthisString && v is String) return target.withDefault(v);
        if (target is AcanthisInt && v is int) return target.withDefault(v);
        if (target is AcanthisDouble && v is num) {
          return target.withDefault(v.toDouble());
        }
        if (target is AcanthisNumber && v is num) return target.withDefault(v);
        if (target is AcanthisBoolean && v is bool) return target.withDefault(v);
        if (target is AcanthisStringBool && v is bool) {
          return target.withDefault(v);
        }
        if (target is AcanthisDuration && v is Duration) {
          return target.withDefault(v);
        }
      }
      if (method == 'warn' || method == 'refine') {
        final pred = args.named['onCheck'] ??
            (args.positional.isNotEmpty ? args.positional.first : null);
        if (pred is! _SimplePredicate) {
          throw AcanthisDslParseException(
            '.$method() expects a simple predicate like `onCheck: (v) => v.length >= 12`',
            offset,
          );
        }
        final name = args.named['name'] as String? ??
            args.named['code'] as String? ??
            (method == 'warn' ? 'warning' : 'custom');
        final error = args.named['error'] as String?;
        final severity = method == 'warn'
            ? AcanthisIssueSeverity.warning
            : (args.named['severity'] as AcanthisIssueSeverity? ??
                AcanthisIssueSeverity.error);
        if (target is AcanthisString) {
          final updated = _carry(
            target,
            target.refine(
              onCheck: (v) => pred.check(v),
              name: name,
              error: error,
              severity: severity,
            ),
          );
          if (pred.minLengthHint != null) {
            final len = pred.minLengthHint!;
            generators[updated] = (r) =>
                r.nextBool() ? 'secret12' : 'correct-horse-battery'.padRight(len, 'x');
          }
          return updated;
        }
        if (target is AcanthisInt) {
          return target.refine(
            onCheck: (v) => pred.check(v),
            name: name,
            error: error,
            severity: severity,
          );
        }
        if (target is AcanthisNumber) {
          return target.refine(
            onCheck: (v) => pred.check(v),
            name: name,
            error: error,
            severity: severity,
          );
        }
      }
    }

    if (target is AcanthisString) {
      return switch (method) {
        'trim' => () {
            final s = _carry(target, target.trim());
            generators.putIfAbsent(
              s,
              () => (r) => const [
                    'Ada Lovelace',
                    'Grace Hopper',
                    'Alan Turing',
                  ][r.nextInt(3)],
            );
            return s;
          }(),
        'toLowerCase' => () {
            final s = _carry(target, target.toLowerCase());
            generators.putIfAbsent(
              s,
              () => (r) => const ['ada', 'grace', 'alan'][r.nextInt(3)],
            );
            return s;
          }(),
        'toUpperCase' => () {
            final s = _carry(target, target.toUpperCase());
            generators.putIfAbsent(
              s,
              () => (r) => const ['ADA', 'GRACE', 'ALAN'][r.nextInt(3)],
            );
            return s;
          }(),
        'encode' => _carry(target, target.encode()),
        'decode' => _carry(target, target.decode()),
        'coerce' => _carry(target, target.coerce()),
        'min' => () {
            final n = _reqInt(args, 0, 'length', offset);
            final s = _carry(target, target.min(n));
            if (generators.containsKey(s)) {
              final prev = generators[s]!;
              generators[s] = (r) {
                final v = prev(r).toString();
                return v.length >= n ? v : v.padRight(n, 'x');
              };
            }
            return s;
          }(),
        'max' => () {
            final n = _reqInt(args, 0, 'length', offset);
            final s = _carry(target, target.max(n));
            if (generators.containsKey(s)) {
              final prev = generators[s]!;
              generators[s] = (r) {
                final v = prev(r).toString();
                return v.length <= n ? v : v.substring(0, n);
              };
            }
            return s;
          }(),
        'length' =>
          _carry(target, target.length(_reqInt(args, 0, 'length', offset))),
        'notEmpty' => _carry(target, target.notEmpty()),
        'email' => () {
            final s = _carry(
              target,
              target.email(pattern: args.named['pattern'] as RegExp?),
              hint: 'email',
            );
            generators[s] = (r) => const [
                  'ada@example.com',
                  'grace@example.com',
                  'alan@example.com',
                ][r.nextInt(3)];
            return s;
          }(),
        'url' => () {
            final s = _carry(
              target,
              target.url(
                hostname: args.named['hostname'] as RegExp?,
                protocol: args.named['protocol'] as RegExp?,
              ),
              hint: 'https://...',
            );
            generators[s] =
                (r) => 'https://app-${10 + r.nextInt(90)}.acanthis.dev';
            return s;
          }(),
        'uri' => _carry(target, target.uri(), hint: 'URI'),
        'uuid' => _carry(
            target,
            target.uuid(version: args.named['version'] as UuidVersion?),
            hint: 'UUID',
          ),
        'guid' => _carry(target, target.guid(), hint: 'GUID'),
        'ulid' => _carry(target, target.ulid(), hint: 'ULID'),
        'cuid' => _carry(target, target.cuid(), hint: 'CUID'),
        'cuid2' => _carry(target, target.cuid2(), hint: 'CUID2'),
        'nanoid' => _carry(target, target.nanoid(), hint: 'NanoID'),
        'jwt' => _carry(target, target.jwt(), hint: 'JWT'),
        'base64' => _carry(target, target.base64(), hint: 'base64'),
        'hexColor' => _carry(target, target.hexColor(), hint: '#RRGGBB'),
        'card' => () {
            final s = _carry(target, target.card(), hint: 'Luhn card');
            generators[s] = (r) => const [
                  '4242 4242 4242 4242',
                  '4532-0151-1283-0366',
                ][r.nextInt(2)];
            return s;
          }(),
        'iban' => () {
            final s = _carry(target, target.iban(), hint: 'IBAN');
            generators[s] = (r) => const [
                  'DE89370400440532013000',
                  'GB82WEST12345698765432',
                  'FR7630006000011234567890189',
                ][r.nextInt(3)];
            return s;
          }(),
        'dateTime' => _carry(target, target.dateTime(), hint: 'ISO datetime'),
        'time' => _carry(target, target.time(), hint: 'HH:MM:SS'),
        'isoDate' => () {
            final s = _carry(target, target.isoDate(), hint: 'YYYY-MM-DD');
            generators[s] = (r) {
              final m = (1 + r.nextInt(12)).toString().padLeft(2, '0');
              final d = (1 + r.nextInt(28)).toString().padLeft(2, '0');
              return '2026-$m-$d';
            };
            return s;
          }(),
        'isoDateTime' => () {
            final allowOffset = args.named['offset'] as bool? ?? false;
            final s = _carry(
              target,
              target.isoDateTime(
                precision: (args.named['precision'] as num?)?.toInt(),
                offset: allowOffset,
                local: args.named['local'] as bool? ?? false,
              ),
              hint: allowOffset ? 'YYYY-MM-DDTHH:MM:SS+HH:MM' : 'YYYY-MM-DDTHH:MM:SSZ',
            );
            generators[s] = (r) {
              final h = r.nextInt(24).toString().padLeft(2, '0');
              final m = r.nextInt(60).toString().padLeft(2, '0');
              return '2026-06-15T$h:$m:00${allowOffset ? '+02:00' : 'Z'}';
            };
            return s;
          }(),
        'isoTime' => () {
            final s = _carry(
              target,
              target.isoTime(
                precision: (args.named['precision'] as num?)?.toInt(),
              ),
              hint: 'HH:MM:SS',
            );
            generators[s] = (r) {
              final h = r.nextInt(24).toString().padLeft(2, '0');
              final m = r.nextInt(60).toString().padLeft(2, '0');
              return '$h:$m:00';
            };
            return s;
          }(),
        'contains' => target.contains(_reqString(args, 0, 'value', offset)),
        'startsWith' => target.startsWith(_reqString(args, 0, 'value', offset)),
        'endsWith' => target.endsWith(_reqString(args, 0, 'value', offset)),
        'exact' => target.exact(_reqString(args, 0, 'value', offset)),
        'contained' => () {
            final vals =
                _reqList(args, 0, 'values', offset).map((e) => e.toString()).toList();
            final s = target.contained(vals);
            if (vals.isNotEmpty) {
              choices[s] = vals;
              generators[s] = (r) => vals[r.nextInt(vals.length)];
            }
            return s;
          }(),
        'pattern' => target.pattern(
            args.positional.first is RegExp
                ? args.positional.first as RegExp
                : _reqString(args, 0, 'pattern', offset),
          ),
        'upperCase' => target.upperCase(),
        'lowerCase' => target.lowerCase(),
        'mixedCase' => target.mixedCase(),
        'letters' => target.letters(strict: args.named['strict'] as bool? ?? true),
        'digits' => target.digits(strict: args.named['strict'] as bool? ?? true),
        'alphanumeric' =>
          target.alphanumeric(strict: args.named['strict'] as bool? ?? true),
        _ => throw AcanthisDslParseException(
            'Unknown string method ".$method()".${_didYouMean(method, _stringMethodNames, prefix: '.')}',
            offset,
          ),
      };
    }

    if (target is AcanthisInt) {
      return switch (method) {
        'coerce' => target.coerce(),
        'gte' => target.gte(_reqInt(args, 0, 'value', offset)),
        'lte' => target.lte(_reqInt(args, 0, 'value', offset)),
        'gt' => target.gt(_reqInt(args, 0, 'value', offset)),
        'lt' => target.lt(_reqInt(args, 0, 'value', offset)),
        'between' => target.between(
            _reqInt(args, 0, 'min', offset),
            _reqInt(args, 1, 'max', offset),
          ),
        'positive' => target.positive(),
        'negative' => target.negative(),
        'nonNegative' => target.nonNegative(),
        'nonPositive' => target.nonPositive(),
        'multipleOf' => target.multipleOf(_reqInt(args, 0, 'value', offset)),
        'exact' => target.exact(_reqInt(args, 0, 'value', offset)),
        'enumerated' => target.enumerated(
            _reqList(args, 0, 'values', offset).map((e) => (e as num).toInt()).toList(),
          ),
        _ => throw AcanthisDslParseException(
            'Unknown integer method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisDouble) {
      return switch (method) {
        'coerce' => target.coerce(),
        'gte' => target.gte(_reqNum(args, 0, 'value', offset).toDouble()),
        'lte' => target.lte(_reqNum(args, 0, 'value', offset).toDouble()),
        'gt' => target.gt(_reqNum(args, 0, 'value', offset).toDouble()),
        'lt' => target.lt(_reqNum(args, 0, 'value', offset).toDouble()),
        'between' => target.between(
            _reqNum(args, 0, 'min', offset).toDouble(),
            _reqNum(args, 1, 'max', offset).toDouble(),
          ),
        'positive' => target.positive(),
        'negative' => target.negative(),
        'nonNegative' => target.nonNegative(),
        'nonPositive' => target.nonPositive(),
        'finite' => target.finite(),
        _ => throw AcanthisDslParseException(
            'Unknown doubleType method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisNumber) {
      return switch (method) {
        'coerce' => target.coerce(),
        'gte' => target.gte(_reqNum(args, 0, 'value', offset)),
        'lte' => target.lte(_reqNum(args, 0, 'value', offset)),
        'gt' => target.gt(_reqNum(args, 0, 'value', offset)),
        'lt' => target.lt(_reqNum(args, 0, 'value', offset)),
        'between' => target.between(
            _reqNum(args, 0, 'min', offset),
            _reqNum(args, 1, 'max', offset),
          ),
        'positive' => target.positive(),
        'negative' => target.negative(),
        'nonNegative' => target.nonNegative(),
        'nonPositive' => target.nonPositive(),
        'multipleOf' => target.multipleOf(_reqInt(args, 0, 'value', offset)),
        'exact' => target.exact(_reqNum(args, 0, 'value', offset)),
        'finite' => target.finite(),
        'integer' => target.integer(),
        'double' => target.double(),
        _ => throw AcanthisDslParseException(
            'Unknown number method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisBoolean) {
      return switch (method) {
        'coerce' => target.coerce(),
        'isTrue' => target.isTrue(),
        'isFalse' => target.isFalse(),
        _ => throw AcanthisDslParseException(
            'Unknown boolean method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisStringBool) {
      return switch (method) {
        'isTrue' => target.isTrue(),
        'isFalse' => target.isFalse(),
        _ => throw AcanthisDslParseException(
            'Unknown stringBool method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisUri) {
      return switch (method) {
        'https' => target.https(),
        'http' => target.http(),
        'scheme' => target.scheme(_reqString(args, 0, 'scheme', offset)),
        'schemes' => target.schemes(
            _reqList(args, 0, 'schemes', offset).map((e) => e.toString()),
          ),
        'host' => target.host(args.positional.firstOrNull as String?),
        'hasHost' => target.hasHost(),
        'absolute' => target.absolute(),
        'relative' => target.relative(),
        _ => throw AcanthisDslParseException(
            'Unknown uri method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisDuration) {
      return switch (method) {
        'coerce' => target.coerce(),
        'positive' => target.positive(),
        'negative' => target.negative(),
        'nonNegative' => target.nonNegative(),
        'nonPositive' => target.nonPositive(),
        'min' => target.min(args.positional.first as Duration),
        'max' => target.max(args.positional.first as Duration),
        'between' => target.between(
            args.positional[0] as Duration,
            args.positional[1] as Duration,
          ),
        _ => throw AcanthisDslParseException(
            'Unknown duration method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisBigInt) {
      return switch (method) {
        'coerce' => target.coerce(),
        'positive' => target.positive(),
        'negative' => target.negative(),
        'nonNegative' => target.nonNegative(),
        'nonPositive' => target.nonPositive(),
        _ => throw AcanthisDslParseException(
            'Unknown bigInt method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisBytes) {
      return switch (method) {
        'coerce' => target.coerce(),
        'min' => target.min(_reqInt(args, 0, 'length', offset)),
        'max' => target.max(_reqInt(args, 0, 'length', offset)),
        'length' => target.length(_reqInt(args, 0, 'length', offset)),
        'notEmpty' => target.notEmpty(),
        _ => throw AcanthisDslParseException(
            'Unknown bytes method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisDate) {
      return switch (method) {
        'coerce' => target.coerce(),
        'min' => target.min(args.positional.first as DateTime),
        'max' => target.max(args.positional.first as DateTime),
        _ => throw AcanthisDslParseException(
            'Unknown date method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisList) {
      return switch (method) {
        'min' => target.min(_reqInt(args, 0, 'min', offset)),
        'max' => target.max(_reqInt(args, 0, 'max', offset)),
        'length' => target.length(_reqInt(args, 0, 'length', offset)),
        'unique' => target.unique(),
        'contains' => target.contains(args.positional.first),
        _ => throw AcanthisDslParseException(
            'Unknown list method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisSet) {
      return switch (method) {
        'coerce' => target.coerce(),
        'min' => target.min(_reqInt(args, 0, 'min', offset)),
        'max' => target.max(_reqInt(args, 0, 'max', offset)),
        'length' => target.length(_reqInt(args, 0, 'length', offset)),
        'notEmpty' => target.notEmpty(),
        'contains' => target.contains(args.positional.first),
        _ => throw AcanthisDslParseException(
            'Unknown set method ".$method()"',
            offset,
          ),
      };
    }

    if (target is AcanthisTuple) {
      return switch (method) {
        'variadic' => target.variadic(),
        _ => throw AcanthisDslParseException(
            'Unknown tuple method ".$method()"',
            offset,
          ),
      };
    }

    if (target is ObjectSchema) {
      return switch (method) {
        'optionals' => target.optionals(
            _reqList(args, 0, 'fields', offset).map((e) => e.toString()).toList(),
          ),
        'partial' => target.partial(deep: args.named['deep'] as bool? ?? false),
        'patch' => target.patch(deep: args.named['deep'] as bool? ?? false),
        'passthrough' => target.passthrough(
            type: args.named['type'] as Schema<Object?, Object?>?,
          ),
        'unknownKeys' =>
          target.unknownKeys(args.positional.first as AcanthisUnknownKeys),
        'pick' => target.pick(
            _reqList(args, 0, 'fields', offset).map((e) => e.toString()),
          ),
        'omit' => target.omit(
            _reqList(args, 0, 'fields', offset).map((e) => e.toString()),
          ),
        'minProperties' =>
          target.minProperties(_reqInt(args, 0, 'min', offset)),
        'maxProperties' =>
          target.maxProperties(_reqInt(args, 0, 'max', offset)),
        'lengthProperties' =>
          target.lengthProperties(_reqInt(args, 0, 'length', offset)),
        'alias' => target.alias(
            _reqString(args, 0, 'field', offset),
            _reqString(args, 1, 'alias', offset),
          ),
        'aliases' => target.aliases({
            for (final e in _reqMap(args, 0, 'mapping', offset).entries)
              e.key.toString(): (e.value as List).map((x) => x.toString()),
          }),
        'namingConvention' => target.namingConvention(
            args.positional.first as AcanthisNamingConvention,
          ),
        'atLeastOneOf' => target.atLeastOneOf(
            _reqList(args, 0, 'fields', offset).map((e) => e.toString()),
            error: args.named['error'] as String?,
          ),
        'mutuallyExclusive' => target.mutuallyExclusive(
            _reqList(args, 0, 'fields', offset).map((e) => e.toString()),
            error: args.named['error'] as String?,
          ),
        'exactlyOneOf' => target.exactlyOneOf(
            _reqList(args, 0, 'fields', offset).map((e) => e.toString()),
            error: args.named['error'] as String?,
          ),
        'requiredTogether' => target.requiredTogether(
            _reqList(args, 0, 'fields', offset).map((e) => e.toString()),
            error: args.named['error'] as String?,
          ),
        'requiredWith' => target.requiredWith(
            _reqString(args, 0, 'field', offset),
            _reqList(args, 1, 'requiredFields', offset).map((e) => e.toString()),
            error: args.named['error'] as String?,
          ),
        'prohibitedWith' => target.prohibitedWith(
            _reqString(args, 0, 'field', offset),
            _reqList(args, 1, 'prohibitedFields', offset).map((e) => e.toString()),
            error: args.named['error'] as String?,
          ),
        _ => throw AcanthisDslParseException(
            'Unknown object method ".$method()".${_didYouMean(method, _objectMethodNames, prefix: '.')}',
            offset,
          ),
      };
    }

    throw AcanthisDslParseException('Cannot call ".$method()" here', offset);
  }

  String _reqString(_CallArgs args, int i, String name, int offset) {
    if (i >= args.positional.length || args.positional[i] is! String) {
      throw AcanthisDslParseException('Expected String for $name', offset);
    }
    return args.positional[i] as String;
  }

  int _reqInt(_CallArgs args, int i, String name, int offset) {
    if (i >= args.positional.length || args.positional[i] is! num) {
      throw AcanthisDslParseException('Expected int for $name', offset);
    }
    return (args.positional[i] as num).toInt();
  }

  num _reqNum(_CallArgs args, int i, String name, int offset) {
    if (i >= args.positional.length || args.positional[i] is! num) {
      throw AcanthisDslParseException('Expected number for $name', offset);
    }
    return args.positional[i] as num;
  }

  List<Object?> _reqList(_CallArgs args, int i, String name, int offset) {
    if (i >= args.positional.length || args.positional[i] is! List) {
      throw AcanthisDslParseException('Expected List for $name', offset);
    }
    return args.positional[i] as List<Object?>;
  }

  Map<Object?, Object?> _reqMap(_CallArgs args, int i, String name, int offset) {
    if (i >= args.positional.length || args.positional[i] is! Map) {
      throw AcanthisDslParseException('Expected Map for $name', offset);
    }
    return args.positional[i] as Map<Object?, Object?>;
  }

  Schema<Object?, Object?> _reqSchema(
    _CallArgs args,
    int i,
    String name,
    int offset,
  ) {
    if (i >= args.positional.length ||
        args.positional[i] is! Schema<Object?, Object?>) {
      throw AcanthisDslParseException('Expected Schema for $name', offset);
    }
    return args.positional[i] as Schema<Object?, Object?>;
  }
}

class _NamespaceRef {
  const _NamespaceRef(this.name);
  final String name;
}
