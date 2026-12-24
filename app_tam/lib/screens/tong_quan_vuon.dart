import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/chung.dart';
import 'chi_tiet_khu_vuc.dart';

/// Thứ tự xếp: khu quá thưa, quá dày lên đầu, rồi chưa đo, cuối là phù hợp.
const thuTuTrangThai = ['thua', 'day', 'chua_do', 'dat'];

/// Trạng thái lần đo gần nhất, chưa đo lần nào thì 'chua_do'.
String trangThaiKhu(KhuVuc kv) {
  final t = kv.trangThaiGanNhat;
  return (t == null || t == 'chua_ro') ? 'chua_do' : t;
}

List<KhuVuc> xepTheoTrangThai(List<KhuVuc> ds) => [...ds]..sort((a, b) {
    final c = thuTuTrangThai
        .indexOf(trangThaiKhu(a))
        .compareTo(thuTuTrangThai.indexOf(trangThaiKhu(b)));
    return c != 0 ? c : a.ten.compareTo(b.ten);
  });

Color mauKhu(String tt) =>
    tt == 'chua_do' ? const Color(0xFFBDB6A6) : Mau.theoTrangThai(tt);

/// Tổng quan cả vườn: mỗi khu vực là một thẻ có ảnh lần đo gần nhất.
class ManHinhTongQuanVuon extends StatefulWidget {
  const ManHinhTongQuanVuon({super.key});
  @override
  State<ManHinhTongQuanVuon> createState() => _ManHinhTongQuanVuonState();
}

class _ManHinhTongQuanVuonState extends State<ManHinhTongQuanVuon> {
  List<Vuon> _vuon = [];
  List<KhuVuc> _ds = [];
  int? _vuonId; // null = tất cả vườn
  String _loc = 'tat_ca'; // tat_ca | can_xu_ly | chua_do
  bool _dangTai = true;
  Object? _loi;

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    try {
      final v = await ApiService.layVuon();
      final k = await ApiService.layKhuVuc();
      if (!mounted) return;
      setState(() {
        _vuon = v;
        _ds = k;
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

  bool _canXuLy(KhuVuc k) => ['thua', 'day'].contains(trangThaiKhu(k));

  List<KhuVuc> get _theoVuon =>
      _ds.where((k) => _vuonId == null || k.vuonId == _vuonId).toList();

  Future<void> _mo(KhuVuc kv) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ManHinhChiTietKhuVuc(khuVucId: kv.id)));
    if (mounted) _tai();
  }

