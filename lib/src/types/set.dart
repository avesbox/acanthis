import '../common/issue.dart';
import '../common/issue_sink.dart';
import '../common/map_schema.dart';
import '../common/operations.dart';
import '../common/results.dart';
import '../common/schema.dart';
import '../common/schema_graph.dart';
import '../common/validation_scope.dart';
import '../common/value_schema.dart';
import '../registries/metadata_registry.dart';

/// Base class for audited built-in set checks.
abstract base class SetCheck<T> implements Check<Set<T>> {
  const SetCheck(this.code, {this.parameters = const {}});
  final String code;
  final Map<String, Object?> parameters;

  bool test(Set<T> value);

  @override
  void evaluate(Set<T> value, CheckContext context) {
    if (!test(value)) {
      context.addIssue(code, parameters: parameters);
    }
  }
}

final class MinItemsSetCheck<T> extends SetCheck<T> {
  MinItemsSetCheck(this.minItems)
    : super('minItems', parameters: singleIssueParameter('minItems', minItems));
  final int minItems;
  @override
  bool test(Set<T> value) => value.length >= minItems;
}

final class MaxItemsSetCheck<T> extends SetCheck<T> {
  MaxItemsSetCheck(this.maxItems)
    : super('maxItems', parameters: singleIssueParameter('maxItems', maxItems));
  final int maxItems;
  @override
  bool test(Set<T> value) => value.length <= maxItems;
}

final class LengthSetCheck<T> extends SetCheck<T> {
  LengthSetCheck(this.length)
    : super('length', parameters: singleIssueParameter('length', length));
  final int length;
  @override
  bool test(Set<T> value) => value.length == length;
}

final class ContainsSetCheck<T> extends SetCheck<T> {
  ContainsSetCheck(this.item)
    : super('containsItem', parameters: singleIssueParameter('item', item));
  final T item;
  @override
  bool test(Set<T> value) => value.contains(item);
}

final class AnyOfSetCheck<T> extends SetCheck<T> {
  AnyOfSetCheck(Iterable<T> items)
    : items = List<T>.unmodifiable(items),
      super('anyOf', parameters: {'items': List<T>.unmodifiable(items)});
  final List<T> items;
  @override
  bool test(Set<T> value) => items.any(value.contains);
}

final class EveryOfSetCheck<T> extends SetCheck<T> {
  EveryOfSetCheck(Iterable<T> items)
    : items = List<T>.unmodifiable(items),
      _allowed = Set<T>.unmodifiable(items),
      super('everyOf', parameters: {'items': List<T>.unmodifiable(items)});
  final List<T> items;
  final Set<T> _allowed;
  @override
  bool test(Set<T> value) => value.every(_allowed.contains);
}

/// First-class [Set<T>] schema accepting [Set] or [List] inputs.
///
/// By default, duplicate elements in a [List] fail with `uniqueItems` to match
/// JSON Schema `uniqueItems: true`. Call [coerce] to silently deduplicate.
final class AcanthisSet<T> extends ValueSchemaBase<Set<T>, AcanthisSet<T>> {
  AcanthisSet(this.element, {this.coercionEnabled = false});

