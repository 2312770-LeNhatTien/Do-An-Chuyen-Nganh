import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import 'bieu_do.dart';
import 'chung.dart';

/// Số liệu của một khu vực qua thời gian: gộp theo ngày, nhận xét xu hướng,
/// thẻ cảnh báo mật độ. Dùng chung cho Dashboard và trang chi tiết khu vực.

/// Một ngày có đo: các lần đo cùng ngày được lấy trung bình.
class NgayDo {
  final DateTime ngay;
  final double x; // ngày sau trồng (hoặc ngày theo dõi)
  final double? matDo, chePhu;
  final int soCay;
  final String trangThai;
  const NgayDo(this.ngay, this.x, this.matDo, this.chePhu, this.soCay,
      this.trangThai);
}

/// Mốc ngày 0 của trục hoành: ngày trồng, nếu chưa nhập thì ngày đo đầu.
DateTime _moc(KhuVuc kv, List<DiemDienBien> ds) {
  final t = kv.ngayTrong ?? ds.first.thoiDiem;
  return DateTime(t.year, t.month, t.day);
}

/// Tên trục hoành của biểu đồ.
String nhanTrucNgay(KhuVuc kv) =>
    kv.ngayTrong != null ? 'Ngày sau trồng' : 'Ngày theo dõi';

/// Gộp các lần đo theo ngày (ds đã sắp xếp cũ trước).
List<NgayDo> gopTheoNgay(List<DiemDienBien> ds, KhuVuc kv) {
  if (ds.isEmpty) return [];
  final moc = _moc(kv, ds);
  final nhom = <DateTime, List<DiemDienBien>>{};
  for (final d in ds) {
    final k = DateTime(d.thoiDiem.year, d.thoiDiem.month, d.thoiDiem.day);
    nhom.putIfAbsent(k, () => []).add(d);
  }
  final kq = <NgayDo>[];
  for (final e in nhom.entries) {
    final md = e.value.where((d) => d.matDo != null).map((d) => d.matDo!);
    final cp = e.value.where((d) => d.doChePhu != null).map((d) => d.doChePhu!);
    final mdTb = md.isEmpty ? null : md.reduce((a, b) => a + b) / md.length;
    final cpTb = cp.isEmpty ? null : cp.reduce((a, b) => a + b) / cp.length;
    final soCay =
        (e.value.map((d) => d.soCay).reduce((a, b) => a + b) / e.value.length)
            .round();
    final String tt;
    if (mdTb == null) {
      tt = e.value.last.trangThai;
    } else if (mdTb < kv.matDoMin) {
      tt = 'thua';
    } else if (mdTb > kv.matDoMax) {
      tt = 'day';
    } else {
      tt = 'dat';
    }
    kq.add(NgayDo(e.key, e.key.difference(moc).inDays.toDouble(), mdTb, cpTb,
        soCay, tt));
  }
  kq.sort((a, b) => a.ngay.compareTo(b.ngay));
  return kq;
}

/// "ngày 19" nếu có ngày trồng, ngược lại "ngày 13/10".
String tenNgay(KhuVuc kv, NgayDo d) => kv.ngayTrong != null
    ? 'ngày ${d.x.toStringAsFixed(0)}'
    : 'ngày ${d.ngay.day}/${d.ngay.month}';

/// Biểu đồ mật độ theo ngày, điểm ngoài ngưỡng được đánh dấu.
Widget bieuDoMatDo(KhuVuc kv, List<NgayDo> ngay,
    {String thongBaoTrong =
        'Cần ít nhất hai lần đo khu vực này\nthì mới vẽ được biểu đồ'}) {
  final co = ngay.where((d) => d.matDo != null).toList();
  return BieuDoDuong(
    diem: co
        .map((d) => DiemBieuDo(
              d.x,
              d.matDo!,
              Mau.theoTrangThai(d.trangThai),
              noiBat: d.trangThai == 'thua' || d.trangThai == 'day',
            ))
        .toList(),
    daiMin: kv.matDoMin,
    daiMax: kv.matDoMax,
    donVi: 'cây/m²',
    chuThichDuong: 'Mật độ',
    nhanTrucX: nhanTrucNgay(kv),
    thongBaoTrong: thongBaoTrong,
  );
}

Widget bieuDoChePhu(KhuVuc kv, List<NgayDo> ngay,
    {String thongBaoTrong =
        'Cần ít nhất hai lần đo khu vực này\nthì mới vẽ được biểu đồ'}) {
  final co = ngay.where((d) => d.chePhu != null).toList();
  return BieuDoDuong(
    diem: co.map((d) => DiemBieuDo(d.x, d.chePhu!, Mau.laGia)).toList(),
    donVi: '%',
    chuThichDuong: 'Độ che phủ',
    nhanTrucX: nhanTrucNgay(kv),
    thongBaoTrong: thongBaoTrong,
  );
}

