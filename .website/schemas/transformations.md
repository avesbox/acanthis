---
description: Transform values in order, compose typed pipelines, and control coercion and defaults.
---

# Transformations

## Same-type transforms

`.transform()` replaces the current value while keeping the schema's output type.

```dart
final name = string().transform((value) => value.trim()).min(2);
print(name.parse(' Ada ')); // Ada
print(name.validate(' A ')); // false
```

Checks and transforms run in declaration order. `string().min(2).trim()` checks the original length before trimming. Use `.transformAsync(CallbackAsyncTransform<T, T>(...))` and async parsing for asynchronous transformations.

## Pipes

`.pipe(target, transform: converter)` can change the output type. It validates the source, converts its parsed value once, then validates the target.

```dart
final age = string().trim().pipe(integer().gte(18), transform: int.parse);
final int value = age.parse(' 21 ');
print(value); // 21
print(age.validate('17')); // false: the target rejects it.
print(age.tryParse('hello').issues.first.code); // transform
```

A failed source skips the converter and target, even if it has typed recovery. A failed target keeps only correctly typed target recovery. Converters are synchronous; either schema stage can be async, in which case use async parsing.

### Pipeline defaults

```dart
final age = string().pipe(integer().gte(18), transform: int.parse).withDefault(21);
print(age.parse(null)); // 21
```

A pipeline default is an **output** value. It bypasses the source and converter on missing/null input, but still passes through the target and the pipeline's own operations.

## Output mapping (`mapOutput`) {#map-output}

When you only need to convert a validated value into a Dart domain type (such as a generated extension-type DTO or record) without adding a separate target schema, use `.mapOutput<T>()`:

```dart
final userSchema = object({
  'name': string().trim().min(2),
  'age': integer().gte(18),
}).mapOutput((data) => (name: data['name'] as String, age: data['age'] as int));

final user = userSchema.parse({'name': ' Ada ', 'age': 28});
print(user.name); // Ada
```

`mapOutput` skips the mapper on invalid input, preserves `FormatException` as a `transform` issue, and propagates other callback errors.

## Branding (`brand`) {#branding}

Use `.brand<B>(wrap, name: ...)` to wrap a validated representation in a nominal Dart extension type or wrapper class while keeping diagnostics, seeded mocking, and audited JSON/OpenAPI export intact. See the [Branding guide](/branding) for full examples, export options (`includeBrandExtension`), and composition details.

## Default values

For ordinary native schemas, `.withDefault(value)` replaces missing/null input before normal validation.

```dart
final name = string().min(2).withDefault('Guest');
print(name.parse(null)); // Guest
print(name.validate('A')); // false
print(string().min(2).withDefault('x').validate(null)); // false
```

Defaults must pass their checks. Supplied invalid input is not replaced. [Presence and defaults](/presence-and-defaults) explains omitted object fields and PATCH behavior.

## Type coercion

Enable `.coerce()` to accept the schema's supported conversions before checks and transformations.

```dart
final count = integer().coerce().positive();
print(count.parse('3')); // 3
print(count.validate('3.5')); // false
```

### Accepted conversions

| Schema | Additional accepted input |
| --- | --- |
| `string().coerce()` | Numbers, booleans, and `DateTime`, using `toString()` |
| `number().coerce()` | Trimmed strings accepted by `num.tryParse` |
| `integer().coerce()` | Finite whole numbers and numeric strings representing whole numbers |
| `doubleType().coerce()` | Finite numbers and strings parsing to finite doubles |
| `boolean().coerce()` | Numeric 0/1; trimmed, case-insensitive strings true/false/0/1 (use [`stringBool()`](/schemas/numbers#string-bool) for yes/no/on/off) |
| `date().coerce()` | Numeric milliseconds since the epoch; date strings already work with `date()` |
| `enumeration().coerce()` | Integer enum indices (equivalent to `byIndex: true`) |
| `duration().coerce()` | Finite numeric milliseconds; ISO-8601 duration strings already work with `duration()` |
| `bigInt().coerce()` | Dart `int` values and trimmed integer strings |
| `bytes().coerce()` | `List<int>` (each element `0..255`) and Base64 strings |
| `set().coerce()` | Silently deduplicates duplicate items instead of emitting `uniqueItems` |

Coercion does not stringify arbitrary maps or lists. Null follows the nullable/default policy. Already correctly typed numeric values bypass conversion; add `.finite()` when required. Date parsing follows Dart's parser and timezone behavior.

### Execution order

Missing/null defaults resolve first, then coercion, then declared checks and transforms. A pipe introduces a new source/converter/target boundary. Collecting parsing stops at a transform after a failure; [collection policies](/contextual-rules#collection-policies) can stop earlier.

### `coerce()` and unions {#coerce-and-unions}

```dart
final value = union<Object?>([number().coerce(), string()]);
print(value.parse('42')); // 42, a number.
print(value.parse('hello')); // hello, a string.
```

The first successful plain branch supplies the result. Put the branch whose conversion you prefer first.

## Callback exceptions

| Callback | Behavior when it throws |
| --- | --- |
| Pipeline converter, `mapOutput()`, or `.brand()` wrapper | `FormatException` becomes a `transform` issue; other exceptions propagate |
| Refinement, transform, rule, getter, or factory | Exceptions propagate |

`tryParse()` handles validation failures; it does not catch every application error. Handle service failures explicitly when they need a different UI response from invalid input. Native pipelines and arbitrary transformations are rejected by [strict export](/export-compatibility).

Built-in decoding transforms can report malformed encoded input as a `transform` issue. This does not make arbitrary exceptions from application transforms into validation failures.
