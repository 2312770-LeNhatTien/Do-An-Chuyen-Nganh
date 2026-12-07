import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';

/// Những mảnh giao diện dùng lại ở nhiều màn hình.

/// Báo lỗi ngắn ở đáy màn hình. Lỗi từ máy chủ đã là câu tiếng Việt;
/// lỗi mạng thì đổi thành lời khuyên dễ hiểu.
void baoLoi(BuildContext context, Object loi) {
  final s = '$loi';
  final loiMang = s.contains('SocketException') ||
      s.contains('TimeoutException') ||
      s.contains('ClientException') ||
      s.contains('Connection');
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(loiMang
        ? 'Không kết nối được máy chủ. Kiểm tra máy chủ đã bật và điện '
            'thoại cùng Wi-Fi với máy tính.'
        : s),
    duration: const Duration(seconds: 4),
  ));
}

void baoXong(BuildContext context, String s) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
}

/// Hỏi lại trước khi làm việc không quay lại được (xoá, khoá...).
Future<bool> xacNhan(
  BuildContext context, {
  required String tieuDe,
  required String noiDung,
  String nutDongY = 'Đồng ý',
  bool nguyHiem = false,
}) async {
  final kq = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(tieuDe),
      content: Text(noiDung, style: Chu.than),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Huỷ')),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          style: TextButton.styleFrom(
              foregroundColor: nguyHiem ? Mau.datBazan : Mau.laGia),
          child: Text(nutDongY),
        ),
      ],
    ),
  );
  return kq == true;
}

/// Kiểu ô nhập chung cho mọi biểu mẫu.
InputDecoration oNhap(String nhan,
        {String? goiY, IconData? icon, String? chuThich, Widget? cuoi}) =>
    InputDecoration(
      labelText: nhan,
      hintText: goiY,
      helperText: chuThich,
      helperMaxLines: 3,
      filled: true,
      fillColor: Mau.the,
      labelStyle: const TextStyle(color: Mau.chuNhat),
      prefixIcon: icon == null ? null : Icon(icon, color: Mau.laVua, size: 22),
      suffixIcon: cuoi,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Bo.vua),
        borderSide: const BorderSide(color: Mau.vien),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Bo.vua),
        borderSide: const BorderSide(color: Mau.vien),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Bo.vua),
        borderSide: const BorderSide(color: Mau.laNon, width: 1.8),
      ),
    );

/// Màn hình trống: không có dữ liệu, hoặc tải lỗi.
class TrangTrong extends StatelessWidget {
  final IconData icon;
  final String tieuDe, moTa;
  final Widget? nut;

  const TrangTrong({
    super.key,
    required this.icon,
    required this.tieuDe,
    required this.moTa,
    this.nut,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 60, 32, 30),
      child: Column(
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: const BoxDecoration(
                color: Mau.laNhat, shape: BoxShape.circle),
            child: Icon(icon, size: 44, color: Mau.laVua),
          ),
          const SizedBox(height: 18),
          Text(tieuDe, style: Chu.tieuDe, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(moTa, style: Chu.phu, textAlign: TextAlign.center),
          if (nut != null) ...[
            const SizedBox(height: 20),
            nut!,
          ],
        ],
      ),
    );
  }
}

/// Tiêu đề một mục trong danh sách.
class TieuDeMuc extends StatelessWidget {
  final String s;
  final Widget? benPhai;
  const TieuDeMuc(this.s, {super.key, this.benPhai});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 10),
        child: Row(
          children: [
            Expanded(child: Text(s, style: Chu.tieuDe)),
            if (benPhai != null) benPhai!,
          ],
        ),
      );
}

/// Viên nhãn nhỏ có màu, ví dụ "Trồng dày", "Quản lý", "Đã khoá".
class NhanMau extends StatelessWidget {
  final String s;
  final Color mau;
  final Color? nen;
  const NhanMau(this.s, this.mau, {super.key, this.nen});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: nen ?? mau.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(s,
            style: TextStyle(
                fontFamily: Chu.font,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: mau)),
      );
}

/// Nhãn trạng thái mật độ: Phù hợp / Quá dày / Quá thưa.
class NhanTrangThai extends StatelessWidget {
  final String trangThai;
  const NhanTrangThai(this.trangThai, {super.key});

  @override
  Widget build(BuildContext context) => NhanMau(
        Mau.nhanNgan(trangThai),
        Mau.theoTrangThai(trangThai),
        nen: Mau.nenTrangThai(trangThai),
      );
}

/// Ảnh thu nhỏ từ máy chủ (ảnh kết quả có viền cây), bo góc. Không có ảnh
/// thì hiện ô xanh nhạt có biểu tượng lá.
class AnhThuNho extends StatelessWidget {
  final String? duongDan;
  final double coi;
  final double bo;
  final IconData iconThay;

