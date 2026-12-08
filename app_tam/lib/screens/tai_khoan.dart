import 'package:flutter/material.dart';

import '../api.dart';
import '../khung_chinh.dart';
import '../theme.dart';
import '../widgets/chung.dart';
import 'cai_dat.dart';
import 'dang_nhap.dart';
import 'huong_dan.dart';
import 'mo_hinh_ai.dart';
import 'quan_ly_loai_rau.dart';
import 'quan_ly_nguoi_dung.dart';
import 'vuon.dart';

/// Tab Cài đặt: thông tin người dùng, cài đặt đo, phần quản lý (chỉ
/// tài khoản quản lý thấy), đổi mật khẩu, đăng xuất.
class ManHinhTaiKhoan extends StatefulWidget {
  const ManHinhTaiKhoan({super.key});
  @override
  State<ManHinhTaiKhoan> createState() => _ManHinhTaiKhoanState();
}

class _ManHinhTaiKhoanState extends State<ManHinhTaiKhoan> {
  CaiDat? _caiDat;

  @override
  void initState() {
    super.initState();
    _taiCaiDat();
  }

  Future<void> _taiCaiDat() async {
    final cd = await CaiDat.doc();
    if (mounted) setState(() => _caiDat = cd);
  }

  Future<void> _dangXuat() async {
    final dongY = await xacNhan(context,
        tieuDe: 'Đăng xuất?',
        noiDung: 'Lần sau mở app sẽ phải đăng nhập lại.',
        nutDongY: 'Đăng xuất');
    if (!dongY) return;
    await ApiService.dangXuat();
    await dangXuatGoogle();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const ManHinhDangNhap()), (_) => false);
  }

  Future<void> _doiMatKhau() async {
    final cu = TextEditingController();
    final moi = TextEditingController();
    final lai = TextEditingController();
    final dongY = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Đổi mật khẩu'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: cu,
                  obscureText: true,
                  decoration: oNhap('Mật khẩu hiện tại')),
              const SizedBox(height: 10),
              TextField(
                  controller: moi,
                  obscureText: true,
                  decoration: oNhap('Mật khẩu mới', chuThich: 'Ít nhất 6 ký tự')),
              const SizedBox(height: 10),
              TextField(
                  controller: lai,
                  obscureText: true,
                  decoration: oNhap('Nhập lại mật khẩu mới')),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Huỷ')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Đổi')),
        ],
      ),
    );
    if (dongY != true || !mounted) return;
    if (moi.text != lai.text) {
      baoLoi(context, 'Hai lần nhập mật khẩu mới không giống nhau');
      return;
    }
    try {
      await ApiService.doiMatKhau(cu.text, moi.text);
      // Máy chủ đã đăng xuất mọi thiết bị, kể cả máy này.
      await ApiService.dangXuat();
      if (!mounted) return;
      baoXong(context, 'Đã đổi mật khẩu. Đăng nhập lại bằng mật khẩu mới.');
      Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const ManHinhDangNhap()),
          (_) => false);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final toi = ApiService.toi;
    final ql = ApiService.laQuanLy;

    return Scaffold(
      appBar: AppBar(toolbarHeight: 68, title: const Text('Cài đặt')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 30),
        children: [
          // --- người dùng ---
          Container(
            decoration: BoxDecoration(
              gradient: Mau.gradientLa,
              borderRadius: BorderRadius.circular(Bo.lon),
              boxShadow: Bong.noi,
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -30,
                  top: -40,
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        alignment: Alignment.center,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.4),
                              width: 1.5),
                        ),
                        child: (toi?.anh ?? '').isNotEmpty
                            ? Image.network(toi!.anh!,
                                width: 60, height: 60, fit: BoxFit.cover)
                            : Text(
                          (toi == null || toi.hoTen.trim().isEmpty)
                              ? '?'
                              : toi.hoTen.trim().split(' ').last[0],
                          style: const TextStyle(
                              fontFamily: Chu.font,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(toi?.hoTen ?? '',
                                style: const TextStyle(
                                    fontFamily: Chu.font,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white)),
                            const SizedBox(height: 2),
                            Text(
                                toi?.email ?? '@${toi?.tenDangNhap ?? ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontFamily: Chu.font,
                                    fontSize: 14,
                                    color: Colors.white70)),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(toi?.tenVaiTro ?? '',
                                  style: const TextStyle(
                                      fontFamily: Chu.font,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // --- vườn ---
          const TieuDeMuc('Vườn của tôi'),
          _nhom([
            _muc(Icons.yard_rounded, 'Vườn và khu vực',
                'Thêm, sửa, xoá vườn và các khu vực trong vườn', () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ManHinhVuon()));
              if (context.mounted) KhungChinh.cua(context)?.duLieuDaDoi();
            }),
          ]),

          // --- đo ---
          const TieuDeMuc('Đo'),
          _nhom([
            _muc(
              Icons.straighten_rounded,
              'Cách tính diện tích',
              _caiDat?.moTa ?? '',
              () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ManHinhCaiDatDo()));
                _taiCaiDat();
              },
            ),
            _muc(
              Icons.tune_rounded,
              'Ngưỡng tin cậy',
              _caiDat == null ? '' : _caiDat!.tinCay.toStringAsFixed(2),
              () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ManHinhTinCay()));
                _taiCaiDat();
              },
            ),
            _muc(Icons.memory_rounded, 'Mô hình AI',
                'Bộ dữ liệu, loại cây nhận ra được, độ chính xác', () {
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ManHinhMoHinhAI()));
            }),
          ]),

          // --- quản lý ---
          if (ql) ...[
            const TieuDeMuc('Quản lý'),
            _nhom([
              _muc(Icons.group_rounded, 'Người dùng',
                  'Xem tài khoản, phân quyền, khoá', () {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ManHinhQuanLyNguoiDung()));
              }),
              _muc(Icons.eco_rounded, 'Loại cây và ngưỡng mật độ',
                  'Khoảng mật độ hợp lý để cảnh báo dày / thưa', () async {
                await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ManHinhQuanLyLoaiRau()));
                if (context.mounted) KhungChinh.cua(context)?.duLieuDaDoi();
              }),
            ]),
          ],

          // --- tài khoản ---
          const TieuDeMuc('Tài khoản'),
          _nhom([
            if (toi?.coMatKhau ?? false)
              _muc(Icons.lock_reset_rounded, 'Đổi mật khẩu',
                  'Sẽ phải đăng nhập lại', _doiMatKhau),
            _muc(Icons.settings_ethernet_rounded, 'Kết nối máy chủ',
                'Chạm để xem hoặc đổi địa chỉ', () async {
              await moDoiMayChu(context);
              if (mounted) setState(() {});
            }),
            _muc(Icons.menu_book_rounded, 'Hướng dẫn sử dụng',
                'Cách chụp và đọc kết quả', () {
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ManHinhHuongDan()));
            }),
          ]),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _dangXuat,
            style: OutlinedButton.styleFrom(
              foregroundColor: Mau.datBazan,
              side: BorderSide(color: Mau.datBazan.withValues(alpha: 0.4)),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Đăng xuất'),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'Đếm thân, lá · Đồ án chuyên ngành\n'
              'Khoa Công nghệ Thông tin — Trường Đại học Đà Lạt',
              style: Chu.phu,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  /// Gom các mục vào một thẻ, ngăn bằng đường kẻ mảnh.
  Widget _nhom(List<Widget> muc) => TheMem(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (var i = 0; i < muc.length; i++) ...[
              if (i > 0) const Divider(height: 1, indent: 70, endIndent: 16),
              muc[i],
            ],
          ],
        ),
      );

  Widget _muc(IconData icon, String tieuDe, String phu, VoidCallback? onTap) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Mau.laNhat,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Mau.laGia, size: 22),
        ),
        title: Text(tieuDe, style: Chu.nhan.copyWith(fontSize: 15.5)),
        subtitle: phu.isEmpty ? null : Text(phu, style: Chu.phu),
        trailing: onTap == null
            ? null
            : const Icon(Icons.chevron_right_rounded, color: Mau.chuNhat),
        onTap: onTap,
      );
}
