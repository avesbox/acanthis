---
description: Match exact values, accept alternative shapes, and validate structured strings.
---

# Literals and unions

## Literals

`literal(value)` requires that value before running added checks and transformations.

```dart
final tag = literal('published');
print(tag.validate('published')); // true
print(tag.validate('draft')); // false

print(literal<int>(1).validate(1.0)); // false
print(literal<num>(1).validate(1.0)); // true
```

Matching uses the declared Dart type and `==`. Lists and maps do not gain deep equality. Use scalar literals for tags and JSON contracts. `literal(null)` accepts null.

## Unions {#union}

`union<T>()` accepts a value when one of its branches succeeds. Plain branches run in declaration order; the first valid branch supplies the output.

```dart
final identifier = union<Object?>([string(), integer()]);
print(identifier.parse('acct_1')); // acct_1
print(identifier.parse(42)); // 42
print(identifier.validate(false)); // false
```

`.or<T>(alternatives)` includes its receiver as the first branch.

```dart
final value = string().or<Object?>([number(), boolean()]);
print(value.parse(true)); // true
```

Failed union diagnostics retain branch issues (see [results and issues](/validation-results#structured-diagnostics)). Branch order matters when coercion or transformations overlap.

Even on a plain `union()`, Acanthis looks for a shared literal/enum key or disjoint Dart types across branches and builds a direct lookup table automatically, so large unions stay fast without extra syntax.

## Discriminated unions {#discriminated-union}

When every branch is an object tagged with the same key (like `'status'` or `'type'`), `discriminatedUnion()` jumps straight to the matching branch instead of testing each option in order:

```dart
final result = discriminatedUnion<Map<String, Object?>>('status', {
  'success': object({
    'status': literal('success'),
    'data': string(),
  }),
  'error': object({
    'status': literal('error'),
    'message': string().notEmpty(),
  }),
});

result.parse({'status': 'success', 'data': 'Loaded'});
```

Because Acanthis knows which branch you meant, errors stay focused:

- Missing or unknown tag → a single `invalidDiscriminator` issue at `['status']` listing the expected values.
- Valid tag, bad field → only that branch's field errors, never noise from the other branches.

### Nested or computed tags (`discriminatedUnionBy()`)

If the tag isn't a top-level property (for example, a version number tucked inside `meta`), pass a custom extractor:

```dart
final payload = discriminatedUnionBy<Map<String, Object?>>(
  (input) => input is Map && input['meta'] is Map
      ? (input['meta'] as Map)['version']
      : null,
  {
    1: object({'meta': object({'version': literal(1)}), 'name': string()}),
    2: object({'meta': object({'version': literal(2)}), 'fullName': string()}),
  },
  name: 'version',
);

payload.parse({'meta': {'version': 2}, 'fullName': 'Ada Lovelace'});
```

## `variant()`

A variant pairs a cheap guard with a full schema. Use it to select tagged shapes before running their child checks.

```dart
final shape = union<Map<String, Object?>>([
  variant(
    name: 'circle',
    guard: (value) => value is Map && value['type'] == 'circle',
    schema: object({'type': literal('circle'), 'radius': number().positive()}),
  ),
  variant(
    name: 'rectangle',
    guard: (value) => value is Map && value['type'] == 'rectangle',
    schema: object({
      'type': literal('rectangle'),
      'width': number().positive(),
      'height': number().positive(),
    }),
  ),
]);
print(shape.validate({'type': 'circle', 'radius': 10})); // true
```

Matching variants are tried in order. If a matching variant fails, later matching variants can still succeed. When variants and plain branches are mixed, matching variants run before the plain alternatives, regardless of where plain branches appear in the list.

Keep guards pure and cheap, and name variants for branch diagnostics. Guard callbacks are application code; strict export rejects guarded unions (see [export compatibility](/export-compatibility)). Prefer [`discriminatedUnion()`](#discriminated-union) when dispatching on a single property tag.

## Template literals

`template()` combines literal string pieces and supported scalar schemas. It validates a complete string and returns that string.

```dart
final size = template([number().positive(), string().contained(['px', 'em', 'rem'])]);
print(size.parse('12px')); // 12px
print(size.validate('15pt')); // false

final item = template(['item-', integer().positive()]);
print(item.parse('item-42')); // item-42
```

Segment shapes choose substring boundaries, then segment schemas validate typed values. Their transformations feed later checks without rewriting the returned template string. Failed checks do not retry alternative splits. Use literal separators to make boundaries unambiguous. Async segments require async parsing; complex object segments and guarded segment unions are unsupported.
