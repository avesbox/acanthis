import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';

import 'package:acanthis/acanthis.dart';

import 'dsl_parser.dart';

@JS('__acanthisWasmValidateEmail')
external set _jsValidateEmail(JSFunction fn);

@JS('__acanthisWasmEvalDynamic')
external set _jsEvalDynamic(JSFunction fn);

@JS('__acanthisWasmMockDynamic')
external set _jsMockDynamic(JSFunction fn);

@JS('__acanthisWasmEvalDsl')
external set _jsEvalDsl(JSFunction fn);

@JS('__acanthisWasmMockDsl')
external set _jsMockDsl(JSFunction fn);

Object? _jsonFriendly(Object? value) {
  if (value == null || value is bool || value is num || value is String) {
    return value;
  }
  if (value is Enum) return value.name;
  if (value is Uri) return value.toString();
  if (value is Duration) return value.toString();
  if (value is DateTime) return value.toIso8601String();
  if (value is BigInt) return value.toString();
  if (value is Map) {
    return {
      for (final entry in value.entries)
        entry.key.toString(): _jsonFriendly(entry.value),
    };
  }
  if (value is Iterable) {
    return [for (final item in value) _jsonFriendly(item)];
  }
  return value.toString();
}

AcanthisMessageCatalog _catalogFor(String locale) => locale == 'it'
    ? AcanthisMessageCatalogs.italian.extend({
        'app.weak_password': (p) =>
            'Usa almeno ${p['min'] ?? 12} caratteri per una password più sicura',
        'app.short_warning': (p) =>
            'Consigliati almeno ${p['min'] ?? 12} caratteri',
      })
    : AcanthisMessageCatalogs.english.extend({
        'app.weak_password': (p) =>
            'Consider using at least ${p['min'] ?? 12} characters',
        'app.short_warning': (p) =>
            'Consider using at least ${p['min'] ?? 12} characters',
      });

class _BuiltDynamic {
  _BuiltDynamic(this.schema, this.generators);
  final ObjectSchema schema;
  final Map<Schema<Object?, Object?>, AcanthisMockGenerator> generators;
}

int? _asInt(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String && v.trim().isNotEmpty) return int.tryParse(v.trim());
  return null;
}

num? _asNum(Object? v) {
  if (v is num) return v;
  if (v is String && v.trim().isNotEmpty) return num.tryParse(v.trim());
  return null;
}

