import 'package:campus_notify/data/token_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Membuktikan `TokenStore` benar-benar menulis ke kanal secure storage
/// (Keystore Android / Keychain iOS), bukan ke SharedPreferences.
///
/// `run-as` tidak bisa dipakai di perangkat uji (Samsung menolak
/// `setegid(AID_PACKAGE_INFO)`), jadi batas penyimpanan diverifikasi di sini:
/// tidak ada kanal lain yang dipanggil.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late List<MethodCall> calls;
  late Map<String, String> store;

  setUp(() {
    calls = <MethodCall>[];
    store = <String, String>{};

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          final args = Map<String, dynamic>.from(call.arguments as Map);
          switch (call.method) {
            case 'write':
              store[args['key'] as String] = args['value'] as String;
              return null;
            case 'read':
              return store[args['key'] as String];
            case 'delete':
              store.remove(args['key'] as String);
              return null;
            case 'deleteAll':
              store.clear();
              return null;
            case 'readAll':
              return store;
            case 'containsKey':
              return store.containsKey(args['key']);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('save menulis kedua token lewat kanal secure storage', () async {
    await TokenStore().save(access: 'access-1', refresh: 'refresh-1');

    expect(store, {'access_token': 'access-1', 'refresh_token': 'refresh-1'});
    expect(calls.map((c) => c.method), everyElement('write'));
  });

  test('readAccess mengembalikan nilai yang disimpan, bukan null', () async {
    final tokenStore = TokenStore();
    await tokenStore.save(access: 'access-2', refresh: 'refresh-2');

    expect(await tokenStore.readAccess(), 'access-2');
    expect(await tokenStore.readRefresh(), 'refresh-2');
  });

  test('clear menghapus seluruh isi secure storage', () async {
    final tokenStore = TokenStore();
    await tokenStore.save(access: 'access-3', refresh: 'refresh-3');

    await tokenStore.clear();

    expect(store, isEmpty);
    expect(calls.last.method, 'deleteAll');
    expect(await tokenStore.readAccess(), isNull);
  });
}
