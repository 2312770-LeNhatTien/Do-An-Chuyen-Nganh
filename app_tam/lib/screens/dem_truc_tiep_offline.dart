import 'package:flutter/material.dart';
import 'package:ultralytics_yolo/ultralytics_yolo.dart';

import '../api.dart';
import '../dem_offline.dart';
import '../dong_bo.dart';
import '../theme.dart';
import '../widgets/chung.dart';
import 'cai_dat.dart';
import 'ket_qua_offline.dart';

/// Quét trực tiếp khi không có mạng: mô hình chạy ngay trên điện thoại
/// (khung camera YOLOView của plugin), [BoTheoDoi] nối cây giữa các khung
/// để không đếm trùng khi lia máy. Kém chính xác hơn quét qua máy chủ.
class ManHinhDemTrucTiepOffline extends StatefulWidget {
  final KhuVuc? khuVuc;
  final CaiDat caiDat;
  const ManHinhDemTrucTiepOffline(
      {super.key, required this.khuVuc, required this.caiDat});

  @override
  State<ManHinhDemTrucTiepOffline> createState() => _TrangThai();
}

class _TrangThai extends State<ManHinhDemTrucTiepOffline> {
  final _dieuKhien = YOLOViewController();
  // ở khung hình liên tục (khoảng 15-30 khung/giây) nên đòi thấy 5 khung
  final _bo = BoTheoDoi(minLan: 5);
  int _soCay = 0;
  bool _dangLuu = false;

  void _coKetQua(List<YOLOResult> ds) {
    if (_dangLuu) return;
    _bo.capNhat(ds.map((r) => (r.normalizedBox, r.className)).toList());
    if (_bo.tong != _soCay && mounted) setState(() => _soCay = _bo.tong);
  }

  Future<void> _dung() async {
    setState(() => _dangLuu = true);
    try {
      final anh = await _dieuKhien.captureFrame();
      final kq = await DemOffline.ketQuaTrucTiep(
          _bo, anh, widget.khuVuc, widget.caiDat);
      await DongBo.them(kq, widget.khuVuc, widget.caiDat,
          nguon: 'truc_tiep', loaiCay: _bo.loaiNhieuNhat, anhKhung: anh);
      if (!mounted) return;
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) => ManHinhKetQuaOffline(
                  kq: kq,
                  tenKhuVuc: widget.khuVuc?.tenDayDu ?? 'Không chọn khu vực')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _dangLuu = false);
      baoLoi(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          YOLOView(
            modelPath: DemOffline.moHinhCho(widget.khuVuc?.loaiRau),
            task: YOLOTask.segment,
            controller: _dieuKhien,
            confidenceThreshold: widget.caiDat.tinCay,
            onResult: _coKetQua,
            // mặc định chỉ giữ 30 vùng mỗi khung, ruộng dày sẽ thiếu
            onModelLoad: (_, __) => _dieuKhien.setNumItemsThreshold(300),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Đóng',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Đếm trên điện thoại (không có mạng)',
                          style: TextStyle(color: Colors.white, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _bangSo(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bangSo() => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(Bo.lon),
        ),
        child: Row(
          children: [
            Text('$_soCay',
                style: Chu.conSo.copyWith(color: Colors.white, fontSize: 44)),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('cây đã đếm\nLia chậm, giữ máy ngang tầm',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
            ),
            FilledButton(
              onPressed: _dangLuu ? null : _dung,
              child: Text(_dangLuu ? 'Đang lưu...' : 'Dừng'),
            ),
          ],
        ),
      );
}
