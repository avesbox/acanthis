# Date schemas

`date()` creates an immutable `AcanthisDate` (`Schema<DateTime, DateTime>`).

## Input decoding

- Without `.coerce()`: accepts `DateTime` values and ISO-8601 `String` values
  parsed via `DateTime.tryParse`.
- With `.coerce()`: additionally accepts finite numeric millisecond timestamps
  within Dart's `DateTime` range (`±8,640,000,000,000,000` ms), truncating
  fractional `double` timestamps via `toInt()`.
- Invalid inputs fail with code `type` and `{'expected': 'DateTime'}` without
  a recovery value.

## Built-in checks

All built-in date checks are `final class` subclasses of `DateCheck`:

- `min(DateTime)` (`MinDateCheck`, code `min`, `{'value': iso8601}`)
- `max(DateTime)` (`MaxDateCheck`, code `max`, `{'value': iso8601}`)
- `differsFrom(DateTime, Duration)` (`DiffersFromCheck`, code `differsFrom`,
  `{'fromDate': iso8601, 'difference': microseconds}`)
- `differsFromNow(Duration)` (`DiffersFromNowCheck`, code `differsFromNow`,
  `{'difference': microseconds}`)

## Export and mocking

- Native `AcanthisDate` schemas have no audited JSON Schema / OpenAPI contract
  and throw `AcanthisSchemaExportException` on export.
- `mockSeeded` supports `min`, `max`, and `differsFrom` (default sampling range
  2000–2030 UTC) and rejects `differsFromNow` because it depends on wall-clock
  time.
