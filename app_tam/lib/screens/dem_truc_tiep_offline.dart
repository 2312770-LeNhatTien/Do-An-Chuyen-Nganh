import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ultralytics_yolo/ultralytics_yolo.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../api.dart';
import '../dem_offline.dart';
import '../dong_bo.dart';
import '../ve_offline.dart';
import '../widgets/chung.dart';
import '../widgets/khung_dem.dart';
import '../widgets/ve_cay.dart';
import 'cai_dat.dart';
import 'ket_qua.dart';

/// Quét trực tiếp khi không có mạng: mô hình chạy ngay trên điện thoại
/// (khung camera YOLOView của plugin), [BoTheoDoi] nối cây giữa các khung
/// để không đếm trùng khi lia máy. Kém chính xác hơn quét qua máy chủ.
///
/// Khung hộp plugin tự vẽ được tắt đi, app lấy mask từng cây để vẽ viền ôm
/// lá và số thứ tự giống lúc quét qua máy chủ.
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
  final _bo = BoTheoDoi(minLan: 3);
  BuocDem _tt = BuocDem.dangMo;
  String? _loi;

  Map<String, dynamic>? _khung; // khung mới nhất cho VeCay
  int _trongKhung = 0;
  double _chePhu = 0, _fps = 0;
  final _dongHo = Stopwatch()..start();

  // ảnh minh hoạ: chụp lúc trong khung có nhiều cây đã đếm nhất
  Uint8List? _anh;
  List<(Rect, int)> _soTrongAnh = [];
  int _nhieuNhat = 0;
  bool _dangChup = false;
  final _tuLanChup = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    _dieuKhien.setShowOverlays(false);
    // mặc định chỉ giữ 30 vùng mỗi khung (plugin cho tối đa 100)
    _dieuKhien.setThresholds(
        confidenceThreshold: widget.caiDat.tinCay,
        iouThreshold: 0.7,
        numItemsThreshold: 100);
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  void _batDau() {
    WakelockPlus.enable();
    setState(() => _tt = BuocDem.dangDem);
  }

  /// Một khung hình đã nhận diện xong: nối vào các cây đang theo dõi rồi vẽ.
  void _coKhung(Map<String, dynamic> k) {
    if (_tt != BuocDem.dangDem || !mounted) return;
    final cay = [
      for (final d in (k['detections'] as List? ?? []))
        CayOffline(_hop(d['normalizedBox']), '${d['className']}', d['mask'])
    ];
    final chePhu = tinhChePhu(cay);
    final vet = _bo.capNhat(cay.map((c) => (c.hop, c.lop)).toList(),
        chePhu: chePhu);
    for (final (i, c) in cay.indexed) {
      c.so = vet[i].so;
    }

    final w = (k['imageWidth'] as num?)?.toDouble() ?? 1;
    final h = (k['imageHeight'] as num?)?.toDouble() ?? 1;
    final giay = _dongHo.elapsedMilliseconds / 1000;
    _dongHo.reset();
    setState(() {
      _khung = _choVe(cay, w, h);
      _trongKhung = cay.length;
      _chePhu = chePhu;
      if (giay > 0) _fps = _fps == 0 ? 1 / giay : _fps * 0.8 + 0.2 / giay;
    });
    _chupNeuNhieuCay(cay, w, h);
  }

  static Rect _hop(dynamic b) {
    double so(String k) => (b[k] as num).toDouble();
    return Rect.fromLTRB(so('left'), so('top'), so('right'), so('bottom'));
  }

  Map<String, dynamic> _choVe(List<CayOffline> cay, double w, double h) => {
        'w': w,
        'h': h,
        'cay': [
          for (final c in cay)
            {
              'so': c.so,
              'tam': [c.tam.dx * w, c.tam.dy * h],
              'vien': [
                for (final o in c.vien) [o.dx * w, o.dy * h]
              ],
            }
        ],
      };

  Future<void> _chupNeuNhieuCay(List<CayOffline> cay, double w, double h) async {
    final coSo = cay.where((c) => c.so != null).toList();
    if (_dangChup ||
        coSo.length <= _nhieuNhat ||
        _tuLanChup.elapsedMilliseconds < 1000) {
      return;
    }
    _dangChup = true;
    _tuLanChup.reset();
    try {
      final co = MediaQuery.sizeOf(context);
      final anh = await _dieuKhien.captureFrame();
      if (anh == null || _tt != BuocDem.dangDem) return;
      _anh = anh;
      _nhieuNhat = coSo.length;
      _soTrongAnh = [for (final c in coSo) (_theoManHinh(c.hop, w, h, co), c.so!)];
    } catch (_) {
      // không chụp được thì thôi, lần sau chụp lại
    } finally {
      _dangChup = false;
    }
  }

  /// Ảnh chụp là phần camera đang hiện trên màn hình (phóng cho phủ kín, cắt
  /// phần thừa), nên đổi toạ độ khung camera sang toạ độ ảnh chụp.
  static Rect _theoManHinh(Rect r, double w, double h, Size co) {
    final tl = math.max(co.width / w, co.height / h);
    final lech = Offset((co.width - w * tl) / 2, (co.height - h * tl) / 2);
    double x(double v) => (v * w * tl + lech.dx) / co.width;
    double y(double v) => (v * h * tl + lech.dy) / co.height;
    return Rect.fromLTRB(x(r.left), y(r.top), x(r.right), y(r.bottom));
  }

  Future<void> _dung() async {
    setState(() => _tt = BuocDem.dangLuu);
    try {
      final anh = _anh ?? await _dieuKhien.captureFrame();
      await _dieuKhien.pause();
      final kq = await DemOffline.ketQuaTrucTiep(
          _bo, anh, _soTrongAnh, widget.khuVuc, widget.caiDat);
      await DongBo.them(kq, widget.khuVuc, widget.caiDat);
      if (!mounted) return;
      Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => ManHinhKetQua(lanDo: kq)));
    } catch (e) {
      if (!mounted) return;
      _dieuKhien.resume();
      setState(() {
        _tt = BuocDem.dangDem;
        _loi = 'Chưa lưu được: $e';
      });
    }
  }

  Future<void> _xacNhanThoat() async {
    final bo = await xacNhan(context,
        tieuDe: 'Bỏ lần đếm này?',
        noiDung: 'Số cây đang đếm sẽ không được lưu.',
        nutDongY: 'Bỏ',
        nguyHiem: true);
    if (!bo || !mounted) return;
    setState(() => _tt = BuocDem.sanSang);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final dangBan = _tt == BuocDem.dangDem || _tt == BuocDem.dangLuu;
    return PopScope(
      canPop: !dangBan,
      onPopInvokedWithResult: (daThoat, _) {
        if (!daThoat && _tt == BuocDem.dangDem) _xacNhanThoat();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              YOLOView(
                modelPath: DemOffline.tepMoHinh(widget.khuVuc?.loaiRau),
                task: YOLOTask.segment,
                controller: _dieuKhien,
                confidenceThreshold: widget.caiDat.tinCay,
                // mask từng cây khá nặng, 8 khung mỗi giây là đủ để theo dõi
                streamingConfig: const YOLOStreamingConfig.custom(
                    includeMasks: true, inferenceFrequency: 8),
                onStreamingData: _coKhung,
                onModelError: (loi, _, __) {
                  if (mounted) setState(() => _loi = 'Không nạp được mô hình: $loi');
                },
                onModelLoad: (_, __) {
                  if (mounted && _tt == BuocDem.dangMo) {
                    setState(() => _tt = BuocDem.sanSang);
                  }
                },
              ),
              if (dangBan)
                IgnorePointer(child: CustomPaint(painter: VeCay(_khung))),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: DaiSoDem(
                  dangDem: dangBan,
                  tong: _bo.tong,
                  trongKhung: _trongKhung,
                  chePhu: _chePhu,
                  fps: _fps,
                  viTri: widget.khuVuc?.ten ?? 'Không chọn khu vực',
                  loaiCay: widget.khuVuc?.tenLoaiRau ?? 'Loại cây mặc định',
                  ghiChu: 'offline',
                  onDong: () => Navigator.pop(context),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ThanhDuoiDem(
                  buoc: _tt,
                  loi: _loi,
                  nhac: _tt == BuocDem.dangDem
                      ? 'Đi chậm dọc khu vực · cây viền đỏ có số là đã đếm'
                      : _tt == BuocDem.sanSang
                          ? 'Đang đếm bằng điện thoại vì không có mạng'
                          : '',
                  onBatDau: _batDau,
                  onDung: _dung,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
