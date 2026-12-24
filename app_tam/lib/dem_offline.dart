import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:ultralytics_yolo/ultralytics_yolo.dart';

import 'api.dart';
import 've_offline.dart';
import 'screens/cai_dat.dart';

/// Một cây mô hình nhận ra trên điện thoại. Toạ độ chia theo khung hình (0..1).
class CayOffline {
  int? so; // số thứ tự, null nếu chưa được tính
  final Rect hop;
  final String lop;
  final List? mask;

  CayOffline(this.hop, this.lop, this.mask);

  /// Viền ôm sát lá, rỗng nếu mô hình không trả mask.
  late final List<Offset> vien = mask == null ? const [] : layVien(mask!);
  late final Offset tam = tamVien(vien) ?? hop.center;
}

/// Đếm cây ngay trên điện thoại bằng mô hình TFLite (cùng mô hình với máy
/// chủ, xuất sang TFLite). Làm giống các bước của máy chủ trong dem_cay.py
/// và mat_do.py rồi trả về [LanDo] nên dùng chung màn kết quả với lúc có mạng.
/// Đây là kết quả tạm, có mạng thì máy chủ đếm lại và lưu vào lịch sử.
class DemOffline {
  static YOLO? _yolo;
  static String? _tepDangNap;

  // cùng số liệu với config.py của máy chủ
  static const _leAnh = 0.03;
  static const _dienTichBienMin = 0.02;
  static const _fovNgang = 65.0, _fovDoc = 50.0, _buChieuCao = 100.0;

  /// Súp lơ dùng bản 3 lớp, xà lách và bắp cải dùng bản 2 lớp (giống máy chủ).
  static String tepMoHinh(String? maLoai) => maLoai == 'sup_lo'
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

  static Future<List<CayOffline>> _nhanDien(
      Uint8List anh, KhuVuc? kv, CaiDat cd) async {
    final yolo = await _napMoHinh(tepMoHinh(kv?.loaiRau));
    final kq = await yolo.predict(anh,
        confidenceThreshold: cd.tinCay, iouThreshold: 0.7);
    final co = kq['imageSize'] as Map? ?? {};
    final w = _so(co['width'], 1), h = _so(co['height'], 1);
    final boxes = kq['boxes'] as List? ?? [];
    final masks = kq['masks'] as List? ?? [];
    return [
      for (final (i, b) in boxes.indexed)
        CayOffline(
            Rect.fromLTRB(_so(b['x1']) / w, _so(b['y1']) / h, _so(b['x2']) / w,
                _so(b['y2']) / h),
            '${b['className'] ?? b['class'] ?? ''}',
            i < masks.length ? masks[i] as List? : null),
    ];
  }

  static double _so(dynamic v, [double macDinh = 0]) =>
      (v as num?)?.toDouble() ?? macDinh;

  // -------------------------------------------------------------------
  // ẢNH
  // -------------------------------------------------------------------

  /// Đếm một ảnh. [kv] là khu vực đang chọn (null nếu đo thử).
  static Future<LanDo> dem(File tep, KhuVuc? kv, CaiDat cd) async {
    final (png, tiLe) = await _xoayDungChieu(await tep.readAsBytes());
    final tatCa = await _nhanDien(png, kv, cd);
    final cay = xepThuTu(tatCa.where(_hopLe).toList());
    final chePhu = _lam1(tinhChePhu(tatCa));
    final (lr, nhac) = await _chonLoaiCay(_loaiNhieuNhat(cay), kv);
    final dt = _dienTich(cd);

    final anhKq = await veAnhKetQua(png, cay, [
      'Tổng: ${cay.length} cây',
      'Độ che phủ: ${chePhu.round()}%',
    ]);
    BanDoMatDo? bd;
    if (dt != null && lr != null && lr.max > 0) {
      bd = BanDoMatDo.tinh(
          cay.map((c) => c.tam).toList(), tiLe, dt, lr.min, lr.max);
    }
    return _lanDo(
      nguon: 'anh',
      soCay: cay.length,
      matDo: dt == null ? null : cay.length / dt,
      dienTich: dt,
      chePhu: chePhu,
      lr: lr,
      nhac: nhac,
      kv: kv,
      anhKetQua: anhKq,
      anhBanDo: bd == null ? null : await veBanDo(png, cay, bd),
      chiTiet: {if (bd != null) 'ti_le_vung': bd.tiLe},
    );
  }

