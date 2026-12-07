import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';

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
        'nhap_tay' => 'Vùng chụp ${dienTich.toStringAsFixed(2)} m²',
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
                  'Ảnh không cho biết vùng đất rộng bao nhiêu, nên cần một '
                  'trong các cách dưới đây để tính ra mật độ (cây/m²) và vẽ '
                  'bản đồ mật độ. Độ che phủ thì không cần diện tích.',
                  style: Chu.phu,
                ),
                const SizedBox(height: 8),
                const SizedBox(height: 6),
                ..._tenCheDo.entries.map((e) {
                  final chon = cd.cheDoDienTich == e.key;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TheMem(
                      bo: Bo.vua,
                      mau: chon ? Mau.laNhat : Mau.the,
                      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                      onTap: () => _doi(cheDo: e.key),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.value,
                                    style: Chu.nhan.copyWith(fontSize: 15.5)),
                                const SizedBox(height: 2),
                                Text(_giaiThichCheDo[e.key]!, style: Chu.phu),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                              chon
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: chon ? Mau.laGia : Mau.chuNhat),
                        ],
                      ),
                    ),
                  );
                }),
                if (cd.cheDoDienTich == 'chieu_cao') ...[
                  const SizedBox(height: 10),
                  Text('Chiều cao của bạn: ${cd.chieuCao.toStringAsFixed(0)} cm',
                      style: Chu.nhan),
                  Slider(
                    value: cd.chieuCao.clamp(140, 195).toDouble(),
                    min: 140,
                    max: 195,
                    divisions: 55,
                    activeColor: Mau.laGia,
                    onChanged: (v) => _doi(chieuCao: v),
                  ),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: Mau.nenPhu,
                        borderRadius: BorderRadius.circular(Bo.vua)),
                    child: const Text(
                      'Đây chỉ là ước tính: lệch 10% độ cao làm diện tích lệch '
                      'khoảng 21%. Giữ tư thế chụp giống nhau giữa các lần đo '
                      'thì số liệu mới so sánh được với nhau.',
                      style: Chu.phu,
                    ),
                  ),
                ],
                if (cd.cheDoDienTich == 'nhap_tay') ...[
                  const SizedBox(height: 10),
                  Text('Diện tích vùng chụp: ${cd.dienTich.toStringAsFixed(2)} m²',
                      style: Chu.nhan),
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
                  'Mỗi cây mô hình nhận ra đều kèm một mức tin cậy từ 0 đến 1. '
                  'Chỉ những cây có mức tin cậy từ ngưỡng này trở lên mới được đếm.',
                  style: Chu.phu,
                ),
                const SizedBox(height: 16),
                Text('Ngưỡng: ${cd.tinCay.toStringAsFixed(2)}', style: Chu.nhan),
                Slider(
                  value: cd.tinCay.clamp(0.3, 0.8).toDouble(),
                  min: 0.3,
                  max: 0.8,
                  divisions: 10,
                  activeColor: Mau.laGia,
                  onChanged: _doi,
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: Mau.nenPhu,
                      borderRadius: BorderRadius.circular(Bo.vua)),
                  child: const Text(
                    'Kéo thấp: bắt được cả cây nhỏ, cây bị che, nhưng dễ đếm nhầm '
                    'cỏ hoặc vật khác thành cây.\n'
                    'Kéo cao: chắc chắn hơn nhưng dễ bỏ sót cây.\n'
                    'Mặc định 0,50 là mức đã kiểm thử, nên giữ nếu không có lý do.',
                    style: Chu.phu,
                  ),
                ),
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
