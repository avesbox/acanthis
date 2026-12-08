import 'package:acanthis/acanthis.dart';

Future<void> main() async {
  final profileSchema = object({
    'name': string().trim().min(1),
    'age': string().trim().pipe(integer().gte(18), transform: int.parse),
  });

  final session = await profileSchema.watchAsync({
    'name': 'Ada',
    'age': '21',
  }, debounce: const Duration(milliseconds: 25));

  try {
    final batch = await session.batch([
      AcanthisEdit.set('name', 'Grace'),
      AcanthisEdit.set('age', '24'),
    ]);
    print('Updated: ${batch.validated}');

    final invalid = await session.set('age', '17');
    print('Added issues: ${invalid.addedIssues.map((i) => i.code).toList()}');

    final fixed = await session.set('age', '18');
    print('Removed issues: ${fixed.removedIssues.map((i) => i.code).toList()}');
    print('Final validated state: ${fixed.validated}');
  } finally {
    session.dispose();
  }
}
