import '../registries/metadata_registry.dart';
import '../common/fast_schema.dart';
import '../common/issue_sink.dart';
import '../common/results.dart';
import '../common/schema_operations.dart';
import '../common/value_schema.dart';
import '../validators/boolean.dart';

final class AcanthisBoolean extends ValueSchemaBase<bool, AcanthisBoolean>
    implements FastSchema<bool> {
  AcanthisBoolean({this.coercionEnabled = false, bool? defaultValue})
    : super(configuredDefault: defaultValue, ownDefault: defaultValue != null);
  AcanthisBoolean._(
    this.coercionEnabled,
    SchemaOperations<bool> operations,
    bool? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );
  final bool coercionEnabled;
  bool get isIdentity => !hasOperations && !coercionEnabled && !hasDefault;
  AcanthisBoolean coerce() => copySchemaMetadata(
    this,
    AcanthisBoolean._(true, operations, configuredDefault, ownDefault),
  );
  AcanthisBoolean isTrue() => withCheck(const IsTrueCheck());
  AcanthisBoolean isFalse() => withCheck(const IsFalseCheck());
  @override
  AcanthisBoolean rebuild(
    SchemaOperations<bool> operations,
    bool? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisBoolean._(coercionEnabled, operations, defaultValue, hasDefault),
  );

  bool? _decode(Object? input) {
    if (input is bool) return input;
    if (coercionEnabled) {
      if (input is num) {
        if (input == 1) return true;
        if (input == 0) return false;
      } else if (input is String) {
        return switch (input.trim().toLowerCase()) {
          'true' || '1' => true,
          'false' || '0' => false,
          _ => null,
        };
      }
    }
    return null;
  }

  @override
  AcanthisOutcome<bool> parseValue(Object? input, bool collect) {
    final value = _decode(input);
    return value == null
        ? AcanthisInvalid<bool>.withoutValue(
            IssueSink.single(
              'type',
              parameters: const {'expected': 'bool'},
            ).takeIssues(),
          )
        : AcanthisValid(value);
  }

  late final bool _fastChecks =
      !coercionEnabled &&
      !isAsync &&
      transformations.isEmpty &&
      checks.every((check) => check is BooleanCheck);
  @override
  bool get canFast => isIdentity || _fastChecks;
  @override
  bool? tryFast(Object? input) {
    if (!canFast) return null;
    input ??= defaultValue;
    if (input is! bool) return null;
    for (final check in checks) {
      if (!(check as BooleanCheck).test(input)) return null;
    }
    return input;
  }
}

AcanthisBoolean boolean() => AcanthisBoolean();

/// Configurable string-to-boolean schema for env vars, CLI flags, and query params.
///
/// Accepts `bool` values directly or trimmed strings matching [truthy] / [falsy].
final class AcanthisStringBool
    extends ValueSchemaBase<bool, AcanthisStringBool> {
  static const defaultTruthy = {'true', '1', 'yes', 'on', 'y'};
  static const defaultFalsy = {'false', '0', 'no', 'off', 'n'};

  factory AcanthisStringBool({
    Iterable<String> truthy = defaultTruthy,
    Iterable<String> falsy = defaultFalsy,
    bool caseSensitive = false,
    bool? defaultValue,
  }) {
    String norm(String v) => caseSensitive ? v.trim() : v.trim().toLowerCase();
    final t = Set<String>.unmodifiable(truthy.map(norm));
    final f = Set<String>.unmodifiable(falsy.map(norm));
    if (t.isEmpty || f.isEmpty) {
      throw ArgumentError('truthy and falsy sets must not be empty');
    }
    if (t.intersection(f).isNotEmpty) {
      throw ArgumentError('truthy and falsy sets must be disjoint');
    }
    return AcanthisStringBool._(
      t,
      f,
      caseSensitive,
      SchemaOperations<bool>(),
      defaultValue,
      defaultValue != null,
    );
  }

  AcanthisStringBool._(
    this.truthy,
    this.falsy,
    this.caseSensitive,
    SchemaOperations<bool> operations,
    bool? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final Set<String> truthy;
  final Set<String> falsy;
  final bool caseSensitive;

  AcanthisStringBool isTrue() => withCheck(const IsTrueCheck());
  AcanthisStringBool isFalse() => withCheck(const IsFalseCheck());

  @override
  AcanthisStringBool rebuild(
    SchemaOperations<bool> operations,
    bool? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisStringBool._(
      truthy,
      falsy,
      caseSensitive,
      operations,
      defaultValue,
      hasDefault,
    ),
  );

  @override
  AcanthisOutcome<bool> parseValue(Object? input, bool collect) {
    if (input is bool) return AcanthisValid(input);
    if (input is String) {
      final normalized = caseSensitive
          ? input.trim()
          : input.trim().toLowerCase();
      if (truthy.contains(normalized)) return AcanthisValid(true);
      if (falsy.contains(normalized)) return AcanthisValid(false);
    }
    return AcanthisInvalid<bool>.withoutValue(
      IssueSink.single(
        'type',
        parameters: const {'expected': 'bool'},
      ).takeIssues(),
    );
  }
}

/// Construct a configurable string-to-boolean schema.
AcanthisStringBool stringBool({
  Iterable<String> truthy = AcanthisStringBool.defaultTruthy,
  Iterable<String> falsy = AcanthisStringBool.defaultFalsy,
  bool caseSensitive = false,
}) => AcanthisStringBool(
  truthy: truthy,
  falsy: falsy,
  caseSensitive: caseSensitive,
);
