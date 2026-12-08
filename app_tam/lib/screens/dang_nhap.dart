import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../api.dart';
import '../khung_chinh.dart';
import '../theme.dart';
import '../widgets/chung.dart';

bool _daKhoiTaoGoogle = false;

/// Đăng xuất khỏi Google trên máy để lần sau chọn được tài khoản khác.
Future<void> dangXuatGoogle() async {
  if (!_daKhoiTaoGoogle) return;
  try {
    await GoogleSignIn.instance.signOut();
  } catch (_) {}
}

/// Hộp sửa địa chỉ máy chủ, dùng ở màn hình đăng nhập và Cài đặt.
Future<void> moDoiMayChu(BuildContext context) async {
  final o = TextEditingController(text: ApiService.diaChi);
  bool? ketNoi;
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, datLai) => AlertDialog(
        title: const Text('Địa chỉ máy chủ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: o,
              keyboardType: TextInputType.url,
              decoration: oNhap('Địa chỉ',
                  goiY: 'http://192.168.1.10:8000',
                  chuThich: 'Chạy lệnh ipconfig trên máy tính, lấy dòng '
                      'IPv4 Address rồi thêm :8000'),
            ),
            if (ketNoi != null) ...[
              const SizedBox(height: 10),
              Row(children: [
                Icon(
                    ketNoi! ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                    color: ketNoi! ? Mau.laNon : Mau.datBazan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(ketNoi! ? 'Kết nối được' : 'Không kết nối được',
                      style: Chu.than),
                ),
              ]),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await ApiService.luuDiaChi(o.text);
              final ok = await ApiService.kiemTraKetNoi();
              datLai(() => ketNoi = ok);
            },
            child: const Text('Thử kết nối'),
          ),
          TextButton(
            onPressed: () async {
              await ApiService.luuDiaChi(o.text);
              if (c.mounted) Navigator.pop(c);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    ),
  );
}

/// Màn hình đăng nhập. Cách chính là tài khoản Google: tài khoản nào cũng
/// vào được, lần đầu máy chủ tự tạo tài khoản kèm một vườn trống.
/// Tên đăng nhập + mật khẩu vẫn giữ cho tài khoản admin.
/// Địa chỉ máy chủ ẩn sau biểu tượng ở góc trên để không lộ khi demo.
class ManHinhDangNhap extends StatefulWidget {
  /// true khi bị đưa về đây vì phiên đăng nhập đã hết.
  final bool hetPhien;
  const ManHinhDangNhap({super.key, this.hetPhien = false});

  @override
  State<ManHinhDangNhap> createState() => _ManHinhDangNhapState();
}

class _ManHinhDangNhapState extends State<ManHinhDangNhap> {
  final _oTen = TextEditingController();
  final _oMatKhau = TextEditingController();
  bool _anMatKhau = true;
  bool _dangGui = false;
  bool _hienMatKhau = false;
  String? _loi;

  @override
  void initState() {
    super.initState();
    if (widget.hetPhien) {
      _loi = 'Phiên đăng nhập đã hết hoặc tài khoản đã thay đổi. '
          'Hãy đăng nhập lại.';
    }
  }

  @override
  void dispose() {
    _oTen.dispose();
    _oMatKhau.dispose();
    super.dispose();
  }