  AcanthisSet._(
    this.element,
    this.coercionEnabled,
    SchemaOperations<Set<T>> operations,
    Set<T>? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final Schema<Object?, T> element;
  final bool coercionEnabled;

  @override
  Iterable<Schema<Object?, Object?>> get schemaChildren => [element];

  @override
  late final bool isAsync = schemaGraphIsAsync(this);

  /// Silently deduplicate [List] inputs instead of rejecting duplicates.
  AcanthisSet<T> coerce() => copySchemaMetadata(
    this,
    AcanthisSet._(element, true, operations, configuredDefault, ownDefault),
  );

  AcanthisSet<T> min(int count) => withCheck(MinItemsSetCheck<T>(count));
  AcanthisSet<T> max(int count) => withCheck(MaxItemsSetCheck<T>(count));
  AcanthisSet<T> length(int count) => withCheck(LengthSetCheck<T>(count));
  AcanthisSet<T> notEmpty() => min(1);
  AcanthisSet<T> contains(T value) => withCheck(ContainsSetCheck<T>(value));
  AcanthisSet<T> anyOf(Iterable<T> values) =>
      withCheck(AnyOfSetCheck<T>(values));
  AcanthisSet<T> everyOf(Iterable<T> values) =>
      withCheck(EveryOfSetCheck<T>(values));
  Schema<Object?, T> unwrap() => element;

  @override
  AcanthisSet<T> withDefault(Set<T> value) =>
      rebuild(operations, Set<T>.unmodifiable(value), true);

  @override
  AcanthisSet<T> rebuild(
    SchemaOperations<Set<T>> operations,
    Set<T>? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisSet._(
      element,
      coercionEnabled,
      operations,
      defaultValue,
      hasDefault,
    ),
  );

  AcanthisOutcome<Set<T>> _invalidInput() =>
      AcanthisInvalid<Set<T>>.withoutValue(
        IssueSink.single(
          'type',
          parameters: {'expected': 'Set<$T>'},
        ).takeIssues(),
      );

  @override
  AcanthisOutcome<Set<T>> parseValue(Object? input, bool collect) {
    if (input is! Iterable<Object?>) return _invalidInput();
    final sink = IssueSink();
    final output = <T>{};
    var hasValue = true;
    var index = 0;
    for (final rawItem in input) {
      AcanthisValidationScope.current.throwIfCancelled();
      final result = collect
          ? element.tryParse(rawItem)
          : element.parseOutcome(rawItem);
      AcanthisValidationScope.current.throwIfCancelled();
      for (final issue in result.issues) {
        sink.add(issue.prefixed(index));
      }
      if (result is AcanthisInvalid<T> && !result.hasValue) {
        hasValue = false;
      } else {
        final parsed = result.value;
        if (!output.add(parsed) && !coercionEnabled) {
          sink.addIssue('uniqueItems', path: [index]);
        }
      }
      if (!collect && sink.hasErrors) {
        return AcanthisInvalid<Set<T>>.withoutValue(sink.takeIssues());
      }
      index++;
    }
    if (!hasValue) {
      return AcanthisInvalid<Set<T>>.withoutValue(sink.takeIssues());
    }
    if (sink.hasErrors) {
      return AcanthisInvalid<Set<T>>(sink.takeIssues(), value: output);
    }
    return sink.isEmpty
        ? AcanthisValid(output)
        : AcanthisValid.withIssues(output, sink.takeIssues());
  }

  @override
  Future<AcanthisOutcome<Set<T>>> parseValueAsync(
    Object? input,
    bool collect,
  ) async {
    if (input is! Iterable<Object?>) return _invalidInput();
    final sink = IssueSink();
    final output = <T>{};
    var hasValue = true;
    var index = 0;
    for (final rawItem in input) {
      AcanthisValidationScope.current.throwIfCancelled();
      final result = await parseMapChildAsync(element, rawItem, collect);
      AcanthisValidationScope.current.throwIfCancelled();
      for (final issue in result.issues) {
        sink.add(issue.prefixed(index));
      }
      if (result is AcanthisInvalid<T> && !result.hasValue) {
        hasValue = false;
      } else {
        final parsed = result.value;
        if (!output.add(parsed) && !coercionEnabled) {
          sink.addIssue('uniqueItems', path: [index]);
        }
      }
      if (!collect && sink.hasErrors) {
        return AcanthisInvalid<Set<T>>.withoutValue(sink.takeIssues());
      }
      index++;
    }
    if (!hasValue) {
      return AcanthisInvalid<Set<T>>.withoutValue(sink.takeIssues());
    }
    if (sink.hasErrors) {
      return AcanthisInvalid<Set<T>>(sink.takeIssues(), value: output);
    }
    return sink.isEmpty
        ? AcanthisValid(output)
        : AcanthisValid.withIssues(output, sink.takeIssues());
  }
}

/// Construct a [Set<T>] schema.
AcanthisSet<T> set<T>(Schema<Object?, T> element) => AcanthisSet<T>(element);

extension SetSchemaComposition<I, O> on Schema<I, O> {
  AcanthisSet<O> set() => AcanthisSet<O>(this);
}
