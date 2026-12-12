import '../registries/metadata_registry.dart';
import '../common/validation_scope.dart';
import '../common/issue.dart';
import '../common/results.dart';
import '../common/schema.dart';
import '../common/schema_graph.dart';
import '../common/schema_operations.dart';
import '../common/value_schema.dart';
import '../validators/common.dart';
import '../validators/number.dart';
import '../validators/string.dart';
import 'boolean.dart';
import 'brand.dart';
import 'enum.dart';
import 'list.dart';
import 'literal.dart';
import 'number.dart';
import 'object.dart';
import 'pipeline.dart';
import 'string.dart';
import 'variant.dart';

final class AcanthisUnion<T> extends ValueSchemaBase<T, AcanthisUnion<T>> {
  factory AcanthisUnion(List<Object?> elements) {
    final types = <Schema<Object?, T>>[];
    final variants = <AcanthisVariant<T>>[];
    for (final element in elements) {
      if (element is AcanthisVariant<T>) {
        variants.add(element);
      } else if (element is Schema<Object?, T>) {
        types.add(element);
      } else {
        throw ArgumentError.value(
          element,
          'elements',
          'Expected a schema or guarded variant of $T',
        );
      }
    }
    return AcanthisUnion._(
      List.unmodifiable(types),
      List.unmodifiable(variants),
      SchemaOperations<T>(),
      null,
      false,
    );
  }
  AcanthisUnion._(
    this.alternatives,
    this.variants,
    SchemaOperations<T> operations,
    T? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );
  final List<Schema<Object?, T>> alternatives;
  final List<AcanthisVariant<T>> variants;
  bool get hasGuards => variants.isNotEmpty;

  late final _UnionIndex<T>? _index =
      variants.isEmpty && alternatives.length >= 2
      ? _buildUnionIndex<T>(alternatives)
      : null;

  /// Automatically inferred discriminator property name when all alternatives
  /// are objects with pairwise-disjoint constant tags on a shared required field.
  String? get inferredDiscriminatorKey {
    final index = _index;
    return index is _KeyUnionIndex<T> ? index.key : null;
  }

  /// Whether this union uses an automatic O(1) dispatch index.
  bool get isIndexed => _index != null;
  @override
  Iterable<Schema<Object?, Object?>> get schemaChildren => [
    ...variants.map((v) => v.schema),
    ...alternatives,
  ];
  @override
  late final bool isAsync = schemaGraphIsAsync(this);
  @override
  AcanthisUnion<T> rebuild(
    SchemaOperations<T> operations,
    T? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisUnion._(
      alternatives,
      variants,
      operations,
      defaultValue,
      hasDefault,
    ),
  );
  Iterable<Schema<Object?, T>> _candidates(
    Object? input,
    List<List<AcanthisIssue>> branches,
  ) sync* {
    for (final v in variants) {
      AcanthisValidationScope.current.throwIfCancelled();
      final accepted = v.guard(input);
      AcanthisValidationScope.current.throwIfCancelled();
      if (accepted) {
        yield v.schema;
      } else {
        branches.add([
          AcanthisIssue(
            path: [],
            code: 'variantGuard',
            parameters: {'name': v.name},
          ),
        ]);
      }
    }
    yield* alternatives;
  }

  AcanthisOutcome<T> _failure(
    Object? input,
    List<List<AcanthisIssue>> branches,
  ) {
    final issues = [AcanthisIssue(path: [], code: 'union', branches: branches)];
    return input is T
        ? AcanthisInvalid(issues, value: input)
        : AcanthisInvalid<T>.withoutValue(issues);
  }

  @override
  AcanthisOutcome<T> parseValue(Object? input, bool collect) {
    final index = _index;
    if (index != null) {
      final target = index.lookup(input);
      if (target != null) {
        AcanthisValidationScope.current.throwIfCancelled();
        final result = collect
            ? target.tryParse(input)
            : target.parseOutcome(input);
        AcanthisValidationScope.current.throwIfCancelled();
        if (result.isValid) return result;
        if (index is _KeyUnionIndex<T> || !collect) {
          return _failure(input, [result.issues]);
        }
      }
    }
    final branches = <List<AcanthisIssue>>[];
    for (final child in _candidates(input, branches)) {
      AcanthisValidationScope.current.throwIfCancelled();
      final result = child.tryParse(input);
      AcanthisValidationScope.current.throwIfCancelled();
      if (result.isValid) return result;
      branches.add(result.issues);
    }
    return _failure(input, branches);
  }

