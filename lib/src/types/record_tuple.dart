import '../common/issue.dart';
import '../common/map_schema.dart';
import '../common/results.dart';
import '../common/schema.dart';
import '../common/schema_graph.dart';
import '../common/validation_scope.dart';
import '../common/value_schema.dart';
import '../registries/metadata_registry.dart';

/// Shared contract for fixed-arity typed Dart Record tuple schemas.
abstract base class AcanthisRecordTuple<
  R extends Record,
  Self extends Schema<Object?, R>
>
    extends ValueSchemaBase<R, Self> {
  AcanthisRecordTuple({
    required List<Schema<Object?, Object?>> elements,
    super.operations,
    super.configuredDefault,
    super.ownDefault,
  }) : elements = List.unmodifiable(elements);

  final List<Schema<Object?, Object?>> elements;

  int get arity => elements.length;

  @override
  Iterable<Schema<Object?, Object?>> get schemaChildren => elements;

  @override
  late final bool isAsync = schemaGraphIsAsync(this);

  /// Extract raw positional elements from a [List] or matching Dart [Record].
  List<Object?>? extractItems(Object? input);

  /// Construct the strongly typed Dart [Record] from validated positional values.
  R buildRecord(List<Object?> values);

  AcanthisOutcome<List<Object?>> _parseRawElements(
    Object? input,
    bool collect,
  ) {
    final raw = extractItems(input);
    if (raw == null) {
      if (input is List) {
        return AcanthisInvalid<List<Object?>>.withoutValue([
          AcanthisIssue(
            path: const [],
            code: 'tuple',
            parameters: {'length': arity, 'variadic': false},
          ),
        ]);
      }
      return AcanthisInvalid<List<Object?>>.withoutValue([
        AcanthisIssue(
          path: const [],
          code: 'type',
          parameters: {'expected': 'List (length $arity)'},
        ),
      ]);
    }
    final output = List<Object?>.filled(arity, null, growable: false);
    final issues = <AcanthisIssue>[];
    var hasErrors = false;
    var recovery = true;
    for (var i = 0; i < arity; i++) {
      AcanthisValidationScope.current.throwIfCancelled();
      final child = elements[i];
      final result = collect
          ? child.tryParse(raw[i])
          : child.parseOutcome(raw[i]);
      AcanthisValidationScope.current.throwIfCancelled();
      for (final issue in result.issues) {
        issues.add(issue.prefixed(i));
        if (issue.severity == AcanthisIssueSeverity.error) hasErrors = true;
      }
      if (result is AcanthisInvalid && !result.hasValue) {
        recovery = false;
      } else {
        output[i] = result.value;
      }
      if (!collect && !result.isValid) {
        return AcanthisInvalid<List<Object?>>.withoutValue(issues);
      }
    }
    if (!hasErrors) {
      return issues.isEmpty
          ? AcanthisValid(output)
          : AcanthisValid.withIssues(output, issues);
    }
    return recovery
        ? AcanthisInvalid(issues, value: output)
        : AcanthisInvalid<List<Object?>>.withoutValue(issues);
  }

  Future<AcanthisOutcome<List<Object?>>> _parseRawElementsAsync(
    Object? input,
    bool collect,
  ) async {
    final raw = extractItems(input);
    if (raw == null) {
      if (input is List) {
        return AcanthisInvalid<List<Object?>>.withoutValue([
          AcanthisIssue(
            path: const [],
            code: 'tuple',
            parameters: {'length': arity, 'variadic': false},
          ),
        ]);
      }
      return AcanthisInvalid<List<Object?>>.withoutValue([
        AcanthisIssue(
          path: const [],
          code: 'type',
          parameters: {'expected': 'List (length $arity)'},
        ),
      ]);
    }
    final output = List<Object?>.filled(arity, null, growable: false);
    final issues = <AcanthisIssue>[];
    var hasErrors = false;
    var recovery = true;
    for (var i = 0; i < arity; i++) {
      AcanthisValidationScope.current.throwIfCancelled();
      final child = elements[i];
      final result = await parseMapChildAsync(child, raw[i], collect);
      AcanthisValidationScope.current.throwIfCancelled();
      for (final issue in result.issues) {
        issues.add(issue.prefixed(i));
        if (issue.severity == AcanthisIssueSeverity.error) hasErrors = true;
      }
      if (result is AcanthisInvalid && !result.hasValue) {
        recovery = false;
      } else {
        output[i] = result.value;
      }
      if (!collect && !result.isValid) {
        return AcanthisInvalid<List<Object?>>.withoutValue(issues);
      }
    }
    if (!hasErrors) {
      return issues.isEmpty
          ? AcanthisValid(output)
          : AcanthisValid.withIssues(output, issues);
    }
    return recovery
        ? AcanthisInvalid(issues, value: output)
        : AcanthisInvalid<List<Object?>>.withoutValue(issues);
  }

  AcanthisOutcome<R> _wrapRecord(AcanthisOutcome<List<Object?>> outcome) {
    if (outcome is AcanthisValid<List<Object?>>) {
      final record = buildRecord(outcome.value);
      return outcome.issues.isEmpty
          ? AcanthisValid(record)
          : AcanthisValid.withIssues(record, outcome.issues);
    }
    final invalid = outcome as AcanthisInvalid<List<Object?>>;
    if (invalid.hasValue) {
      return AcanthisInvalid(invalid.issues, value: buildRecord(invalid.value));
    }
    return AcanthisInvalid<R>.withoutValue(invalid.issues);
  }

  @override
  AcanthisOutcome<R> parseValue(Object? input, bool collect) =>
      _wrapRecord(_parseRawElements(input, collect));

  @override
  Future<AcanthisOutcome<R>> parseValueAsync(
    Object? input,
    bool collect,
  ) async => _wrapRecord(await _parseRawElementsAsync(input, collect));
}

