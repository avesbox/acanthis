import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:email_validator/email_validator.dart';

import '../common/issue.dart' show freezeIssueParameters;
import '../common/operations.dart';
import 'password_range_lookup_stub.dart'
    if (dart.library.io) 'password_range_lookup_io.dart';

/// Built-in predicates have a direct execution path without a context on success.
/// Custom checks implement [Check] and receive the normal diagnostic context.
sealed class StringCheck implements Check<String> {
  StringCheck(this.code, {Map<String, Object?> parameters = const {}})
    : parameters = parameters.isEmpty
          ? const {}
          : freezeIssueParameters(parameters);

  const StringCheck._frozen(this.code, this.parameters);

  final String code;
  final Map<String, Object?> parameters;

  bool test(String value);

  @override
  void evaluate(String value, CheckContext context) {
    if (!test(value)) context.addIssue(code, parameters: parameters);
  }
}

final class EmailStringCheck extends StringCheck {

  final RegExp? pattern;

  EmailStringCheck({this.pattern}) : super('email');
  @override
  bool test(String value) {
    if (pattern != null) {
      return pattern!.hasMatch(value);
    }
    return EmailValidator.validate(value);
  }
}

final class MinStringLengthCheck extends StringCheck {
  MinStringLengthCheck(this.value)
    : super('minLength', parameters: {'value': value});
  final int value;
  @override
  bool test(String value) => value.length >= this.value;
}

final class MaxStringLengthCheck extends StringCheck {
  MaxStringLengthCheck(this.value)
    : super('maxLength', parameters: {'value': value});
  final int value;
  @override
  bool test(String value) => value.length <= this.value;
}

final class ExactStringLengthCheck extends StringCheck {
  ExactStringLengthCheck(this.value)
    : super('exactLength', parameters: {'value': value});
  final int value;
  @override
  bool test(String value) => value.length == this.value;
}

final class UriStringCheck extends StringCheck {
  UriStringCheck() : super('uri');
  @override
  bool test(String value) => Uri.tryParse(value) != null;
}

final class UrlStringCheck extends StringCheck {

  /// The hostname to validate against. If null, any hostname is accepted.
  final RegExp? hostname;

  /// The protocol to validate against. If null, any protocol is accepted.
  final RegExp? protocol;

  UrlStringCheck({this.hostname, this.protocol}) : super('url');
  @override
  bool test(String value) {
    if (value.isEmpty) return false;
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return false;
    }
    if (hostname != null && !hostname!.hasMatch(uri.host)) {
      return false;
    }
    if (protocol != null && !protocol!.hasMatch(uri.scheme)) {
      return false;
    }
    return true;
  }
}

const _strictTrueParameters = <String, Object?>{'strict': true};
const _strictFalseParameters = <String, Object?>{'strict': false};

class _RegexStringCheck extends StringCheck {
  _RegexStringCheck(super.code, this.regExp, {super.parameters});
  const _RegexStringCheck._frozen(super.code, this.regExp, super.parameters)
    : super._frozen();
  final RegExp regExp;
  @override
  bool test(String value) => regExp.hasMatch(value);
}

final class PatternLettersStringChecks extends _RegexStringCheck {
  PatternLettersStringChecks({this.strict = true})
    : super._frozen(
        'letters',
        strict ? _strictPattern : _loosePattern,
        strict ? _strictTrueParameters : _strictFalseParameters,
      );
  static final _strictPattern = RegExp(r'^[a-zA-Z]+$');
  static final _loosePattern = RegExp(r'[a-zA-Z]+');
  final bool strict;
}

final class PatternDigitsStringChecks extends _RegexStringCheck {
  PatternDigitsStringChecks({this.strict = true})
    : super._frozen(
        'digits',
        strict ? _strictPattern : _loosePattern,
        strict ? _strictTrueParameters : _strictFalseParameters,
      );
  static final _strictPattern = RegExp(r'^[0-9]+$');
  static final _loosePattern = RegExp(r'[0-9]+');
  final bool strict;
}

final class PatternAlphanumericStringChecks extends _RegexStringCheck {
  PatternAlphanumericStringChecks({this.strict = true})
    : super._frozen(
        'alphanumeric',
        strict ? _strictPattern : _loosePattern,
        strict ? _strictTrueParameters : _strictFalseParameters,
      );
  static final _strictPattern = RegExp(r'^[a-zA-Z0-9]+$');
  static final _loosePattern = RegExp(r'[a-zA-Z0-9]+');
  final bool strict;
}

