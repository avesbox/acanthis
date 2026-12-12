import 'package:meta/meta.dart';

import '../common/issue.dart';
import '../common/map_schema.dart';
import '../common/results.dart';
import '../common/schema.dart';
import '../common/schema_graph.dart';
import '../common/validation_scope.dart';
import '../common/value_schema.dart';
import '../registries/metadata_registry.dart';

/// A representation-preserving nominal brand schema wrapping a validated [inner]
/// value of type [U] into a branded Dart type [B] (such as an extension type or
/// wrapper class).
///
/// Validation failures from [inner] retain their original codes, paths,
/// parameters, and union branches. The explicit [brandName] provides stable
/// schema-level identity independent of Dart extension-type erasure.
///
/// Audited JSON Schema and OpenAPI 3.1 exports preserve the representation of
/// [inner] when the brand adds no unaudited checks or transformations. Set
/// [includeBrandExtension] to `true` to opt into emitting `x-acanthis-brand`.
final class AcanthisBrand<U, B>
    extends ValueSchemaBase<B, AcanthisBrand<U, B>> {
  factory AcanthisBrand({
    required Schema<Object?, U> inner,
    required B Function(U value) wrap,
    required String name,
    bool includeBrandExtension = false,
    B? defaultValue,
    bool hasDefault = false,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Brand name must not be empty');
    }
    return AcanthisBrand._(
      inner,
      wrap,
      trimmed,
      includeBrandExtension,
      SchemaOperations<B>(),
      defaultValue,
      hasDefault || defaultValue != null,
    );
  }

  AcanthisBrand._(
    this.inner,
    this.wrapFn,
    this.brandName,
    this.includeBrandExtension,
    SchemaOperations<B> operations,
    B? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  /// The underlying representation schema.
  final Schema<Object?, U> inner;

  /// Converts a valid [U] value into its nominal branded type [B].
  final B Function(U value) wrapFn;

  /// Explicit, erasure-independent brand identifier.
  final String brandName;

  /// Whether audited JSON Schema / OpenAPI exports emit `x-acanthis-brand`.
  final bool includeBrandExtension;

  @override
  Iterable<Schema<Object?, Object?>> get schemaChildren => [inner];

  @override
  late final bool isAsync = schemaGraphIsAsync(this);

  @override
  AcanthisBrand<U, B> rebuild(
    SchemaOperations<B> operations,
    B? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisBrand._(
      inner,
      wrapFn,
      brandName,
      includeBrandExtension,
      operations,
      defaultValue,
      hasDefault,
    ),
  );

  @override
  AcanthisOutcome<B> parseInput(Object? input, bool collect) =>
      input == null && hasDefault
      ? AcanthisValid(defaultValue as B)
      : parseValue(input, collect);

  @override
  Future<AcanthisOutcome<B>> parseInputAsync(
    Object? input,
    bool collect,
  ) async => input == null && hasDefault
      ? AcanthisValid(defaultValue as B)
      : parseValueAsync(input, collect);

  @internal
  bool acceptsOutput(Object? value) => value is B;

  @internal
  AcanthisOutcome<B> mockFromParsedInput(Object? input) {
    final wrapped = _wrap(AcanthisValid(input as U));
    return applyOperations(wrapped, true);
  }

  AcanthisOutcome<B> _wrap(AcanthisOutcome<U> source) {
    final scope = AcanthisValidationScope.current;
    scope.throwIfCancelled();
    if (!source.isValid) return AcanthisInvalid<B>.withoutValue(source.issues);
    try {
      final wrapped = wrapFn(source.value);
      scope.throwIfCancelled();
      return source.issues.isEmpty
          ? AcanthisValid(wrapped)
          : AcanthisValid.withIssues(wrapped, source.issues);
    } on FormatException {
      return AcanthisInvalid<B>.withoutValue([
        AcanthisIssue(path: const [], code: 'transform'),
      ]);
    }
  }

  @override
  AcanthisOutcome<B> parseValue(Object? input, bool collect) =>
      _wrap(collect ? inner.tryParse(input) : inner.parseOutcome(input));

  @override
  Future<AcanthisOutcome<B>> parseValueAsync(
    Object? input,
    bool collect,
  ) async => _wrap(await parseMapChildAsync(inner, input, collect));
}

/// Top-level factory creating a representation-preserving [AcanthisBrand].
AcanthisBrand<U, B> brand<U, B>(
  Schema<Object?, U> inner,
  B Function(U value) wrap, {
  required String name,
  bool includeBrandExtension = false,
  B? defaultValue,
}) => AcanthisBrand<U, B>(
  inner: inner,
  wrap: wrap,
  name: name,
  includeBrandExtension: includeBrandExtension,
  defaultValue: defaultValue,
);

/// Fluent branding extension for any [Schema].
extension BrandSchemaComposition<I, U> on Schema<I, U> {
  /// Wrap validated [U] output in a nominal branded type [B] while preserving
  /// underlying diagnostics and audited wire representation.
  AcanthisBrand<U, B> brand<B>(
    B Function(U value) wrap, {
    required String name,
    bool includeBrandExtension = false,
    B? defaultValue,
  }) => AcanthisBrand<U, B>(
    inner: this,
    wrap: wrap,
    name: name,
    includeBrandExtension: includeBrandExtension,
    defaultValue: defaultValue,
  );
}
