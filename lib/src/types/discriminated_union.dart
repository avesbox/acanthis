import '../common/issue.dart';
import '../common/map_schema.dart';
import '../common/results.dart';
import '../common/schema.dart';
import '../common/schema_graph.dart';
import '../common/validation_scope.dart';
import '../common/value_schema.dart';
import '../registries/metadata_registry.dart';

/// O(1) tag-indexed union schema.
///
/// Dispatches directly to the matching branch using either a map property
/// ([discriminator]) or a custom tag extractor ([AcanthisDiscriminatedUnion.by]),
/// avoiding linear branch scanning and noisy multi-branch errors.
final class AcanthisDiscriminatedUnion<T>
    extends ValueSchemaBase<T, AcanthisDiscriminatedUnion<T>> {
  factory AcanthisDiscriminatedUnion(
    String discriminator,
    Map<Object, Schema<Object?, T>> branches,
  ) {
    if (discriminator.isEmpty) {
      throw ArgumentError.value(
        discriminator,
        'discriminator',
        'Discriminator property name must not be empty',
      );
    }
    if (branches.isEmpty) {
      throw ArgumentError.value(
        branches,
        'branches',
        'Discriminated union requires at least one branch',
      );
    }
    return AcanthisDiscriminatedUnion._(
      discriminator,
      null,
      Map.unmodifiable(branches),
      SchemaOperations<T>(),
      null,
      false,
    );
  }

  factory AcanthisDiscriminatedUnion.by(
    Object? Function(Object? input) extractor,
    Map<Object, Schema<Object?, T>> branches, {
    String? name,
  }) {
    if (branches.isEmpty) {
      throw ArgumentError.value(
        branches,
        'branches',
        'Discriminated union requires at least one branch',
      );
    }
    if (name != null && name.isEmpty) {
      throw ArgumentError.value(
        name,
        'name',
        'Discriminator name must not be empty when provided',
      );
    }
    return AcanthisDiscriminatedUnion._(
      name,
      extractor,
      Map.unmodifiable(branches),
      SchemaOperations<T>(),
      null,
      false,
    );
  }

  AcanthisDiscriminatedUnion._(
    this.discriminator,
    this.discriminatorExtractor,
    this.branches,
    SchemaOperations<T> operations,
    T? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  /// The property name inspected on map inputs, or optional diagnostic label
  /// when [isCustomExtractor] is true.
  final String? discriminator;

  /// Optional custom tag extractor function.
  final Object? Function(Object? input)? discriminatorExtractor;

  /// Tag-to-branch lookup table.
  final Map<Object, Schema<Object?, T>> branches;

  bool get isCustomExtractor => discriminatorExtractor != null;

  late final List<Object> _expectedTags = List<Object>.unmodifiable(
    branches.keys,
  );

  @override
  Iterable<Schema<Object?, Object?>> get schemaChildren => branches.values;

  @override
  late final bool isAsync = schemaGraphIsAsync(this);

  @override
  AcanthisDiscriminatedUnion<T> rebuild(
    SchemaOperations<T> operations,
    T? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisDiscriminatedUnion._(
      discriminator,
      discriminatorExtractor,
      branches,
      operations,
      defaultValue,
      hasDefault,
    ),
  );

  ({Schema<Object?, T>? branch, AcanthisOutcome<T>? failure}) _resolve(
    Object? input,
  ) {
    final scope = AcanthisValidationScope.current;
    scope.throwIfCancelled();
    final extractor = discriminatorExtractor;
    if (extractor != null) {
      final tag = extractor(input);
      scope.throwIfCancelled();
      final branch = tag == null ? null : branches[tag];
      if (branch != null) return (branch: branch, failure: null);
      final name = discriminator;
      return (
        branch: null,
        failure: AcanthisInvalid<T>.withoutValue([
          AcanthisIssue(
            path: name == null ? const [] : [name],
            code: 'invalidDiscriminator',
            parameters: {'discriminator': ?name, 'expected': _expectedTags},
          ),
        ]),
      );
    }
    if (input is! Map) {
      return (
        branch: null,
        failure: AcanthisInvalid<T>.withoutValue([
          AcanthisIssue(
            path: const [],
            code: 'type',
            parameters: const {'expected': 'Map<String, Object?>'},
          ),
        ]),
      );
    }
    final key = discriminator!;
    final branch = input.containsKey(key) ? branches[input[key]] : null;
    if (branch != null) return (branch: branch, failure: null);
    return (
      branch: null,
      failure: AcanthisInvalid<T>.withoutValue([
        AcanthisIssue(
          path: [key],
          code: 'invalidDiscriminator',
          parameters: {'discriminator': key, 'expected': _expectedTags},
        ),
      ]),
    );
  }

  @override
  AcanthisOutcome<T> parseValue(Object? input, bool collect) {
    final resolved = _resolve(input);
    final failure = resolved.failure;
    if (failure != null) return failure;
    final branch = resolved.branch!;
    final result = collect
        ? branch.tryParse(input)
        : branch.parseOutcome(input);
    AcanthisValidationScope.current.throwIfCancelled();
    return result;
  }

  @override
  Future<AcanthisOutcome<T>> parseValueAsync(
    Object? input,
    bool collect,
  ) async {
    final resolved = _resolve(input);
    final failure = resolved.failure;
    if (failure != null) return failure;
    final branch = resolved.branch!;
    final result = await parseMapChildAsync(branch, input, collect);
    AcanthisValidationScope.current.throwIfCancelled();
    return result;
  }
}

/// Construct an O(1) property-keyed discriminated union schema.
AcanthisDiscriminatedUnion<T> discriminatedUnion<T>(
  String discriminator,
  Map<Object, Schema<Object?, T>> branches,
) => AcanthisDiscriminatedUnion<T>(discriminator, branches);

/// Construct an O(1) discriminated union schema using a custom tag [extractor].
AcanthisDiscriminatedUnion<T> discriminatedUnionBy<T>(
  Object? Function(Object? input) extractor,
  Map<Object, Schema<Object?, T>> branches, {
  String? name,
}) => AcanthisDiscriminatedUnion<T>.by(extractor, branches, name: name);
