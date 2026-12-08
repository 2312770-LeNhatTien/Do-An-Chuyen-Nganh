import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import 'chung.dart';

/// Thẻ một lần đo: ảnh thu nhỏ có viền cây, khu vực · nguồn, số cây và
/// mật độ, giờ đo, nhãn trạng thái. Chạm để xem lại kết quả.
class DongLanDo extends StatelessWidget {
  final LanDo l;
  final VoidCallback onTap;

  /// Hiện tên khu vực (khi danh sách gồm nhiều khu vực).
  final bool hienKhuVuc;

  /// Hiện cả ngày bên cạnh giờ. Danh sách đã nhóm theo ngày thì tắt đi.
  final bool hienNgay;

  const DongLanDo({
    super.key,
    required this.l,
    required this.onTap,
    this.hienKhuVuc = true,
    this.hienNgay = true,
  });

  static IconData iconNguon(String nguon) => switch (nguon) {
        'video' => Icons.videocam_rounded,
        'truc_tiep' => Icons.center_focus_strong_rounded,
        _ => Icons.photo_camera_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final t = l.thoiDiem;
    final tieuDe = hienKhuVuc
        ? '${l.viTri} · ${l.tenNguonNgan}'
        : l.tenNguon;
    final soLieu = <String>[
      '${l.soCay} cây',
      if (l.matDo != null) '${soVN(l.matDo!)} cây/m²',
      if (l.doChePhu != null) 'phủ ${l.doChePhu!.toStringAsFixed(0)}%',
    ].join(' · ');
    final gio = <String>[
      if (hienNgay) '${haiSo(t.day)}/${haiSo(t.month)}',
      '${haiSo(t.hour)}:${haiSo(t.minute)}',
      // ghi chú vị trí đo (vd "Luống 1 - giữa") có ích hơn tên người đo,
      // vì ai cũng chỉ thấy lần đo của mình
      if (l.ghiChu.isNotEmpty) l.ghiChu,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: KC.m),
      child: TheMem(
        onTap: onTap,
        bo: Bo.vua,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Stack(
              children: [
                AnhThuNho(l.anhDaiDien,
                    coi: 68, bo: 14, iconThay: iconNguon(l.nguon)),
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(iconNguon(l.nguon),
                        size: 12, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(width: KC.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tieuDe,
                      style: Chu.nhan.copyWith(fontSize: 15.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(soLieu,
                      style: const TextStyle(
                          fontFamily: Chu.font,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Mau.chu),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.schedule_rounded,
                          size: 13, color: Mau.chuNhat),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(gio,
                            style: Chu.phu.copyWith(fontSize: 12.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: KC.s),
            NhanTrangThai(l.trangThai),
          ],
        ),
      ),
    );
  }
}
