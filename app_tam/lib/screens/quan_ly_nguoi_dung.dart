import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/chung.dart';

/// Quản lý tài khoản người dùng (chỉ tài khoản quản lý).
///
/// Ai đăng nhập bằng Google cũng có tài khoản, là chủ vườn của mình.
/// Hai vai trò:
///   Quản lý    — thêm phần quản lý người dùng, loại cây và ngưỡng mật độ
///   Người dùng — dùng app bình thường với vườn của mình
class ManHinhQuanLyNguoiDung extends StatefulWidget {
  const ManHinhQuanLyNguoiDung({super.key});
  @override
  State<ManHinhQuanLyNguoiDung> createState() => _ManHinhQuanLyNguoiDungState();
}

class _ManHinhQuanLyNguoiDungState extends State<ManHinhQuanLyNguoiDung> {
  List<NguoiDung>? _ds;

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    try {
      final ds = await ApiService.layNguoiDung();
      if (mounted) setState(() => _ds = ds);
    } catch (e) {
      if (mounted) {
        setState(() => _ds = []);
        baoLoi(context, e);
      }
    }
  }

  Future<void> _mo([NguoiDung? nd]) async {
    final daLuu = await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => _ManHinhSuaNguoiDung(nguoiDung: nd)));
    if (daLuu == true) _tai();
  }

  @override
  Widget build(BuildContext context) {
    final ds = _ds;
    return Scaffold(
      appBar: AppBar(title: const Text('Người dùng')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _mo(),
        backgroundColor: Mau.laGia,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_rounded),
        label: const Text('Thêm người'),
      ),
      body: ds == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _tai,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                children: ds.map(_dong).toList(),
              ),
            ),
    );
  }

  Widget _dong(NguoiDung nd) {
    final laToi = nd.id == ApiService.toi?.id;
    return Opacity(
      opacity: nd.dangHoatDong ? 1 : 0.55,
      child: Padding(
        padding: const EdgeInsets.only(bottom: KC.m),
        child: TheMem(
          onTap: () => _mo(nd),
          bo: Bo.vua,
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: nd.laQuanLy ? Mau.laGia : Mau.nenSau,
                foregroundImage:
                    (nd.anh ?? '').isEmpty ? null : NetworkImage(nd.anh!),
                child: Text(
                  nd.hoTen.isEmpty ? '?' : nd.hoTen.trim().split(' ').last[0],
                  style: TextStyle(
                      fontFamily: Chu.font,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: nd.laQuanLy ? Colors.white : Mau.chu),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${nd.hoTen}${laToi ? ' (bạn)' : ''}',
                        style: Chu.nhan),
                    Text(
                        '${nd.laGoogle ? 'Google · ' : ''}${nd.email ?? '@${nd.tenDangNhap}'}',
                        style: Chu.phu,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text('${nd.soVuon} vườn · ${nd.soLanDo} lần đo',
                        style: Chu.phu),
                  ],
                ),
              ),
              if (!nd.dangHoatDong)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: NhanMau('Đã khoá', Mau.chuNhat),
                ),
              NhanMau(nd.tenVaiTro, nd.laQuanLy ? Mau.laGia : Mau.datBazan),
              const Icon(Icons.chevron_right_rounded, color: Mau.chuNhat),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManHinhSuaNguoiDung extends StatefulWidget {
  final NguoiDung? nguoiDung;
  const _ManHinhSuaNguoiDung({this.nguoiDung});

  @override
  State<_ManHinhSuaNguoiDung> createState() => _ManHinhSuaNguoiDungState();
}

class _ManHinhSuaNguoiDungState extends State<_ManHinhSuaNguoiDung> {
  final _oTen = TextEditingController();
  final _oHoTen = TextEditingController();
  final _oMatKhau = TextEditingController();
  String _vaiTro = 'nguoi_dung';
  bool _hoatDong = true;
  bool _dangLuu = false;

  bool get _laSua => widget.nguoiDung != null;
  bool get _laToi => widget.nguoiDung?.id == ApiService.toi?.id;

  @override
  void initState() {
    super.initState();
    final nd = widget.nguoiDung;
    if (nd != null) {
      _oTen.text = nd.tenDangNhap;
      _oHoTen.text = nd.hoTen;
      _vaiTro = nd.vaiTro;
      _hoatDong = nd.dangHoatDong;
    }
  }

  @override
  void dispose() {
    _oTen.dispose();
    _oHoTen.dispose();
    _oMatKhau.dispose();
    super.dispose();
  }

  Future<void> _luu() async {
    if (_oHoTen.text.trim().isEmpty) {
      baoLoi(context, 'Chưa nhập họ tên');
      return;
    }
    if (!_laSua && _oMatKhau.text.length < 6) {
      baoLoi(context, 'Mật khẩu phải có ít nhất 6 ký tự');
      return;
    }
    setState(() => _dangLuu = true);
    try {
      if (_laSua) {
        await ApiService.suaNguoiDung(
          widget.nguoiDung!.id,
          hoTen: _oHoTen.text,
          vaiTro: _vaiTro,
          dangHoatDong: _hoatDong,
          matKhau: _oMatKhau.text.isEmpty ? null : _oMatKhau.text,
        );
        // tự sửa vai trò của mình thì cập nhật lại quyền trên app
        if (_laToi) await ApiService.layToi();
      } else {
        await ApiService.themNguoiDung(
          tenDangNhap: _oTen.text,
          matKhau: _oMatKhau.text,
          hoTen: _oHoTen.text,
          vaiTro: _vaiTro,
        );
      }
      if (!mounted) return;
      baoXong(context, _laSua ? 'Đã lưu thay đổi' : 'Đã tạo tài khoản');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    } finally {
      if (mounted) setState(() => _dangLuu = false);
    }
  }

  Future<void> _xoa() async {
    final nd = widget.nguoiDung!;
    final dongY = await xacNhan(context,
        tieuDe: 'Xoá tài khoản ${nd.tenDangNhap}?',
        noiDung: nd.soLanDo > 0
            ? 'Người này đã có ${nd.soLanDo} lần đo nên không xoá được. '
                'Hãy khoá tài khoản để giữ lại lịch sử.'
            : 'Tài khoản sẽ bị xoá hẳn.',
        nutDongY: 'Xoá',
        nguyHiem: true);
    if (!dongY || !mounted) return;
    try {
      await ApiService.xoaNguoiDung(nd.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_laSua ? 'Sửa tài khoản' : 'Thêm tài khoản'),
        actions: [
          if (_laSua && !_laToi)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Xoá',
              onPressed: _xoa,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
        children: [
          TextField(
            controller: _oTen,
            enabled: !_laSua,
            style: Chu.than,
            autocorrect: false,
            decoration: oNhap('Tên đăng nhập',
                icon: Icons.alternate_email_rounded,
                chuThich: _laSua
                    ? 'Không đổi được tên đăng nhập'
                    : 'Chữ không dấu, số, dấu chấm hoặc gạch dưới. '
                        'Ví dụ: toan, tien.le'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _oHoTen,
            style: Chu.than,
            textCapitalization: TextCapitalization.words,
            decoration: oNhap('Họ tên', icon: Icons.badge_rounded),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _oMatKhau,
            style: Chu.than,
            obscureText: true,
            decoration: oNhap(
              _laSua ? 'Đặt lại mật khẩu' : 'Mật khẩu',
              icon: Icons.lock_outline_rounded,
              chuThich: _laSua
                  ? 'Để trống nếu không đổi. Đặt lại sẽ đăng xuất người này '
                      'khỏi mọi điện thoại.'
                  : 'Ít nhất 6 ký tự',
            ),
          ),
          const TieuDeMuc('Vai trò'),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                  value: 'nguoi_dung',
                  label: Text('Người dùng'),
                  icon: Icon(Icons.person_outline_rounded)),
              ButtonSegment(
                  value: 'quan_ly',
                  label: Text('Quản lý'),
                  icon: Icon(Icons.admin_panel_settings_rounded)),
            ],
            selected: {_vaiTro},
            onSelectionChanged: (s) => setState(() => _vaiTro = s.first),
          ),
          const SizedBox(height: 8),
          Text(
            _vaiTro == 'quan_ly'
                ? 'Quản lý người dùng, loại cây, khu vực và xoá mọi lần đo.'
                : 'Đo và xem số liệu. Chỉ xoá được lần đo của chính mình.',
            style: Chu.phu,
          ),
          if (_laSua && !_laToi) ...[
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _hoatDong,
              activeColor: Mau.laGia,
              onChanged: (v) => setState(() => _hoatDong = v),
              title: const Text('Cho phép đăng nhập', style: Chu.than),
              subtitle: const Text(
                  'Tắt để khoá tài khoản. Lịch sử đo của người này vẫn giữ.',
                  style: Chu.phu),
            ),
          ],
          const SizedBox(height: 26),
          FilledButton(
            onPressed: _dangLuu ? null : _luu,
            child: Text(_dangLuu ? 'Đang lưu...' : 'Lưu'),
          ),
        ],
      ),
    );
  }
}
