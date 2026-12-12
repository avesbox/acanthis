import 'dart:io';

import 'package:acanthis_analyzer_plugin/src/assists.dart';
import 'package:acanthis_analyzer_plugin/src/rules.dart';
import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:test/test.dart';

import 'support/harness.dart';

void main() {
  late Harness harness;
  setUp(() => harness = Harness.create());
  tearDown(() => harness.dispose());

  test(
    'literal bounds intersect; transforms and foreign calls are boundaries',
    () async {
      final result = await harness.resolve(
        harness.write('bounds', '''
import 'package:acanthis/acanthis.dart';
final a = string().min(10).max(2);
final b = list(integer()).max(2).min(3);
final c = integer().gte(3).lt(3);
final d = number().between(10, -2);
final e = string().length(3).max(2);
final valid = integer().gte(3).lte(3);
final transformed = string().min(10).transform((s) => s.substring(0, 1)).max(2);
class Other { Other min(int n) => this; Other max(int n) => this; }
final foreign = Other().min(10).max(2);
void f() { string().max(2).min(3); }
'''),
      );
      expect(result.diagnostics, isEmpty);
      final diagnostics = runRules(result, AcanthisRules());
      expect(diagnostics, hasLength(6));
      expect(
        diagnostics.every(
          (d) => d.code == 'acanthis_contradictory_constraints',
        ),
        isTrue,
      );
    },
  );

  Future<SourceChange> assist(
    String name,
    String source,
    String selection,
    ResolvedCorrectionProducer Function(CorrectionProducerContext) producer,
  ) async {
    final path = harness.write(name, source);
    final result = await harness.resolve(path);
    final library =
        await result.session.getResolvedLibrary(path) as ResolvedLibraryResult;
    final builder = ChangeBuilder(session: result.session);
    await producer(
      CorrectionProducerContext.createResolved(
        libraryResult: library,
        unitResult: result,
        selectionOffset: source.indexOf(selection),
      ),
    ).compute(builder);
    return builder.sourceChange;
  }

  test(
    'literal parse inputs report required keys across all parse variants',
    () async {
      final result = await harness.resolve(
        harness.write('literal_inputs', """
import 'package:acanthis/acanthis.dart';
final schema = object({'name': string(), 'age': integer(), 'nickname': nullable(string()), 'defaulted': integer().withDefault(1)}).optionals(['age']);
final patch = schema.partial();
final mapped = schema.mapOutput((value) => value.length);
final alias = mapped;
void check(Map<String, Object?> data) {
  schema.parse({});
  final result = schema.tryParse({'name': 'Ada'});
  schema.parseAsync({'nickname': null});
  schema.tryParseAsync({'name': 'Ada', 'nickname': null});
  patch.parse({});
  alias.parse({'nickname': null});
  schema.mapOutput((value) => value.length).tryParseAsync({'nickname': null});
  schema.parse(data);
  schema.parse({...data});
  print(result);
}
"""),
      );
      expect(result.diagnostics, isEmpty);
      final diagnostics = runRules(result, AcanthisRules());
      expect(diagnostics, hasLength(5));
      expect(
        diagnostics.every((d) => d.code == 'invalid_literal_schema_input'),
        isTrue,
      );
      expect(diagnostics.first.message, contains("'name', 'nickname'"));
      expect(diagnostics[1].message, contains("'nickname'"));
      expect(diagnostics[2].message, contains("'name'"));
    },
  );

  test('missing-key fix fills nested inputs through aliases for every parse method', () async {
    for (final method in ['parse', 'tryParse', 'parseAsync', 'tryParseAsync']) {
      final comma = method.endsWith('Async') ? ',' : '';
      final source =
          """
import 'package:acanthis/acanthis.dart';
final schema = object({
  'name': string(), 'age': integer(), 'nickname': nullable(string()),
  'address': object({'city': string(), 'zip': integer(), 'optional': boolean()}).optionals(['optional']),
  'optional': boolean(), 'defaulted': integer().withDefault(1),
}).optionals(['optional']);
final mapped = schema.mapOutput((value) => value);
void check() { mapped.$method({'name': 'Ada'$comma /* keep me */}); }
""";
      final change = await assist(
        'fill_$method',
        source,
        "{'name': 'Ada'",
        (c) => FillMissingSchemaKeys(context: c),
      );
      expect(change.edits, hasLength(1));
      final fixed = SourceEdit.applySequence(source, change.edits.single.edits);
      expect(fixed, contains("'name': 'Ada', /* keep me */"));
      expect(fixed.indexOf("'name': 'Ada'"), lessThan(fixed.indexOf('"age":')));
      expect(fixed, contains('"age": 0'));
      expect(fixed, contains('"nickname": null'));
      expect(fixed, contains('"address": {"city": \'\', "zip": 0}'));
      expect(fixed, isNot(contains('"optional":')));
      expect(fixed, isNot(contains('"defaulted":')));
      final result = await harness.resolve(
        harness.write('filled_$method', fixed),
      );
      expect(result.diagnostics, isEmpty);
      expect(runRules(result, AcanthisRules()), isEmpty);
      final again = await assist(
        'filled_again_$method',
        fixed,
        "{'name': 'Ada'",
        (c) => FillMissingSchemaKeys(context: c),
      );
      expect(again.edits, isEmpty);
    }
  });

  test('missing-key fix appends without an extra blank line', () async {
    for (final eol in ['\n', '\r\n']) {
      final source =
          """
import 'package:acanthis/acanthis.dart';
final schema = object({'name': string(), 'age': integer()});
void check() {
  schema.parse({
    'name': 'Ada',
  });
}
"""
              .replaceAll('\n', eol);
      final change = await assist(
        'fill_multiline_${eol.length}',
        source,
        'schema.parse',
        (c) => FillMissingSchemaKeys(context: c),
      );
      final fixed = SourceEdit.applySequence(source, change.edits.single.edits);
      expect(fixed, contains("    'name': 'Ada',$eol    \"age\": 0,$eol  });"));
    }
  });

  test('missing-key fix handles empty typed maps and CRLF', () async {
    final source =
        """
import 'package:acanthis/acanthis.dart';
final schema = object({'enabled': boolean(), 'score': doubleType(), 'items': list(integer())});
void check() { schema.parse(<String, dynamic>{/* keep comment */}); }
"""
            .replaceAll('\n', '\r\n');
    final change = await assist(
      'fill_empty',
      source,
      '<String, dynamic>{',
      (c) => FillMissingSchemaKeys(context: c),
    );
    final fixed = SourceEdit.applySequence(source, change.edits.single.edits);
    expect(fixed, contains('"enabled": false'));
    expect(fixed, contains('"score": 0.0'));
    expect(fixed, contains('"items": []'));
    expect(fixed, contains('/* keep comment */'));
    expect(fixed.replaceAll('\r\n', ''), isNot(contains('\n')));
    final result = await harness.resolve(harness.write('filled_empty', fixed));
    expect(result.diagnostics, isEmpty);
    expect(runRules(result, AcanthisRules()), isEmpty);
  });

  test('missing-key fix appends inside existing nested objects', () async {
    const source = """
import 'package:acanthis/acanthis.dart';
final schema = object({
  'contact': object({
    'email': string(),
    'address': object({'city': string(), 'zip': integer()}),
    'phone': string(),
    'optional': string(),
    'defaulted': integer().withDefault(1),
  }).optionals(['optional']),
});
void check() {
  schema.parse({
    'contact': {
      'email': 'john@example.com',
      'address': {'city': 'Rome' /* keep */},
    },
  });
}
""";
    final initial = await harness.resolve(
      harness.write('nested_initial', source),
    );
    expect(runRules(initial, AcanthisRules()), hasLength(1));
    final change = await assist(
      'fill_nested',
      source,
      'schema.parse',
      (c) => FillMissingSchemaKeys(context: c),
    );
    final fixed = SourceEdit.applySequence(source, change.edits.single.edits);
    expect(fixed, contains("'city': 'Rome', /* keep */\n        \"zip\": 0,"));
    expect(fixed, contains('      },\n      "phone": \'\',\n    },'));
    expect(fixed, isNot(contains('"optional":')));
    expect(fixed, isNot(contains('"defaulted":')));
    final result = await harness.resolve(harness.write('nested_fixed', fixed));
    expect(result.diagnostics, isEmpty);
    expect(runRules(result, AcanthisRules()), isEmpty);
  });

  test(
    'editing a DTO warns when currentUnit is null during registration',
    () async {
      const source = """
import 'package:acanthis/acanthis.dart';
final profileSchema = object({'active': string(), 'contact': object({'email': string()}).nullable()});
""";
      final change = await assist(
        'drift_lifecycle',
        source,
        'profileSchema',
        (c) => GenerateDto(context: c),
      );
      final generated = SourceEdit.applySequence(
        source,
        change.edits.single.edits,
      );
      final edited = generated.replaceFirst(
        'String get active',
        'int get active',
      );
      final result = await harness.resolve(harness.write('edited_dto', edited));
      final diagnostics = runRules(result, AcanthisRules());
      expect(diagnostics.map((d) => d.code), ['out_of_sync_schema_dto']);
      final fixed = await assist(
        'edited_dto_fix',
        edited,
        'profileSchema',
        (c) => GenerateDto(context: c),
      );
      expect(fixed.edits, hasLength(1));
    },
  );

  test(
    'rich derived DTOs resolve and drift fix resynchronizes the block',
    () async {
      const source = """
import 'package:acanthis/acanthis.dart';
final baseSchema = object({'id': integer(), 'name': string(), 'address': object({'city': string()})});
final userSchema = baseSchema.omit(['id']).partial(deep: true);
""";
      final change = await assist(
        'rich',
        source,
        'userSchema',
        (c) => GenerateDto(context: c),
      );
      final generated = SourceEdit.applySequence(
        source,
        change.edits.single.edits,
      );
      expect(generated, contains('factory UserDto.create'));
      expect(generated, contains('static const String nameKey'));
      expect(generated, contains('String? get city'));
      expect(generated, contains('copyWith'));
      expect(generated, contains('toJson()'));
      expect(generated, isNot(contains('get id')));
      final result = await harness.resolve(
        harness.write('rich_generated', generated),
      );
      expect(result.diagnostics, isEmpty);
      expect(runRules(result, AcanthisRules()), isEmpty);
      final stale = generated.replaceFirst(
        "'name': string()",
        "'name': integer()",
      );
      final staleResult = await harness.resolve(
        harness.write('rich_stale', stale),
      );
      expect(runRules(staleResult, AcanthisRules()).map((d) => d.code), [
        'out_of_sync_schema_dto',
      ]);
      final fix = await assist(
        'rich_fix',
        stale,
        'userSchema',
        (c) => GenerateDto(context: c),
      );
      final fixed = SourceEdit.applySequence(stale, fix.edits.single.edits);
      final fixedResult = await harness.resolve(
        harness.write('rich_fixed', fixed),
      );
      expect(fixedResult.diagnostics, isEmpty);
      expect(runRules(fixedResult, AcanthisRules()), isEmpty);
    },
  );

  test('partial aliases keep later additions optional', () async {
    const source = """
import 'package:acanthis/acanthis.dart';
final base = object({'name': string()}).partial();
final userSchema = base.extend({'age': integer()}).merge({'active': boolean()});
""";
    final change = await assist(
      'partial_additions',
      source,
      'userSchema',
      (c) => GenerateDto(context: c),
    );
    final generated = SourceEdit.applySequence(
      source,
      change.edits.single.edits,
    );
    expect(generated, contains('int? get age'));
    expect(generated, contains('bool? get active'));
    expect(generated, isNot(contains('required ')));
    final result = await harness.resolve(
      harness.write('partial_additions_generated', generated),
    );
    expect(result.diagnostics, isEmpty);
  });

  test('typed construction and updates produce usable maps', () async {
    const source = """
import 'package:acanthis/acanthis.dart';
final userSchema = object({'name': string(), 'age': integer(), 'nickname': nullable(string())});
""";
    final change = await assist(
      'construction',
      source,
      'userSchema',
      (c) => GenerateDto(context: c),
    );
    final generated = SourceEdit.applySequence(
      source,
      change.edits.single.edits,
    );
    final result = await harness.resolve(
      harness.write('construction_generated', '''$generated
void main() {
  final user = UserDto.create(name: 'Ada', age: 30, nickname: null);
  final updated = user.copyWith(age: 31);
  final Map<String, dynamic> json = updated.toJson();
  assert(user.age == 30 && updated.age == 31);
  assert(json[UserDto.nameKey] == 'Ada');
}
'''),
    );
    expect(result.diagnostics, isEmpty);
    final run = await Process.run(Platform.resolvedExecutable, [
      '--enable-asserts',
      result.path,
    ]);
    expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
  });

  test(
    'class assist generates resolved schemas with prefixed nullable lists',
    () async {
      const source = '''
import 'package:acanthis/acanthis.dart' as a;
class User {
 final String name;
 final List<int?>? scores;
 final DateTime created;
 static const version = 1;
 User(this.name, this.scores, this.created);
}
''';
      final change = await assist(
        'model',
        source,
        'User {',
        (c) => GenerateSchema(context: c),
      );
      final changed = SourceEdit.applySequence(
        source,
        change.edits.single.edits,
      );
      expect(changed, contains('final userSchema = a.object('));
      expect(changed, contains('a.nullable(a.list(a.nullable(a.integer())))'));
      expect(changed, isNot(contains('"version":')));
      final result = await harness.resolve(
        harness.write('generated_schema', changed),
      );
      expect(result.diagnostics, isEmpty);
    },
  );

  test('class assist declines unsupported types and name conflicts', () async {
    for (final body in [
      'class User { final Object value; User(this.value); }',
      'class User { final String value; User(this.value); }\nfinal userSchema = 1;',
      'class Base {} class User extends Base { final String value; User(this.value); }',
    ]) {
      final change = await assist(
        'unsupported_${body.length}',
        "import 'package:acanthis/acanthis.dart';\n$body",
        'User ',
        (c) => GenerateSchema(context: c),
      );
      expect(change.edits, isEmpty);
    }
  });

  test(
    'key choices reflect upstream pick and omit and filter a typed prefix',
    () async {
      for (final operation in [
        "pick([''])",
        "omit([''])",
        "addFieldDependency(dependent: '', dependendsOn: 'name', dependency: (a,b) => true)",
      ]) {
        final source =
            '''
import 'package:acanthis/acanthis.dart';
final base = object({'name': string(), 'nickname': string(), 'age': integer()});
final selected = base.omit(['age']);
final result = selected.$operation;
''';
        final change = await assist(
          'keys_${operation.length}',
          source,
          "''",
          (c) => SuggestSchemaKey(context: c),
        );
        expect(change.edits, hasLength(1));
        expect(change.linkedEditGroups.single.suggestions.map((s) => s.value), [
          '"name"',
          '"nickname"',
        ]);
      }
      final change = await assist(
        'prefix',
        '''
import 'package:acanthis/acanthis.dart';
final result = object({'name': string(), 'age': integer()}).pick(['na']);
''',
        "'na'",
        (c) => SuggestSchemaKey(context: c),
      );
      expect(change.linkedEditGroups.single.suggestions.single.value, '"name"');
    },
  );

  test('async detection covers uncompromised, transformAsync, async rules, passthrough type, mapped aliases and all sync entry points', () async {
    final result = await harness.resolve(
      harness.write('async_extended', '''
import 'package:acanthis/acanthis.dart';
final pw = string().uncompromised();
final asyncTx = string().transformAsync(CallbackAsyncTransform((v) async => v));
final asyncRule = object({'a': string()}).checkFieldsAsync(
  ['a'],
  at: 'a',
  name: 'r',
  check: (_) async => true,
);
final asyncCustomRule = object({'a': string()}).rule(
  AcanthisRule<void>.async(
    id: 'r2',
    inputs: ['a'],
    outputs: ['a'],
    check: (_, _) async => const [],
  ),
);
final asyncExtra = object({'a': string()}).passthrough(type: pw);
final mapped = asyncRule.mapOutput((v) => v.length);
final rec = record(string(), pw);
final uni = union<Object?>([pw]);
void check() {
  pw.parse('secret');
  asyncTx.validate('x');
  asyncRule.tryValidate({'a': 'x'});
  asyncCustomRule.watch({'a': 'x'});
  asyncExtra.parse({'a': 'x'});
  mapped.parse({'a': 'x'});
  rec.parse({});
  uni.parse('x');
}
'''),
    );
    expect(result.diagnostics, isEmpty);
    final diagnostics = runRules(result, AcanthisRules());
    expect(
      diagnostics.where((d) => d.code == 'acanthis_sync_parse_async_schema'),
      hasLength(8),
    );
    for (final call in [
      ('asyncTx.validate', 'validateAsync'),
      ('asyncRule.tryValidate', 'tryValidateAsync'),
      ('asyncCustomRule.watch', 'watchAsync'),
    ]) {
      final source =
          '''
import 'package:acanthis/acanthis.dart';
final s = object({'a': string().uncompromised()});
void f() { s.${call.$1.split('.').last}({'a': 'x'}); }
''';
      final fix = await assist(
        'fix_${call.$2}',
        source,
        '.${call.$1.split('.').last}',
        (c) => UseAsyncParse(context: c),
      );
      expect(
        SourceEdit.applySequence(source, fix.edits.single.edits),
        contains('.${call.$2}('),
      );
    }
  });

  test('unknown keys work across chained transforms, checkFields, rule, dot paths, set literals and unknownKeys policy', () async {
    final result = await harness.resolve(
      harness.write('keys_extended', '''
import 'package:acanthis/acanthis.dart';
final schema = object({
  'name': string(),
  'address': object({'city': string()}),
}).meta(const MetadataEntry(id: 'u'));
void check() {
  schema.pick(['missingA']).partial();
  schema.pick({'missingB'}).parseAsync({});
  schema.checkFields(['missingC'], at: 'missingD', name: 'r1', check: (_) => true);
  schema.checkFields([['address', 'missingE']], at: ['address', 'city'], name: 'r2', check: (_) => true);
  schema.rule(AcanthisRule<void>(
    id: 'r3',
    inputs: ['missingF'],
    outputs: ['missingG'],
    check: (_, _) => const [],
  ));
  schema.addFieldDependency(dependent: 'address.city', dependendsOn: 'name', dependency: (a, b) => true);
  schema.addFieldDependency(dependent: 'address.missingH', dependendsOn: 'name', dependency: (a, b) => true);
  schema.unknownKeys(AcanthisUnknownKeys.preserve).pick(['extraAllowed']);
  schema.unknownKeys(AcanthisUnknownKeys.reject).pick(['missingI']);
}
'''),
    );
    expect(result.diagnostics, isEmpty);
    final keys = runRules(
      result,
      AcanthisRules(),
    ).where((d) => d.code == 'acanthis_unknown_key').toList();
    expect(keys, hasLength(9));
    for (final expected in [
      'missingA',
      'missingB',
      'missingC',
      'missingD',
      'missingE',
      'missingF',
      'missingG',
      'missingH',
      'missingI',
    ]) {
      expect(
        keys.any((d) => d.message.contains(expected)),
        isTrue,
        reason: expected,
      );
    }
    final suggestSource = '''
import 'package:acanthis/acanthis.dart';
final s = object({'name': string(), 'age': integer()});
final checked = s.checkFields([''], at: '', name: 'r', check: (_) => true);
''';
    final suggestion = await assist(
      'suggest_check_fields',
      suggestSource,
      "''",
      (c) => SuggestSchemaKey(context: c),
    );
    expect(suggestion.linkedEditGroups.single.suggestions.map((s) => s.value), [
      '"name"',
      '"age"',
    ]);
  });

  test('deep partial recurses into optional direct objects and nullable defaultValue preserves nested DTOs', () async {
    const source = '''
import 'package:acanthis/acanthis.dart';
final userSchema = object({
  'address': object({'city': string()}),
  'billing': object({'zip': integer()}).nullable(defaultValue: {'zip': 100}),
}).optionals(['address']).partial(deep: true);
''';
    final change = await assist(
      'deep_optional_direct',
      source,
      'userSchema',
      (c) => GenerateDto(context: c),
    );
    final generated = SourceEdit.applySequence(
      source,
      change.edits.single.edits,
    );
    expect(generated, contains('UserDtoAddress? get address'));
    expect(generated, contains('String? get city'));
    expect(generated, contains('UserDtoBilling? get billing'));
    expect(generated, contains('int get zip'));
    expect(
      (await harness.resolve(harness.write('deep_opt_out', generated)))
          .diagnostics,
      isEmpty,
    );
  });

  test('contradictory constraints cover sign checks, booleans, notEmpty, property counts and partial between bounds', () async {
    final result = await harness.resolve(
      harness.write('constraints_extended', '''
import 'package:acanthis/acanthis.dart';
void check(num dynamicLow) {
  integer().positive().negative();
  integer().positive().lte(0);
  integer().nonNegative().lt(0);
  boolean().isTrue().isFalse();
  string().notEmpty().max(0);
  object({'a': string()}).minProperties(3).maxProperties(1);
  number().gte(10).between(dynamicLow, 5);
  integer().positive().gte(1);
}
'''),
    );
    expect(result.diagnostics, isEmpty);
    final diagnostics = runRules(
      result,
      AcanthisRules(),
    ).where((d) => d.code == 'acanthis_contradictory_constraints').toList();
    expect(diagnostics, hasLength(7));
  });

  test('literal checks cover validate/watch/pipe, map placeholder, class Map fields and DTO safety', () async {
    final result = await harness.resolve(
      harness.write('literal_extended', '''
import 'package:acanthis/acanthis.dart';
final schema = object({'name': string(), 'meta': record(string(), integer())});
final piped = schema.pipe(instance<Object?>(), transform: (v) => v);
void check() {
  schema.validate({});
  schema.watch({}, scope: const AcanthisValidationScope());
  piped.parse({});
}
'''),
    );
    expect(result.diagnostics, isEmpty);
    expect(
      runRules(
        result,
        AcanthisRules(),
      ).where((d) => d.code == 'invalid_literal_schema_input'),
      hasLength(3),
    );
    const fillSource = '''
import 'package:acanthis/acanthis.dart';
final schema = object({'meta': record(string(), integer())});
void check() { schema.validate({}); }
''';
    final filled = await assist(
      'fill_map',
      fillSource,
      '{}',
      (c) => FillMissingSchemaKeys(context: c),
    );
    expect(
      SourceEdit.applySequence(fillSource, filled.edits.single.edits),
      contains('"meta": {}'),
    );
    const mapClassSource = '''
import 'package:acanthis/acanthis.dart';
class Bag {
  final Map<String, int> counts;
  Bag(this.counts);
}
''';
    final classSchema = await assist(
      'map_class',
      mapClassSource,
      'Bag {',
      (c) => GenerateSchema(context: c),
    );
    final classChanged = SourceEdit.applySequence(
      mapClassSource,
      classSchema.edits.single.edits,
    );
    expect(classChanged, contains('record(string(), integer())'));
    expect(
      (await harness.resolve(harness.write('map_class_out', classChanged)))
          .diagnostics,
      isEmpty,
    );
    final shadowed = await assist(
      'shadowed_dto',
      "import 'package:acanthis/acanthis.dart';\nfinal userSchema = object({'Map': string()});",
      'userSchema',
      (c) => GenerateDto(context: c),
    );
    expect(shadowed.edits, isEmpty);
  });

  test('chained non-Acanthis calls do not silence diagnostics, nullable metadata retains nested DTOs, negative lengths report, and set literals suggest keys', () async {
    final result = await harness.resolve(
      harness.write('chained_non_acanthis', '''
import 'package:acanthis/acanthis.dart';
final schema = object({'name': string()}).refineAsync(
  CallbackAsyncCheck((_, _) async {}),
);
void check() {
  schema.parseAsync({}).then((_) {});
  schema.parse({}).toString();
  schema.pick(['missing']).toString();
  string().max(-1).toString();
  list(integer()).length(-1);
  object({'a': string()}).maxProperties(-1);
}
'''),
    );
    expect(result.diagnostics, isEmpty);
    final diagnostics = runRules(result, AcanthisRules());
    expect(
      diagnostics.where((d) => d.code == 'invalid_literal_schema_input'),
      hasLength(2),
    );
    expect(
      diagnostics.where((d) => d.code == 'acanthis_sync_parse_async_schema'),
      hasLength(1),
    );
    expect(
      diagnostics.where((d) => d.code == 'acanthis_unknown_key'),
      hasLength(1),
    );
    expect(
      diagnostics.where((d) => d.code == 'acanthis_contradictory_constraints'),
      hasLength(3),
    );
    const nullableMetaSource = '''
import 'package:acanthis/acanthis.dart';
final userSchema = object({
  'contact': object({'email': string()}).nullable().meta(const MetadataEntry(id: 'c')),
});
''';
    final dto = await assist(
      'nullable_meta_dto',
      nullableMetaSource,
      'userSchema',
      (c) => GenerateDto(context: c),
    );
    expect(
      dto.edits.single.edits.single.replacement,
      contains('UserDtoContact? get contact'),
    );
    const setSuggestSource = '''
import 'package:acanthis/acanthis.dart';
final s = object({'name': string(), 'age': integer()});
final picked = s.pick({'na'});
''';
    final setSuggestion = await assist(
      'suggest_set_key',
      setSuggestSource,
      "'na'",
      (c) => SuggestSchemaKey(context: c),
    );
    expect(
      setSuggestion.linkedEditGroups.single.suggestions.single.value,
      '"name"',
    );
  });

  test('aliases, sibling constraints, warn, nested async objects and new schema factories behave consistently', () async {
    final result = await harness.resolve(
      harness.write('aliases_siblings_and_new_types', '''
import 'package:acanthis/acanthis.dart';

enum Role { admin, user }

final aliased = object({'firstName': string(), 'age': integer()})
    .alias('firstName', 'first_name')
    .warn(onCheck: (_) => true);
final multiAliased = object({'firstName': string(), 'lastName': string()})
    .aliases({'firstName': ['first_name'], 'lastName': ['last_name']});
final snake = object({'firstName': string()})
    .namingConvention(AcanthisNamingConvention.snakeCase);
final nestedAliased = object({
  'profile': object({'firstName': string()}).alias('firstName', 'first_name'),
});

final pw = string().min(8).uncompromised();
final asyncNested = object({
  'contact': object({'email': string()})
      .refineAsync(CallbackAsyncCheck((_, _) async {})),
});
final asyncNullableNested = object({
  'contact': object({'email': string()})
      .nullable()
      .refineAsync(CallbackAsyncCheck((_, _) async {})),
});
final asyncSet = set(pw).notEmpty();
final asyncTuple = tuple2(pw, string());
final asyncDiscriminated = discriminatedUnion('kind', {'a': object({'pw': pw})});
final asyncDiscriminatedBy = discriminatedUnionBy((v) => v, {'a': pw});
final asyncUri = uri().https().refineAsync(CallbackAsyncCheck((_, _) async {}));
final asyncDuration = duration().positive().refineAsync(CallbackAsyncCheck((_, _) async {}));
final asyncBigInt = bigInt().positive().refineAsync(CallbackAsyncCheck((_, _) async {}));
final asyncBytes = bytes().notEmpty().refineAsync(CallbackAsyncCheck((_, _) async {}));
final asyncStringBool = stringBool().isTrue().refineAsync(CallbackAsyncCheck((_, _) async {}));
final asyncEnum = enumeration(Role.values).coerce().refineAsync(CallbackAsyncCheck((_, _) async {}));
final syncExcludedEnum = enumeration(Role.values)
    .refineAsync(CallbackAsyncCheck((_, _) async {}))
    .exclude([Role.admin]);

void check() {
  // Valid aliased literal inputs must not trigger invalid_literal_schema_input.
  aliased.parse({'first_name': 'Ada', 'age': 30});
  multiAliased.parse({'first_name': 'Ada', 'last_name': 'Lovelace'});
  snake.parse({'first_name': 'Ada'});
  nestedAliased.parse({'profile': {'first_name': 'Ada'}});
  // Missing top-level key still reports.
  nestedAliased.parse({});

  // Unknown keys on aliases and sibling constraints.
  final base = object({'a': string(), 'b': string()});
  base.alias('missingAlias', 'x');
  base.aliases({'missingAliases': ['x']});
  base.atLeastOneOf(['a', 'missingAtLeast']);
  base.mutuallyExclusive(['a', 'missingExclusive']);
  base.exactlyOneOf(['a', 'missingExact']);
  base.requiredTogether(['a', 'missingTogether']);
  base.requiredWith('missingReqTrigger', ['missingReqTarget']);
  base.prohibitedWith('missingProhTrigger', ['missingProhTarget']);

  // Async sync-parse detection across nested objects, chained checks, and new factories.
  pw.parse('password');
  asyncNested.parse({'contact': {'email': 'a@b.c'}});
  asyncNullableNested.parse({'contact': {'email': 'a@b.c'}});
  asyncSet.parse({'password'});
  asyncTuple.parse(['password', 'ok']);
  asyncDiscriminated.parse({'kind': 'a', 'pw': 'password'});
  asyncDiscriminatedBy.parse('password');
  asyncUri.parse('https://example.com');
  asyncDuration.parse(const Duration(seconds: 1));
  asyncBigInt.parse(BigInt.one);
  asyncBytes.parse([1]);
  asyncStringBool.parse('true');
  asyncEnum.parse(Role.user);
  // exclude() drops operations, so sync parse must not warn.
  syncExcludedEnum.parse(Role.user);
}
'''),
    );
    expect(result.diagnostics, isEmpty);
    final diagnostics = runRules(result, AcanthisRules());
    final literals = diagnostics
        .where((d) => d.code == 'invalid_literal_schema_input')
        .toList();
    expect(literals, hasLength(1));
    expect(literals.single.message, contains("'profile'"));

    final keys = diagnostics
        .where((d) => d.code == 'acanthis_unknown_key')
        .toList();
    expect(keys, hasLength(10));
    for (final expected in [
      'missingAlias',
      'missingAliases',
      'missingAtLeast',
      'missingExclusive',
      'missingExact',
      'missingTogether',
      'missingReqTrigger',
      'missingReqTarget',
      'missingProhTrigger',
      'missingProhTarget',
    ]) {
      expect(
        keys.any((d) => d.message.contains(expected)),
        isTrue,
        reason: expected,
      );
    }

    final asyncWarnings = diagnostics
        .where((d) => d.code == 'acanthis_sync_parse_async_schema')
        .toList();
    expect(asyncWarnings, hasLength(13));

    const warnNullableDtoSource = '''
import 'package:acanthis/acanthis.dart';
final userSchema = object({
  'contact': object({'email': string()}).nullable().warn(onCheck: (_) => true),
}).alias('contact', 'contact_info');
''';
    final dto = await assist(
      'warn_nullable_dto',
      warnNullableDtoSource,
      'userSchema',
      (c) => GenerateDto(context: c),
    );
    expect(
      dto.edits.single.edits.single.replacement,
      contains('UserDtoContact? get contact'),
    );
  });
}
