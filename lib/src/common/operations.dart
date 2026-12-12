import 'package:acanthis/src/common/issue_sink.dart';
import 'package:meta/meta.dart';

import 'i18n.dart';
import 'validation_scope.dart';
import 'issue.dart'
    show AcanthisIssue, AcanthisIssueSeverity, freezeIssueParameters;

abstract interface class Check<T> {
  void evaluate(T value, CheckContext context);
}

abstract interface class Transform<I, O> {
  O apply(I value);
}

abstract interface class AsyncCheck<T> {
  Future<void> evaluate(T value, CheckContext context);
}

abstract interface class AsyncTransform<I, O> {
  Future<O> apply(I value);
}

/// A typed custom predicate. Callback exceptions are programming errors.
final class PredicateCheck<T> implements Check<T> {
  PredicateCheck(
    this.predicate, {
    this.code = 'custom',
    Map<String, Object?> parameters = const {},
    this.catalog,
    this.severity = AcanthisIssueSeverity.error,
    Set<String> groups = const {},
  }) : parameters = freezeIssueParameters(parameters),
       groups = groups.isEmpty ? const {} : Set.unmodifiable(groups);

  /// Named fluent refinement; message lookup stays at presentation time.
  factory PredicateCheck.refinement({
    required bool Function(T) onCheck,
    String? error,
    String name = 'custom',
    AcanthisIssueSeverity severity = AcanthisIssueSeverity.error,
    Set<String> groups = const {},
  }) {
    final code = name.isEmpty ? 'custom' : name;
    return PredicateCheck<T>(
      onCheck,
      code: code,
      catalog: error == null
          ? null
          : AcanthisMessageCatalog({code: (_) => error}),
      severity: severity,
      groups: groups,
    );
  }

  final bool Function(T) predicate;
  final String code;
  final Map<String, Object?> parameters;
  final AcanthisMessageCatalog? catalog;
  final AcanthisIssueSeverity severity;
  final Set<String> groups;

  @override
  void evaluate(T value, CheckContext context) {
    if (!AcanthisValidationScope.current.matchesGroups(groups)) return;
    if (!predicate(value)) {
      context.addIssue(
        code,
        parameters: parameters,
        catalog: catalog,
        severity: severity,
      );
    }
  }
}

/// Wraps any [Check] so it only runs when [groups] match the active scope
/// and optionally overrides the severity of emitted diagnostics.
final class GroupedCheck<T> implements Check<T> {
  GroupedCheck(this.inner, {Set<String> groups = const {}, this.severity})
    : groups = groups.isEmpty ? const {} : Set.unmodifiable(groups);

  final Check<T> inner;
  final Set<String> groups;
  final AcanthisIssueSeverity? severity;

  @override
  void evaluate(T value, CheckContext context) {
    if (!AcanthisValidationScope.current.matchesGroups(groups)) return;
    final override = severity;
    if (override == null) {
      inner.evaluate(value, context);
    } else {
      inner.evaluate(value, _SeverityCheckContext(context, override));
    }
  }
}

/// Wraps any [AsyncCheck] so it only runs when [groups] match the active scope
/// and optionally overrides the severity of emitted diagnostics.
final class GroupedAsyncCheck<T> implements AsyncCheck<T> {
  GroupedAsyncCheck(this.inner, {Set<String> groups = const {}, this.severity})
    : groups = groups.isEmpty ? const {} : Set.unmodifiable(groups);

  final AsyncCheck<T> inner;
  final Set<String> groups;
  final AcanthisIssueSeverity? severity;

  @override
  Future<void> evaluate(T value, CheckContext context) async {
    if (!AcanthisValidationScope.current.matchesGroups(groups)) return;
    final override = severity;
    if (override == null) {
      await inner.evaluate(value, context);
    } else {
      await inner.evaluate(value, _SeverityCheckContext(context, override));
    }
  }
}

final class _SeverityCheckContext implements CheckContext {
  const _SeverityCheckContext(this._delegate, this._severity);
  final CheckContext _delegate;
  final AcanthisIssueSeverity _severity;

  @override
  void addIssue(
    String code, {
    List<Object> path = const [],
    Map<String, Object?> parameters = const {},
    AcanthisMessageCatalog? catalog,
    AcanthisIssueSeverity severity = AcanthisIssueSeverity.error,
  }) {
    _delegate.addIssue(
      code,
      path: path,
      parameters: parameters,
      catalog: catalog,
      severity: _severity,
    );
  }
}

final class CallbackCheck<T> implements Check<T> {
  const CallbackCheck(this.callback);
  final void Function(T, CheckContext) callback;

  @override
  void evaluate(T value, CheckContext context) => callback(value, context);
}

final class CallbackAsyncCheck<T> implements AsyncCheck<T> {
  const CallbackAsyncCheck(this.callback);
  final Future<void> Function(T, CheckContext) callback;

  @override
  Future<void> evaluate(T value, CheckContext context) =>
      callback(value, context);
}

final class CallbackTransform<I, O> implements Transform<I, O> {
  const CallbackTransform(this.callback);
  final O Function(I) callback;

  @override
  O apply(I value) => callback(value);
}

final class CallbackAsyncTransform<I, O> implements AsyncTransform<I, O> {
  const CallbackAsyncTransform(this.callback);
  final Future<O> Function(I) callback;

  @override
  Future<O> apply(I value) => callback(value);
}

final class _CheckContext implements CheckContext {
  _CheckContext(this._sink);

  final IssueSink _sink;

  @override
  void addIssue(
    String code, {
    List<Object> path = const [],
    Map<String, Object?> parameters = const {},
    AcanthisMessageCatalog? catalog,
    AcanthisIssueSeverity severity = AcanthisIssueSeverity.error,
  }) {
    if (catalog == null) {
      _sink.addIssue(
        code,
        path: path,
        parameters: parameters,
        severity: severity,
      );
    } else {
      _sink.add(
        AcanthisIssue(
          code: code.isEmpty ? 'custom' : code,
          path: path,
          parameters: parameters,
          defaultCatalog: catalog,
          severity: severity,
        ),
      );
    }
  }
}

abstract interface class CheckContext {
  void addIssue(
    String code, {
    List<Object> path = const [],
    Map<String, Object?> parameters = const {},
    AcanthisMessageCatalog? catalog,
    AcanthisIssueSeverity severity = AcanthisIssueSeverity.error,
  });

  @internal
  factory CheckContext.createContext(IssueSink sink) => _CheckContext(sink);
}

extension ContextualCheckContext on CheckContext {
  Object? get context => AcanthisValidationScope.current.context;
  T contextAs<T>() => AcanthisValidationScope.current.contextAs<T>();
  AcanthisCancellationSignal? get cancellation =>
      AcanthisValidationScope.current.cancellation;
  void throwIfCancelled() => AcanthisValidationScope.current.throwIfCancelled();

  void addWarning(
    String code, {
    List<Object> path = const [],
    Map<String, Object?> parameters = const {},
    AcanthisMessageCatalog? catalog,
  }) => addIssue(
    code,
    path: path,
    parameters: parameters,
    catalog: catalog,
    severity: AcanthisIssueSeverity.warning,
  );

  void addInfo(
    String code, {
    List<Object> path = const [],
    Map<String, Object?> parameters = const {},
    AcanthisMessageCatalog? catalog,
  }) => addIssue(
    code,
    path: path,
    parameters: parameters,
    catalog: catalog,
    severity: AcanthisIssueSeverity.info,
  );
}
