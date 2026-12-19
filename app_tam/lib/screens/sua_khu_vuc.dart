import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/chung.dart';
import 'quan_ly_loai_rau.dart';

/// Thêm hoặc sửa một khu vực trong vườn của mình.
/// Lưu xong trả về khu vực vừa lưu qua Navigator.pop.
class ManHinhSuaKhuVuc extends StatefulWidget {
  final KhuVuc? khuVuc; // null = thêm mới
  final int? vuonId; // thêm mới vào vườn này
  const ManHinhSuaKhuVuc({super.key, this.khuVuc, this.vuonId});

  @override
  State<ManHinhSuaKhuVuc> createState() => _ManHinhSuaKhuVucState();
}

class _ManHinhSuaKhuVucState extends State<ManHinhSuaKhuVuc> {
  final _oTen = TextEditingController();
  final _oDienTich = TextEditingController();
  final _oGhiChu = TextEditingController();
  String? _loaiRau;
  int? _vuonId;
  DateTime? _ngayTrong;
  List<LoaiRau>? _dsRau;
  List<Vuon> _dsVuon = [];
  bool _dangLuu = false;

  bool get _laSua => widget.khuVuc != null;

  @override
  void initState() {
    super.initState();
    final kv = widget.khuVuc;
    if (kv != null) {
      _oTen.text = kv.ten;
      _oDienTich.text = kv.dienTich == null ? '' : soGon(kv.dienTich!);
      _oGhiChu.text = kv.ghiChu;
      _loaiRau = kv.loaiRau;
      _ngayTrong = kv.ngayTrong;
      _vuonId = kv.vuonId;
    } else {
      _vuonId = widget.vuonId;
    }
    _taiRau();
  }

  @override
  void dispose() {
    _oTen.dispose();
    _oDienTich.dispose();
    _oGhiChu.dispose();
    super.dispose();
  }

  Future<void> _taiRau() async {
    try {
      final ds = await ApiService.layLoaiRau();
      final vuon = await ApiService.layVuon();
      if (!mounted) return;
      setState(() {
        _dsRau = ds;
        _dsVuon = vuon;
        if (_vuonId == null && vuon.isNotEmpty) _vuonId = vuon.first.id;
        if (_loaiRau == null && ds.isNotEmpty) _loaiRau = ds.first.ma;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _dsRau = []);
        baoLoi(context, e);
      }
    }
  }

  Future<void> _chonNgay() async {
    final homNay = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _ngayTrong ?? homNay,
      firstDate: DateTime(homNay.year - 2),
      lastDate: homNay,
      helpText: 'Ngày trồng',
    );
    if (d != null) setState(() => _ngayTrong = d);
  }

  Future<void> _luu() async {
    final ten = _oTen.text.trim();
    if (ten.isEmpty) {
      baoLoi(context, 'Chưa nhập tên khu vực');
      return;
    }
    if (_loaiRau == null) {
      baoLoi(context, 'Chưa chọn loại cây');
      return;
    }
    if (_vuonId == null) {
      baoLoi(context, 'Chưa có vườn. Tạo vườn trong Cài đặt → Vườn và khu vực.');
      return;
    }
    double? dienTich;
    if (_oDienTich.text.trim().isNotEmpty) {
      dienTich = docSo(_oDienTich.text);
      if (dienTich == null || dienTich <= 0) {
        baoLoi(context, 'Diện tích phải là một số lớn hơn 0');
        return;
      }
    }

    setState(() => _dangLuu = true);
    try {
      final kv = await ApiService.luuKhuVuc(
        id: widget.khuVuc?.id,
        vuonId: _vuonId,
        ten: ten,
        loaiRau: _loaiRau!,
        dienTich: dienTich,
        ngayTrong: _ngayTrong,
        ghiChu: _oGhiChu.text,
      );
      if (!mounted) return;
      baoXong(context, _laSua ? 'Đã lưu thay đổi' : 'Đã thêm khu vực ${kv.ten}');
      Navigator.pop(context, kv);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    } finally {
      if (mounted) setState(() => _dangLuu = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ds = _dsRau;
    return Scaffold(
      appBar: AppBar(title: Text(_laSua ? 'Sửa khu vực' : 'Thêm khu vực')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
        children: [
          TextField(
            controller: _oTen,
            style: Chu.than,
            textCapitalization: TextCapitalization.sentences,
            decoration: oNhap('Tên khu vực',
                goiY: 'Ví dụ: Luống 1, Nhà kính A1',
                icon: Icons.grass_rounded),
          ),
          const SizedBox(height: 14),
          if (_dsVuon.isNotEmpty)
          DropdownButtonFormField<int>(
            key: ValueKey('vuon${_dsVuon.length}'),
            initialValue: _dsVuon.any((v) => v.id == _vuonId) ? _vuonId : null,
            items: _dsVuon
                .map((v) => DropdownMenuItem(value: v.id, child: Text(v.ten)))
                .toList(),
            onChanged: (v) => setState(() => _vuonId = v),
            decoration: oNhap('Thuộc vườn', icon: Icons.yard_rounded),
          ),
          const SizedBox(height: 18),
          const Text('Loại cây', style: Chu.tieuDe),
          const SizedBox(height: 4),
          const Text(
              'Khoảng mật độ hợp lý của loại cây dùng để cảnh báo dày / thưa.',
              style: Chu.phu),
          const SizedBox(height: 6),
          if (ds == null)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (ds.isEmpty)
            const Text('Chưa có loại cây nào. Thêm loại cây trước.',
                style: Chu.than)
          else
            ...ds.map((r) => RadioListTile<String>(
                  value: r.ma,
                  groupValue: _loaiRau,
                  onChanged: (v) => setState(() => _loaiRau = v),
                  title: Text(r.ten, style: Chu.than),
                  subtitle: Text(
                      'Vừa ${soGon(r.min)}–${soGon(r.max)} cây/m²',
                      style: Chu.phu),
                  contentPadding: EdgeInsets.zero,
                  activeColor: Mau.laGia,
                )),
          if (ApiService.laQuanLy)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ManHinhQuanLyLoaiRau()));
                _taiRau();
              },
              icon: const Icon(Icons.tune_rounded, size: 19),
              label: const Text('Quản lý loại cây'),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _oDienTich,
            style: Chu.than,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: oNhap('Diện tích khu vực (m²) — không bắt buộc',
                icon: Icons.square_foot_rounded,
                chuThich: 'Chỉ để ghi chép. Mật độ vẫn tính theo vùng chụp.'),
          ),
          const SizedBox(height: 14),
          Material(
            color: Mau.the,
            borderRadius: BorderRadius.circular(Bo.vua),
            child: ListTile(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Bo.vua),
                  side: const BorderSide(color: Mau.vien)),
              leading: const Icon(Icons.event_rounded, color: Mau.laGia),
              title: const Text('Ngày trồng', style: Chu.phu),
              subtitle: Text(
                  _ngayTrong == null ? 'Chưa chọn' : ngayDayDu(_ngayTrong!),
                  style: Chu.than),
              trailing: _ngayTrong == null
                  ? const Icon(Icons.chevron_right_rounded)
                  : IconButton(
                      tooltip: 'Bỏ ngày trồng',
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () => setState(() => _ngayTrong = null),
                    ),
              onTap: _chonNgay,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _oGhiChu,
            style: Chu.than,
            maxLines: 3,
            minLines: 2,
            decoration: oNhap('Ghi chú', goiY: 'Ví dụ: giống xà lách lô lô'),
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
