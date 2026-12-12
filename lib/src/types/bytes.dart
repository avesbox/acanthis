import 'dart:convert';
import 'dart:typed_data';

import '../common/issue.dart';
import '../common/issue_sink.dart';
import '../common/operations.dart';
import '../common/results.dart';
import '../common/schema_operations.dart';
import '../common/value_schema.dart';
import '../registries/metadata_registry.dart';

/// Base class for built-in [Uint8List] checks.
abstract base class BytesCheck implements Check<Uint8List> {
  const BytesCheck(this.code, {this.parameters = const {}});
  final String code;
  final Map<String, Object?> parameters;

  bool test(Uint8List value);

  @override
  void evaluate(Uint8List value, CheckContext context) {
    if (!test(value)) {
      context.addIssue(code, parameters: parameters);
    }
  }
}

final class MinBytesLengthCheck extends BytesCheck {
  MinBytesLengthCheck(this.minBytes)
    : super('minLength', parameters: singleIssueParameter('value', minBytes));
  final int minBytes;
  @override
  bool test(Uint8List value) => value.length >= minBytes;
}

final class MaxBytesLengthCheck extends BytesCheck {
  MaxBytesLengthCheck(this.maxBytes)
    : super('maxLength', parameters: singleIssueParameter('value', maxBytes));
  final int maxBytes;
  @override
  bool test(Uint8List value) => value.length <= maxBytes;
}

final class ExactBytesLengthCheck extends BytesCheck {
  ExactBytesLengthCheck(this.exactBytes)
    : super(
        'exactLength',
        parameters: singleIssueParameter('value', exactBytes),
      );
  final int exactBytes;
  @override
  bool test(Uint8List value) => value.length == exactBytes;
}

final class NotEmptyBytesCheck extends BytesCheck {
  const NotEmptyBytesCheck() : super('notEmpty');
  @override
  bool test(Uint8List value) => value.isNotEmpty;
}

/// First-class binary byte buffer schema returning [Uint8List].
///
/// Strict by default (accepts [Uint8List]). Call [coerce] to also accept
/// `List<int>` (validating each element is in `0..255`) or Base64 [String].
final class AcanthisBytes extends ValueSchemaBase<Uint8List, AcanthisBytes> {
  AcanthisBytes({this.coercionEnabled = false});

  AcanthisBytes._(
    this.coercionEnabled,
    SchemaOperations<Uint8List> operations,
    Uint8List? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final bool coercionEnabled;

  AcanthisBytes coerce() => copySchemaMetadata(
    this,
    AcanthisBytes._(true, operations, configuredDefault, ownDefault),
  );

  AcanthisBytes min(int length) => withCheck(MinBytesLengthCheck(length));
  AcanthisBytes max(int length) => withCheck(MaxBytesLengthCheck(length));
  AcanthisBytes length(int length) => withCheck(ExactBytesLengthCheck(length));
  AcanthisBytes notEmpty() => withCheck(const NotEmptyBytesCheck());

  @override
  AcanthisBytes rebuild(
    SchemaOperations<Uint8List> operations,
    Uint8List? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisBytes._(coercionEnabled, operations, defaultValue, hasDefault),
  );

  @override
  AcanthisOutcome<Uint8List> parseValue(Object? input, bool collect) {
    if (input is Uint8List) return AcanthisValid(input);
    if (coercionEnabled) {
      if (input is List) {
        final bytes = Uint8List(input.length);
        for (var i = 0; i < input.length; i++) {
          final item = input[i];
          if (item is! int || item < 0 || item > 255) {
            return AcanthisInvalid<Uint8List>.withoutValue(
              IssueSink.single(
                'type',
                parameters: const {'expected': 'Uint8List'},
              ).takeIssues(),
            );
          }
          bytes[i] = item;
        }
        return AcanthisValid(bytes);
      }
      if (input is String) {
        try {
          return AcanthisValid(base64Decode(input));
        } on FormatException {
          return AcanthisInvalid<Uint8List>.withoutValue(
            IssueSink.single('base64').takeIssues(),
          );
        }
      }
    }
    return AcanthisInvalid<Uint8List>.withoutValue(
      IssueSink.single(
        'type',
        parameters: const {'expected': 'Uint8List'},
      ).takeIssues(),
    );
  }
}

/// Construct a [Uint8List] binary data schema.
AcanthisBytes bytes() => AcanthisBytes();
