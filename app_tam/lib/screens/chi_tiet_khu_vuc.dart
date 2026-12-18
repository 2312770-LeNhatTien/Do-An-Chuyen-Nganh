import 'package:flutter/material.dart';

import '../api.dart';
import '../khung_chinh.dart';
import '../theme.dart';
import '../widgets/chung.dart';
import '../widgets/dien_bien.dart';
import '../widgets/dong_lan_do.dart';
import '../widgets/goi_y.dart';
import 'ket_qua.dart';
import 'sua_khu_vuc.dart';
import 'xuat_bao_cao.dart';

/// Một khu vực: thông tin, biểu đồ mật độ và độ che phủ qua các lần đo,
/// lịch sử đo. Chủ vườn sửa / xoá khu vực ở đây.
class ManHinhChiTietKhuVuc extends StatefulWidget {
  final int khuVucId;
  const ManHinhChiTietKhuVuc({super.key, required this.khuVucId});

  @override
  State<ManHinhChiTietKhuVuc> createState() => _ManHinhChiTietKhuVucState();
}

class _ManHinhChiTietKhuVucState extends State<ManHinhChiTietKhuVuc> {
  KhuVuc? _kv;
  List<DiemDienBien> _dienBien = [];
  List<LanDo> _lichSu = [];
  Object? _loi;

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    try {
      final kv = await ApiService.layMotKhuVuc(widget.khuVucId);
      final db = await ApiService.layDienBien(widget.khuVucId);
      final ls = await ApiService.layLichSu(khuVucId: widget.khuVucId);
      if (!mounted) return;
      setState(() {
        _kv = kv;
        _dienBien = db;
        _lichSu = ls;
        _loi = null;
      });
    } catch (e) {
      if (mounted) setState(() => _loi = e);
    }
  }

  Future<void> _sua() async {
    final kv = _kv;
    if (kv == null) return;
    final moi = await Navigator.push<KhuVuc>(context,
        MaterialPageRoute(builder: (_) => ManHinhSuaKhuVuc(khuVuc: kv)));
    if (moi != null) _tai();
  }

  Future<void> _xoa() async {
    final kv = _kv;
    if (kv == null) return;
    final dongY = await xacNhan(
      context,
      tieuDe: 'Xoá khu vực "${kv.ten}"?',
      noiDung: kv.soLanDo > 0
          ? 'Cả ${kv.soLanDo} lần đo cùng ảnh, video của khu vực này cũng bị '
              'xoá hẳn, không khôi phục được.'
          : 'Khu vực chưa có lần đo nào.',
      nutDongY: 'Xoá',
      nguyHiem: true,
    );
    if (!dongY || !mounted) return;
    try {
      await ApiService.xoaKhuVuc(kv.id);
      if (!mounted) return;
      baoXong(context, 'Đã xoá khu vực ${kv.ten}');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
  }

  void _doKhuVucNay() {
    final kv = _kv;
    if (kv == null) return;
    final khung = KhungChinh.cua(context);
    Navigator.popUntil(context, (r) => r.isFirst);
    khung?.doKhuVuc(kv.id);
  }

  @override
  Widget build(BuildContext context) {
    final kv = _kv;
    return Scaffold(
      appBar: AppBar(
        title: Text(kv?.ten ?? 'Khu vực'),
        actions: [
          if (kv != null)
            IconButton(
              icon: const Icon(Icons.ios_share_rounded),
              tooltip: 'Xuất báo cáo khu vực',
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ManHinhXuatBaoCao(khuVucId: kv.id))),
            ),
          if (kv != null)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'sua' ? _sua() : _xoa(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'sua', child: Text('Sửa khu vực')),
                PopupMenuItem(value: 'xoa', child: Text('Xoá khu vực')),
              ],
            ),
        ],
      ),
      body: kv == null
          ? (_loi == null
              ? const Center(child: CircularProgressIndicator())
              : TrangTrong(
                  icon: Icons.error_outline_rounded,
                  tieuDe: 'Không tải được',
                  moTa: '$_loi',
                  nut: OutlinedButton(
                      onPressed: _tai, child: const Text('Thử lại'))))
          : RefreshIndicator(
              onRefresh: _tai,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
                children: [
                  _theThongTin(kv),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _doKhuVucNay,
                    icon: const Icon(Icons.center_focus_strong_rounded),
                    label: const Text('Đo khu vực này'),
                  ),
                  ..._phanBieuDo(kv),
                  TieuDeMuc('Các lần đo (${_lichSu.length})'),
                  if (_lichSu.isEmpty)
                    const Text('Chưa đo lần nào.', style: Chu.phu),
                  ..._lichSu.map((l) => DongLanDo(
                        l: l,
                        hienKhuVuc: false,
                        onTap: () async {
                          await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => ManHinhKetQua(lanDo: l)));
                          _tai();
                        },
                      )),
                ],
              ),
            ),
    );
  }

  Widget _theThongTin(KhuVuc kv) {
    final hang = <(String, String)>[
      if (kv.tenVuon.isNotEmpty) ('Vườn', kv.tenVuon),
      ('Loại cây', kv.tenLoaiRau),
      ('Mật độ hợp lý', '${soGon(kv.matDoMin)}–${soGon(kv.matDoMax)} cây/m²'),
      if (kv.ngayTrong != null)
        (
          'Ngày trồng',
          '${ngayDayDu(kv.ngayTrong!)} (${kv.soNgaySauTrong} ngày)'
        ),
      if (kv.dienTich != null)
        ('Diện tích', '${soGon(kv.dienTich!)} m²'),
      if (kv.lanDoCuoi != null) ('Đo gần nhất', ngayGio(kv.lanDoCuoi!)),
    ];

    return TheMem(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (kv.anhDaiDien != null)
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(Bo.lon)),
              child: SizedBox(
                height: 150,
                width: double.infinity,
                child: Image.network(
                  ApiService.urlThuNho(kv.anhDaiDien!, rong: 800),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(color: Mau.laNhat),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
          ...hang.map((h) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(h.$1, style: Chu.than)),
                    Text(h.$2, style: Chu.nhan),
                  ],
                ),
              )),
          if (kv.ghiChu.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(kv.ghiChu, style: Chu.phu),
          ],
          if (kv.trangThaiGanNhat != null) ...[
            const SizedBox(height: 10),
            Row(children: [
              const Text('Lần đo gần nhất: ', style: Chu.phu),
              NhanMau(Mau.nhanTrangThai(kv.trangThaiGanNhat!),
                  Mau.theoTrangThai(kv.trangThaiGanNhat!),
                  nen: Mau.nenTrangThai(kv.trangThaiGanNhat!)),
            ]),
          ],
          if (kv.goiY != null && kv.goiY!.hanhDong != 'giu') ...[
            const SizedBox(height: 10),
            TheGoiY(kv.goiY!),
          ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _phanBieuDo(KhuVuc kv) {
    if (_dienBien.isEmpty) return [];
    final ngay = gopTheoNgay(_dienBien, kv);
    final nxMd = xuHuongMatDo(_dienBien);
    final nxCp = xuHuongChePhu(_dienBien);

    Widget the(String tieuDe, Widget bd) => TheMem(
          padding: const EdgeInsets.fromLTRB(14, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 14),
                child: Text(tieuDe, style: Chu.tieuDe),
              ),
              bd,
            ],
          ),
        );

    return [
      const SizedBox(height: KC.l),
      TheTinhTrang(kv: kv, ngay: ngay),
      const SizedBox(height: KC.l),
      the('Mật độ qua các lần đo', bieuDoMatDo(kv, ngay)),
      if (nxMd != null) ...[
        const SizedBox(height: 12),
        NhanXet(nxMd),
      ],
      const SizedBox(height: KC.l),
      the('Độ che phủ qua các lần đo', bieuDoChePhu(kv, ngay)),
      if (nxCp != null) ...[
        const SizedBox(height: 12),
        NhanXet(nxCp, icon: Icons.eco_rounded),
      ],
    ];
  }
}