  // -------------------------------------------------------------------
  // VIDEO
  // -------------------------------------------------------------------

  static const _kenhVideo = MethodChannel('dem_cay/video');

  /// Đếm video trên điện thoại: lấy khoảng 3 khung mỗi giây (tối đa 90 khung,
  /// xem MainActivity.kt), đếm từng khung rồi nối cây giữa các khung bằng
  /// [BoTheoDoi] để một cây chỉ tính một lần. Kém chính xác hơn máy chủ.
  static Future<LanDo> demVideo(File tep, KhuVuc? kv, CaiDat cd,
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
    final n = khung.length;
    // vài khung tiêu biểu để vẽ, cùng mốc với máy chủ
    final moc = n > 10
        ? {for (final t in [0.15, 0.4, 0.65, 0.9]) (n * t).toInt()}
        : {n ~/ 2};
    final giuLai = <(int, List<CayOffline>, List<VetCay>, int)>[];
    final bo = BoTheoDoi(minLan: 2);
    for (var i = 0; i < n; i++) {
      final cay = await _nhanDien(khung[i], kv, cd);
      final vet = bo.capNhat(cay.map((c) => (c.hop, c.lop)).toList(),
          chePhu: tinhChePhu(cay));
      if (moc.contains(i)) giuLai.add((i, cay, vet, bo.tong));
      tienDo?.call(i + 1, n);
    }

    final anh = <String>[];
    for (final (i, cay, vet, tong) in giuLai) {
      for (final (j, c) in cay.indexed) {
        c.so = vet[j].so;
      }
      final daDem = cay.where((c) => c.so != null).toList();
      anh.add(await veAnhKetQua(khung[i], daDem, [
        'Tổng: $tong cây',
        'Trong khung: ${daDem.length}',
        'Khung hình: ${i + 1}/$n',
      ]));
    }
    return _ketQuaTheoDoi(bo, 'video', anh, kv, cd);
  }

  // -------------------------------------------------------------------
  // QUÉT TRỰC TIẾP
  // -------------------------------------------------------------------

  /// Tổng hợp kết quả quét trực tiếp. [anh] là ảnh chụp lúc đang quét,
  /// [daDem] là các cây đang có số lúc đó (toạ độ theo ảnh [anh]).
  static Future<LanDo> ketQuaTrucTiep(BoTheoDoi bo, Uint8List? anh,
      List<(Rect, int)> daDem, KhuVuc? kv, CaiDat cd) async {
    final khung = <String>[];
    if (anh != null) {
      final cay = await _nhanDien(anh, kv, cd);
      _ganSo(cay, daDem);
      final coSo = cay.where((c) => c.so != null).toList();
      khung.add(await veAnhKetQua(anh, coSo, [
        'Tổng: ${bo.tong} cây',
        'Trong khung: ${coSo.length}',
      ]));
    }
    return _ketQuaTheoDoi(bo, 'truc_tiep', khung, kv, cd);
  }

