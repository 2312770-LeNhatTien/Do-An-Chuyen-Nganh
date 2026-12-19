import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';

/// Khung gợi ý việc cần làm: trồng dặm, tỉa bớt bao nhiêu cây.
/// nenToi = true khi đặt trên khối màu đầu màn kết quả (chữ trắng).
class TheGoiY extends StatelessWidget {
  final GoiY g;
  final bool nenToi;
  const TheGoiY(this.g, {super.key, this.nenToi = false});

  IconData get _icon => switch (g.hanhDong) {
        'dam' => Icons.add_circle_outline_rounded,
        'tia' => Icons.content_cut_rounded,
        'theo_doi' => Icons.visibility_outlined,
        _ => Icons.check_circle_outline_rounded,
      };

  String get _tieuDe => switch (g.hanhDong) {
        'dam' => 'Cần trồng dặm',
        'tia' => 'Cần tỉa bớt',
        'theo_doi' => 'Chưa cần xử lý',
        _ => 'Giữ nguyên',
      };

  String get _tt => switch (g.hanhDong) {
        'dam' => 'thua',
        'tia' => 'day',
        _ => 'dat',
      };

  @override
  Widget build(BuildContext context) {
    final mau = nenToi ? Colors.white : Mau.theoTrangThai(_tt);
    final chu = nenToi ? Colors.white : Mau.chu;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: nenToi
            ? Colors.white.withValues(alpha: 0.14)
            : Mau.nenTrangThai(_tt),
        borderRadius: BorderRadius.circular(Bo.nho),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon, color: mau, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_tieuDe,
                    style: TextStyle(
                        fontFamily: Chu.font,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: mau)),
                const SizedBox(height: 2),
                Text(g.noiDung,
                    style: TextStyle(
                        fontFamily: Chu.font,
                        fontSize: 14.5,
                        height: 1.4,
                        color: chu)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
