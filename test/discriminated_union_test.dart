import 'package:acanthis/acanthis.dart';
import 'package:test/test.dart';

sealed class _Event {
  const _Event();
}

final class _Created extends _Event {
  const _Created(this.id);
  final String id;
}

final class _Deleted extends _Event {
  const _Deleted(this.id, this.reason);
  final String id;
  final String reason;
}

enum _Kind { a, b }

void main() {
  group('discriminatedUnion', () {
    test('dispatches in O(1) to sealed class branches with crisp errors', () {
      var createdCalls = 0;
      var deletedCalls = 0;

      final createdSchema = classSchema<Map<String, Object?>, _Event>()
          .input(
            object({
              'type': literal('created'),
              'id': string().min(1).refine(
                onCheck: (_) {
                  createdCalls++;
                  return true;
                },
              ),
            }),
          )
          .map((m) => _Created(m['id'] as String))
          .build();

      final deletedSchema = classSchema<Map<String, Object?>, _Event>()
          .input(
            object({
              'type': literal('deleted'),
              'id': string().min(1),
              'reason': string().min(3).refine(
                onCheck: (_) {
                  deletedCalls++;
                  return true;
                },
              ),
            }),
          )
          .map((m) => _Deleted(m['id'] as String, m['reason'] as String))
          .build();

      final schema = Acanthis.discriminatedUnion<_Event>('type', {
        'created': createdSchema,
        'deleted': deletedSchema,
      });

      final parsed = schema.parse({'type': 'deleted', 'id': '42', 'reason': 'spam'});
      expect(parsed, isA<_Deleted>());
      expect((parsed as _Deleted).reason, 'spam');
      expect(createdCalls, 0);
      expect(deletedCalls, 1);

      final missingTag = schema.tryParse({'id': '42'});
      expect(missingTag.isValid, isFalse);
      expect(missingTag.issues.single.code, AcanthisIssueCodes.invalidDiscriminator);
      expect(missingTag.issues.single.path, ['type']);
      expect(missingTag.issues.single.parameters['expected'], ['created', 'deleted']);
      expect(
        missingTag.issues.single.formatMessage(catalog: AcanthisMessageCatalogs.italian),
        contains('discriminatore'),
      );

      final badBranch = schema.tryParse({
        'type': 'deleted',
        'id': '42',
        'reason': 'x',
      });
      expect(badBranch.isValid, isFalse);
      expect(badBranch.issues.single.path, ['reason']);
      expect(badBranch.issues.single.code, AcanthisIssueCodes.minLength);
      expect(createdCalls, 0);

      final nonMap = schema.tryParse('not-a-map');
      expect(nonMap.isValid, isFalse);
      expect(nonMap.issues.single.code, AcanthisIssueCodes.type);
    });

    test('supports custom tag extractor via discriminatedUnionBy', () {
      final schema = discriminatedUnionBy<Map<String, Object?>>(
        (input) => input is Map && input['meta'] is Map
            ? (input['meta'] as Map)['version']
            : null,
        {
          1: object({
            'meta': object({'version': literal(1)}),
            'name': string(),
          }),
          2: object({
            'meta': object({'version': literal(2)}),
            'fullName': string(),
          }),
        },
        name: 'version',
      );

      expect(
        schema.parse({
          'meta': {'version': 2},
          'fullName': 'Ada Lovelace',
        })['fullName'],
        'Ada Lovelace',
      );

      final invalid = schema.tryParse({
        'meta': {'version': 99},
      });
      expect(invalid.isValid, isFalse);
      expect(invalid.issues.single.code, AcanthisIssueCodes.invalidDiscriminator);
      expect(invalid.issues.single.path, ['version']);
    });

    test('supports async branches, cancellation, JSON Schema export, and mocking', () async {
      final asyncBranch = object({
        'kind': literal('async'),
        'value': string().refineAsync(
          CallbackAsyncCheck((v, c) async {
            if (v != 'ok') c.addIssue('badValue');
          }),
        ),
      });
      final syncBranch = object({
        'kind': literal('sync'),
        'value': integer(),
      });
      final asyncSchema = discriminatedUnion<Map<String, Object?>>('kind', {
        'async': asyncBranch,
        'sync': syncBranch,
      });

      expect(asyncSchema.isAsync, isTrue);
      expect(
        (await asyncSchema.parseAsync({'kind': 'async', 'value': 'ok'}))['value'],
        'ok',
      );
      expect(
        (await asyncSchema.tryParseAsync({'kind': 'async', 'value': 'no'}))
            .issues
            .single
            .code,
        'badValue',
      );

      final exportable = discriminatedUnion<Map<String, Object?>>('kind', {
        'a': object({'kind': literal('a'), 'x': string()}),
        'b': object({'kind': literal('b'), 'y': boolean()}),
      });
      final exported = exportable.toOpenApiSchema(mode: AcanthisSchemaMode.input);
      expect(exported['discriminator'], {'propertyName': 'kind'});
      expect((exported['anyOf'] as List).length, 2);

      final imported = Acanthis.fromOpenApiSchema(exported);
      expect(imported.validate({'kind': 'a', 'x': 'hi'}), isTrue);
      expect(imported.validate({'kind': 'b', 'y': true}), isTrue);
      expect(imported.validate({'kind': 'a', 'y': true}), isFalse);

      final sample = exportable.mockSeeded(seed: 7);
      expect(exportable.validate(sample), isTrue);
    });
  });

  group('automatic union discrimination', () {
    test('infers O(1) object discriminator key across literal/exact/enum tags', () {
      var aChecks = 0;
      var bChecks = 0;
      final branchA = object({
        'kind': literal('a'),
        'payload': string().refine(
          onCheck: (v) {
            aChecks++;
            return v.isNotEmpty;
          },
        ),
      });
      final branchB = object({
        'kind': string().exact('b'),
        'count': integer().refine(
          onCheck: (v) {
            bChecks++;
            return v > 0;
          },
        ),
      });

      final u = union<Map<String, Object?>>([branchA, branchB]);
      expect(u.isIndexed, isTrue);
      expect(u.inferredDiscriminatorKey, 'kind');

      expect(u.parse({'kind': 'b', 'count': 5})['count'], 5);
      expect(aChecks, 0);
      expect(bChecks, 1);

      final failed = u.tryParse({'kind': 'b', 'count': -1});
      expect(failed.isValid, isFalse);
      expect(aChecks, 0);
      expect(bChecks, 2);
      expect(failed.issues.single.branches.length, 1);
      expect(failed.issues.single.branches.single.single.path, ['count']);
    });

    test('infers O(1) discriminator with AcanthisEnum fields', () {
      final u = union<Map<String, Object?>>([
        object({'kind': enumeration([_Kind.a]), 'v': string()}),
        object({'kind': enumeration([_Kind.b]), 'v': integer()}),
      ]);
      expect(u.inferredDiscriminatorKey, 'kind');
      expect(u.parse({'kind': 'a', 'v': 'hello'})['kind'], _Kind.a);
      expect(u.parse({'kind': _Kind.b, 'v': 3})['kind'], _Kind.b);
    });

    test('infers O(1) runtime-type index for disjoint primitive branches', () {
      var stringCalls = 0;
      var intCalls = 0;
      final u = union<Object>([
        string().refine(
          onCheck: (_) {
            stringCalls++;
            return true;
          },
        ),
        integer().refine(
          onCheck: (_) {
            intCalls++;
            return true;
          },
        ),
        boolean(),
      ]);

      expect(u.isIndexed, isTrue);
      expect(u.inferredDiscriminatorKey, isNull);
      expect(u.parse(42), 42);
      expect(stringCalls, 0);
      expect(intCalls, 1);
    });

    test('disables auto-index when tags overlap or schemas are patches', () {
      final overlapping = union<Map<String, Object?>>([
        object({'kind': literal('same'), 'a': string()}),
        object({'kind': literal('same'), 'b': integer()}),
      ]);
      expect(overlapping.isIndexed, isFalse);

      final patched = union<Map<String, Object?>>([
        object({'kind': literal('a')}).partial(),
        object({'kind': literal('b')}),
      ]);
      expect(patched.isIndexed, isFalse);
    });
  });
}