  /// Ghép số đã đếm vào các cây nhận ra trên ảnh, cặp gần nhau nhất trước.
  static void _ganSo(List<CayOffline> cay, List<(Rect, int)> daDem) {
    final cap = [
      for (final c in cay)
        for (final (hop, so) in daDem)
          if ((c.hop.center - hop.center).distance < hop.longestSide * 0.6)
            ((c.hop.center - hop.center).distance, c, so)
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final dung = <int>{};
    for (final (_, c, so) in cap) {
      if (c.so == null && dung.add(so)) c.so = so;
    }
  }

  static Future<LanDo> _ketQuaTheoDoi(BoTheoDoi bo, String nguon,
      List<String> khung, KhuVuc? kv, CaiDat cd) async {
    final (lr, nhac) = await _chonLoaiCay(bo.loaiNhieuNhat, kv);
    final dt = _dienTich(cd);
    return _lanDo(
      nguon: nguon,
      soCay: bo.tong,
      // giống máy chủ: mật độ = số cây trung bình mỗi khung / diện tích khung
      matDo: dt == null ? null : bo.trungBinhMoiKhung / dt,
      dienTich: dt,
      chePhu: bo.chePhuTb == null ? null : _lam1(bo.chePhuTb!),
      lr: lr,
      nhac: nhac,
      kv: kv,
      khung: khung,
      chiTiet: {
        'tong_khung_hinh': bo.demMoiKhung.length,
        'id_tho': bo.soVet,
        'id_sau_loc': bo.tong,
        'nguong_loc': bo.minLan,
        'trung_binh_moi_khung': _lam1(bo.trungBinhMoiKhung),
        'loai_cay': bo.loaiNhieuNhat,
        'mat_do_theo_doan': matDoTheoDoan(bo.demMoiKhung, dt, lr),
      },
    );
  }

  // -------------------------------------------------------------------
  // TÍNH TOÁN (giống mat_do.py)
  // -------------------------------------------------------------------

  static LanDo _lanDo({
    required String nguon,
    required int soCay,
    required double? matDo,
    required double? dienTich,
    required double? chePhu,
    required LoaiRau? lr,
    required String nhac,
    required KhuVuc? kv,
    String? anhKetQua,
    String? anhBanDo,
    List<String> khung = const [],
    Map<String, dynamic> chiTiet = const {},
  }) {
    final tt = danhGia(matDo, lr);
    const loi = {
      'thua': 'Trồng thưa. Còn chỗ trống, nên dặm thêm cây.',
      'day': 'Trồng dày. Cây dễ thiếu nắng và bí gió.',
      'dat': 'Mật độ vừa. Cây có đủ chỗ phát triển.',
      'chua_ro': 'Chưa đo được diện tích nên chưa tính được mật độ',
    };
    return LanDo(
      id: 0,
      thoiDiem: DateTime.now(),
      nguon: nguon,
      soCay: soCay,
      trangThai: tt,
      thongBao: '${loi[tt]}$nhac',
      khuVucId: kv?.id,
      tenVuon: kv?.tenVuon,
      tenKhuVuc: kv?.ten,
      nguoiDo: ApiService.toi?.hoTen,
      tenLoaiRau: lr?.ten,
      dienTich: dienTich,
      matDo: matDo == null ? null : _lam1(matDo),
      doChePhu: chePhu,
      nguongMin: lr?.min ?? 0,
      nguongMax: lr?.max ?? 0,
      anhKetQua: anhKetQua,
      anhBanDo: anhBanDo,
      khungTieuBieu: khung,
      chiTiet: chiTiet,
      goiY: goiY(matDo, lr, kv?.dienTich, dienTich),
    );
  }

  static double _lam1(double v) => (v * 10).round() / 10;

  /// Trạng thái so với ngưỡng: 'thua' | 'dat' | 'day' | 'chua_ro'.
  static String danhGia(double? matDo, LoaiRau? lr) {
    if (matDo == null || lr == null) return 'chua_ro';
    if (matDo < lr.min) return 'thua';
    return matDo > lr.max ? 'day' : 'dat';
  }

  /// Nên dặm hay tỉa khoảng bao nhiêu cây, tính như goi_y trong mat_do.py.
  static GoiY? goiY(double? matDo, LoaiRau? lr, double? dtKhuVuc, double? dtChup) {
    if (matDo == null || lr == null || lr.max <= 0) return null;
    final tt = danhGia(matDo, lr);
    if (tt == 'dat') {
      return GoiY(
          hanhDong: 'giu', noiDung: 'Mật độ đang vừa, chưa cần dặm hay tỉa.');
    }
    final dt = dtKhuVuc ?? dtChup;
    if (dt == null || dt <= 0) return null;
    final thua = tt == 'thua';
    final so = ((thua ? lr.min - matDo : matDo - lr.max) * dt).round();
    final viec = thua ? 'trồng dặm' : 'tỉa bớt';
    if (so < 1) {
      return GoiY(
          hanhDong: 'theo_doi',
          noiDung: 'Chỉ hơi ${thua ? 'thưa' : 'dày'}, chưa cần $viec. '
              'Đo lại lần sau để theo dõi.');
    }
    final m2 = '${_lam1(dt)}'.replaceAll('.0', '').replaceAll('.', ',');
    final phamVi = dtKhuVuc != null ? 'cả khu vực ($m2 m²)' : 'vùng đã chụp ($m2 m²)';
    return GoiY(
        hanhDong: thua ? 'dam' : 'tia',
        soCay: so,
        noiDung: 'Nên $viec khoảng $so cây cho $phamVi.');
  }

  /// Chia lúc quay thành đầu / giữa / cuối và tính mật độ từng đoạn.
  static List<Map<String, dynamic>> matDoTheoDoan(
      List<int> dem, double? dienTich, LoaiRau? lr) {
    if (dienTich == null || dem.length < 6) return const [];
    const ten = ['Đoạn đầu', 'Đoạn giữa', 'Đoạn cuối'];
    return [
      for (var i = 0; i < 3; i++)
        () {
          final phan =
              dem.sublist(dem.length * i ~/ 3, dem.length * (i + 1) ~/ 3);
          final md = phan.reduce((a, b) => a + b) / phan.length / dienTich;
          return {
            'ten': ten[i],
            'mat_do': _lam1(md),
            'trang_thai': danhGia(md, lr),
          };
        }(),
    ];
  }

  /// Ảnh chụp dọc lưu kèm cờ xoay (EXIF). Flutter giải mã có xoay theo cờ,
  /// rồi lưu lại thành PNG để mô hình và ảnh kết quả cùng một chiều.
  /// Trả về ảnh và tỉ lệ rộng / cao.
  static Future<(Uint8List, double)> _xoayDungChieu(Uint8List byte) async {
    final codec = await ui.instantiateImageCodec(byte);
    final anh = (await codec.getNextFrame()).image;
    final png = await anh.toByteData(format: ui.ImageByteFormat.png);
    final kq = (png!.buffer.asUint8List(), anh.width / anh.height);
    anh.dispose();
    return kq;
  }

  /// Bỏ vùng vừa chạm mép ảnh vừa nhỏ: thường là lá thò vào từ ngoài khung
  /// (giống hop_le trong dem_cay.py).
  static bool _hopLe(CayOffline c) {
    final h = c.hop;
    final chamMep = h.left < _leAnh ||
        h.top < _leAnh ||
        h.right > 1 - _leAnh ||
        h.bottom > 1 - _leAnh;
    return !(chamMep && h.width * h.height < _dienTichBienMin);
  }

  /// Đánh số từng hàng từ trên xuống, trong hàng từ trái sang phải.
  static List<CayOffline> xepThuTu(List<CayOffline> ds) {
    ds.sort((a, b) => a.tam.dy.compareTo(b.tam.dy));
    final kq = <CayOffline>[];
    var hang = <CayOffline>[];
    void xongHang() {
      hang.sort((a, b) => a.tam.dx.compareTo(b.tam.dx));
      kq.addAll(hang);
      hang = [];
    }

    for (final c in ds) {
      if (hang.isNotEmpty &&
          c.tam.dy - hang.first.tam.dy > c.hop.height * 0.5) {
        xongHang();
      }
      hang.add(c);
    }
    xongHang();
    for (final (i, c) in kq.indexed) {
      c.so = i + 1;
    }
    return kq;
  }

  static String? _loaiNhieuNhat(List<CayOffline> cay) {
    final dem = <String, int>{};
    for (final c in cay) {
      dem[c.lop] = (dem[c.lop] ?? 0) + 1;
    }
    return _nhieuNhat(dem);
  }

  /// Ngưỡng theo loại cây của khu vực; nếu mô hình nhận ra loại khác thì
  /// lấy theo loại nhận ra kèm câu nhắc (giống _chon_loai_cay ở máy chủ).
  static Future<(LoaiRau?, String)> _chonLoaiCay(String? loai, KhuVuc? kv) async {
    final ds = await ApiService.loaiRauDaLuu();
    final theoMoHinh = ds.where((l) => l.ma == loai).firstOrNull;
    if (kv == null) return (theoMoHinh ?? ds.firstOrNull, '');
    if (theoMoHinh == null || loai == kv.loaiRau) {
      return (
        LoaiRau(
            ma: kv.loaiRau, ten: kv.tenLoaiRau, min: kv.matDoMin, max: kv.matDoMax),
        ''
      );
    }
    return (
      theoMoHinh,
      ' Lưu ý: khu vực này trồng ${kv.tenLoaiRau} nhưng cây đếm được là '
          '${theoMoHinh.ten}.'
    );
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
}

String? _nhieuNhat(Map<String, int> dem) => dem.isEmpty
    ? null
    : dem.entries.reduce((a, b) => a.value >= b.value ? a : b).key;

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

  final _vet = <VetCay>[];
  final _daDem = <VetCay>{};
  final demMoiKhung = <int>[]; // số cây thấy trong từng khung
  final _chePhu = <double>[];

  /// Tổng số vết đã tạo, kể cả vết bị loại vì hiện quá ít khung.
  int soVet = 0;

  int get tong => _daDem.length;
  double get trungBinhMoiKhung => demMoiKhung.isEmpty
      ? 0
      : demMoiKhung.reduce((a, b) => a + b) / demMoiKhung.length;
  double? get chePhuTb => _chePhu.isEmpty
      ? null
      : _chePhu.reduce((a, b) => a + b) / _chePhu.length;

  String? get loaiNhieuNhat {
    final dem = <String, int>{};
    for (final v in _daDem) {
      final l = v.lopChinh;
      if (l != null) dem[l] = (dem[l] ?? 0) + 1;
    }
    return _nhieuNhat(dem);
  }

  /// Đưa các vùng của một khung vào. Trả về vết của từng vùng (cùng thứ
  /// tự với [ds]), vết đã được đếm thì có số thứ tự.
  List<VetCay> capNhat(List<(Rect, String)> ds, {double? chePhu}) {
    demMoiKhung.add(ds.length);
    if (chePhu != null) _chePhu.add(chePhu);
    final dich = _uocLuongDich(ds);
    for (final v in _vet) {
      v.hop = v.hop.shift(dich);
    }

    final cap = <(double, int, VetCay)>[];
    for (var i = 0; i < ds.length; i++) {
      for (final v in _vet) {
        final d = (ds[i].$1.center - v.hop.center).distance;
        if (d < v.kich * 0.6) cap.add((d, i, v));
      }
    }
    cap.sort((a, b) => a.$1.compareTo(b.$1));
    final cua = List<VetCay?>.filled(ds.length, null);
    final vetXong = <VetCay>{};
    for (final (_, i, v) in cap) {
      if (cua[i] != null || vetXong.contains(v)) continue;
      cua[i] = v;
      vetXong.add(v);
      v.capNhat(ds[i].$1, ds[i].$2);
      if (v.soLan >= minLan && _daDem.add(v)) v.so = _daDem.length;
    }
    for (final v in _vet) {
      if (!vetXong.contains(v)) v.vang++;
    }
    _vet.removeWhere((v) => v.vang > 5);
    for (var i = 0; i < ds.length; i++) {
      if (cua[i] != null) continue;
      _vet.add(cua[i] = VetCay(ds[i].$1, ds[i].$2));
      soVet++;
    }
    return cua.cast<VetCay>();
  }

  Offset _uocLuongDich(List<(Rect, String)> ds) {
    if (_vet.isEmpty) return Offset.zero;
    final dx = <double>[], dy = <double>[];
    for (final (hop, _) in ds) {
      VetCay? ganNhat;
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

/// Một cây đang được theo dõi qua các khung hình.
class VetCay {
  Rect hop;
  int? so; // số thứ tự khi đã đủ số khung
  int soLan = 1;
  int vang = 0;
  final _lop = <String, int>{};

  VetCay(this.hop, String lop) {
    _lop[lop] = 1;
  }

  double get kich => max(hop.width, hop.height);

  String? get lopChinh => _nhieuNhat(_lop);

  void capNhat(Rect moi, String lop) {
    hop = moi;
    soLan++;
    vang = 0;
    _lop[lop] = (_lop[lop] ?? 0) + 1;
  }
}
