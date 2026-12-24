import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import 'dem_offline.dart';
import 'theme.dart';

/// Vẽ ảnh kết quả ngay trên điện thoại, cùng kiểu với ve_ket_qua.py ở máy
/// chủ: viền đỏ ôm sát lá, chấm tâm, ô số, bảng tổng số và bản đồ mật độ.

/// Cạnh dài của ảnh kết quả lưu trên máy.
const _canhAnh = 1280.0;

// màu bản đồ mật độ, giống MAU_TRANG_THAI trong ve_ket_qua.py
const mauThua = Color(0xFFFACD46);
const mauDat = Color(0xFF6ECD6E);
const mauDay = Color(0xFFEB6464);

// ---------------------------------------------------------------------
// ĐƯỜNG VIỀN
// ---------------------------------------------------------------------

/// Lấy đường viền của vùng lá lớn nhất trong mask (ô > 0 là lá).
///
/// Đi dọc theo cạnh các ô, luôn giữ lá ở bên phải cho tới khi về chỗ cũ.
/// Trả về toạ độ 0..1 theo khung hình, đã làm mượt cho bớt răng cưa.
List<Offset> layVien(List mask) {
  final h = mask.length;
  final w = h == 0 ? 0 : (mask.first as List).length;
  bool la(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && (mask[y][x] as num) > 0;

  final daQua = <int>{};
  var lonNhat = <Offset>[];
  var dtLonNhat = 0.0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!la(x, y) || la(x, y - 1) || daQua.contains(y * w + x)) continue;
      final vien = _diVien(la, x, y, w, daQua);
      final dt = dienTichVien(vien).abs();
      if (dt > dtLonNhat) {
        dtLonNhat = dt;
        lonNhat = vien;
      }
    }
  }
  if (lonNhat.isEmpty) return lonNhat;
  return _lamMuot(lonNhat).map((o) => Offset(o.dx / w, o.dy / h)).toList();
}

// phải, xuống, trái, lên
const _dx = [1, 0, -1, 0], _dy = [0, 1, 0, -1];

List<Offset> _diVien(
    bool Function(int, int) la, int x0, int y0, int w, Set<int> daQua) {
  // ô nằm trước mặt, bên trái và bên phải hướng đi
  bool truoc(int x, int y, int huong, bool ben) => switch (huong) {
        0 => la(x, ben ? y : y - 1),
        1 => la(ben ? x - 1 : x, y),
        2 => la(x - 1, ben ? y - 1 : y),
        _ => la(ben ? x : x - 1, y - 1),
      };

  final vien = <Offset>[];
  var x = x0, y = y0, huong = 0;
  do {
    vien.add(Offset(x.toDouble(), y.toDouble()));
    if (huong == 0) daQua.add(y * w + x); // cạnh trên của ô này đã đi qua
    x += _dx[huong];
    y += _dy[huong];
    if (truoc(x, y, huong, false)) {
      huong = (huong + 3) % 4; // rẽ trái
    } else if (!truoc(x, y, huong, true)) {
      huong = (huong + 1) % 4; // rẽ phải
    }
  } while (x != x0 || y != y0 || huong != 0);
  return vien;
}

List<Offset> _lamMuot(List<Offset> v) {
  for (var lan = 0; lan < 3; lan++) {
    final n = v.length;
    v = [
      for (var i = 0; i < n; i++)
        (v[(i + n - 1) % n] + v[i] * 2 + v[(i + 1) % n]) / 4
    ];
  }
  return v;
}

double dienTichVien(List<Offset> v) {
  var s = 0.0;
  for (var i = 0; i < v.length; i++) {
    final a = v[i], b = v[(i + 1) % v.length];
    s += a.dx * b.dy - b.dx * a.dy;
  }
  return s / 2;
}

/// Trọng tâm đa giác (giống xac_dinh_tam trong dem_cay.py), null nếu quá nhỏ.
Offset? tamVien(List<Offset> v) {
  final dt = dienTichVien(v);
  if (dt.abs() < 1e-9) return null;
  var tam = Offset.zero;
  for (var i = 0; i < v.length; i++) {
    final a = v[i], b = v[(i + 1) % v.length];
    tam += (a + b) * (a.dx * b.dy - b.dx * a.dy);
  }
  return tam / (6 * dt);
}

