import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../khung_chinh.dart';
import '../theme.dart';
import '../widgets/chung.dart';
import '../widgets/dong_lan_do.dart';
import 'cai_dat.dart';
import 'dem_truc_tiep.dart';
import 'huong_dan.dart';
import 'ket_qua.dart';
import 'sua_khu_vuc.dart';

/// Trang chủ "Đếm cây": chọn khu vực rồi chọn cách đếm — quét trực
/// tiếp, chọn/chụp ảnh, hoặc chọn video có sẵn.
///
/// Khu vực chọn từ danh sách chứ không gõ tên như trước — gõ sai một chữ
/// là thành khu vực mới, số liệu bị tách làm hai.
class TrangChu extends StatefulWidget {
  const TrangChu({super.key});
  @override
  State<TrangChu> createState() => TrangChuState();
}

class TrangChuState extends State<TrangChu> {
  final _picker = ImagePicker();

  bool _dangXuLy = false;
  bool _laVideo = false;

  List<KhuVuc> _dsKhuVuc = [];
  KhuVuc? _khuVuc;
  bool _khongChonKhuVuc = false;
  List<LanDo> _ganDay = [];
  CaiDat? _caiDat;
  bool _daTai = false;

  @override
  void initState() {
    super.initState();
    taiLai();
  }

  Future<void> taiLai() async {
    final cd = await CaiDat.doc();
    try {
      final ds = await ApiService.layKhuVuc();
      final ganDay = await ApiService.layLichSu(gioiHan: 5);
      final idTruoc = _khuVuc?.id ?? await CaiDat.khuVucLanTruoc();
      if (!mounted) return;
      setState(() {
        _caiDat = cd;
        _dsKhuVuc = ds;
        _ganDay = ganDay;
        _khuVuc = ds.where((k) => k.id == idTruoc).firstOrNull;
        if (_khuVuc == null && !_khongChonKhuVuc && ds.length == 1) {
          _khuVuc = ds.first;
        }
        _daTai = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _caiDat = cd;
        _daTai = true;
      });
      baoLoi(context, e);
    }
  }

  /// Gọi từ trang chi tiết khu vực ("Đo khu vực này").
  Future<void> chonKhuVucTheoId(int id) async {
    final kv = _dsKhuVuc.where((k) => k.id == id).firstOrNull;
    if (kv != null) {
      _chon(kv);
    } else {
      await CaiDat.nhoKhuVuc(id);
      await taiLai();
    }
  }

  void _chon(KhuVuc? kv) {
    setState(() {
      _khuVuc = kv;
      _khongChonKhuVuc = kv == null;
    });
    CaiDat.nhoKhuVuc(kv?.id);
  }

  // -------------------------------------------------------------------
  // ĐO
  // -------------------------------------------------------------------

  /// Chưa chọn khu vực thì hỏi trước, tránh đo xong mới biết lưu nhầm.
  Future<bool> _sanSangDo() async {
    if (_khuVuc != null || _khongChonKhuVuc) return true;
    await _moChonKhuVuc();
    return _khuVuc != null || _khongChonKhuVuc;
  }

  Future<void> _chupAnh(ImageSource nguon) async {
    if (!await _sanSangDo()) return;
    // máy chủ chỉ cần cạnh dài 2048, thu nhỏ trước cho gửi lên nhanh hơn
    final f = await _picker.pickImage(
        source: nguon, imageQuality: 90, maxWidth: 2048, maxHeight: 2048);
    if (f == null) return;

    setState(() {
      _dangXuLy = true;
      _laVideo = false;
    });
    try {
      final cd = await CaiDat.doc();
      final kq = await ApiService.demAnh(
        File(f.path),
        khuVucId: _khuVuc?.id,
        cheDoDienTich: cd.cheDoDienTich,
        chieuCaoNguoi: cd.chieuCao,
        dienTich: cd.dienTich,
        tinCay: cd.tinCay,
      );
      await _moKetQua(kq);
    } catch (e) {
      _baoLoiDo(e);
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Future<void> _quayVideo(ImageSource nguon) async {
    if (!await _sanSangDo()) return;
    final f = await _picker.pickVideo(
      source: nguon,
      maxDuration: const Duration(seconds: 45),
    );
    if (f == null) return;

    setState(() {
      _dangXuLy = true;
      _laVideo = true;
    });
    try {
      final cd = await CaiDat.doc();
      final kq = await ApiService.demVideo(
        File(f.path),
        khuVucId: _khuVuc?.id,
        cheDoDienTich: cd.cheDoDienTich,
        chieuCaoNguoi: cd.chieuCao,
        dienTich: cd.dienTich,
        tinCay: cd.tinCay,
      );
      await _moKetQua(kq);
    } catch (e) {
      _baoLoiDo(e);
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  /// Màn hình camera tự chuyển sang màn hình kết quả khi bấm Dừng,
  /// nên quay về đây là đã xong.
  Future<void> _demTrucTiep() async {
    if (!await _sanSangDo()) return;
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ManHinhDemTrucTiep(khuVuc: _khuVuc)));
    if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
  }

  Future<void> _moKetQua(LanDo kq) async {
    if (!mounted) return;
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => ManHinhKetQua(lanDo: kq)));
    if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
  }

