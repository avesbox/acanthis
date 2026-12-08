import 'dart:convert';

import 'package:acanthis/acanthis.dart';
import 'package:test/test.dart';

void main() {
  test('R4 single-root export shares sibling refs and omits unreachable entries', () {
    const addressKey = SchemaKey<Map<String, Object?>, ObjectSchema>(
      'common.address.v1',
    );
    const orderKey = SchemaKey<Map<String, Object?>, ObjectSchema>(
      'commerce.order.v1',
    );
    const unsupportedKey = SchemaKey<String, AcanthisString>(
      'internal.async_only',
    );

    final address = object({'city': string().notEmpty()});
    final order = object({'billing': address, 'shipping': address});
    final unsupported = string().refine(onCheck: (v) => v.startsWith('x'));

    final registry =
        (SchemaRegistryBuilder()
              ..add(addressKey, address)
              ..add(orderKey, order)
              ..add(unsupportedKey, unsupported))
            .build();

    final exported = registry.exportJsonSchema(
      orderKey,
      mode: AcanthisSchemaMode.input,
    );
    expect(
      exported[r'$schema'],
      'https://json-schema.org/draft/2020-12/schema',
    );
    expect(exported[r'$ref'], r'#/$defs/commerce.order.v1');
    final defs = exported[r'$defs'] as Map<String, Object?>;
    expect(defs.keys.toList(), ['commerce.order.v1', 'common.address.v1']);
    final orderDef = defs['commerce.order.v1'] as Map<String, Object?>;
    final props = orderDef['properties'] as Map<String, Object?>;
    expect(props['billing'], {r'$ref': r'#/$defs/common.address.v1'});
    expect(props['shipping'], {r'$ref': r'#/$defs/common.address.v1'});

    // Independent validation via JSON Schema importer matches runtime behavior.
    final contract = fromJsonSchema(exported);
    expect(
      contract.validate({
        'billing': {'city': 'Rome'},
        'shipping': {'city': 'Milan'},
      }),
      isTrue,
    );
    expect(
      contract.validate({
        'billing': {'city': ''},
        'shipping': {'city': 'Milan'},
      }),
      isFalse,
    );

    // Standalone export remains unaffected by registry membership.
    final standalone = order.toJsonSchema(mode: AcanthisSchemaMode.input);
    expect(standalone.containsKey(r'$defs'), isFalse);
  });

  test('R4/R5 export is deterministic regardless of registration order', () {
    const aKey = SchemaKey<String, AcanthisString>('a.id');
    const bKey = SchemaKey<Map<String, Object?>, ObjectSchema>('b.user');
    final idSchema = string().notEmpty();
    final userSchema = object({'id': idSchema, 'backupId': idSchema});

    final first =
        (SchemaRegistryBuilder()
              ..add(aKey, idSchema)
              ..add(bKey, userSchema))
            .build();
    final second =
        (SchemaRegistryBuilder()
              ..add(bKey, userSchema)
              ..add(aKey, idSchema))
            .build();

    expect(
      jsonEncode(first.exportJsonSchemaBundle(mode: AcanthisSchemaMode.input)),
      jsonEncode(second.exportJsonSchemaBundle(mode: AcanthisSchemaMode.input)),
    );
    expect(
      jsonEncode(
        first.exportOpenApiComponents(mode: AcanthisSchemaMode.output),
      ),
      jsonEncode(
        second.exportOpenApiComponents(mode: AcanthisSchemaMode.output),
      ),
    );
  });

  test(
    'R4/R5 handles registered recursive schemas and avoids anon collisions',
    () {
      const nodeKey = SchemaKey<Map<String, Object?>, ObjectSchema>(
        'tree.node',
      );
      const reservedCollisionKey = SchemaKey<String, AcanthisString>('_s0');
      const holderKey = SchemaKey<Map<String, Object?>, ObjectSchema>('holder');

      final treeNode = object({
        'name': string().notEmpty(),
        'children': lazy((parent) => parent.list()),
      }).optionals(['children']);

      final anonRecursive = object({
        'tag': string(),
        'next': lazy((parent) => parent.nullable()),
      });

      final reservedString = string().notEmpty();
      final holder = object({
        'root': treeNode,
        'anon': anonRecursive,
        'label': reservedString,
      });

      final registry =
          (SchemaRegistryBuilder()
                ..add(nodeKey, treeNode)
                ..add(reservedCollisionKey, reservedString)
                ..add(holderKey, holder))
              .build();

      final jsonDoc = registry.exportJsonSchema(
        holderKey,
        mode: AcanthisSchemaMode.input,
      );
      final defs = jsonDoc[r'$defs'] as Map<String, Object?>;
      expect(defs.keys, containsAll(['holder', 'tree.node', '_s0']));
      // Anonymous recursive node must not clobber registered '_s0'.
      expect(defs['_s0'], {
        'type': 'string',
        'allOf': [
          {'minLength': 1},
        ],
      });
      final nodeDef = defs['tree.node'] as Map<String, Object?>;
      expect(((nodeDef['properties'] as Map)['children'] as Map)['items'], {
        r'$ref': r'#/$defs/tree.node',
      });

      final contract = fromJsonSchema(jsonDoc);
      expect(
        contract.validate({
          'root': {
            'name': 'root',
            'children': [
              {'name': 'leaf'},
            ],
          },
          'anon': {
            'tag': 'a',
            'next': {'tag': 'b', 'next': null},
          },
          'label': 'ok',
        }),
        isTrue,
      );
      expect(
        contract.validate({
          'root': {
            'name': 'root',
            'children': [
              {'name': ''},
            ],
          },
          'anon': {'tag': 'a', 'next': null},
          'label': 'ok',
        }),
        isFalse,
      );
    },
  );

  test('R5 OpenAPI components rebases refs and imported contracts', () {
    const importedKey = SchemaKey<Object?, AcanthisJsonContract>('ext.pair');
    const wrapperKey = SchemaKey<Map<String, Object?>, ObjectSchema>(
      'api.wrapper',
    );

    final imported = fromJsonSchema({
      r'$defs': {
        'flag': {'type': 'boolean'},
      },
      'type': 'array',
      'prefixItems': [
        {r'$ref': r'#/$defs/flag'},
      ],
      'minItems': 1,
      'maxItems': 1,
    });
    final wrapper = object({'pair': imported});
    final registry =
        (SchemaRegistryBuilder()
              ..add(importedKey, imported)
              ..add(wrapperKey, wrapper))
            .build();

    final openApi = registry.exportOpenApiComponents(
      mode: AcanthisSchemaMode.output,
      roots: [wrapperKey],
    );
    final components = openApi['components'] as Map<String, Object?>;
    final schemas = components['schemas'] as Map<String, Object?>;
    expect(schemas.keys, containsAll(['api.wrapper', 'ext.pair']));
    final wrapperDef = schemas['api.wrapper'] as Map<String, Object?>;
    expect((wrapperDef['properties'] as Map)['pair'], {
      r'$ref': '#/components/schemas/ext.pair',
    });
    // Verify every nested $ref uses #/components/schemas/ and validates cleanly
    // when mapped into a JSON Schema $defs document.
    final encoded = jsonEncode(schemas);
    expect(encoded, isNot(contains(r'#/$defs/')));
    expect(encoded, contains('#/components/schemas/'));
    final asJsonDefs = jsonDecode(
      encoded.replaceAll('#/components/schemas/', r'#/$defs/'),
    ) as Map<String, Object?>;
    final resolved = fromJsonSchema({
      r'$ref': r'#/$defs/api.wrapper',
      r'$defs': asJsonDefs,
    });
    expect(
      resolved.validate({
        'pair': [true],
      }),
      isTrue,
    );
    expect(
      resolved.validate({
        'pair': ['bad'],
      }),
      isFalse,
    );
  });

  test(
    'R4/R5 dual-mode bundles keep input and output definitions distinct',
    () {
      const configKey = SchemaKey<Map<String, Object?>, ObjectSchema>('cfg');
      final config = object({'retries': number().gte(0).withDefault(3)});
      final registry = (SchemaRegistryBuilder()..add(configKey, config))
          .build();

      final openApiDual = registry.exportOpenApiComponentsBundle(
        inputRoots: [configKey],
        outputRoots: [configKey],
      );
      final schemas =
          (openApiDual['components'] as Map)['schemas'] as Map<String, Object?>;
      expect(schemas.keys.toList(), ['cfg.Input', 'cfg.Output']);

      final jsonDual = registry.exportJsonSchemaModesBundle(
        inputRoots: [configKey],
        outputRoots: [configKey],
      );
      final defs = jsonDual[r'$defs'] as Map<String, Object?>;
      expect(defs.keys.toList(), ['cfg.Input', 'cfg.Output']);

      final inputContract = fromJsonSchema({
        r'$ref': r'#/$defs/cfg.Input',
        r'$defs': defs,
      });
      final outputContract = fromJsonSchema({
        r'$ref': r'#/$defs/cfg.Output',
        r'$defs': defs,
      });
      // Input permits missing/null defaulted field; output requires it.
      expect(inputContract.validate(<String, Object?>{}), isTrue);
      expect(inputContract.validate({'retries': null}), isTrue);
      expect(outputContract.validate(<String, Object?>{}), isFalse);
      expect(outputContract.validate({'retries': null}), isFalse);
      expect(outputContract.validate({'retries': 3}), isTrue);

      expect(
        () => registry.exportJsonSchemaModesBundle(
          inputSuffix: 'Same',
          outputSuffix: 'Same',
        ),
        throwsA(isA<AcanthisSchemaExportException>()),
      );
      expect(
        () => registry.exportOpenApiComponentsBundle(
          inputSuffix: '',
          outputSuffix: 'Out',
        ),
        throwsA(isA<AcanthisSchemaExportException>()),
      );
    },
  );

  test('token errors and failed exports do not poison subsequent exports', () {
    const goodKey = SchemaKey<String, AcanthisString>('good');
    const badKey = SchemaKey<String, AcanthisString>('bad');
    // ignore: prefer_const_constructors
    final conflictingKey = SchemaKey<String, AcanthisString>('good');

    final registry =
        (SchemaRegistryBuilder()
              ..add(goodKey, string().notEmpty())
              ..add(badKey, string().refine(onCheck: (_) => true)))
            .build();

    expect(
      () => registry.exportJsonSchema(
        conflictingKey,
        mode: AcanthisSchemaMode.input,
      ),
      throwsA(
        isA<SchemaRegistryException>().having(
          (e) => e.reason,
          'reason',
          SchemaRegistryError.tokenConflict,
        ),
      ),
    );
    expect(
      () => registry.exportJsonSchema(badKey, mode: AcanthisSchemaMode.input),
      throwsA(isA<AcanthisSchemaExportException>()),
    );
    // Registry remains clean after failure.
    final exported = registry.exportJsonSchema(
      goodKey,
      mode: AcanthisSchemaMode.input,
    );
    expect(fromJsonSchema(exported).validate('ok'), isTrue);
    expect(fromJsonSchema(exported).validate(''), isFalse);
  });
}
