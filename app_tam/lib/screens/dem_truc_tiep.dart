import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/khung_dem.dart';
import '../widgets/ve_cay.dart';
import 'cai_dat.dart';
import 'ket_qua.dart';


/// Đếm cây trực tiếp khi lia camera dọc khu vực.
///
/// Cách làm: app lấy thẳng khung hình xem trước của camera (không chụp ảnh
/// thật, nên nhanh và camera không bị khựng), thu nhỏ rồi gửi lên máy chủ
/// qua WebSocket. Máy chủ chạy tracking và trả về viền cây kèm số thứ tự,
/// app vẽ đè lên màn hình camera. Cách đếm giống hệt khi đếm trên video
/// quay sẵn: mỗi cây được gán một ID, ID nào xuất hiện đủ số khung hình
/// mới được cộng vào tổng.
///
/// Tối đa 2 khung đang chờ máy chủ trả lời: trong lúc máy chủ xử lý khung
/// này thì khung sau đã trên đường đi, đỡ mất thời gian chờ mạng. Gửi dồn
/// nhiều hơn thì khung hình xếp hàng chờ và màn hình bị trễ dần.
class ManHinhDemTrucTiep extends StatefulWidget {
  /// Khu vực đang đo, null = đo thử không gắn khu vực.
  final KhuVuc? khuVuc;
  const ManHinhDemTrucTiep({super.key, this.khuVuc});

  @override
  State<ManHinhDemTrucTiep> createState() => _ManHinhDemTrucTiepState();
}

class _ManHinhDemTrucTiepState extends State<ManHinhDemTrucTiep> {
  CameraController? _cam;
  WebSocketChannel? _kenh;
  StreamSubscription? _nghe;

  BuocDem _tt = BuocDem.dangMo;
  String? _loi;

  /// Kết quả khung hình gần nhất máy chủ trả về, dùng để vẽ viền cây.
  Map<String, dynamic>? _khung;
  int _tong = 0;
  int _trongKhung = 0;
  double _chePhu = 0;
  double _khungMoiGiay = 0;
  int _nguongKhung = 0;
  final _dongHo = Stopwatch();

  /// Thời điểm (ms) nhận 10 khung gần nhất — FPS tính trên cửa sổ trượt
  /// nên phản ánh tốc độ hiện tại, không bị kéo xuống bởi lúc mới bắt đầu.
  final _moc = ListQueue<int>();

  /// Loại cây đang đếm: lấy theo khu vực, máy chủ xác nhận khi sẵn sàng.
  String? _tenLoaiCay;

  Completer<void>? _choSanSang;

  /// Số khung đã gửi mà máy chủ chưa trả lời, và lúc gửi khung gần nhất.
  int _dangCho = 0;
  int _guiLuc = 0;
  static const _toiDaDangCho = 2;
  Completer<Map<String, dynamic>>? _choKetQua;
  bool _daMatKetNoi = false; // kênh đã đóng thì bấm Dừng không chờ nữa

