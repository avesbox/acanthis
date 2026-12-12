---
description: Parse directly into Dart enums, Uri, Duration, BigInt, and Uint8List.
---

# Dart types

JSON only gives you strings, numbers, and booleans, but Dart apps work with `Enum`, `Uri`, `Duration`, `BigInt`, and `Uint8List`. These schemas validate incoming data and hand you the real Dart type directly.

## Enums {#enums}

Use `enumeration()` when you want a Dart `Enum` value back instead of a `String`. It accepts either the enum's wire name or an existing enum instance.

```dart
enum Role { admin, editor, viewer }

final role = enumeration(Role.values);

role.parse('admin');      // => Role.admin
role.parse(Role.editor);  // => Role.editor
role.validate('owner');   // => false
```

If your API sends `UPPERCASE` names or integer indices, pass `nameTransformer` or enable `.coerce()` (or `byIndex: true`):

```dart
final upper = enumeration(
  Role.values,
  nameTransformer: (r) => r.name.toUpperCase(),
);
upper.parse('VIEWER'); // => Role.viewer

final byIndex = enumeration(Role.values).coerce();
byIndex.parse(0); // => Role.admin
```

Need a narrower set of values? Derive one with `.exclude()` or `.extract()`:

```dart
final nonAdmin = role.exclude([Role.admin]);
nonAdmin.validate('admin'); // => false
nonAdmin.parse('editor');   // => Role.editor

final onlyAdmin = role.extract([Role.admin]);
onlyAdmin.parse('admin');   // => Role.admin
```

::: tip
`exclude()` and `extract()` return a fresh enum schema without earlier checks or transforms. Add any extra `.refine()` calls after narrowing.
:::

## URIs {#uri}

`uri()` parses a string (or an existing `Uri`) into a Dart `Uri`. If you only want to validate the string and keep it as a `String`, use `string().uri()` or `url()` instead.

```dart
final webhook = uri().https().host('hooks.example.com');

final Uri parsed = webhook.parse('https://hooks.example.com/events');
parsed.path; // => '/events'

webhook.validate('http://hooks.example.com/events'); // => false (not https)
webhook.validate('https://other.example.com');       // => false (wrong host)
```

Available checks:

```dart
uri().scheme('https');            // Exact scheme (case-insensitive)
uri().schemes(['http', 'https']); // Any of the listed schemes
uri().https();                    // Same as scheme('https')
uri().http();                     // Same as schemes(['http', 'https'])
uri().host('acanthis.dev');       // Exact host
uri().hasHost();                  // Any non-empty host
uri().absolute();                 // Must include a scheme
uri().relative();                 // Must not include a scheme
```

## Durations {#duration}

`duration()` accepts a `Duration` or an ISO 8601 duration string (`PT1H30M`, `P2D`, `P1W`, `-PT5.5S`) and returns a `Duration`.

```dart
final timeout = duration().positive().max(const Duration(hours: 2));

timeout.parse('PT1H30M');                  // => 1:30:00.000000
timeout.parse(const Duration(seconds: 5)); // => 0:00:05.000000
timeout.validate('PT3H');                  // => false
```

Enable `.coerce()` to also accept numeric milliseconds:

```dart
duration().coerce().parse(5000); // => 0:00:05.000000
```

Available checks: `.min()`, `.max()`, `.between()`, `.positive()`, `.negative()`, `.nonNegative()`, and `.nonPositive()`.

## BigInt {#bigint}

Use `bigInt()` for integers that don't fit in a 64-bit `int` (like blockchain amounts or 128-bit IDs). Turn on `.coerce()` to also accept regular `int` values and numeric strings.

```dart
final wei = bigInt().coerce().nonNegative();

wei.parse(100);                         // => BigInt.from(100)
wei.parse('1000000000000000000000000'); // => BigInt.parse(...)
wei.validate(-1);                       // => false
```

Available checks: `.gte()` (`.min()`), `.lte()` (`.max()`), `.gt()`, `.lt()`, `.between()`, `.positive()`, `.negative()`, `.nonNegative()`, `.nonPositive()`, `.multipleOf()`, and `.exact()`.

## Bytes {#bytes}

`bytes()` validates a `Uint8List`. Enable `.coerce()` when binary data arrives as a `List<int>` (checked to be `0..255`) or a Base64 string.

```dart
import 'dart:convert';
import 'dart:typed_data';
import 'package:acanthis/acanthis.dart';

final token = bytes().coerce().min(16).max(64);

final Uint8List fromList = token.parse(List.filled(16, 1));
final Uint8List fromBase64 = token.parse(base64Encode(List.filled(16, 1)));
```

Available checks: `.min()`, `.max()`, `.length()`, and `.notEmpty()`.
