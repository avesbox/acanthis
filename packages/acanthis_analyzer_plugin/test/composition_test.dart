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
  var iteration = 0;
  setUp(() => harness = Harness.create());
  tearDown(() => harness.dispose());

  Future<SourceChange> assist(String source) async {
    final path = harness.write('assist_${iteration++}', source);
    final result = await harness.resolve(path);
    final library =
        await result.session.getResolvedLibrary(path) as ResolvedLibraryResult;
    final builder = ChangeBuilder(session: result.session);
    await GenerateDto(
      context: CorrectionProducerContext.createResolved(
        libraryResult: library,
        unitResult: result,
        selectionOffset: source.indexOf('userSchema'),
      ),
    ).compute(builder);
    return builder.sourceChange;
  }

  test('nested local aliases, nullable objects and composition generate usable DTOs', () async {
    const source = '''
import 'package:acanthis/acanthis.dart' as a;
final address = a.object({'city': a.string()}).extend({'zip': a.integer()});
final userSchema = a.object({'address': address,
 'optional': a.object({'name': a.string()}),
 'maybe': a.nullable(a.object({'label': a.string()}))})
 .optionals(['optional'])
 .extend({'age': a.string()}).merge({'age': a.integer()});
''';
    final change = await assist(source);
    final changed = SourceEdit.applySequence(source, change.edits.single.edits);
    expect(changed, contains('UserDtoAddress get address'));
    expect(changed, contains('UserDtoOptional? get optional'));
    expect(changed, contains('UserDtoMaybe? get maybe'));
    expect(changed, contains('int get age'));
    expect(changed, contains('int get zip'));
    final executable =
        '''
$changed
void main() {
 final user = userSchema.mapOutput(UserDto.new).parse({
   'address': {'city': 'Rome', 'zip': 123}, 'maybe': null, 'age': 4});
 assert(user.address.city == 'Rome');
 assert(user.address.zip == 123);
 assert(user.optional == null);
 assert(user.maybe == null);
 assert(user.age == 4);
 final other = userSchema.mapOutput(UserDto.new).parse({
   'address': {'city': 'Paris', 'zip': 456}, 'maybe': {'label': 'yes'}, 'age': 5});
 assert(other.maybe!.label == 'yes');
}
''';
    final path = harness.write('generated', executable);
    expect((await harness.resolve(path)).diagnostics, isEmpty);
    final run = await Process.run(Platform.resolvedExecutable, [
      '--packages=.dart_tool/package_config.json',
      '--enable-asserts',
      path,
    ]);
    expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
  });

  test(
    'extend keeps definitions; merge replaces and retains optional keys only',
    () async {
      const source = '''
import 'package:acanthis/acanthis.dart';
final userSchema = object({'a': string(), 'b': nullable(string()), 'c': nullable(string())})
 .optionals(['a', 'b']).extend({'a': integer(), 'newField': integer()})
 .merge({'a': integer(), 'b': integer(), 'c': integer()});
''';
      final change = await assist(source);
      final generated = change.edits.single.edits.single.replacement;
      expect(generated, contains('int? get a'));
      expect(generated, contains('int? get b'));
      expect(generated, contains('int get c'));
      expect(generated, contains('int get newField'));
      final extended = await assist(
        "import 'package:acanthis/acanthis.dart';\n"
        "final userSchema = object({'value': string()}).extend({'value': integer()});",
      );
      expect(
        extended.edits.single.edits.single.replacement,
        contains('String get value'),
      );
    },
  );

  test('composition supports effective keys and async additions without ignored-field warnings', () async {
    final result = await harness.resolve(
      harness.write('rules', '''
import 'package:acanthis/acanthis.dart';
final base = object({'name': string()});
final merged = base.merge({'age': integer(),
 'child': object({'label': string().refineAsync(CallbackAsyncCheck((_, _) async {}))})});
final extended = base.extend({'name': string().refineAsync(CallbackAsyncCheck((_, _) async {}))});
final replaced = merged.merge({'child': string()});
void f() {
 merged.pick(['age', 'missing']);
 merged.parse({});
 extended.parse({});
 replaced.parse({});
 object({'x': string()}).extend({'y': integer()}).omit(['bad']);
}
'''),
    );
    expect(result.diagnostics, isEmpty);
    final diagnostics = runRules(result, AcanthisRules());
    expect(
      diagnostics.where((d) => d.code == 'acanthis_unknown_key'),
      hasLength(2),
    );
    expect(
      diagnostics.where((d) => d.code == 'acanthis_sync_parse_async_schema'),
      hasLength(1),
    );
  });

  test('unknown additions suppress DTOs and unknown nested shape stays a map', () async {
    for (final operation in ['merge', 'extend']) {
      final change = await assist(
        "import 'package:acanthis/acanthis.dart';\n"
        "final additions = {'age': integer()};\n"
        "final userSchema = object({'name': string()}).$operation({...additions});",
      );
      expect(change.edits, isEmpty);
    }
    final fallback = await assist(
      "import 'package:acanthis/acanthis.dart';\n"
      "final fields = {'value': string()};\n"
      "final userSchema = object({'child': object({...fields})});",
    );
    expect(
      fallback.edits.single.edits.single.replacement,
      contains('Map<String, Object?> get child'),
    );
  });

  test('nested generated names cannot overwrite existing declarations or collide internally', () async {
    for (final suffix in ['class UserDtoChild {}', 'final UserDtoChild = 1;']) {
      final change = await assist(
        "import 'package:acanthis/acanthis.dart';\n"
        "final userSchema = object({'child': object({'name': string()})});\n$suffix",
      );
      expect(change.edits, isEmpty);
    }
    final collision = await assist(
      "import 'package:acanthis/acanthis.dart';\n"
      "final userSchema = object({'child': object({'x': string()}),"
      "'Child': object({'y': string()})});",
    );
    expect(collision.edits, isEmpty);
  });

  test(
    'sync replaces all nested generated types and removes obsolete children',
    () async {
      const source =
          "import 'package:acanthis/acanthis.dart';\n"
          "final userSchema = object({'child': object({'name': string()})});";
      final created = await assist(source);
      final changed = SourceEdit.applySequence(
        source,
        created.edits.single.edits,
      ).replaceFirst("'child': object({'name': string()})", "'age': integer()");
      final synced = await assist(changed);
      final output = SourceEdit.applySequence(
        changed,
        synced.edits.single.edits,
      );
      expect(output, isNot(contains('UserDtoChild')));
      expect(output, contains('int get age'));
      expect(
        (await harness.resolve(harness.write('synced', output))).diagnostics,
        isEmpty,
      );
    },
  );
}
