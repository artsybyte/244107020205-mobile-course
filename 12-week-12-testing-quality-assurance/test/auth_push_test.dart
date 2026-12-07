import 'package:campus_notify/routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('routeFromMessage', () {
    test('menormalkan route kosong, tanpa slash, dan dengan slash', () {
      expect(routeFromMessage(const {}), '/');
      expect(
        routeFromMessage(const {'route': 'pengumuman/3'}),
        '/pengumuman/3',
      );
      expect(
        routeFromMessage(const {'route': '/pengumuman/3'}),
        '/pengumuman/3',
      );
    });

    test('membawa id pengumuman dari payload', () {
      const data = {'route': '/pengumuman/3', 'id': '3'};

      expect(data['id'], '3');
      expect(routeFromMessage(data), '/pengumuman/3');
    });

    test('mengabaikan route yang hanya berisi spasi (kasus tepi)', () {
      expect(routeFromMessage(const {'route': '   '}), '/');
    });
  });
}