/// Phần trăm khung hình có lá, tính trên mọi vùng nhận ra.
double tinhChePhu(List<CayOffline> ds) {
  final co = ds.where((c) => c.mask != null).toList();
  if (co.isEmpty) return 0;
  final h = co.first.mask!.length;
  final w = (co.first.mask!.first as List).length;
  final coLa = Uint8List(w * h);
  for (final c in co) {
    for (var y = 0; y < h; y++) {
      final hang = c.mask![y] as List;
      for (var x = 0; x < w; x++) {
        if ((hang[x] as num) > 0) coLa[y * w + x] = 1;
      }
    }
  }
  return coLa.fold<int>(0, (t, v) => t + v) / (w * h) * 100;
}

// ---------------------------------------------------------------------
// ẢNH ĐẾM CÂY
// ---------------------------------------------------------------------

/// Vẽ viền, tâm, số thứ tự lên ảnh gốc rồi lưu ra tệp tạm. [dong] là các
/// dòng của bảng ở góc trên (dòng đầu chữ to màu xanh).
Future<String> veAnhKetQua(
        Uint8List anh, List<CayOffline> cay, List<String> dong) =>
    _veLenAnh(anh, (canvas, co, s) {
      _veCay(canvas, co, s, cay);
      _veBang(canvas, s, dong);
    });

void _veCay(Canvas canvas, Size co, double s, List<CayOffline> ds) {
  final but = Paint()
    ..color = Mau.vienCay
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3 * s
    ..strokeJoin = StrokeJoin.round;
  final to = Paint()..color = Mau.vienCay;
  Offset doi(Offset o) => Offset(o.dx * co.width, o.dy * co.height);

  for (final c in ds) {
    if (c.vien.length < 3) continue;
    canvas.drawPath(Path()..addPolygon(c.vien.map(doi).toList(), true), but);
  }
  for (final c in ds) {
    _veTam(canvas, doi(c.tam), 7 * s, to.color, const Color(0xFFFFFFFF), 2 * s);
    if (c.so == null) continue;
    final chu = _chu('${c.so}', 22 * s, const Color(0xFFFFFFFF));
    final pad = 6 * s;
    final rong = chu.width + 2 * pad, cao = chu.height + pad;
    final goc = doi(c.hop.topLeft);
    final x = min(max(0.0, goc.dx), max(0.0, co.width - rong));
    final y = max(0.0, goc.dy - cao);
    canvas.drawRect(Rect.fromLTWH(x, y, rong, cao), to);
    chu.paint(canvas, Offset(x + pad, y + pad / 2));
  }
}

void _veTam(Canvas canvas, Offset o, double r, Color nen, Color vien, double day) {
  canvas.drawCircle(o, r, Paint()..color = nen);
  canvas.drawCircle(
      o,
      r,
      Paint()
        ..color = vien
        ..style = PaintingStyle.stroke
        ..strokeWidth = day);
}

void _veBang(Canvas canvas, double s, List<String> dong) {
  final chu = [
    for (final (i, d) in dong.indexed)
      _chu(d, (i == 0 ? 34 : 19) * s,
          i == 0 ? const Color(0xFF78FF78) : const Color(0xFFFFFFFF)),
  ];
  final le = 14 * s;
  final rong = chu.map((c) => c.width).reduce(max) + 2 * le;
  final cao = chu.fold(0.0, (t, c) => t + c.height) + 2 * le;
  canvas.drawRect(Rect.fromLTWH(16 * s, 16 * s, rong, cao),
      Paint()..color = const Color(0xB8000000));
  var y = 16 * s + le;
  for (final c in chu) {
    c.paint(canvas, Offset(16 * s + le, y));
    y += c.height;
  }
}

TextPainter _chu(String s, double co, Color mau) => TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              fontFamily: Chu.font,
              fontSize: co,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: mau)),
      textDirection: TextDirection.ltr,
    )..layout();

// ---------------------------------------------------------------------
// BẢN ĐỒ MẬT ĐỘ
// ---------------------------------------------------------------------

/// Mật độ tại từng ô lưới (cây/m²), làm giống ban_do_mat_do trong mat_do.py:
/// mỗi cây loang ra thành vệt hình chuông, cộng lại, bù phần bị cắt ở mép.
class BanDoMatDo {
  final int w, h;
  final Float64List o;
  final double nguongMin, nguongMax;
  BanDoMatDo._(this.w, this.h, this.o, this.nguongMin, this.nguongMax);

