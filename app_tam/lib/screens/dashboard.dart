import 'package:flutter/material.dart';

import '../api.dart';
import '../khung_chinh.dart';
import '../theme.dart';
import '../widgets/chon_khu_vuc.dart';
import '../widgets/chung.dart';
import '../widgets/dien_bien.dart';
import '../widgets/dong_lan_do.dart';
import 'chi_tiet_khu_vuc.dart';
import 'ket_qua.dart';
import 'sua_khu_vuc.dart';
import 'tong_quan_vuon.dart';
import 'xuat_bao_cao.dart';

/// Tab Dashboard — phần "giám sát phát triển" của đề tài.
///
/// Mặc định xem toàn bộ trang trại: số liệu chung, tỉ lệ trạng thái, thẻ
/// từng khu vực. Chọn một khu vực thì xem chi tiết: số liệu lần đo gần nhất
/// so với lần trước, biểu đồ mật độ theo ngày sau trồng có vùng phù hợp,
/// và thẻ cảnh báo khi mật độ ra ngoài ngưỡng.
class ManHinhDashboard extends StatefulWidget {
  const ManHinhDashboard({super.key});
  @override
  State<ManHinhDashboard> createState() => ManHinhDashboardState();
}

class ManHinhDashboardState extends State<ManHinhDashboard> {
  List<KhuVuc> _ds = [];
  Map<String, dynamic> _tk = {};
  bool _dangTai = true;
  Object? _loi;

  /// Khu vực đang xem, null = toàn bộ khu vực.
  int? _kvId;
  List<DiemDienBien> _dienBien = [];
  List<LanDo> _ganDay = [];

  /// Khoảng thời gian của biểu đồ: 7, 14 ngày, 0 = cả vụ.
  int _khoang = 0;

  /// Chữ trong ô tìm khu vực / vườn ở phần tổng quan.
  String _tim = '';

  KhuVuc? get _kv => _ds.where((k) => k.id == _kvId).firstOrNull;

  @override
  void initState() {
    super.initState();
    taiLai();
  }

