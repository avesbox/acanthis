import 'dart:convert';
import 'dart:io';

Future<String> defaultPasswordRangeLookup(String prefix) async {
  const timeout = Duration(seconds: 10);
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final request = await client
        .getUrl(Uri.https('api.pwnedpasswords.com', '/range/$prefix'))
        .timeout(timeout);
    request.headers.set('Add-Padding', 'true');
    final response = await request.close().timeout(timeout);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Password range service returned ${response.statusCode}',
      );
    }
    return await response.transform(utf8.decoder).join().timeout(timeout);
  } finally {
    client.close(force: true);
  }
}
