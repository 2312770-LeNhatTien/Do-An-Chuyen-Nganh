import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/chung.dart';

/// Xuất báo cáo: chọn khu vực, khoảng thời gian, nội dung, định dạng
/// (PDF / CSV / ZIP ảnh), xem trước rồi tạo file và chia sẻ (Zalo, Gmail,
/// Drive, lưu vào máy...).
class ManHinhXuatBaoCao extends StatefulWidget {
  /// Khu vực chọn sẵn, null = toàn bộ khu vực.
  final int? khuVucId;
  const ManHinhXuatBaoCao({super.key, this.khuVucId});

  @override
  State<ManHinhXuatBaoCao> createState() => _ManHinhXuatBaoCaoState();
}

class _ManHinhXuatBaoCaoState extends State<ManHinhXuatBaoCao> {
  List<KhuVuc> _dsKhuVuc = [];
  int? _kvId;

  /// 7, 30 ngày; 0 = cả vụ; -1 = tự chọn.
  int _khoang = 0;
  DateTimeRange? _tuChon;

  String _dinhDang = 'pdf';
  final Set<String> _noiDung = {'tom_tat', 'bieu_do', 'anh', 'ban_do', 'bang'};

  Map<String, dynamic>? _xemTruoc;
  bool _dangXem = false;
  bool _dangTao = false;
  int _lanXem = 0; // bỏ kết quả xem trước cũ nếu người dùng đổi nhanh

  static const _tenNoiDung = <(String, String, IconData)>[
    ('tom_tat', 'Tóm tắt số liệu', Icons.summarize_rounded),
    ('bieu_do', 'Biểu đồ mật độ theo thời gian', Icons.show_chart_rounded),
    ('anh', 'Ảnh có mask và số đếm', Icons.image_rounded),
    ('ban_do', 'Bản đồ mật độ phân bố', Icons.blur_on_rounded),
    ('bang', 'Bảng chi tiết từng lần quét', Icons.table_rows_rounded),
  ];

  KhuVuc? get _kv => _dsKhuVuc.where((k) => k.id == _kvId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _kvId = widget.khuVucId;
    _taiKhuVuc();
  }

