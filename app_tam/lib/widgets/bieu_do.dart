import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../theme.dart';

/// Một điểm trên biểu đồ.
class DiemBieuDo {
  final double x; // ngày sau trồng, hoặc thứ tự lần đo
  final double giaTri;
  final Color mau;
  final bool noiBat; // điểm ngoài ngưỡng — vẽ to, đặc màu
  const DiemBieuDo(this.x, this.giaTri, this.mau, {this.noiBat = false});
}

/// Biểu đồ vùng: đường cong mượt, tô chuyển màu xanh phía dưới, dải
/// "vùng phù hợp" nằm ngang. Điểm ngoài ngưỡng được đánh dấu riêng.
///
/// Tự vẽ bằng CustomPainter thay vì dùng thư viện biểu đồ: biểu đồ chỉ cần
/// một đường và một dải ngưỡng, thêm thư viện chỉ để vẽ chừng đó là không
/// cần thiết, lại thêm rủi ro xung đột phiên bản.
class BieuDoDuong extends StatelessWidget {
  final List<DiemBieuDo> diem;
  final double? daiMin, daiMax;
  final String donVi;
  final String chuThichDuong;
  final String nhanTrucX;
  final double cao;

  /// Lời nhắn khi chưa đủ điểm để vẽ.
  final String thongBaoTrong;

  const BieuDoDuong({
    super.key,
    required this.diem,
    required this.donVi,
    required this.chuThichDuong,
    this.daiMin,
    this.daiMax,
    this.nhanTrucX = '',
    this.cao = 210,
    this.thongBaoTrong =
        'Cần ít nhất hai lần đo khu vực này\nthì mới vẽ được biểu đồ',
  });

  @override
  Widget build(BuildContext context) {
    if (diem.length < 2) {
      return Container(
        height: 130,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Mau.nenPhu,
          borderRadius: BorderRadius.circular(Bo.vua),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            thongBaoTrong,
            textAlign: TextAlign.center,
            style: Chu.phu,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: cao,
          child: CustomPaint(
            size: Size.infinite,
            painter: _VeBieuDo(diem, daiMin, daiMax, nhanTrucX),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            if (daiMin != null && daiMax != null)
              _chuThich(
                  Container(
                    width: 14,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Mau.laNon.withValues(alpha: 0.25),
                      border: Border.all(
                          color: Mau.laNon.withValues(alpha: 0.6), width: 1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  'Vùng phù hợp ${soNgan(daiMin!)}–${soNgan(daiMax!)}'),
            _chuThich(
                Container(
                    width: 16,
                    height: 3,
                    decoration: BoxDecoration(
                        color: Mau.laGia,
                        borderRadius: BorderRadius.circular(2))),
                '$chuThichDuong ($donVi)'),
            if (diem.any((d) => d.noiBat))
              _chuThich(
                  Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                          color: Mau.datKho, shape: BoxShape.circle)),
                  'Ngoài ngưỡng'),
          ],
        ),
      ],
    );
  }

  static String soNgan(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  Widget _chuThich(Widget dau, String s) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [dau, const SizedBox(width: 6), Text(s, style: Chu.phu)],
      );
}

class _VeBieuDo extends CustomPainter {
  final List<DiemBieuDo> diem;
  final double? daiMin, daiMax;
  final String nhanTrucX;

  _VeBieuDo(this.diem, this.daiMin, this.daiMax, this.nhanTrucX);

  @override
  void paint(Canvas canvas, Size size) {
    const leTrai = 34.0, lePhai = 10.0, leTren = 10.0;
    final leDuoi = nhanTrucX.isEmpty ? 24.0 : 40.0;
    final w = size.width - leTrai - lePhai;
    final h = size.height - leTren - leDuoi;

    // --- thang đo bao trùm dữ liệu lẫn dải ngưỡng ---
    final ds = <double>[
      ...diem.map((d) => d.giaTri),
      if (daiMin != null) daiMin!,
      if (daiMax != null) daiMax!,
    ];
    var minY = ds.reduce(math.min);
    var maxY = ds.reduce(math.max);
    final dem = (maxY - minY) * 0.15 + 2;
    minY = math.max(0, minY - dem).floorToDouble();
    maxY = (maxY + dem).ceilToDouble();

    final minX = diem.first.x, maxX = diem.last.x;
    final rongX = (maxX - minX) == 0 ? 1.0 : maxX - minX;
    double toaDoY(double v) => leTren + h - (v - minY) / (maxY - minY) * h;
    double toaDoX(double x) => leTrai + (x - minX) / rongX * w;

    // --- lưới ngang và nhãn trục Y ---
    final luoi = Paint()
      ..color = Mau.vien
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final v = minY + (maxY - minY) * i / 3;
      final y = toaDoY(v);
      _netDut(canvas, Offset(leTrai, y), Offset(leTrai + w, y), luoi);
      _chu(canvas, v.toStringAsFixed(0), Offset(0, y - 7), 11, Mau.chuNhat);
    }

