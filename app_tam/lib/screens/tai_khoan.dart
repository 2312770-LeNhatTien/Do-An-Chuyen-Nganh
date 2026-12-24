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

  Future<void> _mo(Widget man) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => man));

  @override
  Widget build(BuildContext context) {
    final cd = _caiDat;
    return Scaffold(
      appBar: AppBar(
          toolbarHeight: 68, titleSpacing: 20, title: const Text('Cài đặt')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
        children: [
          _nguoiDung(),
          const SizedBox(height: KC.xl),
          _nhom([
            _muc(Icons.yard_outlined, 'Vườn và khu vực', onTap: () async {
              await _mo(const ManHinhVuon());
              if (context.mounted) KhungChinh.cua(context)?.duLieuDaDoi();
            }),
          ]),

          const TieuDeMuc('Khi đo'),
          _nhom([
            _muc(Icons.straighten_rounded, 'Cách tính diện tích',
                phu: cd?.moTa, onTap: () async {
              await _mo(const ManHinhCaiDatDo());
              _taiCaiDat();
            }),
            _muc(Icons.tune_rounded, 'Ngưỡng tin cậy',
                giaTri: cd == null ? null : soVN(cd.tinCay, 2), onTap: () async {
              await _mo(const ManHinhTinCay());
              _taiCaiDat();
            }),
            _muc(Icons.memory_rounded, 'Mô hình AI',
                onTap: () => _mo(const ManHinhMoHinhAI())),
            _muc(Icons.menu_book_outlined, 'Hướng dẫn chụp',
                onTap: () => _mo(const ManHinhHuongDan())),
          ]),

          if (ApiService.laQuanLy) ...[
            const TieuDeMuc('Quản lý'),
            _nhom([
              _muc(Icons.group_outlined, 'Người dùng',
                  onTap: () => _mo(const ManHinhQuanLyNguoiDung())),
              _muc(Icons.eco_outlined, 'Loại cây và ngưỡng mật độ',
                  onTap: () async {
                await _mo(const ManHinhQuanLyLoaiRau());
                if (context.mounted) KhungChinh.cua(context)?.duLieuDaDoi();
              }),
            ]),
          ],

          const TieuDeMuc('Tài khoản và kết nối'),
          _nhom([
            _muc(Icons.dns_outlined, 'Máy chủ', phu: ApiService.diaChi,
                onTap: () async {
              await moDoiMayChu(context);
              if (mounted) setState(() {});
            }),
            if (ApiService.toi?.coMatKhau ?? false)
              _muc(Icons.lock_outline_rounded, 'Đổi mật khẩu',
                  onTap: _doiMatKhau),
            _muc(Icons.logout_rounded, 'Đăng xuất',
                mau: Mau.datDam, onTap: _dangXuat),
          ]),
          const SizedBox(height: KC.xl),
          const Text(
            'Đếm thân, lá · Đồ án chuyên ngành\n'
            'Khoa Công nghệ Thông tin, Trường Đại học Đà Lạt',
            style: Chu.phu,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _nguoiDung() {
    final toi = ApiService.toi;
    final ten = toi?.hoTen.trim() ?? '';
    final anh = toi?.anh ?? '';
    return Row(
      children: [
        CircleAvatar(
          radius: 26,
          backgroundColor: Mau.laGia,
          foregroundImage: anh.isEmpty ? null : NetworkImage(anh),
          child: Text(ten.isEmpty ? '?' : ten.split(' ').last[0].toUpperCase(),
              style: Chu.tieuDe.copyWith(color: Colors.white)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ten,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Chu.tieuDe),
              Text(
                  '${toi?.email ?? '@${toi?.tenDangNhap ?? ''}'} · '
                  '${toi?.tenVaiTro ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Chu.phu),
            ],
          ),
        ),
      ],
    );
  }

  /// Gom các mục vào một thẻ, ngăn bằng đường kẻ mảnh.
  Widget _nhom(List<Widget> muc) => TheMem(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (i, m) in muc.indexed) ...[
              if (i > 0) const Divider(height: 1, indent: 54),
              m,
            ],
          ],
        ),
      );

  /// Một dòng cài đặt. [phu] là giá trị dài nằm dưới tên, [giaTri] là giá
  /// trị ngắn nằm bên phải.
  Widget _muc(IconData icon, String ten,
          {String? phu,
          String? giaTri,
          Color? mau,
          required VoidCallback onTap}) =>
      ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
        minTileHeight: 54,
        horizontalTitleGap: 14,
        minLeadingWidth: 24,
        leading: Icon(icon, size: 24, color: mau ?? Mau.laGia),
        title: Text(ten,
            style: Chu.nhan.copyWith(
                fontSize: 15.5, color: mau, fontWeight: FontWeight.w500)),
        subtitle: phu == null ? null : Text(phu, style: Chu.phu),
        trailing: mau != null
            ? null
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (giaTri != null)
                  Text(giaTri, style: Chu.phu.copyWith(fontSize: 15)),
                const Icon(Icons.chevron_right_rounded, color: Mau.chuNhat),
              ]),
        onTap: onTap,
      );
}
