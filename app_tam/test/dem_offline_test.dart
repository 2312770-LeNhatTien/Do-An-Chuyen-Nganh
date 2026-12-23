import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:dem_than_la/dem_offline.dart';

/// 3 hàng cây cách nhau 0,25; khung nhìn thấy 3 cột. Lia camera sang phải thì
/// mỗi khung cây dịch trái một đoạn [dich].
List<(Rect, String)> khung(double dich) => [
      for (var h = 0; h < 3; h++)
        for (var c = 0; c < 8; c++)
          if (0.2 + c * 0.25 - dich > 0 && 0.2 + c * 0.25 - dich < 0.95)
            (
              Rect.fromCenter(
                  center: Offset(0.2 + c * 0.25 - dich, 0.2 + h * 0.3),
                  width: 0.15,
                  height: 0.15),
              'xa_lach'
            ),
    ];

void main() {
  test('Đứng yên: mỗi cây chỉ đếm một lần', () {
    final bo = BoTheoDoi(minLan: 3);
    for (var i = 0; i < 10; i++) {
      bo.capNhat(khung(0));
    }
    expect(bo.tong, 9); // 3 hàng x 3 cột đang thấy
    expect(bo.loaiNhieuNhat, 'xa_lach');
  });

  test('Lia máy qua cả hàng: không đếm trùng khi cây trôi ngang', () {
    final bo = BoTheoDoi(minLan: 2);
    for (var i = 0; i < 20; i++) {
      bo.capNhat(khung(i * 0.08));
    }
    // 8 cột x 3 hàng = 24 cây, cho lệch vài cây ở mép
    expect(bo.tong, inInclusiveRange(21, 26));
  });

  test('Vùng chỉ hiện một khung (nhiễu) không tính là cây', () {
    final bo = BoTheoDoi(minLan: 3);
    bo.capNhat([(const Rect.fromLTWH(0.1, 0.1, 0.1, 0.1), 'xa_lach')]);
    for (var i = 0; i < 5; i++) {
      bo.capNhat([]);
    }
    expect(bo.tong, 0);
  });
}
