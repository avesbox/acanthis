part of 'schema_export.dart';

/// Audited JSON Schema 2020-12 (`$defs`) and OpenAPI 3.1 (`components.schemas`)
/// named bundle exporters for [SchemaRegistry] snapshots (R4 & R5).
extension SchemaRegistryExport on SchemaRegistry {
  /// Export a single registered [rootKey] as a JSON Schema 2020-12 document
  /// referencing only definitions reachable from [rootKey] under `$defs`.
  Map<String, Object?> exportJsonSchema(
    SchemaKey<Object?, Schema<Object?, Object?>> rootKey, {
    required AcanthisSchemaMode mode,
  }) {
    final root = get(rootKey);
    final defs = _exportBundleDefinitions(
      this,
      roots: [(rootKey.id, root)],
      mode: mode,
      refPrefix: r'#/$defs',
    );
    return {
      r'$schema': 'https://json-schema.org/draft/2020-12/schema',
      r'$ref': '#/\$defs/${_escapeRefSegment(rootKey.id)}',
      r'$defs': defs,
    };
  }

  /// Export selected [roots] (or all registered schemas when omitted) into a
  /// single JSON Schema 2020-12 `$defs` bundle for [mode].
  Map<String, Object?> exportJsonSchemaBundle({
    required AcanthisSchemaMode mode,
    Iterable<SchemaKey<Object?, Schema<Object?, Object?>>>? roots,
  }) {
    final resolved = _resolveRoots(this, roots);
    final defs = _exportBundleDefinitions(
      this,
      roots: resolved,
      mode: mode,
      refPrefix: r'#/$defs',
    );
    return {
      r'$schema': 'https://json-schema.org/draft/2020-12/schema',
      r'$defs': defs,
    };
  }

  /// Export both input and output contracts into a single JSON Schema 2020-12
  /// `$defs` bundle with separate, collision-checked names for each mode.
  Map<String, Object?> exportJsonSchemaModesBundle({
    Iterable<SchemaKey<Object?, Schema<Object?, Object?>>>? inputRoots,
    Iterable<SchemaKey<Object?, Schema<Object?, Object?>>>? outputRoots,
    String inputSuffix = 'Input',
    String outputSuffix = 'Output',
  }) {
    final defs = _exportDualModeDefinitions(
      this,
      inputRoots: inputRoots,
      outputRoots: outputRoots,
      inputSuffix: inputSuffix,
      outputSuffix: outputSuffix,
      refPrefix: r'#/$defs',
    );
    return {
      r'$schema': 'https://json-schema.org/draft/2020-12/schema',
      r'$defs': defs,
    };
  }

  /// Export selected [roots] (or all registered schemas when omitted) as an
  /// OpenAPI 3.1 `components.schemas` container with `#/components/schemas/...`
  /// references for [mode].
  Map<String, Object?> exportOpenApiComponents({
    required AcanthisSchemaMode mode,
    Iterable<SchemaKey<Object?, Schema<Object?, Object?>>>? roots,
  }) {
    final resolved = _resolveRoots(this, roots);
    final schemas = _exportBundleDefinitions(
      this,
      roots: resolved,
      mode: mode,
      refPrefix: r'#/components/schemas',
    );
    return {
      'components': {'schemas': schemas},
    };
  }

  /// Export both input and output contracts into a single OpenAPI 3.1
  /// `components.schemas` container with separate, collision-checked names.
  Map<String, Object?> exportOpenApiComponentsBundle({
    Iterable<SchemaKey<Object?, Schema<Object?, Object?>>>? inputRoots,
    Iterable<SchemaKey<Object?, Schema<Object?, Object?>>>? outputRoots,
    String inputSuffix = 'Input',
    String outputSuffix = 'Output',
  }) {
    final schemas = _exportDualModeDefinitions(
      this,
      inputRoots: inputRoots,
      outputRoots: outputRoots,
      inputSuffix: inputSuffix,
      outputSuffix: outputSuffix,
      refPrefix: r'#/components/schemas',
    );
    return {
      'components': {'schemas': schemas},
    };
  }
}

List<(String, Schema<Object?, Object?>)> _resolveRoots(
  SchemaRegistry registry,
  Iterable<SchemaKey<Object?, Schema<Object?, Object?>>>? roots,
) {
  final list = <(String, Schema<Object?, Object?>)>[];
  if (roots == null) {
    for (final entry in registry.entries) {
      list.add((entry.id, entry.schema));
    }
  } else {
    final seen = <String>{};
    for (final key in roots) {
      final schema = registry.get(key);
      if (seen.add(key.id)) list.add((key.id, schema));
    }
  }
  list.sort((a, b) => a.$1.compareTo(b.$1));
  return list;
}

