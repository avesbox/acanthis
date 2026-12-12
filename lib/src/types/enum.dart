import '../common/issue.dart';
import '../common/results.dart';
import '../common/schema_operations.dart';
import '../common/value_schema.dart';
import '../registries/metadata_registry.dart';

/// First-class Dart [Enum] schema returning typed enum instances [T].
///
/// Accepts enum instances in [values] and wire [String] names (mapped via
/// [nameTransformer] or `value.name`). Enable [byIndex] or call [coerce] to
/// also accept integer enum indices.
final class AcanthisEnum<T extends Enum>
    extends ValueSchemaBase<T, AcanthisEnum<T>> {
  factory AcanthisEnum(
    List<T> values, {
    String Function(T value)? nameTransformer,
    bool byIndex = false,
  }) {
    if (values.isEmpty) {
      throw ArgumentError.value(
        values,
        'values',
        'Enum schema requires at least one value',
      );
    }
    final frozenValues = List<T>.unmodifiable(values.toSet());
    final byName = <String, T>{};
    final wireNames = <String>[];
    for (final entry in frozenValues) {
      final name = nameTransformer?.call(entry) ?? entry.name;
      if (byName.containsKey(name)) {
        throw ArgumentError.value(
          name,
          'nameTransformer',
          'Duplicate enum wire name "$name"',
        );
      }
      byName[name] = entry;
      wireNames.add(name);
    }
    final indexMap = <int, T>{
      for (final entry in frozenValues) entry.index: entry,
    };
    return AcanthisEnum._(
      frozenValues,
      Set<T>.unmodifiable(frozenValues),
      Map<String, T>.unmodifiable(byName),
      List<String>.unmodifiable(wireNames),
      Map<int, T>.unmodifiable(indexMap),
      nameTransformer,
      byIndex,
      SchemaOperations<T>(),
      null,
      false,
    );
  }

  AcanthisEnum._(
    this.values,
    this._valueSet,
    this._byName,
    this.wireNames,
    this._byIndex,
    this.nameTransformer,
    this.byIndex,
    SchemaOperations<T> operations,
    T? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final List<T> values;
  final Set<T> _valueSet;
  final Map<String, T> _byName;
  final List<String> wireNames;
  final Map<int, T> _byIndex;
  final String Function(T value)? nameTransformer;
  final bool byIndex;

  /// Also accept integer enum indices.
  AcanthisEnum<T> coerce() => copySchemaMetadata(
    this,
    AcanthisEnum._(
      values,
      _valueSet,
      _byName,
      wireNames,
      _byIndex,
      nameTransformer,
      true,
      operations,
      configuredDefault,
      ownDefault,
    ),
  );

  /// Derive a narrower enum schema excluding [excluded] values.
  AcanthisEnum<T> exclude(Iterable<T> excluded) {
    final removed = excluded.toSet();
    final remaining = values.where((v) => !removed.contains(v)).toList();
    if (remaining.isEmpty) {
      throw ArgumentError('Cannot exclude all values from enum schema');
    }
    return AcanthisEnum<T>(
      remaining,
      nameTransformer: nameTransformer,
      byIndex: byIndex,
    );
  }

  /// Derive a narrower enum schema containing only [included] values.
  AcanthisEnum<T> extract(Iterable<T> included) {
    final wanted = included.toSet();
    final remaining = values.where(wanted.contains).toList();
    if (remaining.isEmpty) {
      throw ArgumentError('Cannot extract empty value set from enum schema');
    }
    return AcanthisEnum<T>(
      remaining,
      nameTransformer: nameTransformer,
      byIndex: byIndex,
    );
  }

  @override
  AcanthisEnum<T> rebuild(
    SchemaOperations<T> operations,
    T? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisEnum._(
      values,
      _valueSet,
      _byName,
      wireNames,
      _byIndex,
      nameTransformer,
      byIndex,
      operations,
      defaultValue,
      hasDefault,
    ),
  );

  @override
  AcanthisOutcome<T> parseValue(Object? input, bool collect) {
    if (input is T) {
      if (_valueSet.contains(input)) return AcanthisValid(input);
      return AcanthisInvalid<T>.withoutValue([
        AcanthisIssue(
          path: const [],
          code: 'enumerated',
          parameters: {'values': wireNames},
        ),
      ]);
    }
    if (input is String) {
      final matched = _byName[input];
      if (matched != null) return AcanthisValid(matched);
      return AcanthisInvalid<T>.withoutValue([
        AcanthisIssue(
          path: const [],
          code: 'enumerated',
          parameters: {'values': wireNames},
        ),
      ]);
    }
    if (byIndex && input is int) {
      final matched = _byIndex[input];
      if (matched != null) return AcanthisValid(matched);
      return AcanthisInvalid<T>.withoutValue([
        AcanthisIssue(
          path: const [],
          code: 'enumerated',
          parameters: {'values': wireNames},
        ),
      ]);
    }
    return AcanthisInvalid<T>.withoutValue([
      AcanthisIssue(
        path: const [],
        code: 'type',
        parameters: {'expected': '$T'},
      ),
    ]);
  }
}

/// Construct a first-class Dart [Enum] schema returning typed values of [T].
AcanthisEnum<T> enumeration<T extends Enum>(
  List<T> values, {
  String Function(T value)? nameTransformer,
  bool byIndex = false,
}) =>
    AcanthisEnum<T>(values, nameTransformer: nameTransformer, byIndex: byIndex);
