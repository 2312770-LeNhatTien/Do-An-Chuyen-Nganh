import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:ultralytics_yolo/ultralytics_yolo.dart';

import 'api.dart';
import 'screens/cai_dat.dart';

/// Một cây đếm được trên điện thoại.
class CayOffline {
  int so = 0;
  final double x1, y1, x2, y2;
  final String lop;
  CayOffline(this.x1, this.y1, this.x2, this.y2, this.lop);

  double get tamX => (x1 + x2) / 2;
  double get tamY => (y1 + y2) / 2;
}

/// Kết quả đếm trên điện thoại khi không có mạng. Chỉ để xem tạm, khi có
/// mạng máy chủ sẽ đếm lại bằng mô hình gốc và lưu vào lịch sử.
class KetQuaOffline {
  final Uint8List? anh; // ảnh đã xoay đúng chiều, dùng để vẽ
  final Uint8List? mask; // lớp tô màu vùng lá do plugin vẽ sẵn
  final int rong, cao;
  final List<CayOffline> cay;
  final double? chePhu; // quét trực tiếp offline không tính
  final double? dienTich, matDo;
  final String trangThai, thongBao;
  final String? tenLoaiRau;
  final double? nguongMin, nguongMax;

  /// Video, quét trực tiếp: tổng số cây cả khu vực (ảnh và [cay] chỉ là
  /// một khung tiêu biểu) và số cây trung bình mỗi khung.
  final int? tongVideo;
  final double? trungBinhMoiKhung;

  KetQuaOffline({
    required this.anh,
    required this.mask,
    required this.rong,
    required this.cao,
    required this.cay,
    required this.chePhu,
    required this.dienTich,
    required this.matDo,
    required this.trangThai,
    required this.thongBao,
    this.tenLoaiRau,
    this.nguongMin,
    this.nguongMax,
    this.tongVideo,
    this.trungBinhMoiKhung,
  });

  bool get laVideo => tongVideo != null;
  int get soCay => tongVideo ?? cay.length;
}

/// Đếm cây ngay trên điện thoại bằng mô hình TFLite (cùng mô hình với máy
/// chủ, xuất sang TFLite). Làm giống các bước của máy chủ trong dem_cay.py
/// và mat_do.py: lọc lá ở mép, đánh số cây, tính diện tích, mật độ, độ che phủ.
class DemOffline {
  static YOLO? _yolo;
  static String? _tepDangNap;

  // cùng số liệu với config.py của máy chủ
  static const _leAnh = 0.03;
  static const _dienTichBienMin = 0.02;
  static const _fovNgang = 65.0, _fovDoc = 50.0, _buChieuCao = 100.0;

  /// Súp lơ dùng bản 3 lớp, xà lách và bắp cải dùng bản 2 lớp (giống máy chủ).
  static String _tepMoHinh(String? maLoai) => maLoai == 'sup_lo'
      ? 'assets/models/ba_lop.tflite'
      : 'assets/models/hai_lop.tflite';

  static Future<YOLO> _napMoHinh(String tep) async {
    if (_yolo != null && _tepDangNap == tep) return _yolo!;
    await _yolo?.dispose();
    // mặc định plugin chỉ giữ 30 vùng, ảnh nhiều cây sẽ bị thiếu
    final y = YOLO(modelPath: tep, task: YOLOTask.segment, numItemsThreshold: 300);
    await y.loadModel();
    _yolo = y;
    _tepDangNap = tep;
    return y;
  }

