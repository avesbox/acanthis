---
description: Validate string lengths, patterns, character sets, and built-in string formats, and apply string transformations.
---

# Strings

## `string()` {#string}

`string()` accepts a Dart `String`. Empty strings are valid unless constrained.

```dart
final name = string().trim().min(2).max(80);
print(name.parse(' Ada ')); // Ada
print(name.validate('A')); // false
```

## Length & contents

```dart
// Length (UTF-16 code units — Dart String.length)
string().min(3);
string().max(80);
string().length(8);
string().notEmpty(); // Preferred over legacy alias required()

// Substrings, regex & choices
string().pattern(RegExp(r'^[a-z0-9-]+$'));
string().contains('dart');
string().startsWith('acct_');
string().endsWith('.dart');
string().exact('active');
string().contained(['draft', 'published']);
```

Use `enumerated()` to match Dart enum names (with an optional `nameTransformer:`):

```dart
enum Status { draft, published }

final status = string().enumerated(Status.values);
print(status.parse('draft')); // 'draft' (a String)
```

## Characters & case

```dart
// Character sets (pass strict: false to match a substring instead of the full string)
string().letters();
string().digits();
string().alphanumeric();
string().alphanumericWithSpaces();
string().specialCharacters();
string().allCharacters();

// Case checks (validate without modifying the string)
string().upperCase();
string().lowerCase();
string().mixedCase();
```

## String formats {#string-formats}

Built-in format checks validate syntax or checksums and return a `String`. All built-in regex patterns are compiled once and cached.

```dart
// Web & emails
string().email();      // 'ada@example.com' (or email())
string().url();        // 'https://acanthis.dev' (scheme + host required; or url())
string().uri();        // 'mailto:ada@example.com' (any valid Dart Uri; use uri() for a Uri object)

// Identifiers
string().uuid();       // '550e8400-e29b-41d4-a716-446655440000' (or uuid(), uuidv4(), uuidv7())
string().guid();       // Any 8-4-4-4-12 hex identifier (or guid())
string().ulid();       // '01ARZ3NDEKTSV4RRFFQ69G5FAV'
string().cuid();       // 'cjld2cjxh0000qzrmn831i7rn'
string().cuid2();      // 'tz4a98xxat96iws9zmbrgj3a'
string().nanoid();     // 'V1StGXR8_Z5jdHi6B-myT' (or nanoid())

// Dates & times (return String; use date() for DateTime)
string().dateTime();     // '2026-01-15T10:30:00Z' (Dart DateTime.tryParse)
string().time();         // '14:30' or '14:30:00'
string().isoDateTime();  // '2026-01-15T10:30:00Z' (strict ISO 8601; or isoDateTime())
string().isoDate();      // '2026-01-15' (calendar-valid ISO 8601; or isoDate())
string().isoTime();      // '14:30', '14:30:00', or '14:30:00.123' (or isoTime())

// Tokens & encoding
string().jwt();        // 3-segment Base64URL JWT structure
string().base64();     // 'SGVsbG8='

// Financial (format & checksum only)
string().card();       // 13–19 digits with Luhn checksum (non-digit characters ignored)
string().iban();       // 15–34 char electronic IBAN (ISO 7064 Mod 97-10)

// Colors & async password check
string().hexColor();       // '#3b82f6'
string().uncompromised();  // Async HIBP k-anonymity check
```

### Emails {#emails}

