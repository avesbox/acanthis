import 'package:acanthis/src/common/operations.dart';
import 'package:meta/meta.dart';

import 'issue.dart' show AcanthisIssueSeverity;
import 'results.dart';
import '../registries/metadata_registry.dart';

/// Built-in composition exposes definition edges without recursively asking
/// descendants for capabilities. Third-party leaves retain their async hook.
@internal
abstract interface class SchemaGraphNode {
  bool get hasLocalAsync;
  Iterable<Schema<Object?, Object?>> get schemaChildren;
}

/// Export introspection for a bound lazy definition; validation stays private.
@internal
abstract interface class ResolvedSchema {
  Schema<Object?, Object?> get resolvedSchema;
  bool get hasWrapperOperations;
  bool get hasOwnDefault;
}

abstract class Schema<Input, Output> {
  const Schema();

  MetadataEntry<Output>? get metadataEntry =>
      schemaMetadata(this) as MetadataEntry<Output>?;
  String get metadataKey => schemaMetadataKey(this);
  Schema<Input, Output> meta(MetadataEntry<Output> metadata) {
    final source = this;
    return attachSchemaMetadata(
      copySchemaMetadata(
        this,
        MetadataSchemaView<Input, Output>(
          source is MetadataSchemaView<Input, Output> ? source.schema : source,
        ),
      ),
      metadata,
    );
  }

  /// Whether this schema requires asynchronous execution.
  bool get isAsync => false;

  /// Return the parsed value; invalid input throws [ValidationError].
  Output parse(Object? input);

  AcanthisOutcome<Output> tryParse(Object? input);

  /// Internal fail-fast composition without exception conversion at each node.
  /// External schemas can implement just the public raw-value parse method.
  @internal
  AcanthisOutcome<Output> parseOutcome(Object? input) {
    try {
      return AcanthisValid(parse(input));
    } on ValidationError catch (error) {
      final failure = error.failure;
      return failure is AcanthisOutcome<Output>
          ? failure as AcanthisOutcome<Output>
          : AcanthisInvalid<Output>.withoutValue(error.issues);
    }
  }

  Future<Output> parseAsync(Object? input) async =>
      (await parseOutcomeAsync(input)).valueOrThrow;

  Future<AcanthisOutcome<Output>> tryParseAsync(Object? input) async =>
      tryParse(input);

  @internal
  Future<AcanthisOutcome<Output>> parseOutcomeAsync(Object? input) async =>
      parseOutcome(input);

  bool validate(Object? input) => parseOutcome(input).isValid;

  bool tryValidate(Object? input) => tryParse(input).isValid;

  Future<bool> validateAsync(Object? input) async =>
      (await parseOutcomeAsync(input)).isValid;

  Future<bool> tryValidateAsync(Object? input) async =>
      (await tryParseAsync(input)).isValid;
}

/// A metadata-only view for third-party schemas; native types keep their type.
@internal
final class MetadataSchemaView<I, O> extends Schema<I, O>
    with AsyncSchema<I, O>, ValidationSchema<I, O>, DefaultSchema<I, O>
    implements SchemaGraphNode, ResolvedSchema {
  MetadataSchemaView(this.schema);
  final Schema<I, O> schema;
  @override
  O parse(Object? input) => schema.parse(input);
  @override
  AcanthisOutcome<O> parseOutcome(Object? input) => schema.parseOutcome(input);
  @override
  AcanthisOutcome<O> tryParse(Object? input) => schema.tryParse(input);
  @override
  Future<O> parseAsync(Object? input) async =>
      (await parseOutcomeAsync(input)).valueOrThrow;
  @override
  Future<AcanthisOutcome<O>> parseOutcomeAsync(Object? input) =>
      schema.parseOutcomeAsync(input);
  @override
  Future<AcanthisOutcome<O>> tryParseAsync(Object? input) =>
      schema.tryParseAsync(input);
  @override
  bool get isAsync => schema.isAsync;
  @override
  bool get hasDefault =>
      schema is DefaultSchema<I, O> &&
      (schema as DefaultSchema<I, O>).hasDefault;
  @override
  O? get defaultValue => schema is DefaultSchema<I, O>
      ? (schema as DefaultSchema<I, O>).defaultValue
      : null;
  @override
  bool get hasLocalAsync => false;
  @override
  Iterable<Schema<Object?, Object?>> get schemaChildren => [schema];
  @override
  Schema<Object?, Object?> get resolvedSchema => schema;
  @override
  bool get hasWrapperOperations => false;
  @override
  bool get hasOwnDefault => false;
}

/// Exposes a null-substituting default to composition schemas.
/// A missing object field is still required unless it has an explicit default.
mixin DefaultSchema<Input, Output> on Schema<Input, Output> {
  Output? get defaultValue;

  bool get hasDefault => defaultValue != null;
}

mixin AsyncSchema<Input, Output> on Schema<Input, Output> {
  @override
  bool get isAsync => true;

  @override
  Future<Output> parseAsync(Object? input);

  @override
  Future<AcanthisOutcome<Output>> tryParseAsync(Object? input);

  @override
  @internal
  Future<AcanthisOutcome<Output>> parseOutcomeAsync(Object? input) async {
    try {
      return AcanthisValid(await parseAsync(input));
    } on ValidationError catch (error) {
      final failure = error.failure;
      return failure is AcanthisOutcome<Output>
          ? failure as AcanthisOutcome<Output>
          : AcanthisInvalid<Output>.withoutValue(error.issues);
    }
  }
}

mixin CheckableSchema<Input, Output> on Schema<Input, Output> {
  List<Check<Output>> get checks;

  /// Add a typed predicate, optionally defining its default catalog message,
  /// diagnostic [severity], and active validation [groups].
  Schema<Input, Output> refine({
    required bool Function(Output) onCheck,
    String? error,
    String name = 'custom',
    AcanthisIssueSeverity severity = AcanthisIssueSeverity.error,
    Set<String> groups = const {},
  });

  /// Add a non-blocking warning predicate.
  Schema<Input, Output> warn({
    required bool Function(Output) onCheck,
    String? error,
    String name = 'warning',
    Set<String> groups = const {},
  }) => refine(
    onCheck: onCheck,
    error: error,
    name: name,
    severity: AcanthisIssueSeverity.warning,
    groups: groups,
  );

  Schema<Input, Output> withCheck(Check<Output> check);
}

mixin TransformableSchema<Input, Output> on Schema<Input, Output> {
  List<Transform<Output, Output>> get transformations;

  /// Transform the current value while preserving the schema's output type.
  Schema<Input, Output> transform(Output Function(Output) onTransform);

  Schema<Input, Output> withTransform(Transform<Output, Output> transform);
}

mixin ValidationSchema<Input, Output> on Schema<Input, Output> {
  @override
  bool validate(Object? input) => parseOutcome(input).isValid;

  @override
  bool tryValidate(Object? input) => tryParse(input).isValid;

  @override
  Future<bool> validateAsync(Object? input) async =>
      (await parseOutcomeAsync(input)).isValid;

  @override
  Future<bool> tryValidateAsync(Object? input) async =>
      (await tryParseAsync(input)).isValid;
}