  factory BanDoMatDo.tinh(List<Offset> tam, double tiLeAnh, double dienTich,
      double nguongMin, double nguongMax) {
    final w = tiLeAnh >= 1 ? 160 : (160 * tiLeAnh).round();
    final h = tiLeAnh >= 1 ? (160 / tiLeAnh).round() : 160;
    final oMoiM2 = w * h / dienTich;
    final sigma = max(1.0, sqrt(oMoiM2 / ((nguongMin + nguongMax) / 2)));
    final diem = Float64List(w * h);
    for (final t in tam) {
      final x = (t.dx * w).toInt().clamp(0, w - 1);
      final y = (t.dy * h).toInt().clamp(0, h - 1);
      diem[y * w + x] += 1;
    }
    final vet = _loang(diem, w, h, sigma);
    final phanTrong =
        _loang(Float64List(w * h)..fillRange(0, w * h, 1), w, h, sigma);
    for (var i = 0; i < vet.length; i++) {
      vet[i] = vet[i] / max(phanTrong[i], 1e-3) * oMoiM2;
    }
    return BanDoMatDo._(w, h, vet, nguongMin, nguongMax);
  }

  /// 0 = thưa, 1 = vừa, 2 = dày
  int vung(double matDo) => matDo < nguongMin
      ? 0
      : matDo > nguongMax
          ? 2
          : 1;

  /// Phần trăm khung hình thưa / vừa / dày.
  Map<String, int> get tiLe {
    final dem = [0, 0, 0];
    for (final v in o) {
      dem[vung(v)]++;
    }
    int pt(int i) => (dem[i] / o.length * 100).round();
    return {'thua': pt(0), 'dat': pt(1), 'day': pt(2)};
  }

  /// Nội suy cho mép vùng mượt khi phóng to (fx, fy trong 0..1).
  double tai(double fx, double fy) {
    final x = (fx * w - 0.5).clamp(0.0, w - 1.0);
    final y = (fy * h - 0.5).clamp(0.0, h - 1.0);
    final x0 = x.floor(), y0 = y.floor();
    final x1 = min(x0 + 1, w - 1), y1 = min(y0 + 1, h - 1);
    final tren = o[y0 * w + x0] * (x0 + 1 - x) + o[y0 * w + x1] * (x - x0);
    final duoi = o[y1 * w + x0] * (x0 + 1 - x) + o[y1 * w + x1] * (x - x0);
    return tren * (y0 + 1 - y) + duoi * (y - y0);
  }
}

/// Làm nhoè Gauss, chạy theo hàng ngang rồi theo cột dọc.
Float64List _loang(Float64List vao, int w, int h, double sigma) {
  final r = min((sigma * 3).toInt(), max(w, h));
  final nhan = [for (var i = -r; i <= r; i++) exp(-i * i / (2 * sigma * sigma))];
  final tong = nhan.reduce((a, b) => a + b);
  Float64List quet(Float64List a, int bx, int by) {
    final ra = Float64List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var t = 0.0;
        for (var i = -r; i <= r; i++) {
          final xx = x + i * bx, yy = y + i * by;
          if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
          t += a[yy * w + xx] * nhan[i + r];
        }
        ra[y * w + x] = t / tong;
      }
    }
    return ra;
  }

  return quet(quet(vao, 1, 0), 0, 1);
}

/// Tô màu mỏng theo mật độ lên ảnh gốc, kèm chú thích ở góc.
Future<String> veBanDo(
    Uint8List anh, List<CayOffline> cay, BanDoMatDo bd) async {
  final lop = await _lopMau(bd);
  try {
    return await _veLenAnh(anh, (canvas, co, s) {
      canvas.drawImageRect(
          lop,
          Offset.zero & Size(lop.width.toDouble(), lop.height.toDouble()),
          Offset.zero & co,
          Paint()..filterQuality = FilterQuality.medium);
      for (final c in cay) {
        _veTam(canvas, Offset(c.tam.dx * co.width, c.tam.dy * co.height), 5 * s,
            const Color(0xFFFFFFFF), const Color(0xFF282828), 1.5 * s);
      }
      _veChuThich(canvas, s, bd.tiLe);
    });
  } finally {
    lop.dispose();
  }
}