Map<String, Object?> _exportBundleDefinitions(
  SchemaRegistry registry, {
  required List<(String, Schema<Object?, Object?>)> roots,
  required AcanthisSchemaMode mode,
  required String refPrefix,
  String Function(String id)? nameForId,
  Set<String>? reservedNames,
}) {
  final mapName = nameForId ?? (String id) => id;
  final namedSchemas = HashMap<Schema<Object?, Object?>, String>.identity();
  final reserved = <String>{...?reservedNames};
  final sortedEntries = List<SchemaRegistryEntry>.of(registry.entries)
    ..sort((a, b) => a.id.compareTo(b.id));
  for (final entry in sortedEntries) {
    final name = mapName(entry.id);
    if (!reserved.add(name)) {
      throw AcanthisSchemaExportException(
        name,
        'Duplicate exported schema definition name "$name".',
      );
    }
    namedSchemas[entry.schema] = name;
  }
  final exporter = _CollectionExport(
    mode,
    refPrefix: refPrefix,
    namedSchemas: namedSchemas,
    reservedNames: reserved,
  );
  final rootSchemas = <Schema<Object?, Object?>>[];
  for (final (id, schema) in roots) {
    final name = mapName(id);
    exporter._emitNamed(schema, name, _exportPath('', name));
    rootSchemas.add(schema);
  }
  exporter._auditDefaultsForRoots(rootSchemas);
  final sortedKeys = exporter._defs.keys.toList()..sort();
  return {for (final key in sortedKeys) key: exporter._defs[key]};
}

Map<String, Object?> _exportDualModeDefinitions(
  SchemaRegistry registry, {
  required Iterable<SchemaKey<Object?, Schema<Object?, Object?>>>? inputRoots,
  required Iterable<SchemaKey<Object?, Schema<Object?, Object?>>>? outputRoots,
  required String inputSuffix,
  required String outputSuffix,
  required String refPrefix,
}) {
  if (inputSuffix.isEmpty || outputSuffix.isEmpty) {
    throw const AcanthisSchemaExportException(
      '',
      'Input and output mode suffixes must be non-empty.',
    );
  }
  if (inputSuffix == outputSuffix) {
    throw const AcanthisSchemaExportException(
      '',
      'Input and output mode suffixes must be distinct.',
    );
  }
  final resolvedInput = inputRoots == null && outputRoots != null
      ? const <(String, Schema<Object?, Object?>)>[]
      : _resolveRoots(registry, inputRoots);
  final resolvedOutput = outputRoots == null && inputRoots != null
      ? const <(String, Schema<Object?, Object?>)>[]
      : _resolveRoots(registry, outputRoots);

  String inputName(String id) => '$id.$inputSuffix';
  String outputName(String id) => '$id.$outputSuffix';

  // Reserve all generated names across both modes up front to reject collisions
  // deterministically before emitting either pass.
  final sharedReserved = <String>{};
  final sortedEntries = List<SchemaRegistryEntry>.of(registry.entries)
    ..sort((a, b) => a.id.compareTo(b.id));
  for (final entry in sortedEntries) {
    for (final candidate in [inputName(entry.id), outputName(entry.id)]) {
      if (!sharedReserved.add(candidate)) {
        throw AcanthisSchemaExportException(
          candidate,
          'Mode-qualified schema name "$candidate" collides with another entry.',
        );
      }
    }
  }

  final combined = <String, Object?>{};
  if (resolvedInput.isNotEmpty) {
    final otherReserved = <String>{
      for (final entry in sortedEntries) outputName(entry.id),
    };
    final inputDefs = _exportBundleDefinitions(
      registry,
      roots: resolvedInput,
      mode: AcanthisSchemaMode.input,
      refPrefix: refPrefix,
      nameForId: inputName,
      reservedNames: otherReserved,
    );
    combined.addAll(inputDefs);
  }
  if (resolvedOutput.isNotEmpty) {
    final otherReserved = <String>{
      ...combined.keys,
      for (final entry in sortedEntries) inputName(entry.id),
    };
    final outputDefs = _exportBundleDefinitions(
      registry,
      roots: resolvedOutput,
      mode: AcanthisSchemaMode.output,
      refPrefix: refPrefix,
      nameForId: outputName,
      reservedNames: otherReserved,
    );
    combined.addAll(outputDefs);
  }

  final sortedKeys = combined.keys.toList()..sort();
  return {for (final key in sortedKeys) key: combined[key]};
}