  /// Đếm một ảnh. [kv] là khu vực đang chọn (null nếu đo thử).
  static Future<KetQuaOffline> dem(File tep, KhuVuc? kv, CaiDat cd) async {
    final (png, rong, cao) = await _xoayDungChieu(await tep.readAsBytes());
    final yolo = await _napMoHinh(_tepMoHinh(kv?.loaiRau));
    final kq = await yolo.predict(png,
        confidenceThreshold: cd.tinCay, iouThreshold: 0.7);

    final tatCa = _docCay(kq);
    final cay = _xepThuTu(
        tatCa.where((c) => _hopLe(c, rong.toDouble(), cao.toDouble())).toList());
    final mask = kq['maskPng'] is Uint8List ? kq['maskPng'] as Uint8List : null;
    final chePhu = mask == null ? 0.0 : await _tinhChePhu(mask);

    final lr = await _chonLoaiCay(cay, kv);
    final dt = _dienTich(cd);
    final matDo = dt == null ? null : cay.length / dt;
    final (tt, tb) = _danhGia(matDo, lr?.min, lr?.max);
    return KetQuaOffline(
      anh: png,
      mask: mask,
      rong: rong,
      cao: cao,
      cay: cay,
      chePhu: chePhu,
      dienTich: dt,
      matDo: matDo,
      trangThai: tt,
      thongBao: tb,
      tenLoaiRau: lr?.ten,
      nguongMin: lr?.min,
      nguongMax: lr?.max,
    );
  }

  static double _so(dynamic v) => (v as num?)?.toDouble() ?? 0;

  static List<CayOffline> _docCay(Map<String, dynamic> kq) =>
      (kq['boxes'] as List? ?? [])
          .map((b) => CayOffline(_so(b['x1']), _so(b['y1']), _so(b['x2']),
              _so(b['y2']), '${b['className'] ?? b['class'] ?? ''}'))
          .toList();

  // -------------------------------------------------------------------
  // VIDEO
  // -------------------------------------------------------------------

  static const _kenhVideo = MethodChannel('dem_cay/video');

  /// Đếm video trên điện thoại: lấy khoảng 3 khung mỗi giây (tối đa 90 khung,
  /// xem MainActivity.kt), đếm từng khung rồi nối cây giữa các khung bằng
  /// [BoTheoDoi] để một cây chỉ tính một lần. Kém chính xác hơn máy chủ.
  static Future<KetQuaOffline> demVideo(File tep, KhuVuc? kv, CaiDat cd,
      {void Function(int xong, int tong)? tienDo}) async {
    final khung = await _kenhVideo.invokeListMethod<Uint8List>('layKhung', {
      'duong_dan': tep.path,
      'khung_moi_giay': 3,
      'toi_da': 90,
      'canh': 960,
    });
    if (khung == null || khung.isEmpty) {
      throw Exception('Không đọc được video');
    }
    final yolo = await _napMoHinh(_tepMoHinh(kv?.loaiRau));
    final bo = BoTheoDoi(minLan: 2);
    var tongChePhu = 0.0;
    Map<String, dynamic>? tieuBieu;
    Uint8List? anhTieuBieu;
    for (var i = 0; i < khung.length; i++) {
      final kq = await yolo.predict(khung[i],
          confidenceThreshold: cd.tinCay, iouThreshold: 0.7);
      final coAnh = kq['imageSize'] as Map? ?? {};
      final w = _so(coAnh['width']), h = _so(coAnh['height']);
      bo.capNhat(_docCay(kq)
          .map((c) => (Rect.fromLTRB(c.x1 / w, c.y1 / h, c.x2 / w, c.y2 / h), c.lop))
          .toList());
      final mask = kq['maskPng'];
      if (mask is Uint8List) tongChePhu += await _tinhChePhu(mask);
      // lấy khung ở giữa video làm ảnh minh hoạ
      if (i == khung.length ~/ 2) {
        tieuBieu = kq;
        anhTieuBieu = khung[i];
      }
      tienDo?.call(i + 1, khung.length);
    }

    final giua = tieuBieu!;
    final co = giua['imageSize'] as Map? ?? {};
    final rong = (co['width'] as num?)?.toInt() ?? 1;
    final cao = (co['height'] as num?)?.toInt() ?? 1;
    final lr = await _chonLoaiCay(
        bo.loaiNhieuNhat == null ? [] : [CayOffline(0, 0, 0, 0, bo.loaiNhieuNhat!)],
        kv);
    final dt = _dienTich(cd);
    // giống máy chủ: mật độ = số cây trung bình mỗi khung / diện tích khung
    final matDo = dt == null ? null : bo.trungBinhMoiKhung / dt;
    final (tt, tb) = _danhGia(matDo, lr?.min, lr?.max);
    return KetQuaOffline(
      anh: anhTieuBieu!,
      mask: giua['maskPng'] is Uint8List ? giua['maskPng'] as Uint8List : null,
      rong: rong,
      cao: cao,
      cay: _xepThuTu(_docCay(giua)),
      chePhu: (tongChePhu / khung.length * 10).round() / 10,
      dienTich: dt,
      matDo: matDo,
      trangThai: tt,
      thongBao: tb,
      tenLoaiRau: lr?.ten,
      nguongMin: lr?.min,
      nguongMax: lr?.max,
      tongVideo: bo.tong,
      trungBinhMoiKhung: bo.trungBinhMoiKhung,
    );
  }

