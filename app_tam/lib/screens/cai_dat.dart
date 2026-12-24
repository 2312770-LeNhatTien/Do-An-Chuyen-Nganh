import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../widgets/chung.dart';

/// Cài đặt đo lưu trên điện thoại, đọc lại mỗi lần đo.
///
/// Loại cây không còn chọn ở đây: mỗi khu vực đã gắn sẵn loại cây của nó.
/// Cách tính diện tích thì phụ thuộc người cầm máy (chiều cao mỗi người
/// khác nhau) nên vẫn để trên từng điện thoại.
class CaiDat {
  final String cheDoDienTich;
  final double chieuCao, dienTich;

  /// Ngưỡng tin cậy: mô hình chắc chắn từ mức này trở lên mới tính là cây.
  final double tinCay;

  CaiDat(this.cheDoDienTich, this.chieuCao, this.dienTich, [this.tinCay = 0.5]);

  static Future<CaiDat> doc() async {
    final p = await SharedPreferences.getInstance();
    return CaiDat(
      p.getString('che_do_dien_tich') ?? 'chieu_cao',
      p.getDouble('chieu_cao') ?? 165,
      p.getDouble('dien_tich') ?? 0.5,
      p.getDouble('nguong_tin_cay') ?? 0.5,
    );
  }

  Future<void> luu() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('che_do_dien_tich', cheDoDienTich);
    await p.setDouble('chieu_cao', chieuCao);
    await p.setDouble('dien_tich', dienTich);
    await p.setDouble('nguong_tin_cay', tinCay);
  }

  /// Mô tả ngắn để hiện ở Trang chủ.
  String get moTa => switch (cheDoDienTich) {
        'chieu_cao' => 'Ước tính từ chiều cao ${chieuCao.toStringAsFixed(0)} cm',
        'nhap_tay' => 'Vùng chụp ${soVN(dienTich, 2)} m²',
        _ => 'Chỉ đếm cây, không tính mật độ',
      };

  // --- khu vực chọn lần trước, để lần sau mở app khỏi chọn lại ---

  static Future<int?> khuVucLanTruoc() async =>
      (await SharedPreferences.getInstance()).getInt('khu_vuc_chon');

  static Future<void> nhoKhuVuc(int? id) async {
    final p = await SharedPreferences.getInstance();
    if (id == null) {
      await p.remove('khu_vuc_chon');
    } else {
      await p.setInt('khu_vuc_chon', id);
    }
  }
}

/// Chọn cách tính diện tích vùng chụp. Thay đổi được lưu ngay.
class ManHinhCaiDatDo extends StatefulWidget {
  const ManHinhCaiDatDo({super.key});
  @override
  State<ManHinhCaiDatDo> createState() => _ManHinhCaiDatDoState();
}

class _ManHinhCaiDatDoState extends State<ManHinhCaiDatDo> {
  CaiDat? _cd;

  static const _tenCheDo = {
    'chieu_cao': 'Ước tính từ chiều cao của tôi',
    'nhap_tay': 'Tôi tự nhập diện tích',
    'khong': 'Chỉ đếm cây, không tính mật độ',
  };

  static const _giaiThichCheDo = {
    'chieu_cao': 'Đứng thẳng, duỗi tay chụp thẳng xuống. Tiện nhất.',
    'nhap_tay': 'Dùng khi đã đo trước vùng chụp, ví dụ đặt khung đo.',
    'khong': 'Chỉ hiện số cây, không có mật độ và bản đồ mật độ.',
  };

  @override
  void initState() {
    super.initState();
    CaiDat.doc().then((cd) {
      if (mounted) setState(() => _cd = cd);
    });
  }

  void _doi({String? cheDo, double? chieuCao, double? dienTich}) {
    final cu = _cd!;
    final moi = CaiDat(cheDo ?? cu.cheDoDienTich, chieuCao ?? cu.chieuCao,
        dienTich ?? cu.dienTich, cu.tinCay);
    setState(() => _cd = moi);
    moi.luu();
  }