final class PatternAlphanumericWithSpacesStringChecks
    extends _RegexStringCheck {
  PatternAlphanumericWithSpacesStringChecks({this.strict = true})
    : super._frozen(
        'alphanumericWithSpaces',
        strict ? _strictPattern : _loosePattern,
        strict ? _strictTrueParameters : _strictFalseParameters,
      );
  static final _strictPattern = RegExp(r'^[a-zA-Z0-9 ]+$');
  static final _loosePattern = RegExp(r'[a-zA-Z0-9 ]+');
  final bool strict;
}

final class PatternSpecialCharactersStringChecks extends _RegexStringCheck {
  PatternSpecialCharactersStringChecks({this.strict = true})
    : super._frozen(
        'specialCharacters',
        strict ? _strictPattern : _loosePattern,
        strict ? _strictTrueParameters : _strictFalseParameters,
      );
  static final _strictPattern = RegExp(r'^[!@#\$%^&*(),.?":{}|<>]+$');
  static final _loosePattern = RegExp(r'[!@#\$%^&*(),.?":{}|<>]+');
  final bool strict;
}

final class PatternAllCharactersStringChecks extends _RegexStringCheck {
  PatternAllCharactersStringChecks({this.strict = true})
    : super._frozen(
        'allCharacters',
        strict ? _strictPattern : _loosePattern,
        strict ? _strictTrueParameters : _strictFalseParameters,
      );
  static final _strictPattern = RegExp(
    r'^[a-zA-Z0-9!@#\$%^&*(),.?":{}\(\)\[\];_\-\?\!\£\|<> ]+$',
  );
  static final _loosePattern = RegExp(
    r'[a-zA-Z0-9!@#\$%^&*(),.?":{}\(\)\[\];_\-\?\!\£\|<> ]+',
  );
  final bool strict;
}

final class PatternCuidStringChecks extends _RegexStringCheck {
  PatternCuidStringChecks() : super._frozen('cuid', _pattern, const {});
  static final _pattern = RegExp(r'^c[^\s-]{8,}$', caseSensitive: false);
}

final class PatternCuid2StringChecks extends _RegexStringCheck {
  PatternCuid2StringChecks() : super._frozen('cuid2', _pattern, const {});
  static final _pattern = RegExp(r'^[0-9a-z]+$', caseSensitive: false);
}

final class PatternUlidStringChecks extends _RegexStringCheck {
  PatternUlidStringChecks() : super._frozen('ulid', _pattern, const {});
  static final _pattern = RegExp(
    r'^[0-9A-HJKMNP-TV-Z]{26}$',
    caseSensitive: false,
  );
}

enum UuidVersion { v1, v2, v3, v4, v5, v6, v7, v8 }

final class PatternUuidStringChecks extends _RegexStringCheck {
  /// The version of the UUID to validate against. If null, any version is accepted.
  final UuidVersion? version;

  PatternUuidStringChecks({this.version})
    : super._frozen('uuid', uuidPattern(version), _parametersFor(version));

  static final _anyVersionPattern = RegExp(
    r'^(?:[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}|00000000-0000-0000-0000-000000000000|ffffffff-ffff-ffff-ffff-ffffffffffff)$',
    caseSensitive: false,
  );

  static final Map<UuidVersion, RegExp> _versionPatterns = {
    for (final version in UuidVersion.values)
      version: RegExp(
        '^[0-9a-f]{8}-[0-9a-f]{4}-${version.name.substring(1)}[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\$',
        caseSensitive: false,
      ),
  };

  static Map<String, Object?> _parametersFor(UuidVersion? version) =>
      switch (version) {
        null => const {},
        UuidVersion.v1 => const {'version': 'v1'},
        UuidVersion.v2 => const {'version': 'v2'},
        UuidVersion.v3 => const {'version': 'v3'},
        UuidVersion.v4 => const {'version': 'v4'},
        UuidVersion.v5 => const {'version': 'v5'},
        UuidVersion.v6 => const {'version': 'v6'},
        UuidVersion.v7 => const {'version': 'v7'},
        UuidVersion.v8 => const {'version': 'v8'},
      };

  static RegExp uuidPattern(UuidVersion? version) =>
      version == null ? _anyVersionPattern : _versionPatterns[version]!;
}

final class PatternGuidStringChecks extends _RegexStringCheck {
  PatternGuidStringChecks() : super._frozen('guid', _pattern, const {});
  static final _pattern = RegExp(
    r'^([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})$',
    caseSensitive: false,
  );
}

final class PatternNanoidStringChecks extends _RegexStringCheck {
  PatternNanoidStringChecks() : super._frozen('nanoid', _pattern, const {});
  static final _pattern = RegExp(r'^[a-z0-9_-]{21}$', caseSensitive: false);
}