  /// Hiện cả lời khuyên lẫn lỗi thật — lỗi máy chủ và lỗi mạng cần xử lý
  /// khác nhau.
  void _baoLoiDo(Object loi) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Không xử lý được'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loi is! ApiLoi)
                const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: Text(
                    'Kiểm tra máy chủ đã bật chưa, và điện thoại có cùng mạng '
                    'Wi-Fi với máy tính không.',
                    style: Chu.than,
                  ),
                ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Mau.nenPhu,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text('$loi',
                    style: const TextStyle(
                        fontSize: 13.5, color: Mau.chuNhat, height: 1.4)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Đóng')),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------
  // CHỌN KHU VỰC
  // -------------------------------------------------------------------

  Future<void> _moChonKhuVuc() async {
    final chon = await showModalBottomSheet<_LuaChon>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Mau.nen,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (c) => _BangChonKhuVuc(
        ds: _dsKhuVuc,
        dangChon: _khuVuc?.id,
      ),
    );
    if (chon == null || !mounted) return;

    if (chon.themMoi) {
      final moi = await Navigator.push<KhuVuc>(context,
          MaterialPageRoute(builder: (_) => const ManHinhSuaKhuVuc()));
      if (moi == null || !mounted) return;
      await CaiDat.nhoKhuVuc(moi.id);
      _khongChonKhuVuc = false;
      _khuVuc = moi;
      await taiLai();
      if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
      return;
    }
    _chon(chon.khuVuc);
  }

  // -------------------------------------------------------------------
  // GIAO DIỆN
  // -------------------------------------------------------------------