`email()` (alias for `string().email()`) validates addresses using [email_validator](https://pub.dev/packages/email_validator) by default. Pass `pattern:` when you need a specific rule, or reuse one of the built-in presets on `AcanthisRegexes`:

```dart
email().validate('ada@example.com');                          // => true
email(pattern: AcanthisRegexes.html5Email).validate('a@b.c'); // => true
email(pattern: AcanthisRegexes.rfc5322Email);
```

### UUIDs and GUIDs

`uuid()` accepts any RFC 9562/4122 UUID. Pass `version:` or use the `uuidv4()` / `uuidv7()` shorthands to pin a version. Use `guid()` when you want any 8-4-4-4-12 hex identifier without enforcing the RFC variant bits:

```dart
uuid();                           // Any RFC 9562/4122 UUID
uuid(version: UuidVersion.v4);    // Version 4 only (shorthand: uuidv4())
uuid(version: UuidVersion.v7);    // Version 7 only (shorthand: uuidv7())
guid();                           // Any 8-4-4-4-12 hex identifier
```

### URLs

`url()` validates an RFC 3986 URL with a scheme and non-empty host. Pass anchored `RegExp` patterns to `hostname:` or `protocol:` to restrict allowed destinations. Note that `protocol` matches Dart's `Uri.scheme` without the trailing `:` (`'https'`, not `'https:'`):

```dart
final hostSchema = url(hostname: RegExp(r'^(?:[a-z0-9-]+\.)?example\.com$'));
hostSchema.validate('https://example.com');      // => true
hostSchema.validate('https://sub.example.com');  // => true
hostSchema.validate('https://evil-example.com'); // => false
hostSchema.validate('https://example.org');      // => false

final protocolSchema = url(protocol: RegExp(r'^https?$'));
protocolSchema.validate('https://example.com');  // => true
protocolSchema.validate('http://example.com');   // => true
protocolSchema.validate('ftp://example.com');    // => false
```

### Credit card numbers

`card()` validates 13–19 digits against the Luhn checksum. Non-digit characters (such as spaces or hyphens) are ignored before checking:

```dart
final cardSchema = card();
cardSchema.validate('4242 4242 4242 4242'); // => true
cardSchema.validate('424242424242424242');  // => true
cardSchema.validate('4242-4242-4242-4242'); // => true
cardSchema.validate('4242 4242 4242 4243'); // => false (invalid checksum)
```

### IBANs

`iban()` checks electronic IBAN format (2-letter country code, 2 check digits, 11–30 alphanumeric characters) and validates the [ISO 7064 Mod 97-10](https://en.wikipedia.org/wiki/International_Bank_Account_Number#Validating_the_IBAN) checksum. Spaces are rejected; strip them first with `.transform(...)` if your UI allows grouped input:

```dart
final ibanSchema = iban();
ibanSchema.validate('DE89370400440532013000');       // => true
ibanSchema.validate('DE89 3704 0044 0532 0130 00');  // => false (spaces)
ibanSchema.validate('DE89370400440532013001');       // => false (bad checksum)
```

### ISO datetimes

`isoDateTime()` validates strict ISO 8601 timestamps (calendar-valid date, uppercase `T`, and UTC `Z` by default). Unlike `string().dateTime()` (which uses Dart's `DateTime.tryParse`), invalid calendar dates like `2024-02-30` fail instead of rolling over to March:

```dart
final timestamp = isoDateTime();
timestamp.validate('2026-01-15T10:30:00Z');       // => true
timestamp.validate('2026-01-15T10:30:00.123Z');   // => true
timestamp.validate('2026-01-15T10:30:00+02:00');  // => false (offset off)
timestamp.validate('2024-02-30T10:30:00Z');       // => false (invalid date)

// Enable offsets (±HH:MM, ±HHMM, ±HH), local timestamps, or exact precision
isoDateTime(offset: true).validate('2026-01-15T10:30:00+02:00'); // => true
isoDateTime(local: true).validate('2026-01-15T10:30:00');        // => true
isoDateTime(precision: 3).validate('2026-01-15T10:30:00.123Z');  // => true
isoDateTime(precision: 0).validate('2026-01-15T10:30:00Z');      // => true
isoDateTime(precision: -1).validate('2026-01-15T10:30Z');        // => true
```

### ISO dates

`isoDate()` validates strict calendar-accurate `YYYY-MM-DD` strings, including leap years:

```dart
final day = isoDate();
day.validate('2026-01-15'); // => true
day.validate('2024-02-29'); // => true (leap year)
day.validate('2023-02-29'); // => false
day.validate('2026-04-31'); // => false
```

### ISO times

`isoTime()` validates strict 24-hour `HH:MM`, `HH:MM:SS`, or `HH:MM:SS.fff...` strings. Pass `precision:` (`-1` for minutes only, `0` for whole seconds, or `n` for exact fractional digits):

```dart
final clock = isoTime();
clock.validate('09:30');          // => true
clock.validate('09:30:45');       // => true
clock.validate('09:30:45.123');   // => true
clock.validate('9:30');           // => false (two-digit hour required)
clock.validate('09:30:45Z');      // => false (timezone not allowed)

isoTime(precision: -1).validate('09:30');       // => true
isoTime(precision: 0).validate('09:30:45');     // => true
isoTime(precision: 3).validate('09:30:45.123'); // => true
```

### Compromised passwords (async)

```dart
final password = string().min(12).uncompromised();
final ok = await password.validateAsync('correct-horse-battery-staple');
```

`uncompromised({PasswordRangeLookup? lookup})` runs asynchronously (use `parseAsync` / `tryParseAsync` / `validateAsync`). On Dart VM/AOT it defaults to the Have I Been Pwned k-anonymity range API over `dart:io` (sending only the first 5 SHA-1 characters). On **Dart Web / Wasm** — or for offline/cached checks — supply a custom `lookup` callback.

## Transformations

```dart
string().trim();         // Removes leading/trailing whitespace
string().toLowerCase();  // Lowercases text
string().toUpperCase();  // Uppercases text
string().encode();       // UTF-8 -> Base64
string().decode();       // Base64 -> UTF-8 (malformed input yields a transform issue)
```

Operations execute in declaration order: put `.trim()` before `.min(2)` if length should be checked after trimming. For typed `Enum` or `Uri` outputs, see [Dart types](/schemas/dart-types); for cross-type conversion or nominal types, see [transforms, pipes & `mapOutput`](/schemas/transformations) and [branding](/branding). For strict JSON Schema / OpenAPI export rules (such as `min`/`max` UTF-16 semantics), see [export compatibility](/export-compatibility).
