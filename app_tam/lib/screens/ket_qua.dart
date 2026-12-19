import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/chon_khu_vuc.dart';
import '../widgets/chung.dart';
import '../widgets/goi_y.dart';
import '../widgets/xem_video.dart';

/// Màn hình kết quả một lần đo — dùng cho cả kết quả vừa đo xong lẫn khi
/// mở lại một lần đo cũ trong lịch sử.
///
/// Điểm nhấn: khối trên tràn hết mép màn hình và đổi màu theo trạng thái
/// mật độ. Người dùng đứng ngoài nắng cầm máy lên là thấy ngay một mảng
/// màu — xanh là ổn, nâu là dày, vàng là thưa — chưa cần đọc chữ.
class ManHinhKetQua extends StatefulWidget {
  final LanDo lanDo;
  const ManHinhKetQua({super.key, required this.lanDo});

  @override
  State<ManHinhKetQua> createState() => _ManHinhKetQuaState();
}

class _ManHinhKetQuaState extends State<ManHinhKetQua> {
  bool _xemBanDo = false;
  int _khungDangXem = 0;

  /// Bản đang hiện, đổi khi sửa khu vực / ghi chú.
  late LanDo _kq = widget.lanDo;

  /// Sửa khu vực (lỡ chọn nhầm) và ghi chú vị trí đo trong khu vực,
  /// ví dụ "Luống 1 - giữa", vì một khu vực có nhiều chỗ đo.
  Future<void> _sua() async {
    List<KhuVuc> ds;
    try {
      ds = await ApiService.layKhuVuc();
    } catch (e) {
      if (mounted) baoLoi(context, e);
      return;
    }
    if (!mounted) return;
    KhuVuc? kv = ds.where((k) => k.id == _kq.khuVucId).firstOrNull;
    final oGhiChu = TextEditingController(text: _kq.ghiChu);
    final luu = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Mau.nen,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => StatefulBuilder(
        builder: (c, datLai) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 18, 20, 20 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Sửa lần đo', style: Chu.tieuDeLon),
              const SizedBox(height: 14),
              TheMem(
                bo: Bo.vua,
                padding: const EdgeInsets.all(12),
                onTap: () async {
                  final chon = await chonKhuVuc(c,
                      ds: ds,
                      dangChon: kv?.id,
                      tieuDe: 'Chuyển sang khu vực',
                      nhanKhong: 'Không thuộc khu vực',
                      iconKhong: Icons.science_rounded,
                      dangChonKhong: kv == null);
                  if (chon != null) datLai(() => kv = chon.khuVuc);
                },
                child: Row(children: [
                  const Icon(Icons.grass_rounded, color: Mau.laGia),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Khu vực', style: Chu.phu),
                        Text(kv?.tenDayDu ?? 'Không thuộc khu vực',
                            style: Chu.nhan),
                      ],
                    ),
                  ),
                  const Icon(Icons.unfold_more_rounded, color: Mau.laGia),
                ]),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: oGhiChu,
                maxLength: 200,
                textCapitalization: TextCapitalization.sentences,
                decoration: oNhap('Ghi chú vị trí đo',
                    goiY: 'Ví dụ: Luống 1 - giữa',
                    icon: Icons.edit_note_rounded),
              ),
              const SizedBox(height: 10),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Lưu')),
            ],
          ),
        ),
      ),
    );
    if (luu != true || !mounted) return;
    try {
      final moi = await ApiService.suaLanDo(_kq.id,
          khuVucId: kv?.id, ghiChu: oGhiChu.text);
      if (!mounted) return;
      setState(() => _kq = moi);
      baoXong(context, 'Đã lưu');
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
  }

  Future<void> _xoa() async {
    final dongY = await xacNhan(context,
        tieuDe: 'Xoá lần đo này?',
        noiDung: 'Ảnh, video và số liệu của lần đo sẽ bị xoá hẳn.',
        nutDongY: 'Xoá',
        nguyHiem: true);
    if (!dongY || !mounted) return;
    try {
      await ApiService.xoaLanDo(_kq.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kq = _kq;
    final mau = Mau.dauTrangThai(kq.trangThai);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: mau),
      child: Scaffold(
        backgroundColor: Mau.nen,
        body: Column(
          children: [
            _khoiTren(kq, mau),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
                children: [
                  _thongTinPhu(kq),
                  const SizedBox(height: 18),
                  if (kq.laVideo) ..._phanVideo(kq) else ..._phanAnh(kq),
                  const SizedBox(height: 26),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Xong'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------
  // KHỐI MÀU PHÍA TRÊN
  // -------------------------------------------------------------------

  Widget _khoiTren(LanDo kq, Color mau) {
    final dem = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [mau, Color.lerp(mau, Colors.black, 0.28)!],
        ),
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
              color: mau.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 10)),
        ],
      ),
      padding: EdgeInsets.fromLTRB(24, dem + 6, 12, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        kq.viTri,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontFamily: Chu.font,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(Mau.nhanNgan(kq.trangThai),
                          style: const TextStyle(
                              fontFamily: Chu.font,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _sua,
                tooltip: 'Sửa khu vực, ghi chú',
                icon: const Icon(Icons.edit_outlined,
                    color: Colors.white, size: 25),
              ),
              if (ApiService.duocXoa(kq))
                IconButton(
                  onPressed: _xoa,
                  tooltip: 'Xoá lần đo',
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Colors.white, size: 26),
                ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: 'Đóng',
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 29),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${kq.soCay}',
                  style: Chu.conSoLon.copyWith(color: Colors.white)),
              const Padding(
                padding: EdgeInsets.only(bottom: 17, left: 10),
                child: Text('cây',
                    style: TextStyle(
                        fontFamily: Chu.font,
                        fontSize: 29,
                        fontWeight: FontWeight.w600,
                        color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (kq.matDo != null)
            Text(
              kq.laVideo
                  ? 'Trung bình ${kq.matDo!.toStringAsFixed(0)} cây mỗi mét vuông'
                  : '${kq.matDo!.toStringAsFixed(0)} cây trên mỗi mét vuông',
              style: const TextStyle(
                  fontFamily: Chu.font,
                  fontSize: 18.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white),
            )
          else
            const Text('Chưa tính được mật độ',
                style: TextStyle(
                    fontFamily: Chu.font, fontSize: 17, color: Colors.white70)),
          const SizedBox(height: 6),
          Text(kq.thongBao,
              style: const TextStyle(
                  fontFamily: Chu.font,
                  fontSize: 16,
                  color: Colors.white,
                  height: 1.4)),
          if (kq.goiY != null && kq.goiY!.hanhDong != 'giu') ...[
            const SizedBox(height: 12),
            TheGoiY(kq.goiY!, nenToi: true),
          ],
          if (kq.matDo != null && kq.nguongMax > 0) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _thanhMucDo(kq),
            ),
          ],
        ],
      ),
    );
  }

  /// Thanh cho thấy mật độ hiện tại nằm ở đâu so với khoảng khuyến nghị.
  Widget _thanhMucDo(LanDo kq) {
    final min = kq.nguongMin;
    final max = kq.nguongMax;
    final tran = (max * 1.8).clamp(1.0, double.infinity);
    double vt(double v) => (v / tran).clamp(0.0, 1.0);

    return LayoutBuilder(builder: (_, bc) {
      final w = bc.maxWidth;
      return SizedBox(
        height: 40,
        child: Stack(children: [
          Positioned(
            top: 11,
            child: Container(
              width: w,
              height: 8,
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(4)),
            ),
          ),
          Positioned(
            top: 11,
            left: w * vt(min),
            child: Container(
              width: (w * (vt(max) - vt(min))).clamp(3.0, w),
              height: 8,
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4)),
            ),
          ),
          Positioned(
            top: 3,
            left: (w * vt(kq.matDo!) - 3).clamp(0.0, w - 6),
            child: Container(
              width: 6,
              height: 24,
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(3)),
            ),
          ),
          Positioned(
            bottom: 0,
            left: (w * vt(min) - 6).clamp(0.0, (w - 140).clamp(0.0, w)),
            child: Text('Vừa: ${soGon(min)}–${soGon(max)} cây/m²',
                style: const TextStyle(
                    fontFamily: Chu.font, fontSize: 12, color: Colors.white70)),
          ),
        ]),
      );
    });
  }

  // -------------------------------------------------------------------
  // THÔNG TIN PHỤ: độ che phủ, nguồn, người đo, thời điểm
  // -------------------------------------------------------------------

  Widget _thongTinPhu(LanDo kq) {
    return TheMem(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        children: [
          if (kq.doChePhu != null)
            _dong(
                'Độ che phủ',
                '${kq.doChePhu!.toStringAsFixed(0)}%',
                'Phần trăm mặt đất được lá phủ, tính từ vùng mô hình '
                    'khoanh. Tăng dần khi cây lớn.'),
          if (kq.ghiChu.isNotEmpty) _dong('Ghi chú', kq.ghiChu),
          _dong('Cách đo', kq.tenNguon),
          if (kq.tenLoaiRau != null) _dong('Loại cây', kq.tenLoaiRau!),
          if (kq.dienTich != null)
            _dong('Diện tích khung hình',
                '${kq.dienTich!.toStringAsFixed(2)} m² (ước tính)'),
          _dong('Thời điểm', ngayGio(kq.thoiDiem)),
          if (kq.nguoiDo != null) _dong('Người đo', kq.nguoiDo!),
        ],
      ),
    );
  }

  Widget _dong(String nhan, String gt, [String? giaiThich]) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nhan, style: Chu.than),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(gt,
                        style: Chu.nhan, textAlign: TextAlign.right)),
              ],
            ),
            if (giaiThich != null)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 4),
                child: Text(giaiThich, style: Chu.phu),
              ),
          ],
        ),
      );

  // -------------------------------------------------------------------
  // PHẦN ẢNH
  // -------------------------------------------------------------------

  List<Widget> _phanAnh(LanDo kq) {
    final duongDan = _xemBanDo ? kq.anhBanDo : kq.anhKetQua;
    return [
      if (kq.anhBanDo != null) ...[
        _chuyenCheDoXem(),
        const SizedBox(height: 12),
      ],
      if (duongDan != null) _anhPhongTo(duongDan),
      const SizedBox(height: 10),
      if (_xemBanDo)
        _giaiThichBanDo(kq)
      else
        const Text(
          'Mỗi cây được viền đỏ, số trên cây là thứ tự đếm (đọc từ trên '
          'xuống, trái sang phải). Chạm hai ngón để phóng to.',
          style: Chu.phu,
        ),
      if (kq.anhBanDo == null && kq.matDo == null) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: Mau.terracottaNhat,
              borderRadius: BorderRadius.circular(Bo.vua)),
          child: const Text(
            'Lần đo này không có diện tích nên không có mật độ và bản đồ mật '
            'độ. Vào Cài đặt → Cách tính diện tích để bật.',
            style: Chu.phu,
          ),
        ),
      ],
    ];
  }

  Widget _anhPhongTo(String duongDan) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Bo.lon),
          boxShadow: Bong.mem,
        ),
        child: ClipRRect(
        borderRadius: BorderRadius.circular(Bo.lon),
        child: InteractiveViewer(
          maxScale: 5,
          child: Image.network(
            ApiService.urlTep(duongDan),
            fit: BoxFit.contain,
            loadingBuilder: (_, con, tienDo) => tienDo == null
                ? con
                : Container(
                    height: 260,
                    color: Mau.nenPhu,
                    alignment: Alignment.center,
                    child: const CircularProgressIndicator(),
                  ),
            errorBuilder: (_, __, ___) => Container(
              height: 160,
              color: Mau.nenPhu,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(20),
              child: const Text('Không tải được ảnh từ máy chủ',
                  style: Chu.phu, textAlign: TextAlign.center),
            ),
          ),
        ),
        ),
      );

  Widget _chuyenCheDoXem() => ChonDoan<bool>(
        muc: const [(false, 'Từng cây'), (true, 'Bản đồ mật độ')],
        dangChon: _xemBanDo,
        onChon: (v) => setState(() => _xemBanDo = v),
      );

  /// Chú thích màu bản đồ và tỉ lệ từng vùng, nói bằng lời.
  Widget _giaiThichBanDo(LanDo kq) {
    final tl = kq.chiTiet['ti_le_vung'];
    int phan(String k) => (tl is Map) ? ((tl[k] as num?)?.toInt() ?? 0) : 0;
    final thua = phan('thua'), dat = phan('dat'), day = phan('day');

    String nhanXet;
    if (thua == 0 && day == 0) {
      nhanXet = 'Cây phân bố đều, cả khung hình đều có mật độ vừa.';
    } else if (thua >= day) {
      nhanXet = 'Khoảng $thua% khung hình trồng thưa (vùng vàng). '
          'Nên dặm thêm cây ở đó.';
    } else {
      nhanXet = 'Khoảng $day% khung hình trồng dày (vùng đỏ). '
          'Nên tỉa bớt cây ở đó.';
    }

    return TheMem(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nhanXet, style: Chu.than),
          const SizedBox(height: 12),
          // cùng màu với bản đồ máy chủ vẽ (ve_ket_qua.py)
          _oMau(const Color(0xFFFACD46), 'Vàng · Thưa', thua),
          _oMau(const Color(0xFF6ECD6E), 'Xanh · Vừa', dat),
          _oMau(const Color(0xFFEB6464), 'Đỏ · Dày', day),
          const SizedBox(height: 8),
          const Text(
            'Mật độ được ước tính tại từng chỗ dựa trên khoảng cách giữa các '
            'cây xung quanh, nên thấy được chỗ nào thưa, chỗ nào dày chứ '
            'không chỉ con số trung bình.',
            style: Chu.phu,
          ),
        ],
      ),
    );
  }

  Widget _oMau(Color c, String s, int phanTram) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                  color: c, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(s, style: Chu.than)),
            Text('$phanTram%', style: Chu.nhan),
          ],
        ),
      );

  // -------------------------------------------------------------------
  // PHẦN VIDEO / ĐẾM TRỰC TIẾP
  // -------------------------------------------------------------------

  List<Widget> _phanVideo(LanDo kq) {
    final khung = kq.khungTieuBieu;
    final doan = (kq.chiTiet['mat_do_theo_doan'] is List)
        ? (kq.chiTiet['mat_do_theo_doan'] as List)
        : const [];
    return [
      if (kq.video != null) ...[
        const Text('Video đã đánh dấu', style: Chu.tieuDe),
        const SizedBox(height: 10),
        XemVideo(url: ApiService.urlTep(kq.video!)),
        const SizedBox(height: 8),
        const Text(
          'Mỗi cây được viền đỏ kèm số thứ tự. Số lớn nhất bằng tổng số cây '
          'đếm được. Chạm vào video để dừng / phát.',
          style: Chu.phu,
        ),
        const SizedBox(height: 20),
      ] else if (khung.isNotEmpty) ...[
        const Text('Cây được nhận ra', style: Chu.tieuDe),
        const SizedBox(height: 10),
        _anhPhongTo(khung[_khungDangXem.clamp(0, khung.length - 1)]),
        const SizedBox(height: 10),
        Row(
          children: List.generate(khung.length, (i) {
            final chon = i == _khungDangXem;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < khung.length - 1 ? 8 : 0),
                child: GestureDetector(
                  onTap: () => setState(() => _khungDangXem = i),
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: chon ? Mau.laGia : Mau.nenSau,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 20),
      ],
      if (doan.isNotEmpty) ...[
        _matDoTheoDoan(doan, kq),
        const SizedBox(height: 18),
      ],
      _thongTinTracking(kq),
    ];
  }

  /// Mật độ đầu / giữa / cuối khu vực: thấy đoạn nào thưa, đoạn nào dày.
  Widget _matDoTheoDoan(List doan, LanDo kq) {
    final giaTri = doan
        .map((d) => ((d as Map)['mat_do'] as num?)?.toDouble() ?? 0.0)
        .toList();
    final tran = [
      ...giaTri,
      kq.nguongMax * 1.2,
    ].reduce((a, b) => a > b ? a : b);

    return TheMem(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Mật độ dọc khu vực', style: Chu.tieuDe),
          const SizedBox(height: 4),
          const Text(
            'Chia đoạn quay thành đầu, giữa, cuối. Giả định đi đều tay và '
            'giữ máy cùng một độ cao.',
            style: Chu.phu,
          ),
          const SizedBox(height: 12),
          ...List.generate(doan.length, (i) {
            final d = doan[i] as Map;
            final tt = '${d['trang_thai'] ?? ''}';
            final v = giaTri[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                      width: 84,
                      child: Text('${d['ten'] ?? ''}', style: Chu.than)),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, bc) => Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: (bc.maxWidth * v / tran)
                              .clamp(4.0, bc.maxWidth),
                          height: 14,
                          decoration: BoxDecoration(
                            color: Mau.toTrangThai(tt),
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 64,
                    child: Text('${v.toStringAsFixed(0)} cây/m²',
                        textAlign: TextAlign.right, style: Chu.nhan),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  /// Giải thích vì sao số cuối thấp hơn số nhận ra ban đầu.
  Widget _thongTinTracking(LanDo kq) {
    final tt = kq.chiTiet;
    return TheMem(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Cách đếm', style: Chu.tieuDe),
          const SizedBox(height: 12),
          if (tt['tong_khung_hinh'] != null)
            _dong('Số khung hình đã quét', '${tt['tong_khung_hinh']}'),
          if (tt['id_tho'] != null)
            _dong('Cây nhận ra ban đầu', '${tt['id_tho']}'),
          if (tt['id_sau_loc'] != null)
            _dong('Sau khi lọc trùng lặp', '${tt['id_sau_loc']}'),
          if (tt['nguong_loc'] != null)
            _dong('Ngưỡng lọc', 'xuất hiện từ ${tt['nguong_loc']} khung'),
          if (tt['trung_binh_moi_khung'] != null)
            _dong('Trung bình mỗi khung hình',
                '${tt['trung_binh_moi_khung']} cây'),
          if (tt['khung_moi_giay'] != null)
            _dong('Tốc độ đếm trực tiếp', '${tt['khung_moi_giay']} khung/giây'),
          const SizedBox(height: 8),
          const Text(
            'Khi máy quay lướt qua, một cây có thể bị nhận thành nhiều cây do '
            'mất dấu giữa chừng. Ứng dụng chỉ giữ những cây xuất hiện đủ số '
            'khung hình nên số cuối thấp hơn số ban đầu.',
            style: Chu.phu,
          ),
        ],
      ),
    );
  }
}