  @override
  Future<AcanthisOutcome<T>> parseValueAsync(
    Object? input,
    bool collect,
  ) async {
    final index = _index;
    if (index != null) {
      final target = index.lookup(input);
      if (target != null) {
        AcanthisValidationScope.current.throwIfCancelled();
        final result = target is AsyncSchema<Object?, T>
            ? await (collect
                  ? target.tryParseAsync(input)
                  : target.parseOutcomeAsync(input))
            : (collect ? target.tryParse(input) : target.parseOutcome(input));
        AcanthisValidationScope.current.throwIfCancelled();
        if (result.isValid) return result;
        if (index is _KeyUnionIndex<T> || !collect) {
          return _failure(input, [result.issues]);
        }
      }
    }
    final branches = <List<AcanthisIssue>>[];
    for (final child in _candidates(input, branches)) {
      AcanthisValidationScope.current.throwIfCancelled();
      final result = child is AsyncSchema<Object?, T>
          ? await child.tryParseAsync(input)
          : child.tryParse(input);
      AcanthisValidationScope.current.throwIfCancelled();
      if (result.isValid) return result;
      branches.add(result.issues);
    }
    return _failure(input, branches);
  }
}

sealed class _UnionIndex<T> {
  const _UnionIndex();
  Schema<Object?, T>? lookup(Object? input);
}

final class _KeyUnionIndex<T> extends _UnionIndex<T> {
  const _KeyUnionIndex(this.key, this.byTag);
  final String key;
  final Map<Object?, Schema<Object?, T>> byTag;

  @override
  Schema<Object?, T>? lookup(Object? input) {
    if (input is! Map || !input.containsKey(key)) return null;
    return byTag[input[key]];
  }
}

enum _RuntimeDomain { string, boolean, intOnly, doubleOnly, number, list, map }

final class _TypeUnionIndex<T> extends _UnionIndex<T> {
  const _TypeUnionIndex(this.byDomain);
  final Map<_RuntimeDomain, Schema<Object?, T>> byDomain;

  @override
  Schema<Object?, T>? lookup(Object? input) {
    if (input is String) return byDomain[_RuntimeDomain.string];
    if (input is bool) return byDomain[_RuntimeDomain.boolean];
    if (input is int) {
      return byDomain[_RuntimeDomain.intOnly] ??
          byDomain[_RuntimeDomain.number];
    }
    if (input is double) {
      return byDomain[_RuntimeDomain.doubleOnly] ??
          byDomain[_RuntimeDomain.number];
    }
    if (input is List) return byDomain[_RuntimeDomain.list];
    if (input is Map) return byDomain[_RuntimeDomain.map];
    return null;
  }
}

_UnionIndex<T>? _buildUnionIndex<T>(List<Schema<Object?, T>> alternatives) {
  final keyIndex = _tryBuildKeyIndex<T>(alternatives);
  if (keyIndex != null) return keyIndex;
  return _tryBuildTypeIndex<T>(alternatives);
}

ObjectSchema? _unwrapInputObject(Schema<Object?, Object?> schema) {
  var current = schema;
  for (var depth = 0; depth < 16; depth++) {
    if (current is ObjectSchema) return current;
    if (current is MetadataSchemaView) {
      current = current.schema;
    } else if (current is AcanthisBrand) {
      current = current.inner;
    } else if (current is AcanthisPipeline) {
      current = current.inType;
    } else {
      return null;
    }
  }
  return null;
}

Set<Object?>? _extractScalarTags(Schema<Object?, Object?> schema) {
  var current = schema;
  while (current is MetadataSchemaView) {
    current = current.schema;
  }
  if (current is DefaultSchema<Object?, Object?> && current.hasDefault) {
    return null;
  }
  if (current is AcanthisLiteral<Object?>) {
    if (current.transformations.isNotEmpty) return null;
    final value = current.value;
    if (value is String || value is int || value is bool) {
      return {value};
    }
    return null;
  }
  if (current is AcanthisString) {
    if (current.coercionEnabled || current.transformations.isNotEmpty) {
      return null;
    }
    Set<Object?>? allowed;
    for (final check in current.checks) {
      Set<Object?>? next;
      if (check is ExactCheck<String>) {
        next = {check.value};
      } else if (check is EnumeratedStringCheck) {
        next = check.values.toSet();
      } else if (check is ContainedStringCheck) {
        next = check.values.toSet();
      }
      if (next != null) {
        allowed = allowed == null ? next : allowed.intersection(next);
      }
    }
    return allowed != null && allowed.isNotEmpty ? allowed : null;
  }
  if (current is AcanthisNumeric<num>) {
    if (current.coercionEnabled || current.transformations.isNotEmpty) {
      return null;
    }
    Set<Object?>? allowed;
    for (final check in current.checks) {
      Set<Object?>? next;
      if (check is ExactCheck<num> && check.value is int) {
        next = {check.value};
      } else if (check is EnumeratedNumberCheck<num> &&
          check.values.every((v) => v is int)) {
        next = check.values.toSet();
      }
      if (next != null) {
        allowed = allowed == null ? next : allowed.intersection(next);
      }
    }
    return allowed != null && allowed.isNotEmpty ? allowed : null;
  }
  if (current is AcanthisEnum<Enum>) {
    if (current.transformations.isNotEmpty) return null;
    final tags = <Object?>{...current.wireNames, ...current.values};
    if (current.byIndex) {
      for (final value in current.values) {
        tags.add(value.index);
      }
    }
    return tags;
  }
  return null;
}

