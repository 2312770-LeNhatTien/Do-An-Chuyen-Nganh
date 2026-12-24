import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:dem_than_la/api.dart';
import 'package:dem_than_la/dem_offline.dart';
import 'package:dem_than_la/ve_offline.dart';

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

  test('Cây đủ số khung thì có số thứ tự, chưa đủ thì chưa có', () {
    final bo = BoTheoDoi(minLan: 3);
    expect(bo.capNhat(khung(0)).map((v) => v.so), everyElement(isNull));
    bo.capNhat(khung(0));
    final so = bo.capNhat(khung(0)).map((v) => v.so).toList();
    expect(so..sort(), [for (var i = 1; i <= 9; i++) i]);
  });

  test('Viền ôm theo mask chứ không phải khung chữ nhật', () {
    // hình chữ thập 12 x 12, thêm một ô nhiễu ở góc
    final mask = [
      for (var y = 0; y < 12; y++)
        [
          for (var x = 0; x < 12; x++)
            (x >= 4 && x < 8 && y >= 1 && y < 11) ||
                    (y >= 4 && y < 8 && x >= 1 && x < 11) ||
                    (x == 0 && y == 0)
                ? 1.0
                : 0.0
        ]
    ];
    final vien = layVien(mask);
    // chữ thập có 64 ô, khung chữ nhật bao quanh là 100 ô
    expect(dienTichVien(vien).abs() * 144, closeTo(64, 4));
    final tam = tamVien(vien)!;
    expect(tam.dx, closeTo(0.5, 0.01));
    expect(tam.dy, closeTo(0.5, 0.01));
  });

  test('Mask rỗng thì không có viền, tâm lấy theo khung', () {
    final c = CayOffline(const Rect.fromLTRB(0.2, 0.2, 0.4, 0.6), 'xa_lach',
        [List.filled(5, 0.0), List.filled(5, 0.0)]);
    expect(c.vien, isEmpty);
    expect((c.tam - const Offset(0.3, 0.4)).distance, lessThan(1e-9));
  });

  test('Bản đồ mật độ ra cùng tỉ lệ vùng với máy chủ', () {
    // số mẫu tính bằng mat_do.ban_do_mat_do trên máy chủ
    final bd = BanDoMatDo.tinh(
        const [
          Offset(0.18, 0.54),
          Offset(0.25, 0.59),
          Offset(0.39, 0.11),
          Offset(0.06, 0.8),
          Offset(0.19, 0.26),
          Offset(0.6, 0.47),
          Offset(0.51, 0.48),
          Offset(0.4, 0.19),
          Offset(0.4, 0.83),
          Offset(0.34, 0.72),
          Offset(0.42, 0.11),
          Offset(0.47, 0.58),
        ],
        4 / 3, 0.5, 20, 25);
    final tl = bd.tiLe;
    expect(tl['thua'], closeTo(30, 2));
    expect(tl['dat'], closeTo(8, 2));
    expect(tl['day'], closeTo(61, 2));
  });

  test('Gợi ý dặm / tỉa tính giống máy chủ', () {
    final lr = LoaiRau(ma: 'xa_lach', ten: 'Xà lách', min: 20, max: 25);
    final g = DemOffline.goiY(28, lr, 12, 0.5)!;
    expect(g.soCay, 36);
    expect(g.noiDung, 'Nên tỉa bớt khoảng 36 cây cho cả khu vực (12 m²).');
    expect(DemOffline.goiY(22, lr, 12, 0.5)!.hanhDong, 'giu');
    expect(DemOffline.goiY(18, lr, null, 0.5)!.noiDung,
        'Nên trồng dặm khoảng 1 cây cho vùng đã chụp (0,5 m²).');
  });
}
