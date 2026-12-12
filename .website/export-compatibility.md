---
description: Check which native Dart schema behaviors have faithful JSON Schema and OpenAPI representations.
---

# Export compatibility {#schema-export-compatibility}

Every native export helper uses the same strict audit. A contract is emitted only when the schema's supported behavior can be represented faithfully for JSON values. Unsupported behavior throws rather than disappearing from the contract.

## Export helpers

| API | Result | Default mode |
| --- | --- | --- |
| `toJsonSchema(mode: ...)` | JSON Schema 2020-12 map | Input |
| `exportJsonSchema(mode: ...)` | Same JSON Schema map | Explicit mode required |
| `toPrettyJsonSchema(indent: 2, mode: ...)` | Formatted JSON string | Input |
| `toOpenApiSchema(mode: ...)` | OpenAPI 3.1 Schema Object | Explicit mode required |
| `exportOpenApiSchema(mode: ...)` | Same OpenAPI Schema Object | Explicit mode required |

## Supported behavior

Every child, constraint, default, and annotation must pass the audit.

| Native behavior | Export |
| --- | --- |
| Unconstrained strings, numbers, booleans, scalar literals | Supported when scalar equality is representable |
| Objects, lists, sets (scalar elements), untyped and typed record tuples (`tuple2`–`tuple5`), nullable values, string-key records | Supported when their children and checks are supported |
| Optional fields, defaults, PATCH, unknown-key policies | Supported; input/output modes can differ |
| Object field aliases (`alias`, `aliases`, `namingConvention`) | Supported in `output` mode (canonical names); rejected in `input` mode |
| Object sibling constraints (`atLeastOneOf`, `mutuallyExclusive`, `exactlyOneOf`, `requiredTogether`, `requiredWith`, `prohibitedWith`) | Supported as `allOf` clauses when `severity == error` and ungrouped |
| Numeric bounds, scalar equality/enumeration, boolean checks | Supported with representable finite constraints |
| `enumeration()` (without `byIndex`, checks, or transforms) | Supported in `input` mode (`{type: string, enum: [...]}`); rejected in `output` mode |
| Empty/nonempty string constraints and `contained()` / `enumerated()` | Supported |
| Representation-preserving `.brand()` wrappers (without brand-level checks/transforms) | Supported; optional `x-acanthis-brand` via `includeBrandExtension: true` |
| List and set lengths, scalar membership, uniqueness | Supported within the audited equality subset |
| Object property counts | Supported |
| Plain unions, property-based `discriminatedUnion()`, scalar templates, stable recursive objects | Supported subset (`discriminatedUnion` emits `anyOf` + `discriminator`; recursion uses local references) |
| Field-described instances | Declared JSON representation; getters do not run |
| General string lengths, patterns, and formats | Rejected |
| Dart `integer()` / `doubleType()` restrictions | Rejected |
| Coercion, transforms, pipes, `mapOutput()`, custom/async checks, guarded unions, `discriminatedUnionBy()`, field rules | Rejected |
| Native `date()`, `uri()`, `duration()`, `bigInt()`, `bytes()`, `stringBool()`, and opaque domain schemas | Rejected |

## Why some checks are rejected

Acanthis never silently drops a check when exporting. Three mismatches explain most export errors:

- **UTF-16 vs Unicode code points:** Dart's `String.length` (used by `min`/`max`/`length`) counts UTF-16 code units, while JSON Schema `minLength`/`maxLength` counts Unicode code points.
- **Dart `int` vs `double`:** JSON has only one `number` type, so Dart-specific `integer()`/`doubleType()` runtime checks cannot be guaranteed identically in JSON Schema.
- **Imperative Dart code:** Arbitrary callbacks (`.refine()`, `.transform()`, `.pipe()`, `.mapOutput()`, `.coerce()`, guarded variants, and custom field rules) have no declarative JSON Schema equivalent.

When you need exact JSON Schema semantics (including `minLength` and `pattern`), start from an [imported JSON contract](/json-schema#import-a-contract) or keep an explicit boundary schema for export and apply Dart-only checks afterward.

## Input versus output

- **`AcanthisSchemaMode.input`** describes JSON values accepted by the schema (including omitted/null fields filled by defaults).
- **`AcanthisSchemaMode.output`** describes values returned after parsing succeeds (after defaults and unknown-key stripping).

## Handle an export failure {#handle-unsupported-schemas}

```dart
final schema = object({'email': string().email()});
try {
  schema.toJsonSchema();
} on AcanthisSchemaExportException catch (error) {
  print(error.path);   // Points to the unsupported field
  print(error.reason); // Explains why export refused it
}
```

Export never runs validation, conversion, getter, or constructor callbacks. Metadata is copied into fresh JSON containers; cyclic or non-JSON metadata fails explicitly.