/// Nhận xét xu hướng bằng lời, thay vì bắt người dùng tự đọc biểu đồ.
String? xuHuongMatDo(List<DiemDienBien> tatCa) {
  final ds = tatCa.where((d) => d.matDo != null).toList();
  if (ds.length < 2) return null;
  final lech = ds.last.matDo! - ds.first.matDo!;
  final ngay = ds.last.thoiDiem.difference(ds.first.thoiDiem).inDays;
  final trongBaoLau = ngay > 0 ? ' trong $ngay ngày' : '';
  if (lech.abs() < 1.5) {
    return 'Mật độ giữ ổn định qua ${ds.length} lần đo.';
  }
  if (lech < 0) {
    return 'Mật độ giảm ${lech.abs().toStringAsFixed(0)} cây/m²$trongBaoLau. '
        'Có thể do cây chết hoặc đã nhổ bớt.';
  }
  return 'Mật độ tăng ${lech.toStringAsFixed(0)} cây/m²$trongBaoLau. '
      'Có thể do đã dặm thêm cây.';
}

String? xuHuongChePhu(List<DiemDienBien> tatCa) {
  final ds = tatCa.where((d) => d.doChePhu != null).toList();
  if (ds.length < 2) return null;
  final lech = ds.last.doChePhu! - ds.first.doChePhu!;
  final ngay = ds.last.thoiDiem.difference(ds.first.thoiDiem).inDays;
  final trongBaoLau = ngay > 0 ? ' trong $ngay ngày' : '';
  if (lech.abs() < 2) {
    return 'Độ che phủ gần như không đổi$trongBaoLau.';
  }
  if (lech > 0) {
    return 'Độ che phủ tăng ${lech.toStringAsFixed(0)}%$trongBaoLau — '
        'cây đang lớn, tán lá rộng dần.';
  }
  return 'Độ che phủ giảm ${lech.abs().toStringAsFixed(0)}%$trongBaoLau. '
      'Kiểm tra xem cây có bị héo, sâu bệnh hoặc đã thu hoạch bớt không.';
}

/// Ô nhận xét có biểu tượng xu hướng.
class NhanXet extends StatelessWidget {
  final String s;
  final IconData icon;
  const NhanXet(this.s, {super.key, this.icon = Icons.trending_up_rounded});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Mau.laNhat.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(Bo.vua)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 21, color: Mau.laGia),
            const SizedBox(width: 11),
            Expanded(child: Text(s, style: Chu.than.copyWith(fontSize: 15))),
          ],
        ),
      );
}

/// Thẻ tình trạng mật độ hiện tại, ví dụ:
/// "Quá thưa — Từ ngày 19 (16,7 thấp hơn ngưỡng 18). Gợi ý trồng dặm."
class TheTinhTrang extends StatelessWidget {
  final KhuVuc kv;
  final List<NgayDo> ngay; // toàn bộ, không lọc theo khoảng thời gian

  const TheTinhTrang({super.key, required this.kv, required this.ngay});

  @override
  Widget build(BuildContext context) {
    final co = ngay.where((d) => d.matDo != null).toList();
    if (co.isEmpty) return const SizedBox.shrink();
    final cuoi = co.last;
    final tt = cuoi.trangThai;

    // ngày đầu tiên của chuỗi ngày liên tiếp cùng trạng thái tính tới nay
    var dau = cuoi;
    for (var i = co.length - 1; i >= 0 && co[i].trangThai == tt; i--) {
      dau = co[i];
    }
    final md = soVN(cuoi.matDo!);
    final (String tieuDe, String noiDung) = switch (tt) {
      'thua' => (
          'Quá thưa',
          'Từ ${tenNgay(kv, dau)} ($md thấp hơn ngưỡng '
              '${soGon(kv.matDoMin)}). Gợi ý trồng dặm.'
        ),
      'day' => (
          'Quá dày',
          'Từ ${tenNgay(kv, dau)} ($md cao hơn ngưỡng '
              '${soGon(kv.matDoMax)}). Gợi ý tỉa bớt cho cây đủ chỗ lớn.'
        ),
      _ => (
          'Phù hợp',
          'Mật độ $md cây/m² nằm trong ngưỡng '
              '${soGon(kv.matDoMin)}–${soGon(kv.matDoMax)}.'
        ),
    };
    final mau = Mau.theoTrangThai(tt);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Mau.nenTrangThai(tt),
        borderRadius: BorderRadius.circular(Bo.vua),
        border: Border.all(color: mau.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: mau,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
                tt == 'dat'
                    ? Icons.check_rounded
                    : Icons.warning_amber_rounded,
                color: Colors.white,
                size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tieuDe,
                    style: Chu.nhan.copyWith(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Color.lerp(mau, Colors.black, 0.25))),
                const SizedBox(height: 3),
                Text(noiDung, style: Chu.than.copyWith(fontSize: 14.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