  const AnhThuNho(
    this.duongDan, {
    super.key,
    this.coi = 56,
    this.bo = 14,
    this.iconThay = Icons.eco_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final thay = Container(
      width: coi,
      height: coi,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE3EDD3), Color(0xFFC9DAA8)],
        ),
        borderRadius: BorderRadius.circular(bo),
      ),
      child: Icon(iconThay, color: Mau.laVua, size: coi * 0.45),
    );
    final dd = duongDan;
    if (dd == null || dd.isEmpty) return thay;
    return ClipRRect(
      borderRadius: BorderRadius.circular(bo),
      child: Image.network(
        ApiService.urlThuNho(dd, rong: (coi * 3).round()),
        width: coi,
        height: coi,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => thay,
        loadingBuilder: (_, con, tienDo) => tienDo == null ? con : thay,
      ),
    );
  }
}

/// Thẻ số liệu: con số lớn, đơn vị, chênh lệch so với lần trước.
class TheSoLieu extends StatelessWidget {
  final String giaTri, nhan;
  final double? chenh;
  final String? donViChenh;
  final Color mauSo;
  final int soLe;

  const TheSoLieu({
    super.key,
    required this.giaTri,
    required this.nhan,
    this.chenh,
    this.donViChenh,
    this.mauSo = Mau.chu,
    this.soLe = 0,
  });

  @override
  Widget build(BuildContext context) {
    final c = chenh;
    return TheMem(
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      bo: Bo.vua,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(giaTri,
                style: Chu.conSo.copyWith(fontSize: 30, color: mauSo)),
          ),
          const SizedBox(height: 4),
          Text(nhan,
              style: Chu.phu.copyWith(fontSize: 12.5, height: 1.25),
              maxLines: 2),
          const SizedBox(height: 6),
          if (c != null)
            Row(
              children: [
                Icon(
                  c > 0
                      ? Icons.arrow_upward_rounded
                      : c < 0
                          ? Icons.arrow_downward_rounded
                          : Icons.remove_rounded,
                  size: 14,
                  color: c > 0
                      ? Mau.laVua
                      : c < 0
                          ? Mau.datBazan
                          : Mau.chuNhat,
                ),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    '${c > 0 ? '+' : ''}${soVN(c, soLe)}${donViChenh ?? ''}',
                    style: TextStyle(
                        fontFamily: Chu.font,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c > 0
                            ? Mau.laVua
                            : c < 0
                                ? Mau.datBazan
                                : Mau.chuNhat),
                  ),
                ),
              ],
            )
          else
            const Text('—', style: Chu.phu),
        ],
      ),
    );
  }
}

/// Thanh chọn dạng viên thuốc (7 ngày / 14 ngày / Cả vụ...).
class ChonDoan<T> extends StatelessWidget {
  final List<(T, String)> muc;
  final T dangChon;
  final ValueChanged<T> onChon;

  const ChonDoan({
    super.key,
    required this.muc,
    required this.dangChon,
    required this.onChon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Mau.nenPhu,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: muc.map((m) {
          final chon = m.$1 == dangChon;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChon(m.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: chon ? Mau.laGia : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: chon ? Bong.mem : null,
                ),
                child: Text(m.$2,
                    style: TextStyle(
                        fontFamily: Chu.font,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: chon ? Colors.white : Mau.chuNhat)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

String haiSo(int n) => n.toString().padLeft(2, '0');

/// 9/10 lúc 08:30
String ngayGio(DateTime t) =>
    '${t.day}/${t.month} lúc ${haiSo(t.hour)}:${haiSo(t.minute)}';

/// 09/10/2026
String ngayDayDu(DateTime t) => '${haiSo(t.day)}/${haiSo(t.month)}/${t.year}';

/// "hôm nay", "hôm qua", "3 ngày trước", hoặc ngày cụ thể.
String baoLau(DateTime t) {
  final homNay = DateTime.now();
  final d = DateTime(homNay.year, homNay.month, homNay.day)
      .difference(DateTime(t.year, t.month, t.day))
      .inDays;
  if (d <= 0) return 'hôm nay';
  if (d == 1) return 'hôm qua';
  if (d < 7) return '$d ngày trước';
  return '${t.day}/${t.month}';
}

/// Đọc số người dùng gõ, chấp nhận cả dấu phẩy thập phân kiểu Việt Nam.
double? docSo(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

/// 12.0 -> "12", 12.5 -> "12.5"
String soGon(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Số kiểu Việt Nam: 15.0 -> "15,0" (soLe = 1)
String soVN(double v, [int soLe = 1]) =>
    v.toStringAsFixed(soLe).replaceAll('.', ',');
