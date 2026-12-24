import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Vẽ viền và số ID từng cây lên màn hình camera.
///
/// Cây đã được đếm: viền đỏ đậm, chấm tâm, ô số ID — giống ảnh và video
/// kết quả. Không tô màu bên trong để vẫn nhìn rõ lá thật. Dùng chung cho
/// quét qua máy chủ và quét trên điện thoại.
/// Cây máy đã thấy nhưng chưa đủ số khung hình: viền trắng mảnh, chưa
/// đánh số — người dùng biết nên giữ máy thêm một chút.
class VeCay extends CustomPainter {
  final Map<String, dynamic>? khung;
  VeCay(this.khung);

  @override
  void paint(Canvas canvas, Size size) {
    final k = khung;
    if (k == null) return;
    final w = (k['w'] as num).toDouble();
    final h = (k['h'] as num).toDouble();
    if (w <= 0 || h <= 0) return;

    // Đổi toạ độ ảnh sang toạ độ màn hình (phủ kín khung, cắt phần thừa).
    final tl = math.max(size.width / w, size.height / h);
    final dx = (size.width - w * tl) / 2;
    final dy = (size.height - h * tl) / 2;
    Offset doi(num x, num y) => Offset(dx + x * tl, dy + y * tl);

    final butDo = Paint()
      ..color = Mau.vienCay
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    final butTrang = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final toDo = Paint()..color = Mau.vienCay;
    final vienTam = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (final c in (k['cay'] as List)) {
      final so = (c['so'] as num?)?.toInt();
      final vien = (c['vien'] as List?) ?? const [];
      final tam = c['tam'] as List;
      final oTam = doi(tam[0] as num, tam[1] as num);

      var trai = oTam.dx;
      var tren = oTam.dy;
      if (vien.length >= 3) {
        final duong = Path();
        for (var i = 0; i < vien.length; i++) {
          final d = vien[i] as List;
          final o = doi(d[0] as num, d[1] as num);
          if (i == 0) {
            duong.moveTo(o.dx, o.dy);
          } else {
            duong.lineTo(o.dx, o.dy);
          }
          trai = math.min(trai, o.dx);
          tren = math.min(tren, o.dy);
        }
        duong.close();
        canvas.drawPath(duong, so == null ? butTrang : butDo);
      }
      if (so == null) continue;

      canvas.drawCircle(oTam, 6, toDo);
      canvas.drawCircle(oTam, 6, vienTam);

      final chu = TextPainter(
        text: TextSpan(
          text: '$so',
          style: const TextStyle(
              fontFamily: Chu.font,
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final o = Rect.fromLTWH(
        trai,
        math.max(0.0, tren - chu.height - 8),
        chu.width + 12,
        chu.height + 6,
      );
      canvas.drawRRect(
          RRect.fromRectAndRadius(o, const Radius.circular(4)), toDo);
      chu.paint(canvas, Offset(o.left + 6, o.top + 3));
    }
  }

  @override
  bool shouldRepaint(VeCay cu) => cu.khung != khung;
}