  @override
  void initState() {
    super.initState();
    _tenLoaiCay = widget.khuVuc?.tenLoaiRau;
    _moCamera();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _nghe?.cancel();
    _kenh?.sink.close();
    _cam?.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------
  // CAMERA
  // -------------------------------------------------------------------

  Future<void> _moCamera() async {
    try {
      final ds = await availableCameras();
      if (ds.isEmpty) throw Exception('Máy không có camera');
      final sau = ds.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => ds.first,
      );

      // Độ phân giải vừa (khoảng 720 x 480): đủ để mô hình nhận ra cây,
      // ảnh nhẹ nên gửi qua Wi-Fi nhanh. Mô hình đằng nào cũng thu ảnh
      // về 640 điểm ảnh, gửi ảnh lớn hơn chỉ tốn thời gian.
      final cam = CameraController(sau, ResolutionPreset.medium,
          enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
      await cam.initialize();

      // Tắt đèn flash, nếu không trời tối máy sẽ nháy đèn mỗi khung hình.
      try {
        await cam.setFlashMode(FlashMode.off);
      } catch (_) {}
      try {
        await cam.lockCaptureOrientation(DeviceOrientation.portraitUp);
      } catch (_) {}

      if (!mounted) {
        await cam.dispose();
        return;
      }
      setState(() {
        _cam = cam;
        _tt = BuocDem.sanSang;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _loi = e.code == 'CameraAccessDenied'
          ? 'Chưa cho phép dùng camera. Vào Cài đặt của điện thoại, '
              'cấp quyền Camera cho ứng dụng rồi mở lại.'
          : 'Không mở được camera: ${e.description ?? e.code}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _loi = 'Không mở được camera: $e');
    }
  }

  // -------------------------------------------------------------------
  // KẾT NỐI MÁY CHỦ
  // -------------------------------------------------------------------

  Future<void> _batDau() async {
    if (_tt != BuocDem.sanSang) return;
    setState(() {
      _tt = BuocDem.dangKetNoi;
      _loi = null;
      _khung = null;
      _tong = 0;
      _trongKhung = 0;
      _chePhu = 0;
      _khungMoiGiay = 0;
      _moc.clear();
      _dangCho = 0;
    });

    try {
      final cd = await CaiDat.doc();
      final kenh = WebSocketChannel.connect(ApiService.diaChiTrucTiep());
      _kenh = kenh;
      _daMatKetNoi = false;
      await kenh.ready.timeout(const Duration(seconds: 6));

      _choSanSang = Completer<void>();
      _nghe = kenh.stream.listen(
        _nhanTin,
        onError: (e) => _matKetNoi(),
        onDone: _matKetNoi,
      );

      kenh.sink.add(jsonEncode({
        'lenh': 'bat_dau',
        'khu_vuc_id': widget.khuVuc?.id,
        'che_do_dien_tich': cd.cheDoDienTich,
        'chieu_cao_nguoi_cm': cd.chieuCao,
        'dien_tich_m2': cd.dienTich,
        'nguong_tin_cay': cd.tinCay,
      }));

      // Máy chủ phải nạp mô hình cho phiên mới, mất vài giây.
      await _choSanSang!.future.timeout(const Duration(seconds: 30));
    } catch (e) {
      await _dongKenh();
      if (!mounted) return;
      setState(() {
        _tt = BuocDem.sanSang;
        // lỗi máy chủ trả về (dạng chữ) thì hiện nguyên văn
        _loi = e is String
            ? e
            : 'Không kết nối được máy chủ. Kiểm tra máy chủ đã bật và '
                'điện thoại cùng Wi-Fi với máy tính.\n($e)';
      });
      return;
    }

    // Giữ màn hình sáng trong lúc đếm, không thì đi được nửa khu vực
    // màn hình tự tắt.
    try {
      await WakelockPlus.enable();
    } catch (_) {}

    if (!mounted) return;
    setState(() => _tt = BuocDem.dangDem);
    _dongHo
      ..reset()
      ..start();
    try {
      await _cam?.startImageStream(_nhanKhungCamera);
    } catch (e) {
      await _dongKenh();
      if (!mounted) return;
      setState(() {
        _tt = BuocDem.sanSang;
        _loi = 'Không lấy được hình từ camera: $e';
      });
    }
  }

  void _nhanTin(dynamic du) {
    if (du is! String) return;
    final Map<String, dynamic> j = jsonDecode(du);

    switch (j['loai']) {
      case 'san_sang':
        _nguongKhung = (j['min_frame'] as num?)?.toInt() ?? 0;
        final lc = j['ten_loai_cay'];
        if (lc is String && lc.isNotEmpty && mounted) {
          setState(() => _tenLoaiCay = lc);
        }
        if (!(_choSanSang?.isCompleted ?? true)) _choSanSang!.complete();
      case 'khung':
        if (mounted) {
          final bayGio = _dongHo.elapsedMilliseconds;
          _moc.addLast(bayGio);
          while (_moc.length > 10) {
            _moc.removeFirst();
          }
          setState(() {
            _khung = j;
            _tong = (j['tong'] as num).toInt();
            _trongKhung = (j['trong_khung'] as num).toInt();
            _chePhu = (j['che_phu'] as num?)?.toDouble() ?? 0;
            // loại cây mô hình nhận ra, cập nhật dần trong lúc quét
            final lc = j['ten_loai_cay'];
            if (lc is String && lc.isNotEmpty) _tenLoaiCay = lc;
            if (_moc.length >= 2 && _moc.last > _moc.first) {
              _khungMoiGiay =
                  (_moc.length - 1) * 1000 / (_moc.last - _moc.first);
            } else if (bayGio > 0) {
              _khungMoiGiay = (j['khung_thu'] as num) * 1000 / bayGio;
            }
          });
        }
        _xongKhung();
      case 'loi':
        _xongKhung();
        if (j['het_phien'] == true) {
          ApiService.hetPhien();
          return;
        }
        final noiDung = '${j['noi_dung'] ?? 'Lỗi máy chủ'}';
        if (!(_choSanSang?.isCompleted ?? true)) {
          _choSanSang!.completeError(noiDung);
        }
        if (!(_choKetQua?.isCompleted ?? true)) {
          _choKetQua!.completeError(noiDung);
        }
      case 'ket_qua':
        if (!(_choKetQua?.isCompleted ?? true)) _choKetQua!.complete(j);
    }
  }

  void _xongKhung() {
    if (_dangCho > 0) _dangCho--;
  }

  void _matKetNoi() {
    _daMatKetNoi = true;
    _xongKhung();
    if (!(_choSanSang?.isCompleted ?? true)) {
      _choSanSang!.completeError('Máy chủ đóng kết nối');
    }
    if (!(_choKetQua?.isCompleted ?? true)) {
      _choKetQua!.completeError('Mất kết nối trước khi nhận kết quả');
    }
    if (_tt == BuocDem.dangDem && mounted) {
      _dungCamera();
      WakelockPlus.disable();
      setState(() {
        _tt = BuocDem.sanSang;
        _loi = 'Mất kết nối với máy chủ. Lần đếm này chưa được lưu.';
      });
    }
  }

  Future<void> _dongKenh() async {
    await _nghe?.cancel();
    _nghe = null;
    try {
      await _kenh?.sink.close().timeout(const Duration(seconds: 2));
    } catch (_) {}
    _kenh = null;
  }

  // -------------------------------------------------------------------
  // VÒNG CHỤP VÀ GỬI KHUNG HÌNH
  // -------------------------------------------------------------------

  /// Camera gọi hàm này cho mỗi khung xem trước (khoảng 30 lần/giây).
  /// Chỉ gửi khi số khung đang chờ chưa đủ, còn lại bỏ qua.
  void _nhanKhungCamera(CameraImage anh) {
    final kenh = _kenh;
    if (_tt != BuocDem.dangDem || kenh == null) return;
    final bayGio = _dongHo.elapsedMilliseconds;
    // máy chủ im lặng quá 5 giây (mất gói tin) thì gửi lại từ đầu
    if (_dangCho >= _toiDaDangCho && bayGio - _guiLuc > 5000) _dangCho = 0;
    if (_dangCho >= _toiDaDangCho) return;

    _dangCho++;
    _guiLuc = bayGio;
    // đóng gói ở isolate riêng, luồng giao diện rảnh nên camera không giật
    _dongGoiRieng(anh, _cam!.description.sensorOrientation).then((goi) {
      if (goi == null || _tt != BuocDem.dangDem || _kenh != kenh) {
        _xongKhung();
        return;
      }
      kenh.sink.add(goi);
    });
  }

  static Future<Uint8List?> _dongGoiRieng(CameraImage anh, int xoay) =>
      Isolate.run(() => _dongGoi(anh, xoay));

  /// Đóng gói khung YUV420 thành I420 thu nhỏ (cạnh dài khoảng 480 điểm
  /// ảnh). 12 byte đầu: "YUV4", rộng, cao, góc xoay. Máy chủ tự đổi sang
  /// ảnh màu và xoay đứng lại. Không nén JPEG trên điện thoại vì chậm.
  static Uint8List? _dongGoi(CameraImage anh, int xoay) {
    if (anh.planes.length < 2) return null;
    final f = math.max(1.0, math.max(anh.width, anh.height) / 480);
    final w = (anh.width / f).floor() & ~1;
    final h = (anh.height / f).floor() & ~1;
    final cw = w ~/ 2, ch = h ~/ 2;
    final ra = Uint8List(12 + w * h + 2 * cw * ch);
    ra.setAll(0, 'YUV4'.codeUnits);
    final dau = ByteData.sublistView(ra);
    dau.setUint16(4, w, Endian.little);
    dau.setUint16(6, h, Endian.little);
    dau.setUint16(8, xoay, Endian.little);

    // độ sáng Y
    final py = anh.planes[0];
    var i = 12;
    for (var y = 0; y < h; y++) {
      final hang = (y * f).toInt() * py.bytesPerRow;
      for (var x = 0; x < w; x++) {
        ra[i++] = py.bytes[hang + (x * f).toInt()];
      }
    }
    // màu U, V (Android 3 lớp riêng; iOS 2 lớp, U V xen kẽ)
    final pu = anh.planes[1];
    final hai = anh.planes.length == 2;
    final pv = hai ? pu : anh.planes[2];
    final buocU = pu.bytesPerPixel ?? 1;
    final buocV = pv.bytesPerPixel ?? 1;
    final lechV = hai ? 1 : 0;
    var iv = i + cw * ch;
    for (var y = 0; y < ch; y++) {
      final sy = (y * f).toInt();
      for (var x = 0; x < cw; x++) {
        final sx = (x * f).toInt();
        ra[i++] = pu.bytes[sy * pu.bytesPerRow + sx * buocU];
        ra[iv++] = pv.bytes[sy * pv.bytesPerRow + sx * buocV + lechV];
      }
    }
    return ra;
  }

  Future<void> _dungCamera() async {
    final cam = _cam;
    if (cam != null && cam.value.isStreamingImages) {
      try {
        await cam.stopImageStream();
      } catch (_) {}
    }
  }

  // -------------------------------------------------------------------
  // DỪNG / HUỶ
  // -------------------------------------------------------------------

  Future<void> _dung() async {
    if (_tt != BuocDem.dangDem) return;
    setState(() => _tt = BuocDem.dangLuu);
    await _dungCamera();

    // chờ máy chủ trả lời nốt các khung đã gửi (tối đa 5 giây)
    for (var i = 0; i < 50 && _dangCho > 0; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    _dongHo.stop();

    _choKetQua = Completer<Map<String, dynamic>>();
    if (_daMatKetNoi || _kenh == null) {
      // Mất mạng trước khi bấm Dừng: báo lỗi ngay, không treo 3 phút.
      _choKetQua!.completeError('Mất kết nối trước khi nhận kết quả');
    } else {
      _kenh!.sink.add(jsonEncode({'lenh': 'ket_thuc'}));
    }

    try {
      // Máy chủ còn phải dựng lại video từ các khung đã nhận.
      final j = await _choKetQua!.future.timeout(const Duration(minutes: 3));
      final kq = LanDo.tuJson(j);
      await WakelockPlus.disable();
      await _dongKenh();
      if (!mounted) return;
      Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => ManHinhKetQua(lanDo: kq)));
    } catch (e) {
      await WakelockPlus.disable();
      await _dongKenh();
      if (!mounted) return;
      setState(() {
        _tt = BuocDem.sanSang;
        _loi = 'Không lưu được kết quả: $e';
      });
    }
  }

  Future<void> _xacNhanThoat() async {
    final bo = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bỏ lần đếm này?'),
        content: const Text('Số cây đang đếm sẽ không được lưu.',
            style: Chu.than),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Đếm tiếp')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Bỏ')),
        ],
      ),
    );
    if (bo != true || !mounted) return;
    setState(() => _tt = BuocDem.sanSang);
    await _dungCamera();
    await WakelockPlus.disable();
    await _dongKenh(); // máy chủ thấy ngắt kết nối thì bỏ, không lưu
    if (mounted) Navigator.pop(context);
  }

  // -------------------------------------------------------------------
  // GIAO DIỆN
  // -------------------------------------------------------------------

  bool get _dangBan =>
      _tt == BuocDem.dangDem || _tt == BuocDem.dangLuu;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dangBan,
      onPopInvokedWithResult: (daThoat, _) {
        if (!daThoat && _tt == BuocDem.dangDem) _xacNhanThoat();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(child: _xemCamera()),
              Positioned(top: 0, left: 0, right: 0, child: _daiTren()),
              Positioned(left: 0, right: 0, bottom: 0, child: _thanhDuoi()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _xemCamera() {
    final cam = _cam;
    if (cam == null || !cam.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    // Đứng dọc nên tỉ lệ khung là nghịch đảo tỉ lệ cảm biến.
    final tiLe = 1 / cam.value.aspectRatio;
    return Center(
      child: AspectRatio(
        aspectRatio: tiLe,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPreview(cam),
            if (_dangBan) CustomPaint(painter: VeCay(_khung)),
          ],
        ),
      ),
    );
  }

  Widget _daiTren() => DaiSoDem(
        dangDem: _dangBan,
        tong: _tong,
        trongKhung: _trongKhung,
        chePhu: _chePhu,
        fps: _khungMoiGiay,
        viTri: widget.khuVuc?.ten ?? 'Không chọn khu vực',
        loaiCay: _tenLoaiCay ?? 'Loại cây mặc định',
        ghiChu: _nguongKhung > 0 ? 'đếm sau $_nguongKhung khung' : '',
        onDong: () => Navigator.pop(context),
      );

  Widget _thanhDuoi() {
    final dem = _tt == BuocDem.dangDem;
    final cham = dem &&
        _khungMoiGiay > 0 &&
        _khungMoiGiay < 2 &&
        _dongHo.elapsedMilliseconds > 3000;
    return ThanhDuoiDem(
      buoc: _tt,
      loi: _loi,
      nhacGap: cham,
      nhac: cham
          ? 'Máy chủ xử lý chậm, hãy đi chậm hơn nữa'
          : dem
              ? 'Đi chậm dọc khu vực · cây viền đỏ có số là đã đếm'
              : _tt == BuocDem.sanSang
                  ? 'Đứng trước cây đầu tiên, cầm máy hướng thẳng xuống đất'
                  : '',
      onBatDau: _batDau,
      onDung: _dung,
    );
  }
}