  @override
  Widget build(BuildContext context) {
    final cd = _cd;
    return Scaffold(
      appBar: AppBar(title: const Text('Cách tính diện tích')),
      body: cd == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
              children: [
                const Text(
                  'Cần biết ảnh chụp trúng bao nhiêu mét vuông đất thì mới tính '
                  'được mật độ (cây/m²).',
                  style: Chu.phu,
                ),
                const SizedBox(height: KC.l),
                TheMem(
                  padding: EdgeInsets.zero,
                  child: RadioGroup<String>(
                    groupValue: cd.cheDoDienTich,
                    onChanged: (v) => _doi(cheDo: v),
                    child: Column(children: [
                      for (final (i, e) in _tenCheDo.entries.indexed) ...[
                        if (i > 0) const Divider(height: 1, indent: 56),
                        RadioListTile<String>(
                          value: e.key,
                          activeColor: Mau.laGia,
                          contentPadding: const EdgeInsets.fromLTRB(6, 4, 16, 4),
                          title: Text(e.value,
                              style: Chu.nhan.copyWith(fontSize: 15.5)),
                          subtitle:
                              Text(_giaiThichCheDo[e.key]!, style: Chu.phu),
                        ),
                      ],
                    ]),
                  ),
                ),
                if (cd.cheDoDienTich == 'chieu_cao') ...[
                  _dongGiaTri(
                      'Chiều cao của bạn', '${cd.chieuCao.toStringAsFixed(0)} cm'),
                  Slider(
                    value: cd.chieuCao.clamp(140, 195).toDouble(),
                    min: 140,
                    max: 195,
                    divisions: 55,
                    activeColor: Mau.laGia,
                    onChanged: (v) => _doi(chieuCao: v),
                  ),
                  const Text(
                    'Đây chỉ là ước tính: cầm máy cao hoặc thấp hơn 10% thì diện '
                    'tích lệch khoảng 21%. Lần nào cũng nên chụp cùng một tư thế '
                    'để so sánh được với nhau.',
                    style: Chu.phu,
                  ),
                ],
                if (cd.cheDoDienTich == 'nhap_tay') ...[
                  _dongGiaTri('Diện tích vùng chụp', '${soVN(cd.dienTich, 2)} m²'),
                  Slider(
                    value: cd.dienTich.clamp(0.1, 2.0).toDouble(),
                    min: 0.1,
                    max: 2.0,
                    divisions: 38,
                    activeColor: Mau.laGia,
                    onChanged: (v) => _doi(dienTich: v),
                  ),
                  const Text(
                    'Ví dụ khung đo 80 × 60 cm là 0,48 m².',
                    style: Chu.phu,
                  ),
                ],
              ],
            ),
    );
  }
}


/// Chỉnh ngưỡng tin cậy của mô hình. Thay đổi được lưu ngay.
class ManHinhTinCay extends StatefulWidget {
  const ManHinhTinCay({super.key});
  @override
  State<ManHinhTinCay> createState() => _ManHinhTinCayState();
}

class _ManHinhTinCayState extends State<ManHinhTinCay> {
  CaiDat? _cd;

  @override
  void initState() {
    super.initState();
    CaiDat.doc().then((cd) {
      if (mounted) setState(() => _cd = cd);
    });
  }

  void _doi(double v) {
    final cu = _cd!;
    final moi = CaiDat(cu.cheDoDienTich, cu.chieuCao, cu.dienTich,
        double.parse(v.toStringAsFixed(2)));
    setState(() => _cd = moi);
    moi.luu();
  }

  @override
  Widget build(BuildContext context) {
    final cd = _cd;
    return Scaffold(
      appBar: AppBar(title: const Text('Ngưỡng tin cậy')),
      body: cd == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
              children: [
                const Text(
                  'Mô hình chấm cho mỗi cây một điểm chắc chắn từ 0 đến 1. Cây '
                  'có điểm từ ngưỡng này trở lên mới được đếm.',
                  style: Chu.phu,
                ),
                _dongGiaTri('Ngưỡng', soVN(cd.tinCay, 2)),
                Slider(
                  value: cd.tinCay.clamp(0.3, 0.8).toDouble(),
                  min: 0.3,
                  max: 0.8,
                  divisions: 10,
                  activeColor: Mau.laGia,
                  onChanged: _doi,
                ),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text('Thấp: bắt được cây nhỏ, cây bị che nhưng dễ '
                          'đếm nhầm cỏ', style: Chu.phu),
                    ),
                    SizedBox(width: KC.xl),
                    Expanded(
                      child: Text('Cao: ít nhầm hơn nhưng dễ bỏ sót cây',
                          textAlign: TextAlign.right, style: Chu.phu),
                    ),
                  ],
                ),
                const SizedBox(height: KC.l),
                const Text('Mức 0,50 là mức nhóm đã kiểm thử, nên giữ nguyên.',
                    style: Chu.phu),
                const SizedBox(height: 12),
                if (cd.tinCay != 0.5)
                  TextButton(
                    onPressed: () => _doi(0.5),
                    child: const Text('Đặt lại mặc định 0,50'),
                  ),
              ],
            ),
    );
  }
}

/// Tên bên trái, giá trị đang chọn to bên phải, đặt ngay trên thanh kéo.
Widget _dongGiaTri(String ten, String giaTri) => Padding(
      padding: const EdgeInsets.only(top: KC.xl),
      child: Row(children: [
        Expanded(child: Text(ten, style: Chu.nhan)),
        Text(giaTri, style: Chu.tieuDe),
      ]),
    );
