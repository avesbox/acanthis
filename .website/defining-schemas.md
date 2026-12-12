---
description: Choose a native schema, compose it with other schemas, and add checks or transformations.
---

# Schema reference {#defining-schemas}

Every schema starts from a top-level factory imported from `package:acanthis/acanthis.dart` (also available through `Acanthis.*`). Chain checks and transforms fluently, then compose smaller schemas into larger shapes.

```dart
// Primitives
string();                           // String (also email(), url(), uuid(), isoDateTime()...)
number(); integer(); doubleType();  // num, int, double
boolean(); stringBool();            // bool
date();                             // DateTime

// Dart types
enumeration(Role.values);           // Role
uri(); duration(); bigInt(); bytes();

// Structures & collections
object({'name': string()});         // Map<String, Object?>
record(string(), integer());        // Map<String, int>
list(string()); set(string());      // List<String>, Set<String>
tuple([string(), integer()]);       // List<Object?>
tuple2(string(), integer());        // (String, int), up to tuple5()

// Combinators & nominal types
string().nullable();                // String?
literal('active');                  // 'active'
union<Object?>([string(), integer()]);
discriminatedUnion('type', {...});
template(['id_', integer()]);       // String
lazy((parent) => parent.list());    // Recursive objects
string().email().brand(Email._, name: 'Email');
instance<User>(); classSchema<Map<String, Object?>, User>();
```

## Browse schemas

<div class="doc-cards">
  <a href="/schemas/strings.html">
    <strong>Strings</strong>
    <span>Length, regex, case, email, URL, UUID, ISO dates/times, IBAN, card, and HIBP checks.</span>
  </a>
  <a href="/schemas/numbers.html">
    <strong>Numbers, booleans &amp; dates</strong>
    <span>Numeric bounds, coercion, flexible <code>stringBool()</code>, and <code>DateTime</code> validation.</span>
  </a>
  <a href="/schemas/dart-types.html">
    <strong>Dart types</strong>
    <span>Typed <code>Enum</code>, <code>Uri</code>, <code>Duration</code>, <code>BigInt</code>, and <code>Uint8List</code> schemas.</span>
  </a>
  <a href="/schemas/objects.html">
    <strong>Objects</strong>
    <span>Optional fields, unknown keys, field aliases, sibling constraints, shape helpers, and recursion.</span>
  </a>
  <a href="/schemas/records.html">
    <strong>Records</strong>
    <span>Dynamic key/value maps with typed keys and values.</span>
  </a>
  <a href="/schemas/collections.html">
    <strong>Lists, sets &amp; tuples</strong>
    <span>Repeated items, strict or deduplicated sets, variadic tuples, and typed Dart Records.</span>
  </a>
  <a href="/schemas/nullable.html">
    <strong>Nullable values</strong>
    <span>Explicit nullability, modifier order, and presence rules.</span>
  </a>
  <a href="/schemas/unions.html">
    <strong>Literals &amp; unions</strong>
    <span>Exact values, auto-indexed unions, discriminated unions, guarded variants, and templates.</span>
  </a>
  <a href="/schemas/instances.html">
    <strong>Instances &amp; classes</strong>
    <span>Validate existing Dart objects or build typed class instances from maps.</span>
  </a>
  <a href="/branding.html">
    <strong>Branding</strong>
    <span>Wrap validated values in zero-cost Dart extension types.</span>
  </a>
</div>

Objects don't infer Dart classes automatically. When you want typed domain models out of an object schema, reach for `.brand()`, `.mapOutput()`, `classSchema()`, or the optional [Analyzer plugin](/analyzer-plugin) DTO assist.

## Which one should I pick?

- **`string().uri()` vs `uri()`:** `string().uri()` checks syntax and returns a `String`; `uri()` parses into a Dart `Uri` with `.https()`, `.host()`, and `.absolute()` checks.
- **`string().dateTime()` vs `isoDateTime()` vs `date()`:** `string().dateTime()` delegates to Dart's `DateTime.tryParse` (returns `String`); `isoDateTime()` enforces strict calendar-valid ISO 8601 (returns `String`); `date()` returns a `DateTime`.
- **`string().enumerated()` vs `enumeration()`:** `string().enumerated()` returns a `String`; `enumeration()` returns the typed Dart `Enum` value `T`.
- **`boolean().coerce()` vs `stringBool()`:** `boolean().coerce()` accepts `0`/`1` and `'true'`/`'false'`; `stringBool()` also handles `'yes'`/`'no'`/`'on'`/`'off'` and custom word sets.
- **`object()` vs `classSchema()` vs `.brand()` vs Analyzer DTOs:** Start with `object()` for maps; add `.brand()` for zero-cost nominal primitives (`Email`, `UserId`), `classSchema()` / `.mapOutput()` to construct your own Dart classes, or the [Analyzer plugin](/analyzer-plugin) to generate synced `extension type` DTOs with no `build_runner`.

## Composition

Schemas are immutable. Adding a check or modifier always returns a new schema and leaves the original untouched:

```dart
final name = string().min(2);
final shortName = name.max(12);       // name is still unchanged
final names = name.list();            // List<String>
final uniqueNames = name.set();       // Set<String>
final nullableName = name.nullable(); // String?
final nameOrId = name.or<Object?>([integer()]);
final nameAndAge = name.and([integer()]);
```

Modifier order matters: `.nullable().list()` allows null elements (`List<String?>`), while `.list().nullable()` allows the list itself to be null (`List<String>?`).

## Go further

- [Results, issues & severities](/validation-results): `parse`, `tryParse`, `validate`, warnings, and wire-ready errors.
- [Presence and defaults](/presence-and-defaults): optional fields, nullability, defaults, and PATCH semantics.
- [Custom validation](/schemas/refinements): `refine`, non-blocking `.warn()`, async checks, and validation groups.
- [Transforms, coercion & pipes](/schemas/transformations): `.transform()`, `.pipe()`, `.mapOutput()`, and `.coerce()`.
- [Cross-field rules & groups](/contextual-rules): `checkFields`, `AcanthisRule`, request context, and scoped groups.
- [Live validation](/live-validation): incremental sync and async form sessions with debouncing.
- [Registries](/schema-registry), [JSON Schema](/json-schema), [OpenAPI](/open-api-schema), [Mocking](/schemas/mocking), and [Metadata](/metadata).

## Custom schemas

Extend `Schema<Input, Output>` when you need a custom schema type. Implement `parse(Object?)` and `tryParse(Object?)`; `Schema` provides default `isAsync`, `parseAsync`, `tryParseAsync`, `validate`, `tryValidate`, `validateAsync`, and `tryValidateAsync` implementations. Mix in checks, defaults, lists, or nullability only where needed (`AcanthisType` is a factory alias, not a base class).
