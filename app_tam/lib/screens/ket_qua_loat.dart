import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/chung.dart';
import '../widgets/dong_lan_do.dart';
import 'ket_qua.dart';

/// Kết quả khi chọn nhiều ảnh / video một lúc: tóm tắt cả loạt và danh
/// sách từng lần đo. Chạm vào một dòng để xem chi tiết hoặc ghi chú.
class ManHinhKetQuaLoat extends StatefulWidget {
  final List<LanDo> ketQua;
  final List<String> loi;
  const ManHinhKetQuaLoat({super.key, required this.ketQua, this.loi = const []});

  @override
  State<ManHinhKetQuaLoat> createState() => _ManHinhKetQuaLoatState();
}

class _ManHinhKetQuaLoatState extends State<ManHinhKetQuaLoat> {
  late List<LanDo> _ds = widget.ketQua;

  /// Mở lại một lần đo, quay về thì tải lại (có thể đã sửa ghi chú, xoá).
  Future<void> _mo(LanDo l) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => ManHinhKetQua(lanDo: l)));
    try {
      final moi = await ApiService.layLanDo(l.id);
      if (mounted) setState(() => _ds = [for (final x in _ds) x.id == l.id ? moi : x]);
    } catch (_) {
      // đã xoá
      if (mounted) setState(() => _ds = _ds.where((x) => x.id != l.id).toList());
    }
  }

  @override
  Widget build(BuildContext context) {
    final tongCay = _ds.fold<int>(0, (t, l) => t + l.soCay);
    final coMd = _ds.where((l) => l.matDo != null).toList();
    final mdTb = coMd.isEmpty
        ? null
        : coMd.fold<double>(0, (t, l) => t + l.matDo!) / coMd.length;
    int dem(String tt) => _ds.where((l) => l.trangThai == tt).length;

    return Scaffold(
      appBar: AppBar(title: Text('Kết quả ${widget.ketQua.length + widget.loi.length} tệp')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: Mau.gradientLa,
              borderRadius: BorderRadius.circular(Bo.lon),
              boxShadow: Bong.noi,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  _o('${_ds.length}', 'lần đo'),
                  _o('$tongCay', 'cây'),
                  _o(mdTb == null ? '—' : soVN(mdTb), 'cây/m² TB'),
                ]),
                const SizedBox(height: 12),
                Text(
                  'Phù hợp ${dem('dat')} · Quá dày ${dem('day')} · '
                  'Quá thưa ${dem('thua')}',
                  style: const TextStyle(
                      fontFamily: Chu.font, fontSize: 14.5, color: Colors.white),
                ),
              ],
            ),
          ),
          if (widget.loi.isNotEmpty) ...[
            const SizedBox(height: KC.l),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Mau.terracottaNhat,
                  borderRadius: BorderRadius.circular(Bo.vua)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${widget.loi.length} tệp không xử lý được',
                      style: Chu.nhan),
                  const SizedBox(height: 6),
                  ...widget.loi.map((e) => Text(e, style: Chu.phu)),
                ],
              ),
            ),
          ],
          const TieuDeMuc('Từng lần đo'),
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text('Chạm vào một lần đo để xem chi tiết, sửa khu vực '
                'hoặc ghi chú vị trí đo.', style: Chu.phu),
          ),
          ..._ds.map((l) => DongLanDo(l: l, onTap: () => _mo(l))),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Xong'),
          ),
        ],
      ),
    );
  }

  Widget _o(String so, String nhan) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(so, style: Chu.conSo.copyWith(color: Colors.white, fontSize: 32)),
            Text(nhan,
                style: const TextStyle(
                    fontFamily: Chu.font, fontSize: 13.5, color: Colors.white70)),
          ],
        ),
      );
}
