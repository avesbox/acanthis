---
description: Control mock generation with seeded input providers and explicit search and size budgets.
---

# Seeded mocking

`.mockSeeded()` generates typed, validated output within explicit limits.

```dart
final account = object({
  'name': string().min(2).max(12),
  'age': integer().gte(18).lte(65),
});
final sample = account.mockSeeded(
  seed: 42,
  maxAttempts: 64,
  maxDepth: 16,
  maxCollectionLength: 256,
  maxNodes: 4096,
);
print(account.validate(sample)); // true
```

The displayed limits are the defaults. `.mock()` and `.mock(seed)` use this same engine. Identical results require the same schema, library version, seed, limits, generators, SDK, and deterministic callbacks. Cross-SDK random sequences are not guaranteed.

## Supported constraints {#supported-subset}

**Generated automatically:**
- **Scalars & Dart types:** `number()`, `integer()`, `doubleType()`, `boolean()`, `stringBool()`, `literal()`, `.nullable()`, `enumeration()`, `uri()`, `duration()`, `bigInt()`, `bytes()`, `.brand()`, and `date()` with fixed bounds/differences.
- **Strings:** length bounds, `exact()`, `enumerated()`, `contained()`, case checks, `email()`, `uuid()`, `guid()`, `url()`, `uri()`, `dateTime()`, `base64()`, and scalar `template()`.
- **Structures:** `list()`, `set()`, `object()`, `record()`, `tuple()`, `tuple2()`–`tuple5()`, plain `union()`, and property-based `discriminatedUnion()`.
- **Instances & pipelines:** [instance schemas with `.withFactory()` and synchronous pipelines](/schemas/mocking#instances-and-pipelines).

**Requires a custom `generators` provider:**
- Arbitrary `pattern()` regexes and extra string formats (`iban()`, `card()`, `isoDateTime()`, `isoDate()`, `isoTime()`, `ulid()`, `cuid()`, `cuid2()`, `nanoid()`, `jwt()`, `hexColor()`, or custom `email(pattern:)` / `url(hostname:, protocol:)`).
- `discriminatedUnionBy()`, custom `.refine()` / `.transform()`, field rules, and clock-relative `differsFromNow()`.

**Not supported:** Async schemas and `lazy()` recursive resolvers.

Unconstrained numbers sample around `-1000..1000` (within the JSON safe integer range) unless bounds narrow the range. Sparse domains retry up to `maxAttempts`.

## Custom generators

Supply a raw **input** generator keyed by the exact schema instance that needs one:

```dart
final sku = string().pattern(RegExp(r'^SKU-\d{3}$'));
final catalog = object({'codes': sku.list().length(3)});
final sample = catalog.mockSeeded(seed: 42, generators: {
  sku: (random) => 'SKU-${100 + random.nextInt(900)}',
});
print(catalog.validate(sample)); // true
```

- Keys match by schema identity (a fluent clone is a separate key).
- Providers share the seeded `Random` stream and return raw input (which Acanthis then parses and validates normally, including through pipelines).
- A provider unlocks synchronous checks, transforms, rules, and variant guards in its subtree without modifying the schema itself.

## Budgets and failures {#limits}

| Limit | Default | Bounds |
| --- | --- | --- |
| `maxAttempts` | 64 | Positive |
| `maxDepth` | 16 | 1–128 |
| `maxCollectionLength` | 256 | Positive |
| `maxNodes` | 4096 | Positive |

- Contradictory rules, unsupported schemas, or exhausted budgets throw `AcanthisMockException`; invalid limit values throw `ArgumentError`.
- Keep providers, getters, factories, and checks pure and deterministic so the same seed always returns the same value.
- See `example/08-seeded-mocking/main.dart` for a complete runnable example.
