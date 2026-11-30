import 'dart:io';
import 'dart:convert';
import '../lib/vault.dart';

Future<void> main() async {
  final fixture = jsonDecode(await File('tool/web_fixture.json').readAsString());
  final key = await unlock(fixture['meta'], fixture['recovery'], true);
  final item = await decryptItem(key, fixture['record']);
  if (item['title'] != 'Web fixture') throw StateError('Web fixture mismatch');
  final material = await createVault('Synthetic master for format test');
  final meta = {'format_version': 1, 'envelopes': material.envelopes};
  final sealed = await encryptItem(material.key, {'title': 'Test'});
  for (final recovery in [false, true]) {
    final reopened = await unlock(meta, recovery ? material.recovery : 'Synthetic master for format test', recovery);
    if ((await decryptItem(reopened,sealed))['title'] != 'Test') throw StateError('Unlock failed');
  }
  print('Web fixture, master unlock and recovery unlock passed.');
}
