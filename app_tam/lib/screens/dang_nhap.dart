import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../khung_chinh.dart';
import '../theme.dart';
import '../widgets/chung.dart';

/// Màn hình đăng nhập. Địa chỉ máy chủ cũng chỉnh ở đây, vì chưa nối
/// được máy chủ thì không đăng nhập được.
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
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(context,
          MaterialPageRoute(builder: (_) => const KhungChinh()), (_) => false);
    } on ApiLoi catch (e) {
      setState(() => _loi = e.noiDung);
    } catch (_) {
      setState(() => _loi = 'Không kết nối được máy chủ ${ApiService.diaChi}. '
          'Kiểm tra máy chủ đã bật và điện thoại cùng Wi-Fi với máy tính.');
    } finally {
      if (mounted) setState(() => _dangGui = false);
    }
  }

  Future<void> _doiMayChu() async {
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
                  Icon(ketNoi! ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                      color: ketNoi! ? Mau.laNon : Mau.datBazan),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        ketNoi! ? 'Kết nối được' : 'Không kết nối được',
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
    if (mounted) setState(() {});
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
                    const SizedBox(height: 18),
                    TextField(
                      controller: _oTen,
                      style: Chu.than,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: oNhap('Tên đăng nhập',
                          icon: Icons.person_rounded),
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
                          onPressed: () =>
                              setState(() => _anMatKhau = !_anMatKhau),
                        ),
                      ),
                    ),
                    if (_loi != null) ...[
                      const SizedBox(height: 14),
                      Container(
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
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _dangGui ? null : _dangNhap,
                      child: _dangGui
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: Colors.white))
                          : const Text('Đăng nhập'),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Chưa có tài khoản? Nhờ người quản lý tạo cho bạn.',
                      style: Chu.phu,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
            child: TheMem(
              bo: Bo.vua,
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: Mau.laNhat,
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.dns_rounded, color: Mau.laGia),
                ),
                title: const Text('Máy chủ', style: Chu.nhan),
                subtitle: Text(ApiService.diaChi, style: Chu.phu),
                trailing: TextButton(
                    onPressed: _doiMayChu, child: const Text('Đổi')),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
