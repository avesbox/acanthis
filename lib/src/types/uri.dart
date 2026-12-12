import '../common/issue.dart';
import '../common/issue_sink.dart';
import '../common/operations.dart';
import '../common/results.dart';
import '../common/schema_operations.dart';
import '../common/value_schema.dart';
import '../registries/metadata_registry.dart';

/// Base class for built-in [Uri] checks.
abstract base class UriCheck implements Check<Uri> {
  const UriCheck(this.code, {this.parameters = const {}});
  final String code;
  final Map<String, Object?> parameters;

  bool test(Uri value);

  @override
  void evaluate(Uri value, CheckContext context) {
    if (!test(value)) {
      context.addIssue(code, parameters: parameters);
    }
  }
}

final class SchemeUriCheck extends UriCheck {
  SchemeUriCheck(Iterable<String> schemes)
    : schemes = List<String>.unmodifiable(schemes.map((s) => s.toLowerCase())),
      _allowed = Set<String>.unmodifiable(schemes.map((s) => s.toLowerCase())),
      super(
        'uriScheme',
        parameters: {
          'schemes': List<String>.unmodifiable(
            schemes.map((s) => s.toLowerCase()),
          ),
        },
      ) {
    if (this.schemes.isEmpty) {
      throw ArgumentError.value(schemes, 'schemes', 'Must not be empty');
    }
  }

  final List<String> schemes;
  final Set<String> _allowed;

  @override
  bool test(Uri value) => _allowed.contains(value.scheme.toLowerCase());
}

final class HostUriCheck extends UriCheck {
  HostUriCheck([this.expectedHost])
    : super(
        'uriHost',
        parameters: expectedHost == null
            ? const {}
            : singleIssueParameter('host', expectedHost),
      );

  final String? expectedHost;

  @override
  bool test(Uri value) => expectedHost == null
      ? value.hasAuthority && value.host.isNotEmpty
      : value.host.toLowerCase() == expectedHost!.toLowerCase();
}

final class AbsoluteUriCheck extends UriCheck {
  const AbsoluteUriCheck() : super('uriAbsolute');

  @override
  bool test(Uri value) => value.hasScheme;
}

final class RelativeUriCheck extends UriCheck {
  const RelativeUriCheck() : super('uriRelative');

  @override
  bool test(Uri value) => !value.hasScheme;
}

/// First-class [Uri] schema accepting [Uri] or valid URI [String] inputs.
final class AcanthisUri extends ValueSchemaBase<Uri, AcanthisUri> {
  AcanthisUri();

  AcanthisUri._(
    SchemaOperations<Uri> operations,
    Uri? defaultValue,
    bool hasDefault,
  ) : super(
        operations: operations,
        configuredDefault: defaultValue,
        ownDefault: hasDefault,
      );

  AcanthisUri scheme(String scheme) => withCheck(SchemeUriCheck([scheme]));
  AcanthisUri schemes(Iterable<String> schemes) =>
      withCheck(SchemeUriCheck(schemes));
  AcanthisUri https() => scheme('https');
  AcanthisUri http() => schemes(const ['http', 'https']);
  AcanthisUri host([String? expected]) => withCheck(HostUriCheck(expected));
  AcanthisUri hasHost() => withCheck(HostUriCheck());
  AcanthisUri absolute() => withCheck(const AbsoluteUriCheck());
  AcanthisUri relative() => withCheck(const RelativeUriCheck());

  @override
  AcanthisUri rebuild(
    SchemaOperations<Uri> operations,
    Uri? defaultValue,
    bool hasDefault,
  ) => copySchemaMetadata(
    this,
    AcanthisUri._(operations, defaultValue, hasDefault),
  );

  @override
  AcanthisOutcome<Uri> parseValue(Object? input, bool collect) {
    if (input is Uri) return AcanthisValid(input);
    if (input is String) {
      if (input.isEmpty) {
        return AcanthisInvalid<Uri>.withoutValue(
          IssueSink.single('uri').takeIssues(),
        );
      }
      final parsed = Uri.tryParse(input);
      if (parsed != null) return AcanthisValid(parsed);
      return AcanthisInvalid<Uri>.withoutValue(
        IssueSink.single('uri').takeIssues(),
      );
    }
    return AcanthisInvalid<Uri>.withoutValue(
      IssueSink.single(
        'type',
        parameters: const {'expected': 'Uri'},
      ).takeIssues(),
    );
  }
}

/// Construct a [Uri] schema accepting [Uri] or [String] values.
AcanthisUri uri() => AcanthisUri();
