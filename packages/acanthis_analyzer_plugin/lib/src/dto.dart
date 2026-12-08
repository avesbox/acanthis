import 'dart:convert';

import 'package:analyzer/dart/analysis/utilities.dart';

import 'schema.dart';

({int start, int bodyStart, int bodyEnd, int end})? findDtoBlock(
  String source,
  String sourceName,
) {
  final beginMatch = RegExp(
    r'^// acanthis:begin ' + RegExp.escape(sourceName) + r'\r?$',
    multiLine: true,
  ).firstMatch(source);
  if (beginMatch == null) return null;
  var bodyStart = beginMatch.end;
  if (bodyStart < source.length && source.codeUnitAt(bodyStart) == 10) {
    bodyStart++;
  }
  final endMatch = RegExp(
    r'^// acanthis:end ' + RegExp.escape(sourceName) + r'\r?$',
    multiLine: true,
  ).firstMatch(source.substring(bodyStart));
  if (endMatch == null) return null;
  return (
    start: beginMatch.start,
    bodyStart: bodyStart,
    bodyEnd: bodyStart + endMatch.start,
    end: bodyStart + endMatch.end,
  );
}

String? generateDto(String name, List<Field> fields) {
  return _generateDto(name, fields, <String>{});
}

String? _generateDto(String name, List<Field> fields, Set<String> names) {
  if (!names.add(name)) return null;
  const mapMembers = {
    '_data',
    'create',
    'copyWith',
    'toJson',
    'length',
    'keys',
    'values',
    'entries',
    'isEmpty',
    'isNotEmpty',
    'hashCode',
    'runtimeType',
    'cast',
    'addAll',
    'addEntries',
    'clear',
    'containsKey',
    'containsValue',
    'forEach',
    'map',
    'putIfAbsent',
    'remove',
    'removeWhere',
    'update',
    'updateAll',
    'toString',
    'noSuchMethod',
    'Map',
    'String',
    'dynamic',
    'Object',
  };
  final buffer = StringBuffer(
    'extension type $name._(Map<String, dynamic> _data) {\n'
    '  $name(Map<String, dynamic> data) : this._(Map.unmodifiable(data));\n',
  );
  final children = StringBuffer();
  final parameters = StringBuffer();
  final entries = StringBuffer();
  final updates = StringBuffer();
  final updateParameters = StringBuffer();
  final memberNames = {
    ...mapMembers,
    name,
    for (final field in fields)
      ...RegExp(r'[a-zA-Z_$][a-zA-Z0-9_$]*')
          .allMatches(field.typeDisplayString)
          .map((m) => m.group(0)!),
  };
  for (final field in fields) {
    if (!memberNames.add(field.fieldName)) return null;
  }
  for (final field in fields) {
    if (!memberNames.add('${field.fieldName}Key')) return null;
  }
  for (final field in fields) {
    if (!RegExp(r'^[a-zA-Z_$][a-zA-Z0-9_$]*$').hasMatch(field.fieldName) ||
        mapMembers.contains(field.fieldName) ||
        field.typeDisplayString == 'void') {
      return null;
    }
    final key = jsonEncode(field.fieldName).replaceAll(r'$', r'\$');
    final childType =
        '$name${field.fieldName[0].toUpperCase()}${field.fieldName.substring(1)}';
    final type = field.objectFields == null
        ? field.typeDisplayString
        : '$childType${field.isNullable ? '?' : ''}';
    final optionalType = field.isNullable || type == 'dynamic'
        ? type
        : '$type?';
    parameters.writeln(
      '    ${field.isOptional ? '' : 'required '}$type ${field.fieldName},',
    );
    entries.writeln(
      "    ${field.isOptional ? 'if (${field.fieldName} != null) ' : ''}$key: ${field.fieldName},",
    );
    updateParameters.writeln('    $optionalType ${field.fieldName},');
    updates.writeln(
      "    if (${field.fieldName} != null) $key: ${field.fieldName},",
    );
    buffer.writeln('  static const String ${field.fieldName}Key = $key;');
    if (field.objectFields == null) {
      buffer.writeln(
        '  ${field.typeDisplayString} get ${field.fieldName} => '
        '_data[$key] as ${field.typeDisplayString};',
      );
    } else {
      final keyName = field.fieldName;
      final childName =
          '$name${keyName[0].toUpperCase()}${keyName.substring(1)}';
      final child = _generateDto(childName, field.objectFields!, names);
      if (child == null) return null;
      children.writeln(child);
      final nullable = field.isNullable ? '?' : '';
      final guard = field.isNullable ? '_data[$key] == null ? null : ' : '';
      buffer.writeln(
        '  $childName$nullable get $keyName => '
        '$guard$childName(_data[$key] as Map<String, dynamic>);',
      );
    }
  }
  if (fields.isNotEmpty) {
    buffer.writeln(
      '  factory $name.create({\n$parameters  }) => $name({\n$entries  });',
    );
    // shortcut: null keeps the old value, use a sentinel if clearing nullable fields is needed.
    buffer.writeln(
      '  $name copyWith({\n$updateParameters  }) => $name({\n    ..._data,\n$updates  });',
    );
  } else {
    buffer.writeln('  factory $name.create() => $name({});');
    buffer.writeln('  $name copyWith() => $name(_data);');
  }
  buffer.writeln('  Map<String, dynamic> toJson() => Map.of(_data);');
  buffer.writeln('}');
  buffer.write(children);
  final source = buffer.toString();
  if (parseString(
    content: source,
    throwIfDiagnostics: false,
  ).errors.isNotEmpty) {
    return null;
  }
  return source;
}