  /// "Chọn/chụp ảnh": hỏi chụp mới hay lấy ảnh có sẵn.
  Future<void> _chonHoacChupAnh() async {
    final nguon = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _TayCam(),
              const SizedBox(height: 14),
              const Text('Chọn/chụp ảnh', style: Chu.tieuDe),
              const SizedBox(height: 4),
              const Text('Chụp thẳng từ trên xuống để đếm chính xác nhất',
                  style: Chu.phu),
              const SizedBox(height: 16),
              _LuaChonNguon(
                icon: Icons.photo_camera_rounded,
                nhan: 'Chụp ảnh',
                phu: 'Mở camera, chụp ảnh mới',
                onTap: () => Navigator.pop(c, ImageSource.camera),
              ),
              const SizedBox(height: 10),
              _LuaChonNguon(
                icon: Icons.photo_library_rounded,
                nhan: 'Ảnh có sẵn',
                phu: 'Chọn ảnh trong thư viện',
                onTap: () => Navigator.pop(c, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (nguon != null) await _chupAnh(nguon);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: const Text('Đếm cây'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline_rounded, size: 26),
            tooltip: 'Hướng dẫn',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ManHinhHuongDan())),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _dangXuLy
          ? _dangCho()
          : RefreshIndicator(onRefresh: taiLai, child: _noiDung()),
    );
  }

  Widget _dangCho() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 104,
                height: 104,
                padding: const EdgeInsets.all(22),
                decoration: const BoxDecoration(
                    color: Mau.laNhat, shape: BoxShape.circle),
                child: const CircularProgressIndicator(
                    strokeWidth: 5, color: Mau.laGia),
              ),
              const SizedBox(height: 30),
              Text(_laVideo ? 'Đang xử lý video' : 'Đang đếm cây',
                  style: Chu.tieuDeLon),
              const SizedBox(height: 10),
              Text(
                _laVideo
                    ? 'Video phải quét qua từng khung hình\nnên mất khoảng một phút'
                    : 'Khoảng năm giây',
                textAlign: TextAlign.center,
                style: Chu.phu,
              ),
            ],
          ),
        ),
      );

  Widget _noiDung() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 28),
      children: [
        _theKhuVuc(),
        const SizedBox(height: KC.l),
        _NutChinh(
          icon: Icons.center_focus_strong_rounded,
          nhan: 'Quét trực tiếp',
          phu: 'Lia camera, thấy số ngay',
          onTap: _demTrucTiep,
        ),
        const SizedBox(height: KC.m),
        Row(
          children: [
            Expanded(
              child: _NutPhu(
                mau: Mau.laVua,
                icon: Icons.add_a_photo_rounded,
                nhan: 'Chọn/chụp ảnh',
                phu: 'Đếm cây, mật độ và bản đồ mật độ',
                onTap: _chonHoacChupAnh,
              ),
            ),
            const SizedBox(width: KC.m),
            Expanded(
              child: _NutPhu(
                mau: Mau.datBazan,
                icon: Icons.video_library_rounded,
                nhan: 'Chọn video',
                phu: 'Đếm cả khu vực',
                onTap: () => _quayVideo(ImageSource.gallery),
              ),
            ),
          ],
        ),
        const SizedBox(height: KC.s),
        _dongCaiDat(),
        if (_ganDay.isNotEmpty) ...[
          TieuDeMuc(
            'Lần đo gần đây',
            benPhai: TextButton(
              onPressed: () => KhungChinh.cua(context)
                  ?.chuyenTab(KhungChinhState.tabLichSu),
              child: const Text('Xem tất cả'),
            ),
          ),
          ..._ganDay.map((l) => DongLanDo(
                l: l,
                onTap: () => _moKetQua(l),
              )),
        ] else if (_daTai)
          _goiYBatDau(),
      ],
    );
  }

  /// Thẻ khu vực đang chọn, có ảnh thu nhỏ lần đo gần nhất. Chạm để đổi.
  Widget _theKhuVuc() {
    final kv = _khuVuc;
    final chuaCo = _daTai && _dsKhuVuc.isEmpty;

    final String tieuDe;
    final String phu;
    if (kv != null) {
      tieuDe = kv.ten;
      phu = '${kv.tenLoaiRau} · vừa ${soGon(kv.matDoMin)}–'
          '${soGon(kv.matDoMax)} cây/m²';
    } else if (_khongChonKhuVuc) {
      tieuDe = 'Không chọn khu vực';
      phu = 'Đo thử, lần đo không gắn với khu vực nào';
    } else if (chuaCo) {
      tieuDe = 'Chưa có khu vực nào';
      phu = ApiService.laQuanLy
          ? 'Chạm để tạo khu vực đầu tiên'
          : 'Nhờ quản lý tạo khu vực, hoặc chạm để đo thử';
    } else {
      tieuDe = 'Chọn khu vực';
      phu = 'Chạm để chọn khu vực sắp đo';
    }

    return TheMem(
      onTap: _moChonKhuVuc,
      bo: Bo.lon,
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      child: Row(
        children: [
          AnhThuNho(kv?.anhDaiDien,
              coi: 62,
              bo: 16,
              iconThay: kv == null ? Icons.grass_rounded : Icons.eco_rounded),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Text('Khu vực đo', style: Chu.phu),
                  if (kv?.trangThaiGanNhat != null) ...[
                    const SizedBox(width: 8),
                    NhanTrangThai(kv!.trangThaiGanNhat!),
                  ],
                ]),
                const SizedBox(height: 2),
                Text(tieuDe,
                    style: Chu.tieuDe.copyWith(fontSize: 20),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(phu, style: Chu.phu, maxLines: 2),
              ],
            ),
          ),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
                color: Mau.nenPhu, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.unfold_more_rounded,
                color: Mau.laGia, size: 22),
          ),
        ],
      ),
    );
  }

  /// Nhắc cách tính diện tích đang dùng, chạm để đổi.
  Widget _dongCaiDat() {
    final cd = _caiDat;
    if (cd == null) return const SizedBox.shrink();
    return InkWell(
      onTap: () async {
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ManHinhCaiDatDo()));
        final moi = await CaiDat.doc();
        if (mounted) setState(() => _caiDat = moi);
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            const Icon(Icons.straighten_rounded, size: 19, color: Mau.chuNhat),
            const SizedBox(width: 8),
            Expanded(
                child: Text('Diện tích: ${cd.moTa}', style: Chu.phu)),
            const Text('Đổi',
                style: TextStyle(
                    fontFamily: Chu.font,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Mau.laGia)),
          ],
        ),
      ),
    );
  }

  /// Khi chưa có dữ liệu, chỉ đường thay vì để màn hình trống.
  Widget _goiYBatDau() => Padding(
        padding: const EdgeInsets.only(top: 20),
        child: TheMem(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.tips_and_updates_rounded, color: Mau.datKho),
                SizedBox(width: 8),
                Text('Lần đầu dùng?', style: Chu.tieuDe),
              ]),
              const SizedBox(height: 8),
              const Text(
                'Chọn khu vực rồi chụp thẳng từ trên xuống. Xem hướng dẫn để '
                'biết cách chụp cho kết quả chính xác.',
                style: Chu.than,
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ManHinhHuongDan())),
                icon: const Icon(Icons.menu_book_rounded, size: 20),
                label: const Text('Xem hướng dẫn'),
              ),
            ],
          ),
        ),
      );
}