final class PatternJwtStringChecks extends _RegexStringCheck {
  PatternJwtStringChecks() : super._frozen('jwt', _pattern, const {});
  static final _pattern = RegExp(
    r'^[A-Za-z0-9-_]+\.[A-Za-z0-9-_]+\.[A-Za-z0-9-_]*$',
    caseSensitive: false,
  );
}

final class PatternBase64StringChecks extends _RegexStringCheck {
  PatternBase64StringChecks() : super._frozen('base64', _pattern, const {});
  static final _pattern = RegExp(
    r'^([0-9a-zA-Z+/]{4})*(([0-9a-zA-Z+/]{2}==)|([0-9a-zA-Z+/]{3}=))?$',
    caseSensitive: false,
  );
}

final class PatternTimeStringChecks extends _RegexStringCheck {
  PatternTimeStringChecks() : super._frozen('time', _pattern, const {});
  static final _pattern = RegExp(
    r'^([0-1]?[0-9]|2[0-3]):[0-5][0-9](?::([0-5]\d))?$',
    caseSensitive: false,
  );
}

final class PatternHexColorStringChecks extends StringCheck {
  PatternHexColorStringChecks() : super('hexColor');
  static final _pattern = RegExp(r'^#[0-9a-fA-F]{6}$');
  @override
  bool test(String value) => value.length == 7 && _pattern.hasMatch(value);
}

final class PatternStringCheck extends _RegexStringCheck {
  PatternStringCheck(Pattern pattern)
    : super('pattern', _compile(pattern), parameters: {'regExp': pattern});

  static RegExp _compile(Pattern pattern) => switch (pattern) {
    RegExp() => pattern,
    String() => RegExp(pattern),
    _ => throw ArgumentError.value(
      pattern,
      'pattern',
      'Expected String or RegExp',
    ),
  };
}

final class EnumeratedStringCheck<T extends Enum> extends StringCheck {
  factory EnumeratedStringCheck({
    required List<T> enumValues,
    String Function(String)? nameTransformer,
  }) {
    final entries = List<T>.unmodifiable(enumValues);
    if (entries.isEmpty) {
      throw ArgumentError('Enumeration values cannot be empty');
    }
    final names = List<String>.unmodifiable([
      for (final entry in entries)
        nameTransformer?.call(entry.name) ?? entry.name,
    ]);
    return EnumeratedStringCheck._(entries, names);
  }

  EnumeratedStringCheck._(this.enumValues, this.values)
    : _allowed = Set.unmodifiable(values),
      super('enumerated', parameters: {'values': values});
  final List<T> enumValues;
  final List<String> values;
  final Set<String> _allowed;
  @override
  bool test(String value) => _allowed.contains(value);
}

final class ContainedStringCheck extends StringCheck {
  factory ContainedStringCheck({required Iterable<String> values}) {
    final entries = List<String>.unmodifiable(values);
    if (entries.isEmpty) throw ArgumentError('Values cannot be empty');
    return ContainedStringCheck._(entries);
  }
  ContainedStringCheck._(this.values)
    : _allowed = Set.unmodifiable(values),
      super('enumerated', parameters: {'values': values});
  final List<String> values;
  final Set<String> _allowed;
  @override
  bool test(String value) => _allowed.contains(value);
}

final class RequiredStringCheck extends StringCheck {
  RequiredStringCheck() : super('required');
  @override
  bool test(String value) => value.isNotEmpty;
}

final class NotEmptyStringCheck extends StringCheck {
  NotEmptyStringCheck() : super('notEmpty');
  @override
  bool test(String value) => value.isNotEmpty;
}

final class ContainsStringCheck extends StringCheck {
  ContainsStringCheck(this.value)
    : super('contains', parameters: {'value': value});
  final String value;
  @override
  bool test(String value) => value.contains(this.value);
}

final class StartsWithStringCheck extends StringCheck {
  StartsWithStringCheck(this.value)
    : super('startsWith', parameters: {'value': value});
  final String value;
  @override
  bool test(String value) => value.startsWith(this.value);
}

final class EndsWithStringCheck extends StringCheck {
  EndsWithStringCheck(this.value)
    : super('endsWith', parameters: {'value': value});
  final String value;
  @override
  bool test(String value) => value.endsWith(this.value);
}

