import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/chung.dart';

/// Quản lý loại cây và khoảng mật độ hợp lý của từng loại.
///
/// Đây là "ngưỡng cảnh báo có thể cấu hình": trước đây phải sửa config.py
/// trên máy chủ, nay quản lý chỉnh ngay trong app.
class ManHinhQuanLyLoaiRau extends StatefulWidget {
  const ManHinhQuanLyLoaiRau({super.key});
  @override
  State<ManHinhQuanLyLoaiRau> createState() => _ManHinhQuanLyLoaiRauState();
}

class _ManHinhQuanLyLoaiRauState extends State<ManHinhQuanLyLoaiRau> {
  List<LoaiRau>? _ds;

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    try {
      final ds = await ApiService.layLoaiRau();
      if (mounted) setState(() => _ds = ds);
    } catch (e) {
      if (mounted) {
        setState(() => _ds = []);
        baoLoi(context, e);
      }
    }
  }

  Future<void> _mo([LoaiRau? lr]) async {
    final daLuu = await Navigator.push<bool>(context,
        MaterialPageRoute(builder: (_) => _ManHinhSuaLoaiRau(loaiRau: lr)));
    if (daLuu == true) _tai();
  }

  @override
  Widget build(BuildContext context) {
    final ds = _ds;
    return Scaffold(
      appBar: AppBar(title: const Text('Loại cây và ngưỡng')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _mo(),
        backgroundColor: Mau.laGia,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm loại cây'),
      ),
      body: ds == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
              children: [
                const Text(
                  'Mỗi loại cây có một khoảng mật độ hợp lý. Đo ra thấp hơn '
                  'là thưa, cao hơn là dày, và ứng dụng sẽ cảnh báo. Đổi '
                  'ngưỡng chỉ áp dụng cho các lần đo sau.',
                  style: Chu.phu,
                ),
                const SizedBox(height: 12),
                ...ds.map((r) => Padding(
                      padding: const EdgeInsets.only(bottom: KC.m),
                      child: TheMem(
                      bo: Bo.vua,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      onTap: () => _mo(r),
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(14, 4, 10, 4),
                        leading: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                              color: Mau.laNhat,
                              borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.eco_rounded,
                              color: Mau.laGia),
                        ),
                        title: Text(r.ten,
                            style: Chu.nhan.copyWith(fontSize: 16.5)),
                        subtitle: Text(
                          'Vừa ${soGon(r.min)}–${soGon(r.max)} cây/m² · '
                          '${r.soKhuVuc} khu vực'
                          '${r.ghiChu.isNotEmpty ? '\n${r.ghiChu}' : ''}',
                          style: Chu.phu,
                        ),
                        trailing: const Icon(Icons.edit_rounded,
                            color: Mau.chuNhat),
                      ),
                    ),
                    )),
              ],
            ),
    );
  }
}

class _ManHinhSuaLoaiRau extends StatefulWidget {
  final LoaiRau? loaiRau;
  const _ManHinhSuaLoaiRau({this.loaiRau});

  @override
  State<_ManHinhSuaLoaiRau> createState() => _ManHinhSuaLoaiRauState();
}

class _ManHinhSuaLoaiRauState extends State<_ManHinhSuaLoaiRau> {
  final _oTen = TextEditingController();
  final _oMin = TextEditingController();
  final _oMax = TextEditingController();
  final _oGhiChu = TextEditingController();
  final _oHang = TextEditingController();
  final _oCay = TextEditingController();
  bool _dangLuu = false;

  @override
  void initState() {
    super.initState();
    final lr = widget.loaiRau;
    if (lr != null) {
      _oTen.text = lr.ten;
      _oMin.text = soGon(lr.min);
      _oMax.text = soGon(lr.max);
      _oGhiChu.text = lr.ghiChu;
    }
  }

  @override
  void dispose() {
    for (final o in [_oTen, _oMin, _oMax, _oGhiChu, _oHang, _oCay]) {
      o.dispose();
    }
    super.dispose();
  }

