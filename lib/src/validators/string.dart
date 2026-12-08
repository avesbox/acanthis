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
  UrlStringCheck() : super('url');
  @override
  bool test(String value) {
    if (value.isEmpty) return false;
    final uri = Uri.tryParse(value);
    return uri != null && uri.hasScheme && uri.host.isNotEmpty;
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


