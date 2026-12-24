import 'package:flutter/material.dart';

import '../api.dart';
import '../khung_chinh.dart';
import '../theme.dart';
import '../widgets/chung.dart';
import '../widgets/dong_lan_do.dart';
import 'ket_qua.dart';

/// Tab Lịch sử: toàn bộ lần đo, kể cả lần đo không thuộc khu vực nào.
/// Tìm theo vườn, khu vực, ghi chú hoặc ngày, lọc theo nguồn, nhóm theo ngày.
class ManHinhLichSu extends StatefulWidget {
  const ManHinhLichSu({super.key});
  @override
  State<ManHinhLichSu> createState() => ManHinhLichSuState();
}

class ManHinhLichSuState extends State<ManHinhLichSu> {
  List<LanDo>? _ds;
  Object? _loi;
  String _tim = '';
  String? _nguon; // null = tất cả
  final _oTim = TextEditingController();

  static const _locNguon = <(String?, String)>[
    (null, 'Tất cả'),
    ('truc_tiep', 'Realtime'),
    ('anh', 'Ảnh'),
    ('video', 'Video'),
  ];

  @override
  void initState() {
    super.initState();
    taiLai();
  }

  @override
  void dispose() {
    _oTim.dispose();
    super.dispose();
  }

  Future<void> taiLai() async {
    try {
      final ds = await ApiService.layLichSu(gioiHan: 500);
      if (mounted) {
        setState(() {
          _ds = ds;
          _loi = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _ds ??= [];
          _loi = e;
        });
      }
    }
  }

  /// Khớp tên vườn, khu vực, ghi chú, loại cây, hoặc ngày dạng 13/10,
  /// 13/10/2026. Không phân biệt dấu: gõ "luong 1" vẫn ra "Luống 1".
  bool _khop(LanDo l) {
    if (_nguon != null && l.nguon != _nguon) return false;
    final q = boDau(_tim.trim());
    if (q.isEmpty) return true;
    final t = l.thoiDiem;
    final chuoi = [
      l.viTri,
      l.ghiChu,
      l.tenLoaiRau ?? '',
      '${t.day}/${t.month}',
      '${haiSo(t.day)}/${haiSo(t.month)}',
      '${haiSo(t.day)}/${haiSo(t.month)}/${t.year}',
      '${t.day}/${t.month}/${t.year}',
    ].join(' | ');
    return boDau(chuoi).contains(q);
  }

  static const _thu = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ nhật'
  ];

  /// "Hôm nay · 13/10", "Hôm qua · 12/10", "Thứ Hai · 11/10".
  String _tenNhom(DateTime ngay) {
    final n = DateTime.now();
    final d = DateTime(n.year, n.month, n.day).difference(ngay).inDays;
    final dm = '${haiSo(ngay.day)}/${haiSo(ngay.month)}';
    if (d == 0) return 'Hôm nay · $dm';
    if (d == 1) return 'Hôm qua · $dm';
    final namKhac = ngay.year != n.year ? '/${ngay.year}' : '';
    return '${_thu[ngay.weekday - 1]} · $dm$namKhac';
  }

  Future<void> _mo(LanDo l) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => ManHinhKetQua(lanDo: l)));
    if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
  }

  @override
  Widget build(BuildContext context) {
    final ds = _ds;
    return Scaffold(
      appBar: AppBar(
          toolbarHeight: 68, titleSpacing: 20, title: const Text('Lịch sử')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Bo.vua),
                border: Border.all(color: Mau.vien),
              ),
              child: TextField(
                controller: _oTim,
                onChanged: (v) => setState(() => _tim = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Tìm vườn, khu vực, ghi chú hoặc ngày',
                  hintStyle: Chu.phu.copyWith(fontSize: 15),
                  filled: true,
                  fillColor: Mau.the,
                  prefixIcon:
                      const Icon(Icons.search_rounded, color: Mau.chuNhat),
                  suffixIcon: _tim.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Xoá ô tìm',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _oTim.clear();
                            setState(() => _tim = '');
                          },
                        ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(Bo.vua),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 60,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              children: _locNguon.map((m) {
                final chon = _nguon == m.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(m.$2),
                    selected: chon,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _nguon = m.$1),
                    labelStyle: TextStyle(
                        fontFamily: Chu.font,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: chon ? Colors.white : Mau.chu),
                    selectedColor: Mau.laGia,
                    backgroundColor: Mau.the,
                    side: BorderSide(color: chon ? Mau.laGia : Mau.vien),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: ds == null
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(onRefresh: taiLai, child: _danhSach(ds)),
          ),
        ],
      ),
    );
  }

  Widget _danhSach(List<LanDo> tatCa) {
    if (_loi != null && tatCa.isEmpty) {
      return ListView(children: [
        TrangTrong(
          icon: Icons.wifi_off_rounded,
          tieuDe: 'Không tải được',
          moTa: '$_loi',
          nut: OutlinedButton(onPressed: taiLai, child: const Text('Thử lại')),
        ),
      ]);
    }
    final ds = tatCa.where(_khop).toList();
    if (ds.isEmpty) {
      return ListView(children: [
        tatCa.isEmpty
            ? const TrangTrong(
                icon: Icons.history_rounded,
                tieuDe: 'Chưa có lần đo',
                moTa: 'Các lần đo sẽ hiện ở đây')
            : const TrangTrong(
                icon: Icons.search_off_rounded,
                tieuDe: 'Không tìm thấy',
                moTa: 'Thử tìm tên khu vực khác, hoặc ngày dạng 13/10'),
      ]);
    }

    // nhóm theo ngày, danh sách đã sắp xếp mới nhất trước
    final con = <Widget>[];
    DateTime? ngayTruoc;
    for (final l in ds) {
      final t = l.thoiDiem;
      final ngay = DateTime(t.year, t.month, t.day);
      if (ngay != ngayTruoc) {
        final soLan = ds
            .where((x) =>
                x.thoiDiem.year == t.year &&
                x.thoiDiem.month == t.month &&
                x.thoiDiem.day == t.day)
            .length;
        con.add(Padding(
          padding: EdgeInsets.only(top: con.isEmpty ? 6 : 18, bottom: 10),
          child: Row(
            children: [
              Text(_tenNhom(ngay), style: Chu.tieuDe.copyWith(fontSize: 16)),
              const SizedBox(width: 8),
              Text('$soLan lần đo', style: Chu.phu),
            ],
          ),
        ));
        ngayTruoc = ngay;
      }
      con.add(DongLanDo(l: l, hienNgay: false, onTap: () => _mo(l)));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
      children: con,
    );
  }
}
