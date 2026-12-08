import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/chon_khu_vuc.dart';
import '../widgets/chung.dart';
import 'chi_tiet_khu_vuc.dart';
import 'sua_khu_vuc.dart';

/// Vườn và khu vực của người đang đăng nhập.
///
/// Mỗi người là chủ vườn của mình: một người có thể có nhiều vườn, mỗi
/// vườn chia thành nhiều khu vực (luống, nhà kính...). Lần đo gắn vào khu
/// vực, còn vị trí cụ thể trong khu vực thì ghi ở phần ghi chú lần đo.
class ManHinhVuon extends StatefulWidget {
  const ManHinhVuon({super.key});
  @override
  State<ManHinhVuon> createState() => _ManHinhVuonState();
}

class _ManHinhVuonState extends State<ManHinhVuon> {
  List<Vuon> _vuon = [];
  List<KhuVuc> _khuVuc = [];
  bool _dangTai = true;
  Object? _loi;
  String _tim = '';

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
        _khuVuc = k;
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

  Future<void> _suaVuon([Vuon? v]) async {
    final ten = TextEditingController(text: v?.ten ?? '');
    final diaChi = TextEditingController(text: v?.diaChi ?? '');
    final ghiChu = TextEditingController(text: v?.ghiChu ?? '');
    final luu = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(v == null ? 'Thêm vườn' : 'Sửa vườn'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: ten,
                  autofocus: v == null,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: oNhap('Tên vườn', goiY: 'Ví dụ: Vườn nhà, Vườn Xuân Thọ')),
              const SizedBox(height: 10),
              TextField(
                  controller: diaChi,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: oNhap('Địa chỉ (không bắt buộc)')),
              const SizedBox(height: 10),
              TextField(
                  controller: ghiChu,
                  maxLines: 2,
                  decoration: oNhap('Ghi chú (không bắt buộc)')),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Huỷ')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Lưu')),
        ],
      ),
    );
    if (luu != true || !mounted) return;
    try {
      await ApiService.luuVuon(
          id: v?.id, ten: ten.text, diaChi: diaChi.text, ghiChu: ghiChu.text);
      _tai();
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
  }

  Future<void> _xoaVuon(Vuon v) async {
    final dongY = await xacNhan(
      context,
      tieuDe: 'Xoá vườn "${v.ten}"?',
      noiDung: v.soKhuVuc > 0
          ? 'Cả ${v.soKhuVuc} khu vực trong vườn cùng mọi lần đo, ảnh, video '
              'sẽ bị xoá hẳn, không khôi phục được.'
          : 'Vườn chưa có khu vực nào.',
      nutDongY: 'Xoá',
      nguyHiem: true,
    );
    if (!dongY || !mounted) return;
    try {
      await ApiService.xoaVuon(v.id);
      _tai();
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
  }

  Future<void> _themKhuVuc(Vuon v) async {
    final moi = await Navigator.push<KhuVuc>(context,
        MaterialPageRoute(builder: (_) => ManHinhSuaKhuVuc(vuonId: v.id)));
    if (moi != null) _tai();
  }

  Future<void> _moKhuVuc(KhuVuc kv) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ManHinhChiTietKhuVuc(khuVucId: kv.id)));
    _tai();
  }

  @override
  Widget build(BuildContext context) {
    final t = boDau(_tim);
    // vườn hiện ra nếu tên vườn khớp, hoặc có khu vực khớp
    final hien = _vuon.where((v) {
      if (t.isEmpty || boDau('${v.ten} ${v.diaChi}').contains(t)) return true;
      return _khuVuc.any((k) => k.vuonId == v.id && k.khop(_tim));
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Vườn và khu vực')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _suaVuon(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm vườn'),
      ),
      body: _dangTai
          ? const Center(child: CircularProgressIndicator())
          : _loi != null
              ? TrangTrong(
                  icon: Icons.wifi_off_rounded,
                  tieuDe: 'Không tải được',
                  moTa: '$_loi',
                  nut: OutlinedButton(
                      onPressed: _tai, child: const Text('Thử lại')))
              : RefreshIndicator(
                  onRefresh: _tai,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                    children: [
                      OTimKiem(
                          goiY: 'Tìm vườn hoặc khu vực',
                          onDoi: (v) => setState(() => _tim = v)),
                      const SizedBox(height: KC.l),
                      if (_vuon.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 30),
                          child: Text(
                              'Chưa có vườn nào. Bấm "Thêm vườn" để tạo vườn '
                              'đầu tiên, sau đó thêm các khu vực trong vườn.',
                              style: Chu.phu,
                              textAlign: TextAlign.center),
                        ),
                      if (_vuon.isNotEmpty && hien.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 30),
                          child: Text('Không tìm thấy vườn hay khu vực nào',
                              style: Chu.phu, textAlign: TextAlign.center),
                        ),
                      ...hien.map(_theVuon),
                    ],
                  ),
                ),
    );
  }

  Widget _theVuon(Vuon v) {
    var ds = _khuVuc.where((k) => k.vuonId == v.id).toList();
    final t = boDau(_tim);
    if (t.isNotEmpty && !boDau('${v.ten} ${v.diaChi}').contains(t)) {
      ds = ds.where((k) => k.khop(_tim)).toList();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: KC.l),
      child: TheMem(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      gradient: Mau.gradientLa,
                      borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.yard_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(v.ten, style: Chu.tieuDe.copyWith(fontSize: 18)),
                      Text(
                        [
                          '${v.soKhuVuc} khu vực',
                          if (v.diaChi.isNotEmpty) v.diaChi,
                        ].join(' · '),
                        style: Chu.phu,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (c) => c == 'sua' ? _suaVuon(v) : _xoaVuon(v),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'sua', child: Text('Sửa vườn')),
                    PopupMenuItem(value: 'xoa', child: Text('Xoá vườn')),
                  ],
                ),
              ],
            ),
            if (ds.isNotEmpty) const Divider(height: 18, endIndent: 8),
            ...ds.map((kv) => InkWell(
                  onTap: () => _moKhuVuc(kv),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        AnhThuNho(kv.anhDaiDien, coi: 44, bo: 12),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(kv.ten, style: Chu.nhan),
                              Text(
                                '${kv.tenLoaiRau} · '
                                '${kv.lanDoCuoi == null ? 'chưa đo' : 'đo ${baoLau(kv.lanDoCuoi!)}'}',
                                style: Chu.phu,
                              ),
                            ],
                          ),
                        ),
                        if (kv.trangThaiGanNhat != null)
                          NhanTrangThai(kv.trangThaiGanNhat!),
                        const Icon(Icons.chevron_right_rounded,
                            color: Mau.chuNhat),
                      ],
                    ),
                  ),
                )),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _themKhuVuc(v),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Thêm khu vực'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
