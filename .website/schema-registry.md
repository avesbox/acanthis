---
description: Build an immutable catalog of schemas and retrieve them through canonical typed keys.
---

# Schema registries

A schema registry gives an application explicit, typed access to shared schemas. Define canonical keys in the module that owns the contract, then import those keys wherever you need the schema.

## Register and retrieve

```dart
const accountKey = SchemaKey<Map<String, Object?>, ObjectSchema>('account');

final builder = SchemaRegistryBuilder()
  ..add(accountKey, object({'email': string().email()}));
final registry = builder.build();

final ObjectSchema account = registry.get(accountKey);
final Map<String, Object?> value = account.parse({'email': 'ada@example.com'});
print(value['email']); // ada@example.com
```

`SchemaKey<Output, SchemaType>` preserves the parsed type and the concrete schema type. `registry.get(accountKey)` retains object helpers such as `.pick()` and `.patch()`.

## Lookup behavior

| API | Behavior |
| --- | --- |
| `get(key)` | Returns the schema or throws for a missing binding |
| `find(key)` | Returns null for an absent ID |
| `contains(key)` | Checks canonical token identity |
| `entries` | Iterates insertion-ordered, read-only bindings |

Keys use canonical token identity, not only the string ID. A conflicting token with an existing ID throws even through `find()`. IDs must match `[A-Za-z_][A-Za-z0-9_.-]*`. Duplicate IDs, tokens, schema identities, and incompatible bindings throw `SchemaRegistryException` during setup.

## Compose modules

Build a registry in each module, then import its bindings with `builder.addAll(moduleRegistry)`. A failed import leaves the builder unchanged. `build()` snapshots bindings; later builder edits do not affect an existing registry.

Registration and lookup do not parse, mock, export, or run validation callbacks. Bindings are immutable, but captured application state is not deep-frozen. Each application or isolate owns its registry. No global schema catalog is created automatically, and schema registration does not add metadata entries.

## Named JSON Schema & OpenAPI bundles

A `SchemaRegistry` can export shared schemas as a single audited bundle with named references instead of inlining duplicates:

```dart
const addressKey = SchemaKey<Map<String, Object?>, ObjectSchema>('common.address.v1');
const orderKey = SchemaKey<Map<String, Object?>, ObjectSchema>('commerce.order.v1');

final address = object({'city': string().notEmpty()});
final order = object({'billing': address, 'shipping': address});
final registry = (SchemaRegistryBuilder()
      ..add(addressKey, address)
      ..add(orderKey, order))
    .build();

// JSON Schema 2020-12 document referencing #/$defs/common.address.v1
final jsonDoc = registry.exportJsonSchema(orderKey, mode: AcanthisSchemaMode.input);

// OpenAPI 3.1 components.schemas referencing #/components/schemas/common.address.v1
final openApi = registry.exportOpenApiComponents(
  mode: AcanthisSchemaMode.input,
  roots: [orderKey],
);
```

| Bundle API | Output |
| --- | --- |
| `exportJsonSchema(rootKey, mode: ...)` | JSON Schema 2020-12 root `$ref` + reachable `$defs` |
| `exportJsonSchemaBundle(mode: ..., roots: ...)` | JSON Schema 2020-12 `$defs` bundle for selected or all roots |
| `exportJsonSchemaModesBundle(...)` | Separate input & output `$defs` with collision-checked suffixes |
| `exportOpenApiComponents(mode: ..., roots: ...)` | OpenAPI 3.1 `components.schemas` with `#/components/schemas/...` refs |
| `exportOpenApiComponentsBundle(...)` | Separate input & output `components.schemas` with collision-checked suffixes |

Only definitions reachable from the selected roots are audited and emitted, so registering an unrelated unsupported schema never breaks exporting a supported root. Output key ordering is deterministic regardless of registration order, and input/output definitions are never shared across modes.

The repository's `example/06-schema-registry/` directory shows contracts shared across modules and OpenAPI component export. See [metadata](/metadata) for descriptive annotations and the separate metadata registry.