_BuiltDynamic _buildDynamicSchema(Map<String, Object?> spec) {
  final rawFields = (spec['fields'] as List<Object?>? ?? const []);
  final fieldSchemas = <String, Schema<Object?, Object?>>{};
  final optionals = <String>[];
  final generators = <Schema<Object?, Object?>, AcanthisMockGenerator>{};

  for (final item in rawFields) {
    if (item is! Map) continue;
    final name = (item['name'] as String? ?? '').trim();
    if (name.isEmpty || fieldSchemas.containsKey(name)) continue;

    final type = item['type'] as String? ?? 'string';
    final isOptional = item['optional'] == true;
    final isNullable = item['nullable'] == true;
    final doCoerce = item['coerce'] == true;
    final doTrim = item['trim'] == true;
    final minVal = _asNum(item['min']);
    final maxVal = _asNum(item['max']);
    final warnMin = _asInt(item['warnMin']);
    final enumValues = (item['enumValues'] as List<Object?>? ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    Schema<Object?, Object?> fieldSchema;

    switch (type) {
      case 'integer':
        var s = integer();
        if (doCoerce) s = s.coerce();
        if (minVal != null) s = s.gte(minVal.toInt());
        if (maxVal != null) s = s.lte(maxVal.toInt());
        fieldSchema = s;
      case 'number':
        var s = number();
        if (doCoerce) s = s.coerce();
        if (minVal != null) s = s.gte(minVal);
        if (maxVal != null) s = s.lte(maxVal);
        fieldSchema = s;
      case 'boolean':
        var s = boolean();
        if (doCoerce) s = s.coerce();
        fieldSchema = s;
      case 'stringBool':
        fieldSchema = stringBool();
      case 'uri':
        var s = uri();
        if (item['httpsOnly'] == true) s = s.https();
        fieldSchema = s;
      case 'duration':
        var s = duration();
        if (doCoerce) s = s.coerce();
        if (item['positiveOnly'] == true) s = s.positive();
        fieldSchema = s;
      case 'enum':
        final choices =
            enumValues.isEmpty ? const ['draft', 'published'] : enumValues;
        var s = string();
        if (doTrim) s = s.trim();
        s = s.contained(choices);
        fieldSchema = s;
      default:
        var s = string();
        if (doCoerce) s = s.coerce();
        if (doTrim) s = s.trim();
        switch (type) {
          case 'email':
            s = s.email();
          case 'url':
            final httpsOnly = item['httpsOnly'] == true;
            s = s.url(
              protocol: httpsOnly ? RegExp(r'^https$') : RegExp(r'^https?$'),
            );
            generators[s] = (Random r) =>
                '${httpsOnly ? 'https' : 'https'}://app-${10 + r.nextInt(90)}.acanthis.dev';
          case 'uuid':
            s = s.uuid(version: UuidVersion.v4);
          case 'isoDate':
            s = s.isoDate();
            generators[s] = (Random r) {
              final m = (1 + r.nextInt(12)).toString().padLeft(2, '0');
              final d = (1 + r.nextInt(28)).toString().padLeft(2, '0');
              return '2026-$m-$d';
            };
          case 'isoDateTime':
            final allowOffset = item['isoOffset'] == true;
            s = s.isoDateTime(offset: allowOffset);
            generators[s] = (Random r) {
              final h = r.nextInt(24).toString().padLeft(2, '0');
              final m = r.nextInt(60).toString().padLeft(2, '0');
              return '2026-06-15T$h:$m:00${allowOffset ? '+02:00' : 'Z'}';
            };
          case 'isoTime':
            s = s.isoTime();
            generators[s] = (Random r) {
              final h = r.nextInt(24).toString().padLeft(2, '0');
              final m = r.nextInt(60).toString().padLeft(2, '0');
              return '$h:$m:00';
            };
          case 'iban':
            s = s.iban();
            generators[s] = (Random r) => const [
                  'DE89370400440532013000',
                  'GB82WEST12345698765432',
                  'FR7630006000011234567890189',
                ][r.nextInt(3)];
          case 'card':
            s = s.card();
            generators[s] = (Random r) => const [
                  '4242 4242 4242 4242',
                  '4532-0151-1283-0366',
                ][r.nextInt(2)];
          default:
            if (minVal != null && minVal.toInt() > 0) {
              s = s.min(minVal.toInt());
            }
            if (maxVal != null && maxVal.toInt() > 0) {
              s = s.max(maxVal.toInt());
            }
        }
        if (warnMin != null && warnMin > 0) {
          final threshold = warnMin;
          final code =
              name.toLowerCase().contains('pass')
                  ? 'app.weak_password'
                  : 'app.short_warning';
          s = s.withCheck(
            PredicateCheck<String>(
              (v) => v.length >= threshold,
              code: code,
              parameters: {'min': threshold},
              severity: AcanthisIssueSeverity.warning,
            ),
          );
          if (!generators.containsKey(s)) {
            generators[s] = (Random r) =>
                r.nextBool() ? 'secret12' : 'correct-horse-battery';
          }
        }
        fieldSchema = s;
    }

    if (isNullable) {
      final inner = fieldSchema;
      final nullableSchema = inner.nullable();
      if (generators.containsKey(inner)) {
        generators[nullableSchema] = generators[inner]!;
      }
      fieldSchema = nullableSchema;
    }

    fieldSchemas[name] = fieldSchema;
    if (isOptional) optionals.add(name);
  }

  var schema = object(fieldSchemas);
  if (optionals.isNotEmpty) {
    schema = schema.optionals(optionals);
  }

  final unknownKeys = spec['unknownKeys'] as String? ?? 'strip';
  switch (unknownKeys) {
    case 'preserve':
      schema = schema.unknownKeys(AcanthisUnknownKeys.preserve);
    case 'reject':
      schema = schema.unknownKeys(AcanthisUnknownKeys.reject);
    default:
      schema = schema.unknownKeys(AcanthisUnknownKeys.strip);
  }

  final convention = spec['namingConvention'] as String? ?? 'none';
  switch (convention) {
    case 'snakeCase':
      if (fieldSchemas.isNotEmpty) {
        schema = schema.namingConvention(AcanthisNamingConvention.snakeCase);
      }
    case 'kebabCase':
      if (fieldSchemas.isNotEmpty) {
        schema = schema.namingConvention(AcanthisNamingConvention.kebabCase);
      }
    case 'pascalCase':
      if (fieldSchemas.isNotEmpty) {
        schema = schema.namingConvention(AcanthisNamingConvention.pascalCase);
      }
  }

  final sibling = spec['siblingRule'];
  if (sibling is Map) {
    final kind = sibling['kind'] as String? ?? 'none';
    final targetFields = (sibling['fields'] as List<Object?>? ?? const [])
        .map((e) => e.toString())
        .where(fieldSchemas.containsKey)
        .toList();
    if (targetFields.length >= 2) {
      switch (kind) {
        case 'atLeastOneOf':
          schema = schema.atLeastOneOf(targetFields);
        case 'exactlyOneOf':
          schema = schema.exactlyOneOf(targetFields);
        case 'mutuallyExclusive':
          schema = schema.mutuallyExclusive(targetFields);
        case 'requiredTogether':
          schema = schema.requiredTogether(targetFields);
      }
    }
  }

  return _BuiltDynamic(schema, generators);
}

({int line, int column}) _offsetToLineCol(String src, int offset) {
  final clamped = offset.clamp(0, src.length);
  var line = 1;
  var col = 1;
  for (var i = 0; i < clamped; i++) {
    if (src.codeUnitAt(i) == 10) {
      line++;
      col = 1;
    } else {
      col++;
    }
  }
  return (line: line, column: col);
}

Map<String, Object?> _describeFieldSchema(
  String name,
  Schema<Object?, Object?> rawSchema, {
  required bool optional,
  List<String>? overrideChoices,
  List<String>? hints,
}) {
  var nullable = false;
  var schema = rawSchema;
  if (schema is AcanthisNullable) {
    nullable = true;
    schema = schema.element;
  }

  String kind = 'json';
  List<String>? choices = overrideChoices;
  String? fallbackHint;

  if (choices != null && choices.isNotEmpty) {
    kind = 'enum';
  } else if (schema is AcanthisLiteral) {
    final v = schema.value;
    if (v is String) {
      kind = 'enum';
      choices = [v];
    } else if (v is bool) {
      kind = 'boolean';
    } else if (v is num) {
      kind = 'number';
    }
  } else if (schema is AcanthisBoolean) {
    kind = 'boolean';
  } else if (schema is AcanthisStringBool) {
    kind = 'enum';
    choices = const ['true', 'false', 'yes', 'no', '1', '0', 'on', 'off'];
    fallbackHint = 'yes / no / true / false';
  } else if (schema is AcanthisNumeric<int>) {
    kind = 'integer';
    fallbackHint = 'integer';
  } else if (schema is AcanthisNumeric) {
    kind = 'number';
    fallbackHint = 'number';
  } else if (schema is AcanthisString) {
    kind = 'string';
    try {
      final js = schema.toJsonSchema(mode: AcanthisSchemaMode.input);
      final enumRaw = js['enum'];
      if (enumRaw is List && enumRaw.isNotEmpty) {
        kind = 'enum';
        choices = [for (final e in enumRaw) e.toString()];
      }
    } catch (_) {
      // Non-exportable custom check on string; keep as string input.
    }
  } else if (schema is AcanthisUri) {
    kind = 'string';
    fallbackHint = 'https://...';
  } else if (schema is AcanthisDuration) {
    kind = 'string';
    fallbackHint = 'ISO 8601 (e.g. PT30S)';
  } else if (schema is AcanthisDate) {
    kind = 'string';
    fallbackHint = 'ISO date / DateTime';
  } else if (schema is AcanthisBigInt || schema is AcanthisTemplate) {
    kind = 'string';
  }

  final hintText = (hints != null && hints.isNotEmpty)
      ? hints.join(' · ')
      : fallbackHint;

  return {
    'name': name,
    'kind': kind,
    'optional': optional,
    'nullable': nullable,
    if (choices != null) 'choices': choices,
    if (hintText != null) 'hint': hintText,
  };
}

List<Map<String, Object?>> _extractFormFields(
  Schema<Object?, Object?> schema,
  Object? decodedInput, {
  Map<Schema<Object?, Object?>, List<String>> choicesBySchema = const {},
  Map<Schema<Object?, Object?>, List<String>> hintsBySchema = const {},
}) {
  if (schema is ObjectSchema) {
    return [
      for (final entry in schema.fields.entries)
        _describeFieldSchema(
          entry.key,
          entry.value,
          optional: schema.optionalFields.contains(entry.key),
          overrideChoices: choicesBySchema[entry.value],
          hints: hintsBySchema[entry.value],
        ),
    ];
  }
  if (schema is AcanthisDiscriminatedUnion && schema.discriminator != null) {
    final disc = schema.discriminator!;
    final tags = [for (final k in schema.branches.keys) k.toString()];
    Object? activeTag;
    if (decodedInput is Map && decodedInput.containsKey(disc)) {
      activeTag = decodedInput[disc];
    }
    final activeBranch =
        schema.branches[activeTag] ?? schema.branches.values.first;
    final out = <Map<String, Object?>>[
      {
        'name': disc,
        'kind': 'enum',
        'optional': false,
        'nullable': false,
        'choices': tags,
        'isDiscriminator': true,
        'hint': 'branch discriminator',
      },
    ];
    if (activeBranch is ObjectSchema) {
      for (final entry in activeBranch.fields.entries) {
        if (entry.key == disc) continue;
        out.add(
          _describeFieldSchema(
            entry.key,
            entry.value,
            optional: activeBranch.optionalFields.contains(entry.key),
            overrideChoices: choicesBySchema[entry.value],
            hints: hintsBySchema[entry.value],
          ),
        );
      }
    }
    return out;
  }
  return const [];
}

Map<String, Object?> _evaluateSchema({
  required Schema<Object?, Object?> schema,
  required Object? decodedInput,
  required AcanthisMessageCatalog catalog,
  Map<Schema<Object?, Object?>, List<String>> choicesBySchema = const {},
  Map<Schema<Object?, Object?>, List<String>> hintsBySchema = const {},
}) {
  final sw = Stopwatch()..start();
  final outcome = schema.tryParse(decodedInput);
  sw.stop();

  String? exportedSchema;
  String? exportNotice;
  try {
    exportedSchema =
        schema.toPrettyJsonSchema(mode: AcanthisSchemaMode.input);
  } on AcanthisSchemaExportException catch (e) {
    exportNotice =
        'Strict export refused (${e.path.isEmpty ? "/" : e.path}): ${e.reason}';
  }

  return {
    'ok': true,
    'isValid': outcome.isValid,
    'hasWarnings': outcome.hasWarnings,
    'elapsedUs': sw.elapsedMicroseconds,
    'value': outcome.isValid ? _jsonFriendly(outcome.value) : null,
    'issues': [
      for (final issue in outcome.issues)
        {
          'pointer': issue.jsonPointer.isEmpty ? '/' : issue.jsonPointer,
          'field': issue.path.isNotEmpty ? issue.path.first.toString() : '',
          'code': issue.code,
          'severity': issue.severity.name,
          'message': issue.formatMessage(catalog: catalog),
        },
    ],
    'transport': outcome.issues.toTransport(),
    'jsonSchema': exportedSchema,
    'exportNotice': exportNotice,
    'formFields': _extractFormFields(
      schema,
      decodedInput,
      choicesBySchema: choicesBySchema,
      hintsBySchema: hintsBySchema,
    ),
  };
}

void main() {
  // Homepage live email preview session
  final homeEmailSchema = object({
    'account': object({
      'email': string().trim().email(),
    }),
  });
  final homeSession = homeEmailSchema.watch({
    'account': {'email': 'ada@example.com'},
  });

  _jsValidateEmail = ((JSString emailJs, JSString localeJs) {
    final email = emailJs.toDart;
    final catalog = _catalogFor(localeJs.toDart);
    final delta = homeSession.setPath(['account', 'email'], email);
    final firstIssue = delta.issues.isEmpty ? null : delta.issues.first;
    final trimmed = delta.validated != null
        ? ((delta.validated!['account'] as Map)['email'] as String)
        : null;
    return jsonEncode({
      'isValid': delta.validated != null,
      'revision': delta.revision,
      'value': trimmed,
      'pointer': firstIssue?.jsonPointer ?? '/account/email',
      'code': firstIssue?.code,
      'message': firstIssue?.formatMessage(catalog: catalog),
      'transport': delta.issues.toTransport(),
    }).toJS;
  }).toJS;

  _jsEvalDynamic = ((JSString specJsonJs, JSString inputJsonJs, JSString localeJs) {
    final catalog = _catalogFor(localeJs.toDart);

    Map<String, Object?> spec;
    try {
      final decoded = jsonDecode(specJsonJs.toDart);
      if (decoded is! Map) {
        return jsonEncode({'ok': false, 'parseError': 'Invalid schema spec'}).toJS;
      }
      spec = decoded.cast<String, Object?>();
    } on FormatException catch (e) {
      return jsonEncode({'ok': false, 'parseError': e.message}).toJS;
    }

    Object? decodedInput;
    try {
      decodedInput = jsonDecode(inputJsonJs.toDart);
    } on FormatException catch (e) {
      return jsonEncode({
        'ok': false,
        'parseError': 'Invalid JSON input: ${e.message}',
      }).toJS;
    }

    _BuiltDynamic built;
    try {
      built = _buildDynamicSchema(spec);
    } catch (e) {
      return jsonEncode({
        'ok': false,
        'parseError': 'Schema error: $e',
      }).toJS;
    }

    final sw = Stopwatch()..start();
    final outcome = built.schema.tryParse(decodedInput);
    sw.stop();

    String? exportedSchema;
    String? exportNotice;
    try {
      exportedSchema =
          built.schema.toPrettyJsonSchema(mode: AcanthisSchemaMode.input);
    } on AcanthisSchemaExportException catch (e) {
      exportNotice =
          'Strict export refused (${e.path.isEmpty ? "/" : e.path}): ${e.reason}';
    }

    return jsonEncode({
      'ok': true,
      'isValid': outcome.isValid,
      'hasWarnings': outcome.hasWarnings,
      'elapsedUs': sw.elapsedMicroseconds,
      'value': outcome.isValid ? _jsonFriendly(outcome.value) : null,
      'issues': [
        for (final issue in outcome.issues)
          {
            'pointer': issue.jsonPointer.isEmpty ? '/' : issue.jsonPointer,
            'field': issue.path.isNotEmpty ? issue.path.first.toString() : '',
            'code': issue.code,
            'severity': issue.severity.name,
            'message': issue.formatMessage(catalog: catalog),
          },
      ],
      'transport': outcome.issues.toTransport(),
      'jsonSchema': exportedSchema,
      'exportNotice': exportNotice,
    }).toJS;
  }).toJS;

  _jsMockDynamic = ((JSString specJsonJs, JSNumber seedJs) {
    final seed = seedJs.toDartInt;
    final encoder = const JsonEncoder.withIndent('  ');
    try {
      final spec = (jsonDecode(specJsonJs.toDart) as Map).cast<String, Object?>();
      final built = _buildDynamicSchema(spec);
      final sample = built.schema.mockSeeded(
        seed: seed,
        generators: built.generators,
      );
      return encoder.convert(_jsonFriendly(sample)).toJS;
    } catch (_) {
      // Fallback deterministic valid builder when a user adds a custom combination
      final spec = (jsonDecode(specJsonJs.toDart) as Map).cast<String, Object?>();
      final rawFields = (spec['fields'] as List<Object?>? ?? const []);
      final r = Random(seed);
      final map = <String, Object?>{};
      for (final item in rawFields) {
        if (item is! Map) continue;
        final name = (item['name'] as String? ?? '').trim();
        if (name.isEmpty) continue;
        final type = item['type'] as String? ?? 'string';
        final minVal = _asInt(item['min']) ?? 2;
        map[name] = switch (type) {
          'email' => '${const ['ada', 'grace', 'alan'][r.nextInt(3)]}@example.com',
          'url' => 'https://app-${10 + r.nextInt(90)}.acanthis.dev',
          'uri' => 'https://api.acanthis.dev/v1',
          'uuid' => '550e8400-e29b-41d4-a716-446655440000',
          'isoDate' => '2026-06-${(10 + r.nextInt(18))}',
          'isoDateTime' => '2026-06-15T10:30:00Z',
          'isoTime' => '10:30:00',
          'iban' => 'DE89370400440532013000',
          'card' => '4242 4242 4242 4242',
          'integer' => max(minVal, 18 + r.nextInt(40)),
          'number' => max(minVal, 10) + 0.5,
          'boolean' => r.nextBool(),
          'stringBool' => r.nextBool() ? 'yes' : 'off',
          'duration' => 'PT${10 + r.nextInt(45)}S',
          'enum' => ((item['enumValues'] as List<Object?>?)?.firstOrNull ?? 'draft').toString(),
          _ => 'Ada Lovelace'.padRight(minVal, 'x'),
        };
      }
      return encoder.convert(map).toJS;
    }
  }).toJS;

  _jsEvalDsl = ((JSString dartCodeJs, JSString inputJsonJs, JSString localeJs) {
    final dartCode = dartCodeJs.toDart;
    final catalog = _catalogFor(localeJs.toDart);

    ParsedDslResult parsed;
    try {
      parsed = parseAcanthisDsl(dartCode);
    } on AcanthisDslParseException catch (e) {
      final pos = _offsetToLineCol(dartCode, e.offset);
      return jsonEncode({
        'ok': false,
        'schemaError': e.message,
        'line': pos.line,
        'column': pos.column,
      }).toJS;
    } catch (e) {
      return jsonEncode({
        'ok': false,
        'schemaError': e.toString(),
        'line': 1,
        'column': 1,
      }).toJS;
    }

    Object? decodedInput;
    try {
      decodedInput = jsonDecode(inputJsonJs.toDart);
    } on FormatException catch (e) {
      return jsonEncode({
        'ok': false,
        'parseError': 'Invalid JSON input: ${e.message}',
        'formFields': _extractFormFields(
          parsed.schema,
          null,
          choicesBySchema: parsed.choices,
          hintsBySchema: parsed.hints,
        ),
      }).toJS;
    }

    return jsonEncode(
      _evaluateSchema(
        schema: parsed.schema,
        decodedInput: decodedInput,
        catalog: catalog,
        choicesBySchema: parsed.choices,
        hintsBySchema: parsed.hints,
      ),
    ).toJS;
  }).toJS;

  _jsMockDsl = ((JSString dartCodeJs, JSNumber seedJs) {
    final seed = seedJs.toDartInt;
    final encoder = const JsonEncoder.withIndent('  ');
    try {
      final parsed = parseAcanthisDsl(dartCodeJs.toDart);
      final sample = parsed.schema.mockSeeded(
        seed: seed,
        generators: parsed.generators,
      );
      return jsonEncode({
        'ok': true,
        'json': encoder.convert(_jsonFriendly(sample)),
      }).toJS;
    } catch (e) {
      return jsonEncode({
        'ok': false,
        'error': e.toString(),
      }).toJS;
    }
  }).toJS;
}