  /// Dùng cho màn quét trực tiếp offline: đường dẫn mô hình theo loại cây.
  static String moHinhCho(String? maLoai) => _tepMoHinh(maLoai);

  /// Tổng hợp kết quả quét trực tiếp offline (không có ảnh từng khung).
  static Future<KetQuaOffline> ketQuaTrucTiep(
      BoTheoDoi bo, Uint8List? anh, KhuVuc? kv, CaiDat cd) async {
    var rong = 1, cao = 1;
    if (anh != null) {
      final codec = await ui.instantiateImageCodec(anh);
      final a = (await codec.getNextFrame()).image;
      rong = a.width;
      cao = a.height;
      a.dispose();
    }
    final lr = await _chonLoaiCay(
        bo.loaiNhieuNhat == null ? [] : [CayOffline(0, 0, 0, 0, bo.loaiNhieuNhat!)],
        kv);
    final dt = _dienTich(cd);
    final matDo = dt == null ? null : bo.trungBinhMoiKhung / dt;
    final (tt, tb) = _danhGia(matDo, lr?.min, lr?.max);
    return KetQuaOffline(
      anh: anh,
      mask: null,
      rong: rong,
      cao: cao,
      cay: const [],
      chePhu: null,
      dienTich: dt,
      matDo: matDo,
      trangThai: tt,
      thongBao: tb,
      tenLoaiRau: lr?.ten,
      nguongMin: lr?.min,
      nguongMax: lr?.max,
      tongVideo: bo.tong,
      trungBinhMoiKhung: bo.trungBinhMoiKhung,
    );
  }

  /// Ảnh chụp dọc lưu kèm cờ xoay (EXIF). Flutter giải mã có xoay theo cờ,
  /// rồi lưu lại thành PNG để plugin và màn hình kết quả thấy cùng một ảnh.
  static Future<(Uint8List, int, int)> _xoayDungChieu(Uint8List byte) async {
    final codec = await ui.instantiateImageCodec(byte);
    final anh = (await codec.getNextFrame()).image;
    final png = await anh.toByteData(format: ui.ImageByteFormat.png);
    final kq = (png!.buffer.asUint8List(), anh.width, anh.height);
    anh.dispose();
    return kq;
  }

  /// Bỏ vùng vừa chạm mép ảnh vừa nhỏ: thường là lá thò vào từ ngoài khung
  /// (giống hop_le trong dem_cay.py).
  static bool _hopLe(CayOffline c, double w, double h) {
    final chamMep = c.x1 < w * _leAnh ||
        c.y1 < h * _leAnh ||
        c.x2 > w * (1 - _leAnh) ||
        c.y2 > h * (1 - _leAnh);
    final tiLe = (c.x2 - c.x1) * (c.y2 - c.y1) / (w * h);
    return !(chamMep && tiLe < _dienTichBienMin);
  }