  Future<void> _taiKhuVuc() async {
    try {
      final ds = await ApiService.layKhuVuc();
      if (!mounted) return;
      setState(() => _dsKhuVuc = ds);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
    _capNhatXemTruoc();
  }

  /// (từ ngày, đến ngày) theo lựa chọn. null = không giới hạn.
  (DateTime?, DateTime?) get _khoangNgay {
    final n = DateTime.now();
    final homNay = DateTime(n.year, n.month, n.day);
    return switch (_khoang) {
      7 => (homNay.subtract(const Duration(days: 6)), homNay),
      30 => (homNay.subtract(const Duration(days: 29)), homNay),
      -1 => (_tuChon?.start, _tuChon?.end),
      _ => (_kv?.ngayTrong, null), // cả vụ: từ ngày trồng
    };
  }

  /// Nội dung thực sự gửi lên theo định dạng.
  List<String> get _noiDungGui => switch (_dinhDang) {
        'pdf' => _tenNoiDung
            .map((e) => e.$1)
            .where(_noiDung.contains)
            .toList(),
        'zip' => ['anh', if (_noiDung.contains('ban_do')) 'ban_do'],
        _ => ['bang'],
      };

  Future<void> _capNhatXemTruoc() async {
    if (!mounted) return;
    final lan = ++_lanXem;
    setState(() => _dangXem = true);
    final (tu, den) = _khoangNgay;
    try {
      final j = await ApiService.xemTruocBaoCao(
          khuVucId: _kvId, tuNgay: tu, denNgay: den, noiDung: _noiDungGui);
      if (!mounted || lan != _lanXem) return;
      setState(() {
        _xemTruoc = j;
        _dangXem = false;
      });
    } catch (e) {
      if (!mounted || lan != _lanXem) return;
      setState(() => _dangXem = false);
      baoLoi(context, e);
    }
  }

  Future<void> _chonKhoang(int v) async {
    if (v == -1) {
      final n = DateTime.now();
      final r = await showDateRangePicker(
        context: context,
        firstDate: DateTime(n.year - 3),
        lastDate: DateTime(n.year, n.month, n.day),
        initialDateRange: _tuChon,
        helpText: 'Chọn khoảng thời gian',
        saveText: 'Xong',
      );
      if (r == null) return;
      _tuChon = r;
    }
    setState(() => _khoang = v);
    _capNhatXemTruoc();
  }

  Future<void> _moChonKhuVuc() async {
    final chon = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        maxChildSize: 0.92,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            const Text('Khu vực báo cáo', style: Chu.tieuDeLon),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.dashboard_rounded),
              title: const Text('Toàn bộ khu vực', style: Chu.nhan),
              trailing: _kvId == null
                  ? const Icon(Icons.check_circle_rounded, color: Mau.laGia)
                  : null,
              onTap: () => Navigator.pop(c, -1),
            ),
            ..._dsKhuVuc.map((kv) => ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: AnhThuNho(kv.anhDaiDien, coi: 42, bo: 11),
                  title: Text(kv.ten, style: Chu.nhan),
                  subtitle: Text(kv.tenLoaiRau, style: Chu.phu),
                  trailing: kv.id == _kvId
                      ? const Icon(Icons.check_circle_rounded,
                          color: Mau.laGia)
                      : null,
                  onTap: () => Navigator.pop(c, kv.id),
                )),
          ],
        ),
      ),
    );
    if (chon == null) return;
    setState(() => _kvId = chon < 0 ? null : chon);
    _capNhatXemTruoc();
  }

  /// Tải file từ máy chủ, lưu tạm trên máy rồi mở bảng chia sẻ.
  Future<void> _taoVaChiaSe() async {
    setState(() => _dangTao = true);
    final (tu, den) = _khoangNgay;
    try {
      final (duLieu, ten) = await ApiService.taiBaoCao(
        dinhDang: _dinhDang,
        khuVucId: _kvId,
        tuNgay: tu,
        denNgay: den,
        noiDung: _noiDungGui,
      );
      final thuMuc = Directory('${Directory.systemTemp.path}/bao_cao');
      await thuMuc.create(recursive: true);
      final tep = File('${thuMuc.path}/$ten');
      await tep.writeAsBytes(duLieu, flush: true);
      final loai = switch (_dinhDang) {
        'pdf' => 'application/pdf',
        'csv' => 'text/csv',
        _ => 'application/zip',
      };
      if (!mounted) return;
      final tenKv = _xemTruoc?['ten_khu_vuc'] ?? 'Toàn bộ khu vực';
      await SharePlus.instance.share(ShareParams(
        files: [XFile(tep.path, mimeType: loai, name: ten)],
        subject: 'Báo cáo mật độ — $tenKv',
        text: 'Báo cáo mật độ — $tenKv',
      ));
      if (mounted) baoXong(context, 'Đã tạo $ten');
    } catch (e) {
      if (mounted) baoLoi(context, e);
    } finally {
      if (mounted) setState(() => _dangTao = false);
    }
  }

  /// Chép báo cáo tóm tắt dạng chữ để dán vào tin nhắn.
  Future<void> _chepTomTat() async {
    try {
      final s = await ApiService.layBaoCaoTomTat(khuVucId: _kvId);
      await Clipboard.setData(ClipboardData(text: s));
      if (mounted) baoXong(context, 'Đã chép tóm tắt, dán vào tin nhắn được');
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
  }

  // -------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final coDuLieu = ((_xemTruoc?['so_lan'] as num?) ?? 0) > 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Xuất báo cáo'),
        actions: [
          IconButton(
            icon: const Icon(Icons.content_copy_rounded, size: 22),
            tooltip: 'Chép tóm tắt dạng chữ',
            onPressed: _chepTomTat,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          _tieuDe('Khu vực'),
          _oKhuVuc(),
          _tieuDe('Khoảng thời gian'),
          ChonDoan<int>(
            muc: const [
              (7, '7 ngày'),
              (30, '30 ngày'),
              (0, 'Cả vụ'),
              (-1, 'Tự chọn'),
            ],
            dangChon: _khoang,
            onChon: _chonKhoang,
          ),
          const SizedBox(height: 8),
          Text(_moTaKhoang(), style: Chu.phu),
          _tieuDe('Định dạng'),
          Row(
            children: [
              _oDinhDang('pdf', 'PDF', Icons.picture_as_pdf_rounded),
              const SizedBox(width: 10),
              _oDinhDang('csv', 'CSV', Icons.table_chart_rounded),
              const SizedBox(width: 10),
              _oDinhDang('zip', 'ZIP ảnh', Icons.folder_zip_rounded),
            ],
          ),
          _tieuDe('Nội dung'),
          _boNoiDung(),
          _tieuDe('Xem trước'),
          _theXemTruoc(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Mau.the,
          boxShadow: [
            BoxShadow(
                color: Color(0x142B3A1E),
                blurRadius: 20,
                offset: Offset(0, -6)),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: FilledButton.icon(
              onPressed: (_dangTao || !coDuLieu) ? null : _taoVaChiaSe,
              icon: _dangTao
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white))
                  : const Icon(Icons.ios_share_rounded),
              label: Text(_dangTao ? 'Đang tạo báo cáo…' : 'Tạo và chia sẻ'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tieuDe(String s) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(s, style: Chu.tieuDe.copyWith(fontSize: 17)),
      );

  String _moTaKhoang() {
    final (tu, den) = _khoangNgay;
    if (tu == null && den == null) return 'Toàn bộ thời gian';
    if (den == null) return 'Từ ${ngayDayDu(tu!)} (ngày trồng) đến nay';
    if (tu == null) return 'Đến ${ngayDayDu(den)}';
    return 'Từ ${ngayDayDu(tu)} đến ${ngayDayDu(den)}';
  }

  Widget _oKhuVuc() {
    final kv = _kv;
    return TheMem(
      onTap: _moChonKhuVuc,
      bo: Bo.vua,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          kv == null
              ? Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                      gradient: Mau.gradientLa,
                      borderRadius: BorderRadius.circular(12)),
                  child:
                      const Icon(Icons.dashboard_rounded, color: Colors.white),
                )
              : AnhThuNho(kv.anhDaiDien, coi: 46, bo: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kv?.ten ?? 'Toàn bộ khu vực',
                    style: Chu.nhan.copyWith(fontSize: 16)),
                Text(
                    kv == null
                        ? 'Mọi khu vực, kể cả lần đo không gắn khu vực'
                        : '${kv.tenLoaiRau} · ${kv.soLanDo} lần đo',
                    style: Chu.phu),
              ],
            ),
          ),
          const Icon(Icons.expand_more_rounded, color: Mau.laGia),
        ],
      ),
    );
  }

  Widget _oDinhDang(String ma, String nhan, IconData icon) {
    final chon = _dinhDang == ma;
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: chon ? Mau.laGia : Mau.the,
          borderRadius: BorderRadius.circular(Bo.vua),
          boxShadow: chon ? Bong.noi : Bong.mem,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(Bo.vua),
            onTap: () {
              setState(() => _dinhDang = ma);
              _capNhatXemTruoc();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  Icon(icon,
                      size: 28, color: chon ? Colors.white : Mau.laVua),
                  const SizedBox(height: 6),
                  Text(nhan,
                      style: TextStyle(
                          fontFamily: Chu.font,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: chon ? Colors.white : Mau.chu)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _boNoiDung() {
    // Nội dung nào dùng được với định dạng đang chọn
    bool duocChon(String ma) => switch (_dinhDang) {
          'pdf' => true,
          'zip' => ma == 'ban_do',
          _ => false,
        };
    bool dangBat(String ma) => switch (_dinhDang) {
          'pdf' => _noiDung.contains(ma),
          'zip' => ma == 'anh' || (ma == 'ban_do' && _noiDung.contains(ma)),
          _ => ma == 'bang',
        };

    return TheMem(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          ..._tenNoiDung.map((e) {
            final (ma, ten, icon) = e;
            final duoc = duocChon(ma);
            return CheckboxListTile(
              value: dangBat(ma),
              onChanged: duoc
                  ? (v) {
                      setState(() {
                        if (v == true) {
                          _noiDung.add(ma);
                        } else {
                          _noiDung.remove(ma);
                        }
                      });
                      _capNhatXemTruoc();
                    }
                  : null,
              controlAffinity: ListTileControlAffinity.trailing,
              activeColor: Mau.laGia,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              secondary: Icon(icon,
                  color: duoc || dangBat(ma) ? Mau.laVua : Mau.nenSau),
              title: Text(ten,
                  style: Chu.than.copyWith(
                      fontSize: 15,
                      color: duoc || dangBat(ma) ? Mau.chu : Mau.chuNhat)),
            );
          }),
          if (_dinhDang != 'pdf')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 16, color: Mau.chuNhat),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _dinhDang == 'csv'
                          ? 'CSV là bảng tính mở bằng Excel, chỉ gồm bảng chi tiết.'
                          : 'ZIP gồm ảnh có mask của từng lần quét, kèm bảng CSV.',
                      style: Chu.phu.copyWith(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _theXemTruoc() {
    final x = _xemTruoc;
    if (x == null) {
      return const TheMem(
        padding: EdgeInsets.all(30),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final soLan = (x['so_lan'] as num?)?.toInt() ?? 0;
    final md = (x['mat_do_tb'] as num?)?.toDouble();
    final cp = (x['che_phu_tb'] as num?)?.toDouble();
    final dem = (x['dem'] is Map)
        ? Map<String, dynamic>.from(x['dem'] as Map)
        : <String, dynamic>{};
    final soTrang = (x['so_trang'] as num?)?.toInt() ?? 1;
    final soAnh = (x['so_anh'] as num?)?.toInt() ?? 0;
    final kichThuoc = switch (_dinhDang) {
      'pdf' => '~$soTrang trang PDF',
      'zip' => '$soAnh ảnh trong file ZIP',
      _ => '$soLan dòng CSV',
    };

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: _dangXem ? 0.5 : 1,
      child: TheMem(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // đầu trang báo cáo thu nhỏ
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              decoration: const BoxDecoration(
                gradient: Mau.gradientLa,
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(Bo.lon)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                        switch (_dinhDang) {
                          'pdf' => Icons.picture_as_pdf_rounded,
                          'csv' => Icons.table_chart_rounded,
                          _ => Icons.folder_zip_rounded,
                        },
                        color: Mau.datBazan),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Báo cáo mật độ — ${x['ten_khu_vuc'] ?? ''}',
                            style: const TextStyle(
                                fontFamily: Chu.font,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                        const SizedBox(height: 3),
                        Text('${x['khoang'] ?? ''} · $kichThuoc',
                            style: const TextStyle(
                                fontFamily: Chu.font,
                                fontSize: 13,
                                color: Colors.white70)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: soLan == 0
                  ? const Row(
                      children: [
                        Icon(Icons.inbox_rounded, color: Mau.datKho),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                              'Không có lần đo nào trong khoảng này. '
                              'Chọn khoảng thời gian dài hơn.',
                              style: Chu.than),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Row(
                          children: [
                            _soXemTruoc('$soLan', 'lần đo'),
                            _soXemTruoc(md == null ? '—' : soVN(md),
                                'cây/m² TB'),
                            _soXemTruoc(
                                cp == null ? '—' : '${cp.toStringAsFixed(0)}%',
                                'che phủ TB'),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            for (final tt in ['dat', 'day', 'thua']) ...[
                              NhanMau('${Mau.nhanNgan(tt)} ${dem[tt] ?? 0}',
                                  Mau.theoTrangThai(tt),
                                  nen: Mau.nenTrangThai(tt)),
                              const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _soXemTruoc(String so, String nhan) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(so, style: Chu.conSo.copyWith(fontSize: 26)),
            Text(nhan, style: Chu.phu.copyWith(fontSize: 12.5)),
          ],
        ),
      );
}