_KeyUnionIndex<T>? _tryBuildKeyIndex<T>(List<Schema<Object?, T>> alternatives) {
  final objects = <ObjectSchema>[];
  for (final alt in alternatives) {
    final obj = _unwrapInputObject(alt);
    if (obj == null || obj.isPatch || obj.hasAliases) return null;
    objects.add(obj);
  }
  final first = objects.first;
  for (final key in first.fields.keys) {
    if (first.isOptionalField(key)) continue;
    final byTag = <Object?, Schema<Object?, T>>{};
    var valid = true;
    for (var i = 0; i < objects.length; i++) {
      final obj = objects[i];
      if (obj.isOptionalField(key)) {
        valid = false;
        break;
      }
      final field = obj.fields[key];
      if (field == null) {
        valid = false;
        break;
      }
      final tags = _extractScalarTags(field);
      if (tags == null || tags.isEmpty) {
        valid = false;
        break;
      }
      for (final tag in tags) {
        if (byTag.containsKey(tag)) {
          valid = false;
          break;
        }
        byTag[tag] = alternatives[i];
      }
      if (!valid) break;
    }
    if (valid && byTag.isNotEmpty) {
      return _KeyUnionIndex<T>(key, Map.unmodifiable(byTag));
    }
  }
  return null;
}

_RuntimeDomain? _classifyDomain(Schema<Object?, Object?> schema) {
  var current = schema;
  while (current is MetadataSchemaView) {
    current = current.schema;
  }
  if (current is DefaultSchema<Object?, Object?> && current.hasDefault) {
    return null;
  }
  if (current is AcanthisString && !current.coercionEnabled) {
    return _RuntimeDomain.string;
  }
  if (current is AcanthisBoolean && !current.coercionEnabled) {
    return _RuntimeDomain.boolean;
  }
  if (current is AcanthisNumeric<int> && !current.coercionEnabled) {
    return _RuntimeDomain.intOnly;
  }
  if (current is AcanthisNumeric<double> && !current.coercionEnabled) {
    return _RuntimeDomain.doubleOnly;
  }
  if (current is AcanthisNumeric<num> && !current.coercionEnabled) {
    return _RuntimeDomain.number;
  }
  if (current is AcanthisList) return _RuntimeDomain.list;
  if (current is ObjectSchema) return _RuntimeDomain.map;
  return null;
}

_TypeUnionIndex<T>? _tryBuildTypeIndex<T>(
  List<Schema<Object?, T>> alternatives,
) {
  final byDomain = <_RuntimeDomain, Schema<Object?, T>>{};
  for (final alt in alternatives) {
    final domain = _classifyDomain(alt);
    if (domain == null || byDomain.containsKey(domain)) return null;
    if (domain == _RuntimeDomain.number &&
        (byDomain.containsKey(_RuntimeDomain.intOnly) ||
            byDomain.containsKey(_RuntimeDomain.doubleOnly))) {
      return null;
    }
    if ((domain == _RuntimeDomain.intOnly ||
            domain == _RuntimeDomain.doubleOnly) &&
        byDomain.containsKey(_RuntimeDomain.number)) {
      return null;
    }
    byDomain[domain] = alt;
  }
  return _TypeUnionIndex<T>(Map.unmodifiable(byDomain));
}

AcanthisUnion<T> union<T>(List<Object?> elements) => AcanthisUnion<T>(elements);

extension UnionComposition<I, O> on Schema<I, O> {
  AcanthisUnion<T> or<T>(List<Object?> elements) =>
      AcanthisUnion<T>([this, ...elements]);
}