  /// mật độ (cây/m²) = 10000 / (khoảng cách hàng cm × khoảng cách cây cm)
  /// Lấy ±10% quanh con số đó làm khoảng hợp lý.
  void _tinhTuKhoangCach() {
    final hang = docSo(_oHang.text);
    final cay = docSo(_oCay.text);
    if (hang == null || cay == null || hang <= 0 || cay <= 0) {
      baoLoi(context, 'Nhập khoảng cách hàng và khoảng cách cây (cm)');
      return;
    }
    final md = 10000 / (hang * cay);
    setState(() {
      _oMin.text = (md * 0.9).toStringAsFixed(0);
      _oMax.text = (md * 1.1).toStringAsFixed(0);
      if (_oGhiChu.text.trim().isEmpty) {
        _oGhiChu.text =
            'Trồng ${soGon(hang)} × ${soGon(cay)} cm ≈ ${md.toStringAsFixed(0)} cây/m²';
      }
    });
  }

  Future<void> _luu() async {
    final min = docSo(_oMin.text);
    final max = docSo(_oMax.text);
    if (_oTen.text.trim().isEmpty) {
      baoLoi(context, 'Chưa nhập tên loại cây');
      return;
    }
    if (min == null || max == null) {
      baoLoi(context, 'Nhập mật độ thấp nhất và cao nhất');
      return;
    }
    if (min <= 0 || min >= max) {
      baoLoi(context, 'Mật độ thấp nhất phải lớn hơn 0 và nhỏ hơn mật độ cao nhất');
      return;
    }
    setState(() => _dangLuu = true);
    try {
      await ApiService.luuLoaiRau(
        ma: widget.loaiRau?.ma,
        ten: _oTen.text,
        min: min,
        max: max,
        ghiChu: _oGhiChu.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    } finally {
      if (mounted) setState(() => _dangLuu = false);
    }
  }

  Future<void> _xoa() async {
    final lr = widget.loaiRau!;
    final dongY = await xacNhan(context,
        tieuDe: 'Xoá loại cây "${lr.ten}"?',
        noiDung: 'Các lần đo cũ vẫn giữ nguyên.',
        nutDongY: 'Xoá',
        nguyHiem: true);
    if (!dongY || !mounted) return;
    try {
      await ApiService.xoaLoaiRau(lr.ma);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sua = widget.loaiRau != null;
    const so = TextInputType.numberWithOptions(decimal: true);
    return Scaffold(
      appBar: AppBar(
        title: Text(sua ? 'Sửa loại cây' : 'Thêm loại cây'),
        actions: [
          if (sua)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Xoá',
              onPressed: _xoa,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
        children: [
          TextField(
            controller: _oTen,
            style: Chu.than,
            textCapitalization: TextCapitalization.sentences,
            decoration: oNhap('Tên loại cây',
                goiY: 'Ví dụ: Cải thảo', icon: Icons.eco_rounded),
          ),
          const TieuDeMuc('Khoảng mật độ hợp lý (cây/m²)'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _oMin,
                  style: Chu.than,
                  keyboardType: so,
                  decoration: oNhap('Thấp nhất'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _oMax,
                  style: Chu.than,
                  keyboardType: so,
                  decoration: oNhap('Cao nhất'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: Mau.nenPhu, borderRadius: BorderRadius.circular(13)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Tính từ khoảng cách trồng', style: Chu.nhan),
                const SizedBox(height: 4),
                const Text(
                  'Mật độ = 10000 ÷ (khoảng cách hàng × khoảng cách cây). '
                  'Ví dụ 20 × 20 cm là 25 cây/m². Ứng dụng lấy lệch 10% hai '
                  'bên làm khoảng hợp lý.',
                  style: Chu.phu,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _oHang,
                        style: Chu.than,
                        keyboardType: so,
                        decoration: oNhap('Hàng (cm)').copyWith(
                            fillColor: Mau.nen),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _oCay,
                        style: Chu.than,
                        keyboardType: so,
                        decoration: oNhap('Cây (cm)').copyWith(
                            fillColor: Mau.nen),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _tinhTuKhoangCach,
                  child: const Text('Tính và điền vào'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _oGhiChu,
            style: Chu.than,
            maxLines: 2,
            decoration: oNhap('Ghi chú'),
          ),
          const SizedBox(height: 26),
          FilledButton(
            onPressed: _dangLuu ? null : _luu,
            child: Text(_dangLuu ? 'Đang lưu...' : 'Lưu'),
          ),
        ],
      ),
    );
  }
}
