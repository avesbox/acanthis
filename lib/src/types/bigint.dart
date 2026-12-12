import '../common/issue.dart';
import '../common/issue_sink.dart';
import '../common/operations.dart';
import '../common/results.dart';
import '../common/schema_operations.dart';
import '../common/value_schema.dart';
import '../registries/metadata_registry.dart';

/// Base class for built-in [BigInt] checks.
abstract base class BigIntCheck implements Check<BigInt> {
  const BigIntCheck(this.code, {this.parameters = const {}});
  final String code;
  final Map<String, Object?> parameters;

  bool test(BigInt value);

  @override
  void evaluate(BigInt value, CheckContext context) {
    if (!test(value)) {
      context.addIssue(code, parameters: parameters);
    }
  }
}

final class GteBigIntCheck extends BigIntCheck {
  GteBigIntCheck(this.value)
    : super('gte', parameters: singleIssueParameter('value', value.toString()));
  final BigInt value;
  @override
  bool test(BigInt input) => input >= value;
}

final class LteBigIntCheck extends BigIntCheck {
  LteBigIntCheck(this.value)
    : super('lte', parameters: singleIssueParameter('value', value.toString()));
  final BigInt value;
  @override
  bool test(BigInt input) => input <= value;
}

final class GtBigIntCheck extends BigIntCheck {
  GtBigIntCheck(this.value)
    : super('gt', parameters: singleIssueParameter('value', value.toString()));
  final BigInt value;
  @override
  bool test(BigInt input) => input > value;
}

final class LtBigIntCheck extends BigIntCheck {
  LtBigIntCheck(this.value)
    : super('lt', parameters: singleIssueParameter('value', value.toString()));
  final BigInt value;
  @override
  bool test(BigInt input) => input < value;
}

final class BetweenBigIntCheck extends BigIntCheck {
  BetweenBigIntCheck(this.min, this.max)
    : super(
        'between',
        parameters: {'min': min.toString(), 'max': max.toString()},
      );
  final BigInt min;
  final BigInt max;
  @override
  bool test(BigInt input) => input >= min && input <= max;
}

final class PositiveBigIntCheck extends BigIntCheck {
  const PositiveBigIntCheck() : super('positive');
  @override
  bool test(BigInt input) => input > BigInt.zero;
}

final class NegativeBigIntCheck extends BigIntCheck {
  const NegativeBigIntCheck() : super('negative');
  @override
  bool test(BigInt input) => input < BigInt.zero;
}

final class NonNegativeBigIntCheck extends BigIntCheck {
  const NonNegativeBigIntCheck() : super('nonnegative');
  @override
  bool test(BigInt input) => input >= BigInt.zero;
}

final class NonPositiveBigIntCheck extends BigIntCheck {
  const NonPositiveBigIntCheck() : super('nonpositive');
  @override
  bool test(BigInt input) => input <= BigInt.zero;
}

final class MultipleOfBigIntCheck extends BigIntCheck {
  MultipleOfBigIntCheck(this.divisor)
    : super(
        'multipleOf',
        parameters: singleIssueParameter('value', divisor.toString()),
      ) {
    if (divisor == BigInt.zero) {
      throw ArgumentError.value(divisor, 'divisor', 'Must not be zero');
    }
  }
  final BigInt divisor;
  @override
  bool test(BigInt input) => input % divisor == BigInt.zero;
}

final class ExactBigIntCheck extends BigIntCheck {
  ExactBigIntCheck(this.value)
    : super(
        'exact',
        parameters: singleIssueParameter('value', value.toString()),
      );
  final BigInt value;
  @override
  bool test(BigInt input) => input == value;
}

/// First-class [BigInt] schema.
///
/// Strict by default (accepts [BigInt]). Call [coerce] to also accept [int]
/// values and integer [String] representations.
final class AcanthisBigInt extends ValueSchemaBase<BigInt, AcanthisBigInt> {
  AcanthisBigInt({this.coercionEnabled = false});

  AcanthisBigInt._(
    this.coercionEnabled,
    SchemaOperations<BigInt> operations,
    BigInt? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  final bool coercionEnabled;

  AcanthisBigInt coerce() => copySchemaMetadata(
    this,
    AcanthisBigInt._(true, operations, configuredDefault, ownDefault),
  );

  AcanthisBigInt gte(BigInt value) => withCheck(GteBigIntCheck(value));
  AcanthisBigInt min(BigInt value) => gte(value);
  AcanthisBigInt lte(BigInt value) => withCheck(LteBigIntCheck(value));
  AcanthisBigInt max(BigInt value) => lte(value);
  AcanthisBigInt gt(BigInt value) => withCheck(GtBigIntCheck(value));
  AcanthisBigInt lt(BigInt value) => withCheck(LtBigIntCheck(value));
  AcanthisBigInt between(BigInt min, BigInt max) =>
      withCheck(BetweenBigIntCheck(min, max));
  AcanthisBigInt positive() => withCheck(const PositiveBigIntCheck());
  AcanthisBigInt negative() => withCheck(const NegativeBigIntCheck());
  AcanthisBigInt nonNegative() => withCheck(const NonNegativeBigIntCheck());
  AcanthisBigInt nonPositive() => withCheck(const NonPositiveBigIntCheck());
  AcanthisBigInt multipleOf(BigInt value) =>
      withCheck(MultipleOfBigIntCheck(value));
  AcanthisBigInt exact(BigInt value) => withCheck(ExactBigIntCheck(value));

  @override
  AcanthisBigInt rebuild(
    SchemaOperations<BigInt> operations,
    BigInt? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisBigInt._(coercionEnabled, operations, defaultValue, hasDefault),
  );

  @override
  AcanthisOutcome<BigInt> parseValue(Object? input, bool collect) {
    if (input is BigInt) return AcanthisValid(input);
    if (coercionEnabled) {
      if (input is int) return AcanthisValid(BigInt.from(input));
      if (input is String) {
        final parsed = BigInt.tryParse(input.trim());
        if (parsed != null) return AcanthisValid(parsed);
      }
    }
    return AcanthisInvalid<BigInt>.withoutValue(
      IssueSink.single(
        'type',
        parameters: const {'expected': 'BigInt'},
      ).takeIssues(),
    );
  }
}

/// Construct a [BigInt] schema.
AcanthisBigInt bigInt() => AcanthisBigInt();