/// Lớp màu trong suốt cỡ 640: vàng thưa, xanh vừa, đỏ dày, ranh giới trắng.
Future<ui.Image> _lopMau(BanDoMatDo bd) {
  const canh = 640;
  final tl = canh / max(bd.w, bd.h);
  final w = (bd.w * tl).round(), h = (bd.h * tl).round();
  final vung = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      vung[y * w + x] = bd.vung(bd.tai((x + 0.5) / w, (y + 0.5) / h));
    }
  }
  const mau = [mauThua, mauDat, mauDay];
  final px = Uint8List(w * h * 4);
  void dat(int i, Color c, double mo) {
    px[i * 4] = (c.r * 255 * mo).round();
    px[i * 4 + 1] = (c.g * 255 * mo).round();
    px[i * 4 + 2] = (c.b * 255 * mo).round();
    px[i * 4 + 3] = (255 * mo).round();
  }

  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      final ranhGioi = (x + 1 < w && vung[i] != vung[i + 1]) ||
          (y + 1 < h && vung[i] != vung[i + w]);
      ranhGioi ? dat(i, const Color(0xFFFFFFFF), 0.7) : dat(i, mau[vung[i]], 0.38);
    }
  }
  final xong = Completer<ui.Image>();
  ui.decodeImageFromPixels(
      px, w, h, ui.PixelFormat.rgba8888, xong.complete);
  return xong.future;
}

void _veChuThich(Canvas canvas, double s, Map<String, int> tiLe) {
  const trang = Color(0xFFFFFFFF);
  final muc = [
    (mauThua, _chu('Vàng · Thưa', 20 * s, trang), tiLe['thua']),
    (mauDat, _chu('Xanh · Vừa', 20 * s, trang), tiLe['dat']),
    (mauDay, _chu('Đỏ · Dày', 20 * s, trang), tiLe['day']),
  ];
  final tieuDe = _chu('Bản đồ mật độ', 22 * s, trang);
  final le = 14 * s, dong = 32 * s, o = 18 * s;
  final rong = muc.map((m) => m.$2.width).reduce(max) + o + 90 * s + 2 * le;
  canvas.drawRect(
      Rect.fromLTWH(16 * s, 16 * s, rong, 2 * le + 34 * s + 3 * dong),
      Paint()..color = const Color(0xA6000000));
  final x = 16 * s + le;
  var y = 16 * s + le;
  tieuDe.paint(canvas, Offset(x, y));
  y += 36 * s;
  for (final (mau, chu, pt) in muc) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y + 4 * s, o, o), Radius.circular(4 * s)),
        Paint()..color = mau);
    chu.paint(canvas, Offset(x + o + 10 * s, y));
    final so = _chu('$pt%', 20 * s, trang);
    so.paint(canvas, Offset(16 * s + rong - le - so.width, y));
    y += dong;
  }
}

// ---------------------------------------------------------------------
// LƯU ẢNH
// ---------------------------------------------------------------------

/// Mở ảnh gốc, thu về cạnh dài [_canhAnh], vẽ thêm lên trên rồi lưu PNG.
/// s là độ lớn nét vẽ theo cỡ ảnh (giống _ti_le trong ve_ket_qua.py).
Future<String> _veLenAnh(
    Uint8List anh, void Function(Canvas, Size, double s) ve) async {
  final goc = (await (await ui.instantiateImageCodec(anh)).getNextFrame()).image;
  final tl = min(1.0, _canhAnh / max(goc.width, goc.height));
  final co = Size((goc.width * tl).roundToDouble(), (goc.height * tl).roundToDouble());
  final ghi = ui.PictureRecorder();
  final canvas = Canvas(ghi);
  canvas.drawImageRect(
      goc,
      Offset.zero & Size(goc.width.toDouble(), goc.height.toDouble()),
      Offset.zero & co,
      Paint()..filterQuality = FilterQuality.medium);
  ve(canvas, co, max(0.6, co.longestSide / 960));
  final hinh = ghi.endRecording();
  final ra = await hinh.toImage(co.width.toInt(), co.height.toInt());
  final png = await ra.toByteData(format: ui.ImageByteFormat.png);
  hinh.dispose();
  ra.dispose();
  goc.dispose();

  final thuMuc = await getTemporaryDirectory();
  final tep = File(
      '${thuMuc.path}/kq_${DateTime.now().microsecondsSinceEpoch}.png');
  await tep.writeAsBytes(png!.buffer.asUint8List());
  return tep.path;
}
