import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';
import 'screens/trang_chu.dart';
import 'screens/dashboard.dart';
import 'screens/lich_su.dart';
import 'screens/thong_bao.dart';
import 'screens/tai_khoan.dart';

/// Khung chính chứa năm màn hình và thanh điều hướng dưới:
/// Trang chủ · Dashboard · Lịch sử · Cảnh báo · Cài đặt.
///
/// Dùng IndexedStack thay vì tạo lại màn hình mỗi lần chuyển tab — giữ
/// nguyên trạng thái cuộn và dữ liệu đã tải, người dùng không phải chờ lại.
class KhungChinh extends StatefulWidget {
  const KhungChinh({super.key});

  @override
  State<KhungChinh> createState() => KhungChinhState();

  /// Cho phép màn hình con chuyển tab, ví dụ từ trang khu vực bấm
  /// "Đo khu vực này" thì nhảy sang Trang chủ.
  ///
  /// Màn hình mở bằng Navigator.push không nằm bên trong KhungChinh (chúng
  /// là route ngang hàng), nên tìm theo cây widget không thấy — khi đó dùng
  /// bản đang hiển thị được ghi lại lúc tạo.
  static KhungChinhState? cua(BuildContext c) =>
      c.findAncestorStateOfType<KhungChinhState>() ?? KhungChinhState._hienTai;
}

class KhungChinhState extends State<KhungChinh> {
  static const tabTrangChu = 0,
      tabDashboard = 1,
      tabLichSu = 2,
      tabCanhBao = 3,
      tabCaiDat = 4;

  int _tab = tabTrangChu;
  int _soCanhBaoMoi = 0;

  final _khoaDo = GlobalKey<TrangChuState>();
  final _khoaDashboard = GlobalKey<ManHinhDashboardState>();
  final _khoaLichSu = GlobalKey<ManHinhLichSuState>();
  final _khoaThongBao = GlobalKey<ManHinhThongBaoState>();

  static KhungChinhState? _hienTai;

  @override
  void initState() {
    super.initState();
    _hienTai = this;
    demCanhBao();
  }

  @override
  void dispose() {
    if (_hienTai == this) _hienTai = null;
    super.dispose();
  }

  Future<void> demCanhBao() async {
    try {
      final ds = await ApiService.layCanhBao(chiChuaXem: true);
      if (mounted) setState(() => _soCanhBaoMoi = ds.length);
    } catch (_) {}
  }

  void chuyenTab(int i) {
    setState(() => _tab = i);
    switch (i) {
      case tabTrangChu:
        _khoaDo.currentState?.taiLai();
      case tabDashboard:
        _khoaDashboard.currentState?.taiLai();
      case tabLichSu:
        _khoaLichSu.currentState?.taiLai();
      case tabCanhBao:
        _khoaThongBao.currentState?.taiLai();
    }
  }

  /// Chọn sẵn khu vực ở Trang chủ rồi chuyển sang đó.
  void doKhuVuc(int khuVucId) {
    chuyenTab(tabTrangChu);
    _khoaDo.currentState?.chonKhuVucTheoId(khuVucId);
  }

  /// Mở Dashboard của một khu vực (từ cảnh báo, từ trang chi tiết...).
  void xemDashboard(int khuVucId) {
    chuyenTab(tabDashboard);
    _khoaDashboard.currentState?.chonKhuVucTheoId(khuVucId);
  }

  /// Gọi sau mỗi lần đo hoặc khi dữ liệu khu vực thay đổi.
  void duLieuDaDoi() {
    _khoaDo.currentState?.taiLai();
    _khoaDashboard.currentState?.taiLai();
    _khoaLichSu.currentState?.taiLai();
    _khoaThongBao.currentState?.taiLai();
    demCanhBao();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          TrangChu(key: _khoaDo),
          ManHinhDashboard(key: _khoaDashboard),
          ManHinhLichSu(key: _khoaLichSu),
          ManHinhThongBao(key: _khoaThongBao),
          const ManHinhTaiKhoan(),
        ],
      ),
      bottomNavigationBar: _ThanhDuoi(
        tabHienTai: _tab,
        soCanhBao: _soCanhBaoMoi,
        onChon: chuyenTab,
      ),
    );
  }
}

/// Thanh điều hướng tự dựng thay vì dùng BottomNavigationBar mặc định.
///
/// Thanh mặc định cao 56px với biểu tượng 24px — ngoài nắng và với tay bẩn
/// thì nhỏ. Thanh này cao 74px, bo góc trên, bóng mềm; mục đang chọn có nền
/// viên thuốc xanh rêu nên nhìn từ xa vẫn rõ đang ở đâu.
class _ThanhDuoi extends StatelessWidget {
  final int tabHienTai;
  final int soCanhBao;
  final ValueChanged<int> onChon;

  const _ThanhDuoi({
    required this.tabHienTai,
    required this.soCanhBao,
    required this.onChon,
  });

  static const _muc = [
    (Icons.home_rounded, Icons.home_rounded, 'Trang chủ'),
    (Icons.insights_rounded, Icons.insights_rounded, 'Dashboard'),
    (Icons.history_rounded, Icons.history_rounded, 'Lịch sử'),
    (Icons.notifications_none_rounded, Icons.notifications_rounded, 'Cảnh báo'),
    (Icons.settings_rounded, Icons.settings_rounded, 'Cài đặt'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Mau.the,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
              color: Color(0x142B3A1E), blurRadius: 24, offset: Offset(0, -6)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 74,
          child: Row(
            children: List.generate(_muc.length, (i) {
              final chon = tabHienTai == i;
              final (iconThuong, iconDam, nhan) = _muc[i];
              return Expanded(
                child: InkWell(
                  onTap: () => onChon(i),
                  borderRadius: BorderRadius.circular(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOut,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 5),
                            decoration: BoxDecoration(
                              color: chon ? Mau.laGia : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              chon ? iconDam : iconThuong,
                              size: 24,
                              color: chon ? Colors.white : Mau.chuNhat,
                            ),
                          ),
                          if (i == KhungChinhState.tabCanhBao && soCanhBao > 0)
                            Positioned(
                              right: 6,
                              top: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Mau.datBazan,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Mau.the, width: 2),
                                ),
                                child: Text(
                                  soCanhBao > 9 ? '9+' : '$soCanhBao',
                                  style: const TextStyle(
                                      fontFamily: Chu.font,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        nhan,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: Chu.font,
                          fontSize: 11.5,
                          fontWeight:
                              chon ? FontWeight.w700 : FontWeight.w500,
                          color: chon ? Mau.laGia : Mau.chuNhat,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