  @override
  Widget build(BuildContext context) {
    final tenVuon = _vuon.where((v) => v.id == _vuonId).firstOrNull?.ten;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tổng quan vườn'),
        actions: [
          if (_vuon.length > 1)
            // -1 = tất cả vườn (giá trị null bị menu coi như bấm ra ngoài)
            PopupMenuButton<int>(
              initialValue: _vuonId ?? -1,
              onSelected: (id) => setState(() => _vuonId = id == -1 ? null : id),
              itemBuilder: (_) => [
                const PopupMenuItem(value: -1, child: Text('Tất cả vườn')),
                ..._vuon.map(
                    (v) => PopupMenuItem(value: v.id, child: Text(v.ten))),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  Text(tenVuon ?? 'Tất cả vườn',
                      style: Chu.nhan.copyWith(color: Mau.laGia)),
                  const Icon(Icons.expand_more_rounded, color: Mau.laGia),
                ]),
              ),
            ),
        ],
      ),
      body: _dangTai
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(onRefresh: _tai, child: _than()),
    );
  }

  Widget _than() {
    if (_loi != null) {
      return ListView(children: [
        TrangTrong(
          icon: Icons.wifi_off_rounded,
          tieuDe: 'Không tải được',
          moTa: '$_loi',
          nut: OutlinedButton(onPressed: _tai, child: const Text('Thử lại')),
        ),
      ]);
    }
    if (_ds.isEmpty) {
      return ListView(children: const [
        TrangTrong(
          icon: Icons.yard_outlined,
          tieuDe: 'Chưa có khu vực',
          moTa: 'Thêm khu vực ở Dashboard để bắt đầu theo dõi.',
        ),
      ]);
    }

    final tatCa = xepTheoTrangThai(_theoVuon);
    final ds = tatCa.where((k) => switch (_loc) {
          'can_xu_ly' => _canXuLy(k),
          'chua_do' => trangThaiKhu(k) == 'chua_do',
          _ => true,
        }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _chip('tat_ca', 'Tất cả', tatCa.length),
              _chip('can_xu_ly', 'Cần xử lý', tatCa.where(_canXuLy).length),
              _chip('chua_do', 'Chưa đo',
                  tatCa.where((k) => trangThaiKhu(k) == 'chua_do').length),
            ],
          ),
        ),
        const SizedBox(height: KC.m),
        if (ds.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Text(
                _loc == 'can_xu_ly'
                    ? 'Không có khu nào cần xử lý'
                    : 'Không có khu vực nào',
                textAlign: TextAlign.center,
                style: Chu.phu),
          ),
        for (var i = 0; i < ds.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _the(ds[i])),
                  const SizedBox(width: 12),
                  Expanded(
                      child: i + 1 < ds.length
                          ? _the(ds[i + 1])
                          : const SizedBox.shrink()),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _chip(String ma, String nhan, int so) {
    final chon = _loc == ma;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text('$nhan  $so'),
        selected: chon,
        showCheckmark: false,
        onSelected: (_) => setState(() => _loc = ma),
        labelStyle: TextStyle(
            fontFamily: Chu.font,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: chon ? Colors.white : Mau.chu),
        selectedColor: Mau.laGia,
        backgroundColor: Mau.the,
        side: BorderSide(color: chon ? Mau.laGia : Mau.vien),
      ),
    );
  }

  /// Thẻ một khu vực: ảnh lần đo gần nhất, nhãn trạng thái, việc cần làm.
  Widget _the(KhuVuc kv) {
    final tt = trangThaiKhu(kv);
    final mau = mauKhu(tt);
    final md = kv.matDoGanNhat;
    final gy = kv.goiY;
    final lau = kv.lanDoCuoi != null &&
        DateTime.now().difference(kv.lanDoCuoi!).inDays > 7;

    return Container(
      decoration: BoxDecoration(
        color: Mau.the,
        borderRadius: BorderRadius.circular(Bo.vua),
        border: Border.all(color: Mau.vien),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Bo.vua),
          onTap: () => _mo(kv),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(Bo.vua)),
                  child: AspectRatio(aspectRatio: 4 / 3, child: _anh(kv)),
                ),
                Positioned(left: 8, top: 8, child: _nhan(tt, mau)),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kv.ten,
                        style: Chu.nhan.copyWith(fontSize: 15.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                        md == null
                            ? kv.tenLoaiRau
                            : '${kv.tenLoaiRau} · ${soVN(md, md == md.roundToDouble() ? 0 : 1)} cây/m²',
                        style: Chu.phu.copyWith(fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    if (gy != null && gy.canLam) ...[
                      const SizedBox(height: 6),
                      Row(children: [
                        Icon(
                            gy.hanhDong == 'dam'
                                ? Icons.add_rounded
                                : Icons.content_cut_rounded,
                            size: 16,
                            color: mau),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(gy.ngan,
                              style: Chu.nhan
                                  .copyWith(fontSize: 13.5, color: mau)),
                        ),
                      ]),
                    ],
                    const SizedBox(height: 6),
                    Text(
                        kv.lanDoCuoi == null
                            ? 'Chưa có lần đo'
                            : 'Đo ${baoLau(kv.lanDoCuoi!)}',
                        style: Chu.phu.copyWith(
                            fontSize: 12.5,
                            color: lau ? Mau.datBazan : Mau.chuNhat)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _anh(KhuVuc kv) {
    final thay = Container(
      color: Mau.laNhat,
      child: const Icon(Icons.eco_rounded, color: Mau.laVua, size: 36),
    );
    final dd = kv.anhDaiDien;
    if (dd == null || dd.isEmpty) return thay;
    return Image.network(
      ApiService.urlThuNho(dd, rong: 400),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => thay,
    );
  }

  Widget _nhan(String tt, Color mau) => Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                  color: tt == 'thua' ? Mau.vangTuoi : mau,
                  shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(tt == 'chua_do' ? 'Chưa đo' : Mau.nhanNgan(tt),
              style: Chu.nhan.copyWith(fontSize: 12.5, color: Mau.chu)),
        ]),
      );
}
