import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/chung.dart';

/// Cài đặt → Mô hình AI: mô hình đang dùng, bộ dữ liệu, các loại cây
/// nhận ra được, kết quả đánh giá, quy trình làm mô hình và giấy phép.
///
/// Số liệu huấn luyện máy chủ đọc thẳng từ tệp best.pt, nên thay mô hình
/// mới (thêm loại cây) thì trang này tự cập nhật.
class ManHinhMoHinhAI extends StatefulWidget {
  const ManHinhMoHinhAI({super.key});
  @override
  State<ManHinhMoHinhAI> createState() => _ManHinhMoHinhAIState();
}

class _ManHinhMoHinhAIState extends State<ManHinhMoHinhAI> {
  Map<String, dynamic>? _j;
  Object? _loi;

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    try {
      final j = await ApiService.layMoHinh();
      if (mounted) setState(() => _j = j);
    } catch (e) {
      if (mounted) setState(() => _loi = e);
    }
  }

  Map<String, dynamic> _m(String k) =>
      Map<String, dynamic>.from((_j?[k] as Map?) ?? {});

  String _pt(dynamic v) =>
      v == null ? '—' : '${((v as num) * 100).toStringAsFixed(1).replaceAll('.', ',')}%';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mô hình AI')),
      body: _j == null
          ? (_loi == null
              ? const Center(child: CircularProgressIndicator())
              : TrangTrong(
                  icon: Icons.error_outline_rounded,
                  tieuDe: 'Không tải được',
                  moTa: '$_loi',
                  nut: OutlinedButton(
                      onPressed: _tai, child: const Text('Thử lại'))))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
              children: [
                _dau(),
                const TieuDeMuc('Loại cây nhận ra được'),
                _loaiCay(),
                const TieuDeMuc('Bộ dữ liệu'),
                _boDuLieu(),
                const TieuDeMuc('Độ chính xác'),
                _danhGia(),
                const TieuDeMuc('Huấn luyện'),
                _huanLuyen(),
                const TieuDeMuc('Quy trình'),
                _quyTrinh(),
                const TieuDeMuc('Giấy phép'),
                _giayPhep(),
              ],
            ),
    );
  }

  Widget _dau() {
    final m = _m('mo_hinh');
    final ts = (m['so_tham_so'] as num?)?.toDouble() ?? 0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: Mau.gradientLa,
        borderRadius: BorderRadius.circular(Bo.lon),
        boxShadow: Bong.noi,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.memory_rounded, color: Colors.white, size: 34),
          const SizedBox(height: 10),
          Text('${m['ten'] ?? ''}',
              style: const TextStyle(
                  fontFamily: Chu.font,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          const SizedBox(height: 4),
          const Text(
              'Khoanh viền từng cây trong ảnh, nhờ đó đếm được số cây, '
              'tính độ che phủ và nhận ra loại cây.',
              style: TextStyle(
                  fontFamily: Chu.font, fontSize: 14, color: Colors.white70)),
          const SizedBox(height: 14),
          Row(children: [
            _o('${(ts / 1e6).toStringAsFixed(2).replaceAll('.', ',')} tr', 'tham số'),
            _o('${m['dung_luong_mb'] ?? '—'} MB', 'dung lượng'),
            _o('${(_j?['loai_cay'] as List?)?.length ?? 0}', 'loại cây'),
          ]),
          if ('${m['thiet_bi'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Đang chạy: ${m['thiet_bi']}',
                style: const TextStyle(
                    fontFamily: Chu.font, fontSize: 13, color: Colors.white70)),
          ],
        ],
      ),
    );
  }

  Widget _o(String so, String nhan) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(so,
                style: const TextStyle(
                    fontFamily: Chu.font,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
            Text(nhan,
                style: const TextStyle(
                    fontFamily: Chu.font, fontSize: 12.5, color: Colors.white70)),
          ],
        ),
      );

  Widget _loaiCay() {
    final ds = ((_j?['loai_cay'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return TheMem(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < ds.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 70, endIndent: 16),
            ListTile(
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: Mau.laNhat, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.eco_rounded, color: Mau.laGia),
              ),
              title: Text(ds[i]['ten'] ?? ds[i]['ma'] ?? '', style: Chu.nhan),
              subtitle: Text(
                ds[i]['co_trong_danh_muc'] == true
                    ? 'Mã ${ds[i]['ma']} · vừa ${soGon((ds[i]['mat_do_min'] as num).toDouble())}–'
                        '${soGon((ds[i]['mat_do_max'] as num).toDouble())} cây/m²'
                    : 'Mã ${ds[i]['ma']} · chưa có trong danh mục loại cây, '
                        'quản lý cần thêm loại cây tên tương ứng',
                style: Chu.phu,
              ),
              trailing: ds[i]['co_trong_danh_muc'] == true
                  ? null
                  : const Icon(Icons.warning_amber_rounded, color: Mau.datKho),
            ),
          ],
        ],
      ),
    );
  }

  Widget _bang(List<(String, String)> hang) => TheMem(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
        child: Column(
          children: hang
              .map((h) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                            width: 110, child: Text(h.$1, style: Chu.phu)),
                        Expanded(child: Text(h.$2, style: Chu.than)),
                      ],
                    ),
                  ))
              .toList(),
        ),
      );

  Widget _boDuLieu() {
    final ds = ((_j?['bo_du_lieu'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return Column(
      children: [
        for (final d in ds) ...[
          _bang([
            ('Bộ dữ liệu', '${d['ten']}'),
            ('Loại cây', '${d['loai_cay']}'),
            ('Quy mô', '${d['so_anh']} ảnh · khoảng ${d['so_cay']} cây'),
            ('Nguồn', '${d['nguon']}'),
            ('Giấy phép', '${d['giay_phep']}'),
          ]),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _danhGia() {
    final d = _m('danh_gia');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: TheSoLieu(giaTri: _pt(d['map50']), nhan: 'mAP50')),
          const SizedBox(width: 10),
          Expanded(child: TheSoLieu(giaTri: _pt(d['map50_95']), nhan: 'mAP50-95')),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TheSoLieu(giaTri: _pt(d['precision']), nhan: 'Precision')),
          const SizedBox(width: 10),
          Expanded(child: TheSoLieu(giaTri: _pt(d['recall']), nhan: 'Recall')),
        ]),
        const SizedBox(height: 8),
        const Text(
          'Đo trên các ảnh kiểm tra mô hình chưa thấy lúc học. Precision: '
          'trong các cây máy khoanh, bao nhiêu phần trăm là cây thật. Recall: '
          'trong các cây thật, máy tìm ra được bao nhiêu phần trăm. mAP50 '
          'gộp cả hai, càng gần 100% càng tốt.',
          style: Chu.phu,
        ),
      ],
    );
  }

  Widget _huanLuyen() {
    final h = _m('huan_luyen');
    return _bang([
      ('Nơi huấn luyện', '${h['noi_huan_luyen'] ?? ''}'),
      ('Số vòng (epoch)', '${h['so_epoch'] ?? '—'}'),
      ('Cỡ ảnh', '${h['kich_thuoc_anh'] ?? '—'} px'),
      ('Batch', '${h['batch'] ?? '—'}'),
      ('Ngưỡng tin cậy', 'mặc định ${_j?['nguong_tin_cay_mac_dinh']}, đổi trong Cài đặt'),
    ]);
  }

  Widget _quyTrinh() {
    const buoc = [
      ('Thu thập', 'Chụp ảnh ruộng rau nhìn từ trên xuống.'),
      ('Gán nhãn', 'Khoanh viền từng cây trên CVAT.'),
      ('Huấn luyện', 'Train YOLO11n-seg trên Google Colab.'),
      ('Đánh giá', 'Đo mAP, Precision, Recall trên ảnh kiểm tra.'),
      ('Ứng dụng', 'Đưa mô hình lên máy chủ để app đếm cây.'),
    ];
    return TheMem(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        children: [
          for (var i = 0; i < buoc.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                        color: Mau.laGia, shape: BoxShape.circle),
                    child: Text('${i + 1}',
                        style: const TextStyle(
                            fontFamily: Chu.font,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '${buoc[i].$1}  ', style: Chu.nhan),
                      TextSpan(text: buoc[i].$2, style: Chu.than),
                    ])),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _giayPhep() {
    final ds = ((_j?['giay_phep'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return _bang([for (final g in ds) ('${g['ten']}', '${g['giay_phep']}')]);
  }
}
