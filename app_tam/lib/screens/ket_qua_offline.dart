import 'package:flutter/material.dart';

import '../dem_offline.dart';
import '../theme.dart';
import '../widgets/chung.dart';

/// Kết quả đếm trên điện thoại lúc không có mạng. Chỉ là kết quả tạm: lần
/// đo nằm trong hàng chờ, có mạng thì máy chủ đếm lại và lưu vào lịch sử.
class ManHinhKetQuaOffline extends StatelessWidget {
  final KetQuaOffline kq;
  final String tenKhuVuc;
  const ManHinhKetQuaOffline(
      {super.key, required this.kq, required this.tenKhuVuc});

  @override
  Widget build(BuildContext context) {
    final mau = Mau.chuTrangThai(kq.trangThai);
    return Scaffold(
      appBar: AppBar(title: const Text('Kết quả (offline)')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          _thongBaoCho(),
          const SizedBox(height: KC.l),
          if (kq.anh != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(Bo.vua),
              child: _AnhCoSo(kq: kq),
            ),
            if (kq.laVideo)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Một khung hình ở giữa, số trên ảnh chỉ của khung này',
                    style: Chu.phu),
              ),
            const SizedBox(height: KC.l),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${kq.soCay}', style: Chu.conSoLon.copyWith(color: mau)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(kq.laVideo ? 'cây cả khu vực' : 'cây',
                    style: Chu.tieuDe),
              ),
              const Spacer(),
              if (kq.trangThai != 'chua_ro')
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: NhanTrangThai(kq.trangThai),
                ),
            ],
          ),
          Text(kq.thongBao, style: Chu.than),
          const SizedBox(height: KC.l),
          TheMem(
            child: Column(
              children: [
                _dong('Khu vực', tenKhuVuc),
                if (kq.tenLoaiRau != null) _dong('Loại cây', kq.tenLoaiRau!),
                _dong(
                    kq.laVideo ? 'Mật độ trung bình' : 'Mật độ',
                    kq.matDo == null
                        ? 'Chưa tính được'
                        : '${soVN(kq.matDo!)} cây/m²'),
                if (kq.nguongMin != null && kq.nguongMax != null)
                  _dong('Khoảng phù hợp',
                      '${soGon(kq.nguongMin!)}–${soGon(kq.nguongMax!)} cây/m²'),
                if (kq.chePhu != null)
                  _dong('Độ che phủ', '${soVN(kq.chePhu!)}%'),
                if (kq.dienTich != null)
                  _dong('Diện tích khung hình',
                      '${soVN(kq.dienTich!, 2)} m² (ước tính)'),
              ],
            ),
          ),
          const SizedBox(height: KC.xl),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Xong'),
          ),
        ],
      ),
    );
  }

  Widget _thongBaoCho() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Mau.nenPhu,
          borderRadius: BorderRadius.circular(Bo.nho),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.cloud_off_rounded, color: Mau.chuNhat),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Đếm trên điện thoại vì không kết nối được máy chủ nên có thể '
                'lệch vài cây. Lần đo đã lưu chờ đồng bộ, khi có mạng sẽ gửi '
                'lên máy chủ (ảnh, video được máy chủ đếm lại) và lưu vào '
                'lịch sử.',
                style: Chu.phu,
              ),
            ),
          ],
        ),
      );

  Widget _dong(String nhan, String giaTri) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(child: Text(nhan, style: Chu.phu)),
            Text(giaTri, style: Chu.nhan),
          ],
        ),
      );
}

/// Ảnh có tô vùng lá và số thứ tự từng cây, giống ảnh kết quả của máy chủ.
class _AnhCoSo extends StatelessWidget {
  final KetQuaOffline kq;
  const _AnhCoSo({required this.kq});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: kq.rong / kq.cao,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(kq.anh!, fit: BoxFit.fill),
            if (kq.mask != null)
              Opacity(
                opacity: 0.45,
                child: Image.memory(kq.mask!, fit: BoxFit.fill),
              ),
            CustomPaint(painter: _VeSo(kq)),
          ],
        ),
      );
}

class _VeSo extends CustomPainter {
  final KetQuaOffline kq;
  _VeSo(this.kq);

  @override
  void paint(Canvas canvas, Size size) {
    final tl = size.width / kq.rong;
    final vien = Paint()
      ..color = Mau.vienCay
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final nen = Paint()..color = Mau.vienCay;
    for (final c in kq.cay) {
      canvas.drawRect(
          Rect.fromLTRB(c.x1 * tl, c.y1 * tl, c.x2 * tl, c.y2 * tl), vien);
      final chu = TextPainter(
        text: TextSpan(
            text: '${c.so}',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
      final tam = Offset(c.tamX * tl, c.tamY * tl);
      canvas.drawCircle(tam, chu.width / 2 + 6, nen);
      chu.paint(canvas, tam - Offset(chu.width / 2, chu.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _VeSo old) => old.kq != kq;
}
