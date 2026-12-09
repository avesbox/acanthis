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
string().email();      // 'ada@example.com'
string().url();        // 'https://acanthis.dev' (scheme + host required)
string().uri();        // 'mailto:ada@example.com' (any valid Dart Uri)

// Identifiers
string().uuid();       // '550e8400-e29b-41d4-a716-446655440000'
string().ulid();       // '01ARZ3NDEKTSV4RRFFQ69G5FAV'
string().cuid();       // 'cjld2cjxh0000qzrmn831i7rn'
string().cuid2();      // 'tz4a98xxat96iws9zmbrgj3a'
string().nanoid();     // 'V1StGXR8_Z5jdHi6B-myT'

// Dates & times (return String; use date() for DateTime)
string().dateTime();     // '2026-01-15T10:30:00Z' (Dart DateTime.tryParse)
string().time();         // '14:30' or '14:30:00'
string().isoDateTime();  // '2026-01-15T10:30:00Z' (strict ISO 8601)
string().isoDate();      // '2026-01-15' (calendar-valid ISO 8601)
string().isoTime();      // '14:30', '14:30:00', or '14:30:00.123'

// Tokens & encoding
string().jwt();        // 3-segment Base64URL JWT structure
string().base64();     // 'SGVsbG8='

// Financial (format & checksum only)
string().card();       // 13–19 digits with Luhn checksum
string().iban();       // 15–34 char electronic IBAN (ISO 7064 Mod 97-10)

// Colors
string().hexColor();   // '#3b82f6'
```

### Emails {#emails}

To validate email addresses:

```dart
email() // Alias for string().email()
```

By default, the email check uses the [Email Validator](https://pub.dev/packages/email_validator) package which is widely used in Dart/Flutter.
To customize the email validation, you can provide a `pattern` parameter to the `email()` method.

Acanthis exports several useful regexes you could use.

```dart
email(pattern: AcanthisRegexes.html5Email) // HTML5 email regex
email(pattern: AcanthisRegexes.rfc5322Email) // RFC 5322 email regex
```

### UUIDs

To validate UUIDs, use:

```dart
uuid() // Alias for string().uuid()
```

To specify a particular UUID version, pass the `version` parameter:

```dart
uuid(version: UuidVersion.v4) // Validate only version 4 UUIDs

// for convenience, Acanthis also provides version-specific methods:
uuidv4() // Alias for string().uuid(version: UuidVersion.v4)
uuidv7() // Alias for string().uuid(version: UuidVersion.v7)
```

The RFC 9562/4122 UUID spec requires the first two bits of byte 8 to be 10. Other UUID-like identifiers do not enforce this constraint. To validate any UUID-like identifier:

```dart
guid() // Alias for string().guid()
```

### URLs

To validate any RFC 3986 URL with a scheme and host, use:

```dart
url() // Alias for string().url()
```

To validate a URL with a specific hostname or protocol, pass a `RegExp` to the `hostname` or `protocol` parameters:

```dart
final schema = url(hostname: RegExp(r'example\.com$')); // Only example.com and subdomains
schema.parse('https://example.com'); // ✅
schema.parse('https://sub.example.com'); // ✅
schema.parse('https://example.org'); // ❌ hostname mismatch

final protocolSchema = url(protocol: RegExp(r'https?')); // Only http or https
protocolSchema.parse('https://example.com'); // ✅
protocolSchema.parse('http://example.com'); // ✅
protocolSchema.parse('ftp://example.com'); // ❌ protocol mismatch
```


### Credit card numbers

Validate a card number with 13–19 digits and a Luhn checksum:

```dart
final card = card(); // alias for string().card()
card.parse('4242 4242 4242 4242'); // ✅
card.parse('424242424242424242'); // ✅
card.parse('4242-4242-4242-4242'); // ✅
card.parse('4242  4242 4242 4242'); // ❌ no repeated separators
```

### IBANs

Validate an IBAN (International Bank Account Number): 2-letter country code, 2 check digits, and 11–30 alphanumeric characters (15–34 total). The checksum is validated using [ISO 7064 Mod 97-10](https://en.wikipedia.org/wiki/International_Bank_Account_Number#Validating_the_IBAN). The country registry is not consulted, so any valid checksum passes regardless of country code.

Electronic format only is accepted (no spaces or separators). Use `.transform(...)` to remove whitespace before validation.

```dart
final iban = iban(); // alias for string().iban()
iban.parse('DE44500000000000000000'); // ✅
iban.parse('DE44 5000 0000 0000 0000 00'); // ❌ spaces not allowed
iban.parse('DE44500000000000000001'); // ❌ invalid checksum
```

### ISO datetimes

Validate strict ISO 8601 datetime strings (calendar-valid dates, uppercase `T` separator, and `Z` UTC suffix by default). Unlike `string().dateTime()` (which delegates to Dart's `DateTime.tryParse`), invalid calendar dates such as `2024-02-30` are rejected instead of overflowing.

```dart
final timestamp = isoDateTime(); // alias for string().isoDateTime()
timestamp.parse('2026-01-15T10:30:00Z'); // ✅
timestamp.parse('2026-01-15T10:30:00.123Z'); // ✅
timestamp.parse('2026-01-15T10:30:00+02:00'); // ❌ offset not enabled
timestamp.parse('2024-02-30T10:30:00Z'); // ❌ invalid calendar date
```

Use `offset`, `local`, and `precision` to customize accepted timestamps:

```dart
// Allow numeric timezone offsets (±HH:MM, ±HHMM, ±HH) in addition to Z
isoDateTime(offset: true).parse('2026-01-15T10:30:00+02:00'); // ✅

// Allow local datetimes without a timezone suffix
isoDateTime(local: true).parse('2026-01-15T10:30:00'); // ✅

// Enforce fractional second precision (-1 = minutes only, 0 = whole seconds, n = exact digits)
isoDateTime(precision: 3).parse('2026-01-15T10:30:00.123Z'); // ✅
isoDateTime(precision: 0).parse('2026-01-15T10:30:00Z'); // ✅
isoDateTime(precision: -1).parse('2026-01-15T10:30Z'); // ✅
```

### ISO dates

Validate strict calendar-accurate ISO 8601 date strings (`YYYY-MM-DD`), including leap-year rules:

```dart
final day = isoDate(); // alias for string().isoDate()
day.parse('2026-01-15'); // ✅
day.parse('2024-02-29'); // ✅ leap year
day.parse('2023-02-29'); // ❌ not a leap year
day.parse('2026-04-31'); // ❌ invalid day
```

### ISO times

Validate strict 24-hour ISO 8601 time strings (`HH:MM`, `HH:MM:SS`, or `HH:MM:SS.fff...`):

```dart
final clock = isoTime(); // alias for string().isoTime()
clock.parse('09:30'); // ✅
clock.parse('09:30:45'); // ✅
clock.parse('09:30:45.123'); // ✅
clock.parse('9:30'); // ❌ two-digit hour required
clock.parse('09:30:45Z'); // ❌ timezone not allowed

// Enforce precision (-1 = HH:MM, 0 = HH:MM:SS, n = exact fractional digits)
isoTime(precision: -1).parse('09:30'); // ✅
isoTime(precision: 0).parse('09:30:45'); // ✅
isoTime(precision: 3).parse('09:30:45.123'); // ✅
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

Operations execute in declaration order: put `.trim()` before `.min(2)` if length should be checked after trimming. For cross-type conversion or nominal types, see [transforms, pipes & `mapOutput`](/schemas/transformations) and [branding](/branding).
