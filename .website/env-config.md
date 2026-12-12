---
description: Validate and coerce environment variables or app configuration at startup with typed Dart outputs.
---

# Validate app & environment config

Environment variables always arrive as `Map<String, String>`. Validate them once at startup so missing keys, bad URLs, or invalid ports fail fast with a clear report instead of crashing halfway through a request.

```dart
import 'package:acanthis/acanthis.dart';

enum AppEnv { development, staging, production }

final configSchema = object({
  'appEnv': enumeration(AppEnv.values).withDefault(AppEnv.development),
  'port': integer().coerce().between(1, 65535).withDefault(8080),
  'debug': stringBool().withDefault(false),
  'apiBaseUrl': uri().https(),
  'requestTimeout': duration().positive().withDefault(const Duration(seconds: 30)),
  'tlsCertPath': string().notEmpty(),
  'tlsKeyPath': string().notEmpty(),
})
    .namingConvention(AcanthisNamingConvention.snakeCase)
    .optionals(['tlsCertPath', 'tlsKeyPath'])
    .requiredTogether(['tlsCertPath', 'tlsKeyPath']);

Map<String, Object?> loadConfig(Map<String, String> env) {
  // Normalize UPPER_SNAKE_CASE env keys (e.g. API_BASE_URL -> api_base_url)
  final normalized = {
    for (final entry in env.entries) entry.key.toLowerCase(): entry.value,
  };
  final result = configSchema.tryParse(normalized);
  if (!result.isValid) {
    throw StateError(
      'Invalid configuration: ${result.issues.formatFields()}',
    );
  }
  return result.value;
}

void main() {
  final config = loadConfig({
    'APP_ENV': 'production',
    'PORT': '443',
    'DEBUG': 'off',
    'API_BASE_URL': 'https://api.acanthis.dev',
    'REQUEST_TIMEOUT': 'PT15S',
  });

  print(config['appEnv']);         // AppEnv.production
  print(config['port']);           // 443
  print(config['debug']);          // false
  print(config['apiBaseUrl']);     // https://api.acanthis.dev (Uri)
  print(config['requestTimeout']); // 0:00:15.000000 (Duration)
}
```

## Why this works cleanly

- **Zero manual parsing:** `integer().coerce()`, `stringBool()`, `enumeration()`, `uri()`, and `duration()` convert raw strings into typed Dart values in one pass.
- **Snake-case mapping:** `.namingConvention(AcanthisNamingConvention.snakeCase)` maps lowercased `API_BASE_URL` (`api_base_url`) onto `config['apiBaseUrl']` without changing your Dart key names.
- **Paired optional flags:** `.requiredTogether(['tlsCertPath', 'tlsKeyPath'])` ensures you never boot with a certificate path and no private key.
- **Safe defaults:** Missing `APP_ENV`, `PORT`, `DEBUG`, and `REQUEST_TIMEOUT` fall back to validated defaults; pass `Platform.environment` on Dart VM/AOT or `const String.fromEnvironment(...)` maps on Web/Wasm.