  /// Đánh số từng hàng từ trên xuống, trong hàng từ trái sang phải.
  static List<CayOffline> _xepThuTu(List<CayOffline> ds) {
    ds.sort((a, b) => a.tamY.compareTo(b.tamY));
    final kq = <CayOffline>[];
    var hang = <CayOffline>[];
    void xongHang() {
      hang.sort((a, b) => a.tamX.compareTo(b.tamX));
      kq.addAll(hang);
      hang = [];
    }

    for (final c in ds) {
      if (hang.isNotEmpty && c.tamY - hang.first.tamY > (c.y2 - c.y1) * 0.5) {
        xongHang();
      }
      hang.add(c);
    }
    xongHang();
    for (var i = 0; i < kq.length; i++) {
      kq[i].so = i + 1;
    }
    return kq;
  }

  /// Phần trăm điểm ảnh có lá trên lớp mask plugin trả về.
  static Future<double> _tinhChePhu(Uint8List maskPng) async {
    final codec = await ui.instantiateImageCodec(maskPng);
    final anh = (await codec.getNextFrame()).image;
    final rgba = await anh.toByteData(format: ui.ImageByteFormat.rawRgba);
    final tong = anh.width * anh.height;
    anh.dispose();
    if (rgba == null || tong == 0) return 0;
    var coLa = 0;
    for (var i = 3; i < rgba.lengthInBytes; i += 4) {
      if (rgba.getUint8(i) > 0) coLa++;
    }
    return (coLa / tong * 1000).round() / 10;
  }

  /// Ngưỡng theo loại cây của khu vực; nếu mô hình nhận ra loại khác thì
  /// lấy theo loại nhận ra (giống _chon_loai_cay ở máy chủ).
  static Future<LoaiRau?> _chonLoaiCay(List<CayOffline> cay, KhuVuc? kv) async {
    final ds = await ApiService.loaiRauDaLuu();
    final dem = <String, int>{};
    for (final c in cay) {
      dem[c.lop] = (dem[c.lop] ?? 0) + 1;
    }
    final nhieuNhat = dem.isEmpty
        ? null
        : dem.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final theoMoHinh = ds.where((l) => l.ma == nhieuNhat).firstOrNull;
    if (theoMoHinh != null) return theoMoHinh;
    if (kv != null) {
      return LoaiRau(
          ma: kv.loaiRau, ten: kv.tenLoaiRau, min: kv.matDoMin, max: kv.matDoMax);
    }
    return ds.firstOrNull;
  }

  /// Diện tích vùng chụp, công thức giống mat_do.dien_tich_tu_chieu_cao.
  static double? _dienTich(CaiDat cd) {
    if (cd.cheDoDienTich == 'nhap_tay') {
      return cd.dienTich > 0 ? cd.dienTich : null;
    }
    if (cd.cheDoDienTich != 'chieu_cao') return null;
    final d = max(0.2, (cd.chieuCao - _buChieuCao) / 100);
    double tanNua(double doo) => tan(doo / 2 * pi / 180);
    return (2 * d * tanNua(_fovNgang)) * (2 * d * tanNua(_fovDoc));
  }

  static (String, String) _danhGia(double? matDo, double? min, double? max) {
    if (matDo == null || min == null || max == null) {
      return ('chua_ro', 'Chưa đo được diện tích nên chưa tính được mật độ');
    }
    if (matDo < min) return ('thua', 'Trồng thưa. Còn chỗ trống, nên dặm thêm cây.');
    if (matDo > max) return ('day', 'Trồng dày. Cây dễ thiếu nắng và bí gió.');
    return ('dat', 'Mật độ vừa. Cây có đủ chỗ phát triển.');
  }
}

