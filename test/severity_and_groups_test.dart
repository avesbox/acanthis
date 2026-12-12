import 'package:acanthis/acanthis.dart';
import 'package:test/test.dart';

void main() {
  group('severity levels', () {
    test('warnings and infos stay valid, run transforms, and surface on outcome', () {
      final password = string()
          .min(6)
          .warn(
            onCheck: (v) => v.length >= 12,
            name: 'app.weak_password',
            error: 'Consider using at least 12 characters',
          )
          .transform((v) => v.trim());

      final outcome = password.tryParse('  secret1  ');
      expect(outcome.isValid, isTrue);
      expect(outcome.valueOrThrow, 'secret1');
      expect(outcome.errors, isEmpty);
      expect(outcome.hasWarnings, isTrue);
      expect(outcome.warnings.single.code, 'app.weak_password');
      expect(outcome.warnings.single.severity, AcanthisIssueSeverity.warning);
      expect(
        outcome.warnings.single.message,
        'Consider using at least 12 characters',
      );
      expect(outcome.warnings.single.toTransport()['severity'], 'warning');

      // Error severity omits 'severity' key for v1 transport compatibility.
      final failed = password.tryParse('short');
      expect(failed.isValid, isFalse);
      expect(failed.errors.length, 1);
      expect(failed.warnings.length, 1);
      expect(failed.errors.single.toTransport().containsKey('severity'), isFalse);
    });

    test('warnings propagate through object, list, tuple, brand, and live sessions', () {
      final schema = object({
        'password': string().min(4).warn(
          onCheck: (v) => v.length >= 10,
          name: 'app.short_password',
        ),
        'tags': list(
          string().refine(
            onCheck: (v) => !v.contains(' '),
            name: 'app.space_info',
            severity: AcanthisIssueSeverity.info,
          ),
        ),
      }).checkFields(
        ['password'],
        at: 'password',
        name: 'app.rule_runs_despite_warning',
        check: (inputs) => (inputs['password'] as String) != 'banned',
      );

      final outcome = schema.tryParse({
        'password': 'hello',
        'tags': ['has space'],
      });
      expect(outcome.isValid, isTrue);
      expect(outcome.warnings.single.path, ['password']);
      expect(outcome.infos.single.path, ['tags', 0]);
      expect(outcome.issues.warnings.length, 1);
      expect(outcome.issues.infos.length, 1);
      expect(outcome.issues.errors, isEmpty);

      // Rule still enforces errors even though password already had a warning.
      final banned = schema.tryParse({'password': 'banned', 'tags': <String>[]});
      expect(banned.isValid, isFalse);
      expect(banned.errors.single.code, 'app.rule_runs_despite_warning');

      // Live session exposes warnings while keeping validated snapshot populated.
      final session = schema.watch({'password': 'hello', 'tags': <String>[]});
      expect(session.validated, {'password': 'hello', 'tags': <String>[]});
      expect(session.issues.warnings.single.code, 'app.short_password');

      final delta = session.set('password', 'supersecurepassword');
      expect(delta.validated, {
        'password': 'supersecurepassword',
        'tags': <String>[],
      });
      expect(delta.removedIssues.single.code, 'app.short_password');
      expect(session.issues, isEmpty);
    });
  });

  group('rule groups', () {
    test('ungrouped checks always run; grouped checks/rules follow active scope', () {
      final userSchema = object({
        'id': string(),
        'email': string().email(),
        'password': string().refine(
          onCheck: (v) => v.length >= 8,
          name: 'app.create_password',
          groups: {'create'},
        ),
      })
          .optionals(['id', 'password'])
          .checkFields(
            ['id'],
            at: 'id',
            name: 'app.id_required_on_update',
            allowMissing: true,
            groups: {'update'},
            check: (inputs) =>
                inputs.state('id').status == AcanthisFieldStatus.valid,
          )
          .checkFields(
            ['password'],
            at: 'password',
            name: 'app.password_required_on_create',
            allowMissing: true,
            groups: {'create'},
            check: (inputs) =>
                inputs.state('password').status == AcanthisFieldStatus.valid,
          );

      // Default scope (no groups): grouped rules do not trigger.
      expect(userSchema.validate({'email': 'ada@example.com'}), isTrue);

      // 'create' group: requires password >= 8.
      final createScope = const AcanthisValidationScope(groups: {'create'});
      final createFail = createScope.run(
        () => userSchema.tryParse({'email': 'ada@example.com', 'password': '123'}),
      );
      expect(createFail.isValid, isFalse);
      expect(createFail.errors.single.code, 'app.create_password');

      final createOk = createScope.run(
        () => userSchema.tryParse({
          'email': 'ada@example.com',
          'password': 'longpassword',
        }),
      );
      expect(createOk.isValid, isTrue);

      // Wildcard '*' runs all groups.
      final allFail = const AcanthisValidationScope(groups: {'*'}).run(
        () => userSchema.tryParse({'email': 'ada@example.com'}),
      );
      expect(allFail.isValid, isFalse);
      expect(
        allFail.errors.map((e) => e.code),
        containsAll(['app.password_required_on_create']),
      );
    });

    test('GroupedCheck wraps arbitrary checks and live session updateGroups revalidates', () async {
      final schema = object({
        'code': string().withCheck(
          GroupedCheck(
            MinStringLengthCheck(6),
            groups: {'strict'},
            severity: AcanthisIssueSeverity.warning,
          ),
        ),
      });

      final session = schema.watch({'code': 'abc'});
      expect(session.issues, isEmpty);
      expect(session.validated, {'code': 'abc'});

      final delta = session.updateGroups({'strict'});
      expect(delta.validated, {'code': 'abc'});
      expect(delta.addedIssues.single.severity, AcanthisIssueSeverity.warning);
      expect(delta.addedIssues.single.code, AcanthisIssueCodes.minLength);

      final cleared = session.updateGroups(null);
      expect(cleared.removedIssues.length, 1);
      expect(session.issues, isEmpty);

      // Async live session updateGroups
      final asyncSession = await schema.watchAsync({'code': 'abc'});
      expect(asyncSession.issues, isEmpty);
      final asyncDelta = await asyncSession.updateGroups({'strict'});
      expect(asyncDelta.issues.warnings.length, 1);
      asyncSession.dispose();
    });
  });
}