  Future<void> taiLai() async {
    try {
      final ds = await ApiService.layKhuVuc();
      final tk = await ApiService.layThongKe();
      var id = _kvId;
      if (id != null && !ds.any((k) => k.id == id)) id = null;
      List<DiemDienBien> db = [];
      List<LanDo> gd = [];
      if (id != null) {
        db = await ApiService.layDienBien(id);
        gd = await ApiService.layLichSu(khuVucId: id, gioiHan: 3);
      }
      if (!mounted) return;
      setState(() {
        _ds = ds;
        _tk = tk;
        _kvId = id;
        _dienBien = db;
        _ganDay = gd;
        _dangTai = false;
        _loi = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _dangTai = false;
          _loi = e;
        });
      }
    }
  }

  /// Gọi từ nơi khác (ví dụ khung chính) để mở thẳng một khu vực.
  Future<void> chonKhuVucTheoId(int? id) async {
    setState(() {
      _kvId = id;
      _dienBien = [];
      _ganDay = [];
      _dangTai = true;
    });
    await taiLai();
  }

  Future<void> _them() async {
    final moi = await Navigator.push<KhuVuc>(
        context, MaterialPageRoute(builder: (_) => const ManHinhSuaKhuVuc()));
    if (moi != null && mounted) KhungChinh.cua(context)?.duLieuDaDoi();
  }

  Future<void> _moChiTiet(int id) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ManHinhChiTietKhuVuc(khuVucId: id)));
    if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
  }

  void _xuatBaoCao() => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => ManHinhXuatBaoCao(khuVucId: _kvId)));

  Future<void> _moChonKhuVuc() async {
    final chon = await chonKhuVuc(
      context,
      ds: _ds,
      dangChon: _kvId,
      nhanKhong: 'Toàn bộ khu vực',
      phuKhong: 'Tổng quan tất cả vườn',
      dangChonKhong: _kvId == null,
    );
    if (chon == null || !mounted) return;
    chonKhuVucTheoId(chon.khuVuc?.id);
  }

  // -------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final kv = _kv;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: const Text('Dashboard'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: _xuatBaoCao,
              icon: const Icon(Icons.ios_share_rounded, size: 19),
              label: const Text('Xuất báo cáo'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: Mau.laNhat,
                foregroundColor: Mau.laGia,
                textStyle: const TextStyle(
                    fontFamily: Chu.font,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: (kv == null && !_dangTai)
          ? FloatingActionButton.extended(
              onPressed: _them,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Thêm khu vực'),
            )
          : null,
      body: _dangTai && _ds.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: taiLai,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 100),
                children: [
                  if (_loi != null)
                    TrangTrong(
                      icon: Icons.wifi_off_rounded,
                      tieuDe: 'Không tải được',
                      moTa: '$_loi',
                      nut: OutlinedButton(
                          onPressed: taiLai, child: const Text('Thử lại')),
                    )
                  else ...[
                    _boChon(kv),
                    const SizedBox(height: KC.l),
                    if (kv == null) ..._tongQuan() else ..._chiTiet(kv),
                  ],
                ],
              ),
            ),
    );
  }

  /// Thẻ chọn khu vực: "Luống A2 · Xà lách · ngày 21".
  Widget _boChon(KhuVuc? kv) {
    final ten = kv == null
        ? 'Toàn bộ khu vực'
        : [
            kv.tenDayDu,
            kv.tenLoaiRau,
            if (kv.soNgaySauTrong != null) 'ngày ${kv.soNgaySauTrong}',
          ].join(' · ');
    return TheMem(
      onTap: _moChonKhuVuc,
      bo: Bo.vua,
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      child: Row(
        children: [
          kv == null
              ? Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      gradient: Mau.gradientLa,
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.dashboard_rounded,
                      color: Colors.white, size: 22),
                )
              : AnhThuNho(kv.anhDaiDien, coi: 44, bo: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Khu vực', style: Chu.phu),
                Text(ten,
                    style: Chu.nhan.copyWith(fontSize: 16.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const Icon(Icons.expand_more_rounded, color: Mau.laGia),
        ],
      ),
    );
  }

  // ===================================================================
  // TOÀN BỘ KHU VỰC
  // ===================================================================

  List<Widget> _tongQuan() => [
        if ((_tk['tong_lan_do'] ?? 0) > 0) ...[
          _boSoLieu(),
          const SizedBox(height: KC.l),
          _tiLeTrangThai(),
        ],
        if (_ds.isNotEmpty) ...[_nutTongQuanVuon(), const SizedBox(height: KC.l)],
        TieuDeMuc('Các khu vực (${_ds.length})'),
        if (_ds.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Chưa có khu vực nào. Bấm "Thêm khu vực" để tạo khu vực đầu tiên.',
              style: Chu.phu,
            ),
          ),
        if (_ds.length > 3)
          Padding(
            padding: const EdgeInsets.only(bottom: KC.m),
            child: OTimKiem(
                goiY: 'Tìm khu vực hoặc vườn',
                onDoi: (v) => setState(() => _tim = v)),
          ),
        ..._theoVuon(),
      ];

  /// Thẻ mở màn Tổng quan vườn: mỗi khu vực là một ô màu nhỏ như sơ đồ
  /// vườn thu gọn, khu cần xử lý đứng trước.
  Widget _nutTongQuanVuon() {
    final ds = xepTheoTrangThai(_ds);
    final can = ds.where((k) => ['thua', 'day'].contains(trangThaiKhu(k))).length;
    return TheMem(
      onTap: () async {
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ManHinhTongQuanVuon()));
        if (mounted) taiLai();
      },
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(
                child: Text('Tổng quan vườn', style: Chu.tieuDe)),
            Text('Xem',
                style: Chu.nhan.copyWith(fontSize: 14.5, color: Mau.laGia)),
            const Icon(Icons.chevron_right_rounded, color: Mau.laGia),
          ]),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ds.take(24).map((k) => Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: mauKhu(trangThaiKhu(k)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                )).toList(),
          ),
          const SizedBox(height: 10),
          Text(
            can > 0 ? '$can khu cần xử lý' : 'Các khu vực đều ổn',
            style: Chu.nhan.copyWith(
                fontSize: 14, color: can > 0 ? Mau.datBazan : Mau.laVua),
          ),
        ],
      ),
    );
  }

  /// Thẻ khu vực gom theo vườn, có tiêu đề tên vườn.
  List<Widget> _theoVuon() {
    final loc = _ds.where((k) => k.khop(_tim)).toList();
    if (loc.isEmpty && _tim.isNotEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Text('Không tìm thấy khu vực nào', style: Chu.phu),
        )
      ];
    }
    final nhom = <String, List<KhuVuc>>{};
    for (final k in loc) {
      nhom.putIfAbsent(k.tenVuon.isEmpty ? 'Khác' : k.tenVuon, () => []).add(k);
    }
    return [
      for (final e in nhom.entries) ...[
        if (nhom.length > 1 || e.key != 'Khác')
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
            child: Row(children: [
              const Icon(Icons.yard_rounded, size: 18, color: Mau.laVua),
              const SizedBox(width: 6),
              Text(e.key, style: Chu.nhan.copyWith(color: Mau.laGia)),
            ]),
          ),
        ...e.value.map(_theKhuVuc),
      ],
    ];
  }

  Widget _boSoLieu() {
    final md = (_tk['mat_do_tb'] as num?)?.toDouble();
    final cp = (_tk['che_phu_tb'] as num?)?.toDouble();
    return Container(
      decoration: BoxDecoration(
        gradient: Mau.gradientLa,
        borderRadius: BorderRadius.circular(Bo.lon),
        boxShadow: Bong.noi,
      ),
      child: Stack(
        children: [
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _o('${_tk['so_vuon'] ?? 0} · ${_tk['so_khu_vuc'] ?? 0}',
                        'vườn · khu vực'),
                    _o('${_tk['tong_lan_do'] ?? 0}', 'lần đo'),
                    _o(cp == null ? '—' : '${cp.toStringAsFixed(0)}%',
                        'che phủ TB'),
                  ],
                ),
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 14),
                  height: 1,
                  color: Colors.white24,
                ),
                if (md != null) ...[
                  _hangTrang(
                      'Mật độ trung bình', '${soVN(md)} cây/m²'),
                  const SizedBox(height: 7),
                  _hangTrang(
                      'Cao nhất · thấp nhất',
                      '${(_tk['mat_do_cao'] as num?)?.toStringAsFixed(0) ?? '—'} · '
                          '${(_tk['mat_do_thap'] as num?)?.toStringAsFixed(0) ?? '—'} cây/m²'),
                  const SizedBox(height: 7),
                ],
                _hangTrang('Ảnh · video · trực tiếp',
                    '${_tk['so_lan_anh'] ?? 0} · ${_tk['so_lan_video'] ?? 0} · ${_tk['so_lan_truc_tiep'] ?? 0}'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hangTrang(String nhan, String gt) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(nhan,
              style: const TextStyle(
                  fontFamily: Chu.font, fontSize: 14.5, color: Colors.white70)),
          Text(gt,
              style: const TextStyle(
                  fontFamily: Chu.font,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
        ],
      );

  Widget _o(String so, String nhan) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(so,
                style: Chu.conSo.copyWith(color: Colors.white, fontSize: 34)),
            const SizedBox(height: 2),
            Text(nhan,
                style: const TextStyle(
                    fontFamily: Chu.font,
                    fontSize: 13.5,
                    color: Colors.white70)),
          ],
        ),
      );

  /// Thanh ngang tỉ lệ phù hợp / dày / thưa của mọi lần đo.
  Widget _tiLeTrangThai() {
    final dat = ((_tk['so_lan_dat'] ?? 0) as num).toInt();
    final day = ((_tk['so_lan_day'] ?? 0) as num).toInt();
    final thua = ((_tk['so_lan_thua'] ?? 0) as num).toInt();
    final tong = dat + day + thua;
    if (tong == 0) return const SizedBox.shrink();

    return TheMem(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tình trạng các lần đo', style: Chu.tieuDe),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  if (dat > 0)
                    Expanded(
                        flex: dat,
                        child: Container(color: Mau.theoTrangThai('dat'))),
                  if (day > 0)
                    Expanded(flex: day, child: Container(color: Mau.datBazan)),
                  if (thua > 0)
                    Expanded(flex: thua, child: Container(color: Mau.datKho)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _oTiLe('dat', dat, tong),
              _oTiLe('day', day, tong),
              _oTiLe('thua', thua, tong),
            ],
          ),
        ],
      ),
    );
  }

  Widget _oTiLe(String tt, int n, int tong) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    color: Mau.theoTrangThai(tt),
                    borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 6),
              Text(Mau.nhanNgan(tt), style: Chu.phu),
            ]),
            const SizedBox(height: 2),
            Text('$n',
                style: Chu.tieuDe.copyWith(fontSize: 22)),
            Text('${(n * 100 / tong).toStringAsFixed(0)}%',
                style: Chu.phu.copyWith(fontSize: 12)),
          ],
        ),
      );

  /// Thẻ một khu vực: ảnh lần đo gần nhất, tên, loại cây, mật độ.
  Widget _theKhuVuc(KhuVuc kv) {
    final tt = kv.trangThaiGanNhat;
    return Padding(
      padding: const EdgeInsets.only(bottom: KC.m),
      child: TheMem(
        onTap: () => chonKhuVucTheoId(kv.id),
        bo: Bo.vua,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            AnhThuNho(kv.anhDaiDien, coi: 74, bo: 14),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kv.ten,
                      style: Chu.tieuDe.copyWith(fontSize: 17.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    [
                      kv.tenLoaiRau,
                      if (kv.soNgaySauTrong != null)
                        '${kv.soNgaySauTrong} ngày tuổi',
                    ].join(' · '),
                    style: Chu.phu,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (tt != null) ...[
                        NhanTrangThai(tt),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          kv.lanDoCuoi == null
                              ? 'chưa đo'
                              : 'đo ${baoLau(kv.lanDoCuoi!)}',
                          style: Chu.phu.copyWith(fontSize: 12.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (kv.lanDoCuoi != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      kv.matDoGanNhat != null
                          ? soVN(kv.matDoGanNhat!)
                          : '${kv.soCayGanNhat ?? 0}',
                      style: Chu.conSo.copyWith(
                          fontSize: 24,
                          color: tt == null
                              ? Mau.chu
                              : Mau.theoTrangThai(tt)),
                    ),
                    Text(kv.matDoGanNhat != null ? 'cây/m²' : 'cây',
                        style: Chu.phu.copyWith(fontSize: 12)),
                  ],
                ),
              ),
            const Icon(Icons.chevron_right_rounded, color: Mau.chuNhat),
          ],
        ),
      ),
    );
  }

  // ===================================================================
  // MỘT KHU VỰC
  // ===================================================================

  List<Widget> _chiTiet(KhuVuc kv) {
    final ngay = gopTheoNgay(_dienBien, kv);
    final homNay = DateTime.now();
    final tuNgay = DateTime(homNay.year, homNay.month, homNay.day)
        .subtract(Duration(days: _khoang - 1));
    final ngayLoc =
        _khoang == 0 ? ngay : ngay.where((d) => !d.ngay.isBefore(tuNgay)).toList();
    final trong = _khoang == 0
        ? 'Cần ít nhất hai lần đo khu vực này\nthì mới vẽ được biểu đồ'
        : 'Trong $_khoang ngày qua chưa có đủ\nhai ngày đo để vẽ biểu đồ';

    final cuoi = _dienBien.isNotEmpty ? _dienBien.last : null;
    final truoc = _dienBien.length >= 2 ? _dienBien[_dienBien.length - 2] : null;
    double? chenh(double? a, double? b) =>
        (a == null || b == null) ? null : a - b;

    final nhanXetMd = xuHuongMatDo(_dienBien);
    final nhanXetCp = xuHuongChePhu(_dienBien);

    return [
      ChonDoan<int>(
        muc: const [(7, '7 ngày'), (14, '14 ngày'), (0, 'Cả vụ')],
        dangChon: _khoang,
        onChon: (v) => setState(() => _khoang = v),
      ),
      const SizedBox(height: KC.l),
      if (cuoi == null)
        TheMem(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Icon(Icons.insights_rounded, size: 40, color: Mau.laNon),
              const SizedBox(height: 10),
              const Text('Khu vực chưa đo lần nào', style: Chu.tieuDe),
              const SizedBox(height: 4),
              const Text('Đo lần đầu để bắt đầu theo dõi mật độ',
                  style: Chu.phu, textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _doKhuVucNay(kv),
                icon: const Icon(Icons.center_focus_strong_rounded),
                label: const Text('Đo khu vực này'),
              ),
            ],
          ),
        )
      else ...[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: TheSoLieu(
                  giaTri: '${cuoi.soCay}',
                  nhan: 'cây trong khung',
                  chenh: truoc == null
                      ? null
                      : (cuoi.soCay - truoc.soCay).toDouble(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TheSoLieu(
                  giaTri: cuoi.matDo == null ? '—' : soVN(cuoi.matDo!),
                  nhan: 'cây/m²',
                  mauSo: cuoi.matDo == null
                      ? Mau.chu
                      : Mau.theoTrangThai(cuoi.trangThai),
                  chenh: chenh(cuoi.matDo, truoc?.matDo),
                  soLe: 1,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TheSoLieu(
                  giaTri: cuoi.doChePhu == null
                      ? '—'
                      : '${cuoi.doChePhu!.toStringAsFixed(0)}%',
                  nhan: 'độ phủ',
                  chenh: chenh(cuoi.doChePhu, truoc?.doChePhu),
                  donViChenh: '%',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          truoc == null
              ? 'Lần đo ${ngayGio(cuoi.thoiDiem)}'
              : 'Lần đo ${ngayGio(cuoi.thoiDiem)} · so với lần trước',
          style: Chu.phu.copyWith(fontSize: 12.5),
        ),
        const SizedBox(height: KC.l),
        _theBieuDo('Mật độ theo thời gian', 'cây/m² · ${nhanTrucNgay(kv).toLowerCase()}',
            bieuDoMatDo(kv, ngayLoc, thongBaoTrong: trong)),
        const SizedBox(height: KC.m),
        TheTinhTrang(kv: kv, ngay: ngay),
        if (nhanXetMd != null) ...[
          const SizedBox(height: KC.m),
          NhanXet(nhanXetMd),
        ],
        const SizedBox(height: KC.l),
        _theBieuDo('Độ che phủ theo thời gian', '% · ${nhanTrucNgay(kv).toLowerCase()}',
            bieuDoChePhu(kv, ngayLoc, thongBaoTrong: trong)),
        if (nhanXetCp != null) ...[
          const SizedBox(height: KC.m),
          NhanXet(nhanXetCp, icon: Icons.eco_rounded),
        ],
      ],
      const SizedBox(height: KC.l),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => _doKhuVucNay(kv),
              icon: const Icon(Icons.center_focus_strong_rounded, size: 21),
              label: const Text('Đo khu vực này'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _moChiTiet(kv.id),
              icon: const Icon(Icons.info_outline_rounded, size: 21),
              label: const Text('Chi tiết'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(58)),
            ),
          ),
        ],
      ),
      if (_ganDay.isNotEmpty) ...[
        TieuDeMuc('Lần đo gần đây',
            benPhai: TextButton(
                onPressed: () => _moChiTiet(kv.id),
                child: const Text('Xem tất cả'))),
        ..._ganDay.map((l) => DongLanDo(
              l: l,
              hienKhuVuc: false,
              onTap: () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => ManHinhKetQua(lanDo: l)));
                taiLai();
              },
            )),
      ],
    ];
  }

  void _doKhuVucNay(KhuVuc kv) => KhungChinh.cua(context)?.doKhuVuc(kv.id);

  Widget _theBieuDo(String tieuDe, String phu, Widget bieuDo) => TheMem(
        padding: const EdgeInsets.fromLTRB(14, 18, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(tieuDe, style: Chu.tieuDe),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 2, bottom: 14),
              child: Text(phu, style: Chu.phu),
            ),
            bieuDo,
          ],
        ),
      );
}