/// Nối cây giữa các khung hình liên tiếp để một cây chỉ được đếm một lần
/// (bản đơn giản của tracking BoT-SORT trên máy chủ).
///
/// Toạ độ đưa vào đã chia cho kích thước ảnh (0..1). Mỗi khung:
/// 1. Ước lượng camera dịch bao nhiêu: lấy trung vị độ lệch từ mỗi vùng mới
///    tới vết gần nhất.
/// 2. Dời các vết theo độ dịch đó rồi ghép vùng với vết gần nhất (tham lam,
///    cặp gần trước).
/// 3. Vùng không ghép được thành vết mới. Vết thấy đủ [minLan] khung mới
///    tính là một cây; vết mất quá 5 khung thì bỏ.
class BoTheoDoi {
  final int minLan;
  BoTheoDoi({this.minLan = 3});

  final _vet = <_Vet>[];
  final _daDem = <_Vet>{};
  int _soKhung = 0;
  double _tongCay = 0;

  int get tong => _daDem.length;
  double get trungBinhMoiKhung => _soKhung == 0 ? 0 : _tongCay / _soKhung;

  String? get loaiNhieuNhat {
    final dem = <String, int>{};
    for (final v in _daDem) {
      final l = v.lopChinh;
      if (l != null) dem[l] = (dem[l] ?? 0) + 1;
    }
    if (dem.isEmpty) return null;
    return dem.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  void capNhat(List<(Rect, String)> ds) {
    _soKhung++;
    _tongCay += ds.length;
    final dich = _uocLuongDich(ds);
    for (final v in _vet) {
      v.hop = v.hop.shift(dich);
    }

    final cap = <(double, int, _Vet)>[];
    for (var i = 0; i < ds.length; i++) {
      for (final v in _vet) {
        final d = (ds[i].$1.center - v.hop.center).distance;
        if (d < v.kich * 0.6) cap.add((d, i, v));
      }
    }
    cap.sort((a, b) => a.$1.compareTo(b.$1));
    final vungXong = <int>{};
    final vetXong = <_Vet>{};
    for (final (_, i, v) in cap) {
      if (vungXong.contains(i) || vetXong.contains(v)) continue;
      vungXong.add(i);
      vetXong.add(v);
      v.capNhat(ds[i].$1, ds[i].$2);
      if (v.soLan >= minLan) _daDem.add(v);
    }
    for (final v in _vet) {
      if (!vetXong.contains(v)) v.vang++;
    }
    _vet.removeWhere((v) => v.vang > 5);
    for (var i = 0; i < ds.length; i++) {
      if (!vungXong.contains(i)) _vet.add(_Vet(ds[i].$1, ds[i].$2));
    }
  }

  Offset _uocLuongDich(List<(Rect, String)> ds) {
    if (_vet.isEmpty) return Offset.zero;
    final dx = <double>[], dy = <double>[];
    for (final (hop, _) in ds) {
      _Vet? ganNhat;
      var dMin = double.infinity;
      for (final v in _vet) {
        final d = (hop.center - v.hop.center).distance;
        if (d < dMin) {
          dMin = d;
          ganNhat = v;
        }
      }
      if (ganNhat != null && dMin < ganNhat.kich * 1.5) {
        dx.add(hop.center.dx - ganNhat.hop.center.dx);
        dy.add(hop.center.dy - ganNhat.hop.center.dy);
      }
    }
    if (dx.isEmpty) return Offset.zero;
    double giua(List<double> l) => (l..sort())[l.length ~/ 2];
    return Offset(giua(dx), giua(dy));
  }
}

class _Vet {
  Rect hop;
  int soLan = 1;
  int vang = 0;
  final _lop = <String, int>{};

  _Vet(this.hop, String lop) {
    _lop[lop] = 1;
  }

  double get kich => max(hop.width, hop.height);

  String? get lopChinh => _lop.isEmpty
      ? null
      : _lop.entries.reduce((a, b) => a.value >= b.value ? a : b).key;

  void capNhat(Rect moi, String lop) {
    hop = moi;
    soLan++;
    vang = 0;
    _lop[lop] = (_lop[lop] ?? 0) + 1;
  }
}