    // --- dải ngưỡng hợp lý ---
    if (daiMin != null && daiMax != null) {
      final r = Rect.fromLTRB(
          leTrai, toaDoY(daiMax!), leTrai + w, toaDoY(daiMin!));
      canvas.drawRect(r, Paint()..color = Mau.laNon.withValues(alpha: 0.13));
      final vienDai = Paint()
        ..color = Mau.laNon.withValues(alpha: 0.55)
        ..strokeWidth = 1;
      _netDut(canvas, r.topLeft, r.topRight, vienDai);
      _netDut(canvas, r.bottomLeft, r.bottomRight, vienDai);
    }

    // --- đường cong mượt (Catmull-Rom đổi sang Bezier) ---
    final p = diem.map((d) => Offset(toaDoX(d.x), toaDoY(d.giaTri))).toList();
    final duong = Path()..moveTo(p[0].dx, p[0].dy);
    for (var i = 0; i < p.length - 1; i++) {
      final p0 = i == 0 ? p[i] : p[i - 1];
      final p1 = p[i], p2 = p[i + 1];
      final p3 = i + 2 < p.length ? p[i + 2] : p2;
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      duong.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }

    // --- vùng tô chuyển màu dưới đường ---
    final day = leTren + h;
    final vung = Path.from(duong)
      ..lineTo(p.last.dx, day)
      ..lineTo(p.first.dx, day)
      ..close();
    canvas.drawPath(
      vung,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Mau.laNon.withValues(alpha: 0.38),
            Mau.laNon.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(leTrai, leTren, w, h)),
    );
    canvas.drawPath(
      duong,
      Paint()
        ..color = Mau.laGia
        ..strokeWidth = 2.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // --- điểm đo ---
    for (var i = 0; i < diem.length; i++) {
      final d = diem[i];
      final r = d.noiBat ? 6.5 : 4.5;
      canvas.drawCircle(p[i], r + 2.2, Paint()..color = Colors.white);
      canvas.drawCircle(p[i], r, Paint()..color = d.noiBat ? d.mau : Mau.laGia);
    }

    // --- nhãn trục X: khoảng 5 mốc ---
    final buoc = math.max(1, (diem.length / 5).ceil());
    for (var i = 0; i < diem.length; i += buoc) {
      _chu(canvas, diem[i].x.toStringAsFixed(0),
          Offset(p[i].dx - 6, leTren + h + 6), 11, Mau.chuNhat);
    }
    if ((diem.length - 1) % buoc != 0) {
      _chu(canvas, diem.last.x.toStringAsFixed(0),
          Offset(p.last.dx - 10, leTren + h + 6), 11, Mau.chuNhat);
    }
    if (nhanTrucX.isNotEmpty) {
      final tp = _taoChu(nhanTrucX, 11.5, Mau.chuNhat);
      tp.paint(canvas,
          Offset(leTrai + (w - tp.width) / 2, size.height - tp.height));
    }
  }

  void _netDut(Canvas c, Offset a, Offset b, Paint p) {
    const doanNet = 4.0, khoang = 4.0;
    final dai = (b - a).distance;
    if (dai == 0) return;
    final huong = (b - a) / dai;
    var t = 0.0;
    while (t < dai) {
      final cuoi = math.min(t + doanNet, dai);
      c.drawLine(a + huong * t, a + huong * cuoi, p);
      t += doanNet + khoang;
    }
  }

  TextPainter _taoChu(String s, double co, Color mau) => TextPainter(
        text: TextSpan(
            text: s,
            style: TextStyle(fontFamily: Chu.font, fontSize: co, color: mau)),
        textDirection: TextDirection.ltr,
      )..layout();

  void _chu(Canvas c, String s, Offset o, double co, Color mau) =>
      _taoChu(s, co, mau).paint(c, o);

  @override
  bool shouldRepaint(covariant _VeBieuDo cu) =>
      cu.diem != diem || cu.daiMin != daiMin || cu.daiMax != daiMax;
}