/// Thanh nhỏ ở đầu bảng trượt lên.
class _TayCam extends StatelessWidget {
  const _TayCam();
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 44,
          height: 5,
          decoration: BoxDecoration(
            color: Mau.nenSau,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
}

class _LuaChonNguon extends StatelessWidget {
  final IconData icon;
  final String nhan, phu;
  final VoidCallback onTap;
  const _LuaChonNguon(
      {required this.icon,
      required this.nhan,
      required this.phu,
      required this.onTap});

  @override
  Widget build(BuildContext context) => TheMem(
        onTap: onTap,
        bo: Bo.vua,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                  color: Mau.laNhat, borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: Mau.laGia),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nhan, style: Chu.nhan.copyWith(fontSize: 16)),
                  Text(phu, style: Chu.phu),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Mau.chuNhat),
          ],
        ),
      );
}

/// Kết quả của bảng chọn khu vực.
class _LuaChon {
  final KhuVuc? khuVuc; // null = đo không chọn khu vực
  final bool themMoi;
  const _LuaChon(this.khuVuc, {this.themMoi = false});
}

class _BangChonKhuVuc extends StatelessWidget {
  final List<KhuVuc> ds;
  final int? dangChon;
  const _BangChonKhuVuc({required this.ds, this.dangChon});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          const _TayCam(),
          const SizedBox(height: 14),
          const Text('Chọn khu vực đo', style: Chu.tieuDeLon),
          const SizedBox(height: 8),
          ...ds.map((kv) => ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: AnhThuNho(kv.anhDaiDien, coi: 46, bo: 12),
                title: Text(kv.ten, style: Chu.nhan),
                subtitle: Text(
                  '${kv.tenLoaiRau}'
                  '${kv.lanDoCuoi != null ? ' · đo ${baoLau(kv.lanDoCuoi!)}' : ' · chưa đo'}',
                  style: Chu.phu,
                ),
                trailing: kv.id == dangChon
                    ? const Icon(Icons.check_circle_rounded, color: Mau.laGia)
                    : null,
                onTap: () => Navigator.pop(context, _LuaChon(kv)),
              )),
          if (ApiService.laQuanLy)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.add_circle_outline_rounded, color: Mau.laGia),
              title: const Text('Thêm khu vực mới',
                  style: TextStyle(
                      fontFamily: Chu.font,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Mau.laGia)),
              onTap: () =>
                  Navigator.pop(context, const _LuaChon(null, themMoi: true)),
            ),
          const Divider(color: Mau.vien, height: 24),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: const Icon(Icons.science_rounded, color: Mau.chuNhat),
            title: const Text('Không chọn khu vực', style: Chu.nhan),
            subtitle: const Text('Đo thử, không gắn vào khu vực nào',
                style: Chu.phu),
            onTap: () => Navigator.pop(context, const _LuaChon(null)),
          ),
        ],
      ),
    );
  }
}

/// Nút hành động lớn — mục tiêu chạm rộng cho người đeo găng hoặc tay bẩn.
/// Nền chuyển màu xanh rêu, hoạ tiết vòng tròn mờ, bóng nổi.
class _NutChinh extends StatelessWidget {
  final IconData icon;
  final String nhan, phu;
  final VoidCallback onTap;

  const _NutChinh({
    required this.icon,
    required this.nhan,
    required this.phu,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(Bo.lon);
    return Container(
      height: 156,
      decoration: BoxDecoration(
        gradient: Mau.gradientLa,
        borderRadius: r,
        boxShadow: Bong.noi,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              // hoạ tiết trang trí
              Positioned(
                right: -30,
                top: -40,
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
              ),
              Positioned(
                right: 40,
                bottom: -60,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Mau.laNon.withValues(alpha: 0.18),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.fiber_manual_record_rounded,
                                    size: 10, color: Color(0xFFB8E07F)),
                                SizedBox(width: 5),
                                Text('Realtime',
                                    style: TextStyle(
                                        fontFamily: Chu.font,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(nhan,
                              style: const TextStyle(
                                  fontFamily: Chu.font,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                  color: Colors.white)),
                          const SizedBox(height: 2),
                          Text(phu,
                              style: const TextStyle(
                                  fontFamily: Chu.font,
                                  fontSize: 14,
                                  color: Colors.white70)),
                        ],
                      ),
                    ),
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                            width: 1.5),
                      ),
                      child: Icon(icon, size: 40, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút phụ: thẻ sáng, biểu tượng trong ô màu.
class _NutPhu extends StatelessWidget {
  final Color mau;
  final IconData icon;
  final String nhan, phu;
  final VoidCallback onTap;

  const _NutPhu({
    required this.mau,
    required this.icon,
    required this.nhan,
    required this.phu,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TheMem(
      onTap: onTap,
      bo: Bo.lon,
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        height: 112,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: mau.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: mau, size: 25),
            ),
            const Spacer(),
            Text(nhan,
                style: Chu.nhan.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(phu,
                style: Chu.phu.copyWith(fontSize: 12.5, height: 1.3),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