final class CardStringCheck extends StringCheck {
  CardStringCheck() : super('card');
  static final _nonDigits = RegExp(r'\D');
  @override
  bool test(String value) {
    final number = value.replaceAll(_nonDigits, '');
    if (number.length < 13 || number.length > 19) return false;
    var sum = 0;
    var alternate = false;
    for (var index = number.length - 1; index >= 0; index--) {
      var digit = number.codeUnitAt(index) - 48;
      if (alternate) {
        digit *= 2;
        if (digit > 9) digit -= 9;
      }
      sum += digit;
      alternate = !alternate;
    }
    return sum % 10 == 0;
  }
}

final class UpperCaseStringCheck extends StringCheck {
  UpperCaseStringCheck() : super('upperCase');
  @override
  bool test(String value) => value == value.toUpperCase();
}

final class LowerCaseStringCheck extends StringCheck {
  LowerCaseStringCheck() : super('lowerCase');
  @override
  bool test(String value) => value == value.toLowerCase();
}

final class MixedCaseStringCheck extends StringCheck {
  MixedCaseStringCheck() : super('mixedCase');
  @override
  bool test(String value) =>
      value != value.toUpperCase() && value != value.toLowerCase();
}

final class DateTimeStringCheck extends StringCheck {
  DateTimeStringCheck() : super('dateTime');
  @override
  bool test(String value) => DateTime.tryParse(value) != null;
}