  Future<void> _dangNhap() async {
    if (_oTen.text.trim().isEmpty || _oMatKhau.text.isEmpty) {
      setState(() => _loi = 'Nhập tên đăng nhập và mật khẩu');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _dangGui = true;
      _loi = null;
    });
    try {
      await ApiService.dangNhap(_oTen.text, _oMatKhau.text);
      if (mounted) _vaoApp();
    } on ApiLoi catch (e) {
      setState(() => _loi = e.noiDung);
    } catch (_) {
      setState(() => _loi = 'Không kết nối được máy chủ. Kiểm tra máy chủ '
          'đã bật và điện thoại cùng Wi-Fi với máy tính.');
    } finally {
      if (mounted) setState(() => _dangGui = false);
    }
  }

  void _vaoApp() => Navigator.pushAndRemoveUntil(context,
      MaterialPageRoute(builder: (_) => const KhungChinh()), (_) => false);

  Future<void> _dangNhapGoogle() async {
    setState(() {
      _dangGui = true;
      _loi = null;
    });
    try {
      final ma = await ApiService.layMaGoogle();
      if (ma.isEmpty) {
        setState(() => _loi = 'Máy chủ chưa bật đăng nhập Google. '
            'Dùng tên đăng nhập và mật khẩu bên dưới.');
        return;
      }
      final g = GoogleSignIn.instance;
      if (!_daKhoiTaoGoogle) {
        await g.initialize(serverClientId: ma);
        _daKhoiTaoGoogle = true;
      }
      final tk = await g.authenticate();
      final idToken = tk.authentication.idToken;
      if (idToken == null) {
        setState(() => _loi = 'Google không trả về mã xác nhận, thử lại.');
        return;
      }
      await ApiService.dangNhapGoogle(idToken);
      if (mounted) _vaoApp();
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled && mounted) {
        setState(() => _loi = 'Không đăng nhập được Google '
            '(${e.description ?? e.code.name}).');
      }
    } on ApiLoi catch (e) {
      setState(() => _loi = e.noiDung);
    } catch (_) {
      setState(() => _loi = 'Không kết nối được máy chủ. Kiểm tra máy chủ '
          'đã bật và điện thoại cùng Wi-Fi với máy tính.');
    } finally {
      if (mounted) setState(() => _dangGui = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tren = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // --- đầu trang: nền xanh rêu, hoạ tiết vòng tròn ---
          Container(
            height: 250 + tren,
            decoration: const BoxDecoration(
              gradient: Mau.gradientLa,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -50,
                  top: -30,
                  child: Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                Positioned(
                  left: -40,
                  bottom: -60,
                  child: Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Mau.laNon.withValues(alpha: 0.18),
                    ),
                  ),
                ),
                Positioned(
                  top: tren + 6,
                  right: 8,
                  child: IconButton(
                    tooltip: 'Cài đặt kết nối',
                    onPressed: () => moDoiMayChu(context),
                    icon: Icon(Icons.settings_ethernet_rounded,
                        color: Colors.white.withValues(alpha: 0.75), size: 24),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(24, tren + 36, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 1.5),
                        ),
                        child: const Icon(Icons.grass_rounded,
                            color: Colors.white, size: 38),
                      ),
                      const SizedBox(height: 20),
                      const Text('Đếm thân, lá',
                          style: TextStyle(
                              fontFamily: Chu.font,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                              color: Colors.white)),
                      const SizedBox(height: 6),
                      const Text(
                          'Đếm cây rau và theo dõi mật độ phát triển theo từng khu vực',
                          style: TextStyle(
                              fontFamily: Chu.font,
                              fontSize: 14.5,
                              height: 1.4,
                              color: Colors.white70)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // --- thẻ đăng nhập nổi lên trên đầu trang ---
          Transform.translate(
            offset: const Offset(0, -28),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TheMem(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Đăng nhập', style: Chu.tieuDe),
                    const SizedBox(height: 4),
                    const Text(
                        'Dùng tài khoản Google để bắt đầu. Vườn và số liệu '
                        'của bạn chỉ mình bạn xem được.',
                        style: Chu.phu),
                    const SizedBox(height: 18),
                    _nutGoogle(),
                    if (_loi != null) ...[
                      const SizedBox(height: 14),
                      _hopLoi(),
                    ],
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () =>
                          setState(() => _hienMatKhau = !_hienMatKhau),
                      child: Text(_hienMatKhau
                          ? 'Ẩn đăng nhập bằng mật khẩu'
                          : 'Đăng nhập bằng tên đăng nhập'),
                    ),
                    if (_hienMatKhau) ..._oMatKhauDangNhap(),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
      ),
    );
  }

  Widget _nutGoogle() => OutlinedButton(
        onPressed: _dangGui ? null : _dangNhapGoogle,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(58),
          backgroundColor: Colors.white,
          side: const BorderSide(color: Mau.vien, width: 1.5),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Bo.vua)),
        ),
        child: _dangGui
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5))
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('G',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF4285F4))),
                  SizedBox(width: 12),
                  Text('Đăng nhập bằng Google',
                      style: TextStyle(
                          fontFamily: Chu.font,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Mau.chu)),
                ],
              ),
      );

  Widget _hopLoi() => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Mau.terracottaNhat,
          borderRadius: BorderRadius.circular(Bo.nho),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded,
                color: Mau.datBazan, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_loi!,
                  style: const TextStyle(
                      fontFamily: Chu.font,
                      fontSize: 14.5,
                      color: Color(0xFF8E4A31),
                      height: 1.35)),
            ),
          ],
        ),
      );

  List<Widget> _oMatKhauDangNhap() => [
        const SizedBox(height: 6),
        TextField(
          controller: _oTen,
          style: Chu.than,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          decoration: oNhap('Tên đăng nhập', icon: Icons.person_rounded),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _oMatKhau,
          style: Chu.than,
          obscureText: _anMatKhau,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _dangNhap(),
          decoration: oNhap(
            'Mật khẩu',
            icon: Icons.lock_rounded,
            cuoi: IconButton(
              icon: Icon(
                  _anMatKhau
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  color: Mau.chuNhat),
              onPressed: () => setState(() => _anMatKhau = !_anMatKhau),
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _dangGui ? null : _dangNhap,
          child: const Text('Đăng nhập'),
        ),
      ];
}
