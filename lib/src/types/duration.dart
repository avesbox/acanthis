import '../common/issue.dart';
import '../common/issue_sink.dart';
import '../common/operations.dart';
import '../common/results.dart';
import '../common/schema_operations.dart';
import '../common/value_schema.dart';
import '../registries/metadata_registry.dart';

/// Base class for built-in [Duration] checks.
abstract base class DurationCheck implements Check<Duration> {
  const DurationCheck(this.code, {this.parameters = const {}});
  final String code;
  final Map<String, Object?> parameters;

  bool test(Duration value);

  @override
  void evaluate(Duration value, CheckContext context) {
    if (!test(value)) {
      context.addIssue(code, parameters: parameters);
    }
  }
}

final class MinDurationCheck extends DurationCheck {
  MinDurationCheck(this.min)
    : super('gte', parameters: singleIssueParameter('value', min));
  final Duration min;
  @override
  bool test(Duration value) => value >= min;
}

final class MaxDurationCheck extends DurationCheck {
  MaxDurationCheck(this.max)
    : super('lte', parameters: singleIssueParameter('value', max));
  final Duration max;
  @override
  bool test(Duration value) => value <= max;
}

final class BetweenDurationCheck extends DurationCheck {
  BetweenDurationCheck(this.min, this.max)
    : super('between', parameters: {'min': min, 'max': max});
  final Duration min;
  final Duration max;
  @override
  bool test(Duration value) => value >= min && value <= max;
}

final class PositiveDurationCheck extends DurationCheck {
  const PositiveDurationCheck() : super('positive');
  @override
  bool test(Duration value) => value > Duration.zero;
}

final class NegativeDurationCheck extends DurationCheck {
  const NegativeDurationCheck() : super('negative');
  @override
  bool test(Duration value) => value < Duration.zero;
}

final class NonNegativeDurationCheck extends DurationCheck {
  const NonNegativeDurationCheck() : super('nonnegative');
  @override
  bool test(Duration value) => value >= Duration.zero;
}

final class NonPositiveDurationCheck extends DurationCheck {
  const NonPositiveDurationCheck() : super('nonpositive');
  @override
  bool test(Duration value) => value <= Duration.zero;
}

final _isoDurationPattern = RegExp(
  r'^([+-])?P(?:(\d+)W|(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+(?:\.\d+)?)S)?)?)$',
);

Duration? _parseIsoDuration(String input) {
  final match = _isoDurationPattern.firstMatch(input);
  if (match == null) return null;
  final negative = match[1] == '-';
  final weeks = match[2];
  final days = match[3];
  final hours = match[4];
  final minutes = match[5];
  final seconds = match[6];
  if (weeks == null &&
      days == null &&
      hours == null &&
      minutes == null &&
      seconds == null) {
    return null;
  }
  var micros = 0;
  if (weeks != null) {
    final w = int.tryParse(weeks);
    if (w == null) return null;
    micros += w * 7 * Duration.microsecondsPerDay;
  }
  if (days != null) {
    final d = int.tryParse(days);
    if (d == null) return null;
    micros += d * Duration.microsecondsPerDay;
  }
  if (hours != null) {
    final h = int.tryParse(hours);
    if (h == null) return null;
    micros += h * Duration.microsecondsPerHour;
  }
  if (minutes != null) {
    final m = int.tryParse(minutes);
    if (m == null) return null;
    micros += m * Duration.microsecondsPerMinute;
  }
  if (seconds != null) {
    final parts = seconds.split('.');
    final whole = int.tryParse(parts[0]);
    if (whole == null) return null;
    micros += whole * Duration.microsecondsPerSecond;
    if (parts.length == 2) {
      final frac = parts[1].padRight(6, '0').substring(0, 6);
      final fracMicros = int.tryParse(frac);
      if (fracMicros == null) return null;
      micros += fracMicros;
    }
  }
  return Duration(microseconds: negative ? -micros : micros);
}

/// First-class [Duration] schema accepting [Duration] or ISO-8601 duration
/// strings (e.g. `PT1H30M`, `P2D`, `PT0.5S`).
///
/// Call [coerce] to also accept numeric millisecond values.
final class AcanthisDuration
    extends ValueSchemaBase<Duration, AcanthisDuration> {
  AcanthisDuration({this.coercionEnabled = false});

  AcanthisDuration._(
    this.coercionEnabled,
    SchemaOperations<Duration> operations,
    Duration? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final bool coercionEnabled;

  AcanthisDuration coerce() => copySchemaMetadata(
    this,
    AcanthisDuration._(true, operations, configuredDefault, ownDefault),
  );

  AcanthisDuration min(Duration value) => withCheck(MinDurationCheck(value));
  AcanthisDuration max(Duration value) => withCheck(MaxDurationCheck(value));
  AcanthisDuration between(Duration min, Duration max) =>
      withCheck(BetweenDurationCheck(min, max));
  AcanthisDuration positive() => withCheck(const PositiveDurationCheck());
  AcanthisDuration negative() => withCheck(const NegativeDurationCheck());
  AcanthisDuration nonNegative() => withCheck(const NonNegativeDurationCheck());
  AcanthisDuration nonPositive() => withCheck(const NonPositiveDurationCheck());

  @override
  AcanthisDuration rebuild(
    SchemaOperations<Duration> operations,
    Duration? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisDuration._(coercionEnabled, operations, defaultValue, hasDefault),
  );

  @override
  AcanthisOutcome<Duration> parseValue(Object? input, bool collect) {
    if (input is Duration) return AcanthisValid(input);
    if (input is String) {
      final parsed = _parseIsoDuration(input);
      if (parsed != null) return AcanthisValid(parsed);
      return AcanthisInvalid<Duration>.withoutValue(
        IssueSink.single('duration').takeIssues(),
      );
    }
    if (coercionEnabled && input is num && input.isFinite) {
      return AcanthisValid(Duration(milliseconds: input.toInt()));
    }
    return AcanthisInvalid<Duration>.withoutValue(
      IssueSink.single(
        'type',
        parameters: const {'expected': 'Duration'},
      ).takeIssues(),
    );
  }
}

/// Construct a [Duration] schema.
AcanthisDuration duration() => AcanthisDuration();