bool _isLeapYear(int year) =>
    (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

int _daysInMonth(int year, int month) => switch (month) {
  1 || 3 || 5 || 7 || 8 || 10 || 12 => 31,
  4 || 6 || 9 || 11 => 30,
  2 => _isLeapYear(year) ? 29 : 28,
  _ => 0,
};

bool _isValidCalendarDate(String yearText, String monthText, String dayText) {
  final year = int.parse(yearText);
  final month = int.parse(monthText);
  final day = int.parse(dayText);
  return day >= 1 && day <= _daysInMonth(year, month);
}

String _isoTimeFragment(int? precision) {
  if (precision != null && precision < -1) {
    throw ArgumentError.value(
      precision,
      'precision',
      'Must be -1 or greater',
    );
  }
  return switch (precision) {
    null => r'(?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d(?:\.\d+)?)?',
    -1 => r'(?:[01]\d|2[0-3]):[0-5]\d',
    0 => r'(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d',
    _ => '(?:[01]\\d|2[0-3]):[0-5]\\d:[0-5]\\d\\.\\d{$precision}',
  };
}

final class IsoDateStringCheck extends StringCheck {
  IsoDateStringCheck() : super._frozen('isoDate', const {});

  static final _pattern = RegExp(
    r'^(\d{4})-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$',
  );

  @override
  bool test(String value) {
    if (value.length != 10) return false;
    final match = _pattern.firstMatch(value);
    if (match == null) return false;
    return _isValidCalendarDate(match[1]!, match[2]!, match[3]!);
  }
}

final class IsoTimeStringCheck extends _RegexStringCheck {
  IsoTimeStringCheck({this.precision})
    : super._frozen(
        'isoTime',
        _patternFor(precision),
        _parametersFor(precision),
      );

  /// Exact fractional second digits, `0` for whole seconds, `-1` for minutes only,
  /// or `null` to allow `HH:MM`, `HH:MM:SS`, and arbitrary fractional digits.
  final int? precision;

  static final _defaultPattern = RegExp('^${_isoTimeFragment(null)}\$');
  static final _minutePattern = RegExp('^${_isoTimeFragment(-1)}\$');
  static final _secondPattern = RegExp('^${_isoTimeFragment(0)}\$');
  static final _milliPattern = RegExp('^${_isoTimeFragment(3)}\$');
  static final _microPattern = RegExp('^${_isoTimeFragment(6)}\$');

  static RegExp _patternFor(int? precision) => switch (precision) {
    null => _defaultPattern,
    -1 => _minutePattern,
    0 => _secondPattern,
    3 => _milliPattern,
    6 => _microPattern,
    _ => RegExp('^${_isoTimeFragment(precision)}\$'),
  };

  static Map<String, Object?> _parametersFor(int? precision) =>
      precision == null ? const {} : Map.unmodifiable({'precision': precision});
}

final class IsoDateTimeStringCheck extends StringCheck {
  IsoDateTimeStringCheck({
    this.precision,
    this.offset = false,
    this.local = false,
  }) : _pattern = _patternFor(precision, offset, local),
       super._frozen(
         'isoDateTime',
         _parametersFor(precision, offset, local),
       );

  /// Exact fractional second digits, `0` for whole seconds, `-1` for minutes only,
  /// or `null` to allow `HH:MM`, `HH:MM:SS`, and arbitrary fractional digits.
  final int? precision;

  /// Whether numeric timezone offsets (`±HH:MM`, `±HHMM`, `±HH`) are accepted in addition to `Z`.
  final bool offset;

  /// Whether local datetimes without a timezone suffix are accepted.
  final bool local;

  final RegExp _pattern;

  static const _datePrefix = r'^(\d{4})-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])T';

  static final _defaultUtcPattern = _compile(null, false, false);
  static final _defaultOffsetPattern = _compile(null, true, false);
  static final _defaultLocalPattern = _compile(null, false, true);
  static final _defaultOffsetLocalPattern = _compile(null, true, true);

  static RegExp _compile(int? precision, bool offset, bool local) {
    final time = _isoTimeFragment(precision);
    final zone = switch ((offset, local)) {
      (false, false) => 'Z',
      (true, false) => r'(?:Z|[+-](?:[01]\d|2[0-3])(?::?[0-5]\d)?)',
      (false, true) => 'Z?',
      (true, true) => r'(?:Z|[+-](?:[01]\d|2[0-3])(?::?[0-5]\d)?)?',
    };
    return RegExp('$_datePrefix$time$zone\$');
  }

  static RegExp _patternFor(int? precision, bool offset, bool local) {
    if (precision == null) {
      return switch ((offset, local)) {
        (false, false) => _defaultUtcPattern,
        (true, false) => _defaultOffsetPattern,
        (false, true) => _defaultLocalPattern,
        (true, true) => _defaultOffsetLocalPattern,
      };
    }
    return _compile(precision, offset, local);
  }

  static Map<String, Object?> _parametersFor(
    int? precision,
    bool offset,
    bool local,
  ) {
    if (precision == null && !offset && !local) return const {};
    return Map.unmodifiable({
      if (precision != null) 'precision': precision,
      if (offset) 'offset': true,
      if (local) 'local': true,
    });
  }

  @override
  bool test(String value) {
    final match = _pattern.firstMatch(value);
    if (match == null) return false;
    return _isValidCalendarDate(match[1]!, match[2]!, match[3]!);
  }
}

/// Returns HIBP range response text for a five-character SHA-1 prefix.
/// Supplying a lookup makes the check usable with a cached/offline provider.
typedef PasswordRangeLookup = Future<String> Function(String prefix);

final class UncompromisedStringCheck implements AsyncCheck<String> {
  UncompromisedStringCheck({PasswordRangeLookup? lookup})
    : _lookup = lookup ?? defaultPasswordRangeLookup;
  final PasswordRangeLookup _lookup;
  static final _row = RegExp(r'^([0-9A-Fa-f]{35}):([0-9]+)$');

  @override
  Future<void> evaluate(String value, CheckContext context) async {
    final hash = sha1.convert(utf8.encode(value)).toString().toUpperCase();
    final body = await _lookup(hash.substring(0, 5));
    var compromised = false;
    var hasRow = false;
    for (final line in const LineSplitter().convert(body)) {
      final match = _row.firstMatch(line);
      final count = match == null ? null : int.tryParse(match[2]!);
      if (match == null || count == null) {
        throw const FormatException('Malformed password range response');
      }
      hasRow = true;
      if (count > 0 && match[1]!.toUpperCase() == hash.substring(5)) {
        compromised = true;
      }
    }
    if (!hasRow) throw const FormatException('Empty password range response');
    if (compromised) context.addIssue('uncompromised');
  }
}

final class IbanStringCheck extends StringCheck {
  IbanStringCheck() : super._frozen('iban', const {});
  static final _ibanPattern = RegExp(
    r'^[A-Z]{2}(?!00|01|99)[0-9]{2}[A-Z0-9]{11,30}$',
    caseSensitive: false,
  );

  @override
  bool test(String value) {
    if (!_ibanPattern.hasMatch(value)) return false;
    return isIso7064Mod97(value);
  }

  /// Validates ISO 13616 / ISO 7064 Mod 97-10 checksum
  bool isIso7064Mod97(String iban) {
    var remainder = 0;
    for (var i = 4; i < iban.length; i++) {
      remainder = _stepMod97(remainder, iban.codeUnitAt(i));
    }
    for (var i = 0; i < 4; i++) {
      remainder = _stepMod97(remainder, iban.codeUnitAt(i));
    }
    return remainder == 1;
  }

  static int _stepMod97(int remainder, int codeUnit) {
    if (codeUnit >= 97) return (remainder * 100 + (codeUnit - 87)) % 97;
    if (codeUnit >= 65) return (remainder * 100 + (codeUnit - 55)) % 97;
    return (remainder * 10 + (codeUnit - 48)) % 97;
  }
}