/// Fixed 2-element typed tuple schema returning Dart record `(A, B)`.
final class AcanthisTuple2<A, B>
    extends AcanthisRecordTuple<(A, B), AcanthisTuple2<A, B>> {
  AcanthisTuple2(this.first, this.second) : super(elements: [first, second]);

  AcanthisTuple2._(
    this.first,
    this.second,
    SchemaOperations<(A, B)> operations,
    (A, B)? defaultValue,
    bool hasDefault,
  ) : super(
        elements: [first, second],
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final Schema<Object?, A> first;
  final Schema<Object?, B> second;

  @override
  List<Object?>? extractItems(Object? input) {
    if (input is List && input.length == 2) return input;
    if (input case (final a, final b)) return [a, b];
    return null;
  }

  @override
  (A, B) buildRecord(List<Object?> values) => (values[0] as A, values[1] as B);

  @override
  AcanthisTuple2<A, B> rebuild(
    SchemaOperations<(A, B)> operations,
    (A, B)? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisTuple2._(first, second, operations, defaultValue, hasDefault),
  );
}

/// Fixed 3-element typed tuple schema returning Dart record `(A, B, C)`.
final class AcanthisTuple3<A, B, C>
    extends AcanthisRecordTuple<(A, B, C), AcanthisTuple3<A, B, C>> {
  AcanthisTuple3(this.first, this.second, this.third)
    : super(elements: [first, second, third]);

  AcanthisTuple3._(
    this.first,
    this.second,
    this.third,
    SchemaOperations<(A, B, C)> operations,
    (A, B, C)? defaultValue,
    bool hasDefault,
  ) : super(
        elements: [first, second, third],
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final Schema<Object?, A> first;
  final Schema<Object?, B> second;
  final Schema<Object?, C> third;

  @override
  List<Object?>? extractItems(Object? input) {
    if (input is List && input.length == 3) return input;
    if (input case (final a, final b, final c)) return [a, b, c];
    return null;
  }

  @override
  (A, B, C) buildRecord(List<Object?> values) =>
      (values[0] as A, values[1] as B, values[2] as C);

  @override
  AcanthisTuple3<A, B, C> rebuild(
    SchemaOperations<(A, B, C)> operations,
    (A, B, C)? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisTuple3._(
      first,
      second,
      third,
      operations,
      defaultValue,
      hasDefault,
    ),
  );
}

/// Fixed 4-element typed tuple schema returning Dart record `(A, B, C, D)`.
final class AcanthisTuple4<A, B, C, D>
    extends AcanthisRecordTuple<(A, B, C, D), AcanthisTuple4<A, B, C, D>> {
  AcanthisTuple4(this.first, this.second, this.third, this.fourth)
    : super(elements: [first, second, third, fourth]);

  AcanthisTuple4._(
    this.first,
    this.second,
    this.third,
    this.fourth,
    SchemaOperations<(A, B, C, D)> operations,
    (A, B, C, D)? defaultValue,
    bool hasDefault,
  ) : super(
        elements: [first, second, third, fourth],
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final Schema<Object?, A> first;
  final Schema<Object?, B> second;
  final Schema<Object?, C> third;
  final Schema<Object?, D> fourth;

  @override
  List<Object?>? extractItems(Object? input) {
    if (input is List && input.length == 4) return input;
    if (input case (final a, final b, final c, final d)) return [a, b, c, d];
    return null;
  }

  @override
  (A, B, C, D) buildRecord(List<Object?> values) =>
      (values[0] as A, values[1] as B, values[2] as C, values[3] as D);

  @override
  AcanthisTuple4<A, B, C, D> rebuild(
    SchemaOperations<(A, B, C, D)> operations,
    (A, B, C, D)? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisTuple4._(
      first,
      second,
      third,
      fourth,
      operations,
      defaultValue,
      hasDefault,
    ),
  );
}

/// Fixed 5-element typed tuple schema returning Dart record `(A, B, C, D, E)`.
final class AcanthisTuple5<A, B, C, D, E>
    extends
        AcanthisRecordTuple<(A, B, C, D, E), AcanthisTuple5<A, B, C, D, E>> {
  AcanthisTuple5(this.first, this.second, this.third, this.fourth, this.fifth)
    : super(elements: [first, second, third, fourth, fifth]);

  AcanthisTuple5._(
    this.first,
    this.second,
    this.third,
    this.fourth,
    this.fifth,
    SchemaOperations<(A, B, C, D, E)> operations,
    (A, B, C, D, E)? defaultValue,
    bool hasDefault,
  ) : super(
        elements: [first, second, third, fourth, fifth],
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final Schema<Object?, A> first;
  final Schema<Object?, B> second;
  final Schema<Object?, C> third;
  final Schema<Object?, D> fourth;
  final Schema<Object?, E> fifth;

  @override
  List<Object?>? extractItems(Object? input) {
    if (input is List && input.length == 5) return input;
    if (input case (final a, final b, final c, final d, final e)) {
      return [a, b, c, d, e];
    }
    return null;
  }

  @override
  (A, B, C, D, E) buildRecord(List<Object?> values) => (
    values[0] as A,
    values[1] as B,
    values[2] as C,
    values[3] as D,
    values[4] as E,
  );

  @override
  AcanthisTuple5<A, B, C, D, E> rebuild(
    SchemaOperations<(A, B, C, D, E)> operations,
    (A, B, C, D, E)? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisTuple5._(
      first,
      second,
      third,
      fourth,
      fifth,
      operations,
      defaultValue,
      hasDefault,
    ),
  );
}

AcanthisTuple2<A, B> tuple2<A, B>(
  Schema<Object?, A> first,
  Schema<Object?, B> second,
) => AcanthisTuple2<A, B>(first, second);

AcanthisTuple3<A, B, C> tuple3<A, B, C>(
  Schema<Object?, A> first,
  Schema<Object?, B> second,
  Schema<Object?, C> third,
) => AcanthisTuple3<A, B, C>(first, second, third);

AcanthisTuple4<A, B, C, D> tuple4<A, B, C, D>(
  Schema<Object?, A> first,
  Schema<Object?, B> second,
  Schema<Object?, C> third,
  Schema<Object?, D> fourth,
) => AcanthisTuple4<A, B, C, D>(first, second, third, fourth);

AcanthisTuple5<A, B, C, D, E> tuple5<A, B, C, D, E>(
  Schema<Object?, A> first,
  Schema<Object?, B> second,
  Schema<Object?, C> third,
  Schema<Object?, D> fourth,
  Schema<Object?, E> fifth,
) => AcanthisTuple5<A, B, C, D, E>(first, second, third, fourth, fifth);
