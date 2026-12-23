import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'api.dart';
import 'dem_offline.dart';
import 'screens/cai_dat.dart';

/// Một lần đo ảnh làm lúc không có mạng, đang chờ gửi lên máy chủ.
class LanDoCho {
  final String ma; // mã riêng, máy chủ dùng để không lưu trùng
  final String tepAnh; // ảnh/video gốc chép vào thư mục của app, '' nếu không có
  final String nguon; // 'anh' | 'video' | 'truc_tiep'
  final int nguoiDungId;
  final int? khuVucId;
  final String tenKhuVuc;
  final DateTime thoiDiem;
  final String cheDo;
  final double chieuCao, dienTich, tinCay;
  // kết quả đếm tạm trên điện thoại (video chưa đếm thì để trống)
  final int? soCay;
  final double? matDo, chePhu, trungBinhMoiKhung;
  final String? trangThai, loaiCay;
  String loi; // lỗi máy chủ báo khi gửi, rỗng nếu chưa gửi

  LanDoCho({
    required this.ma,
    required this.tepAnh,
    this.nguon = 'anh',
    required this.nguoiDungId,
    required this.khuVucId,
    required this.tenKhuVuc,
    required this.thoiDiem,
    required this.cheDo,
    required this.chieuCao,
    required this.dienTich,
    required this.tinCay,
    this.soCay,
    this.matDo,
    this.chePhu,
    this.trangThai,
    this.trungBinhMoiKhung,
    this.loaiCay,
    this.loi = '',
  });

  bool get laTrucTiep => nguon == 'truc_tiep';

  Map<String, dynamic> toJson() => {
        'ma': ma,
        'tep_anh': tepAnh,
        'nguon': nguon,
        'nguoi_dung_id': nguoiDungId,
        'khu_vuc_id': khuVucId,
        'ten_khu_vuc': tenKhuVuc,
        'thoi_diem': thoiDiem.toIso8601String(),
        'che_do': cheDo,
        'chieu_cao': chieuCao,
        'dien_tich': dienTich,
        'tin_cay': tinCay,
        'so_cay': soCay,
        'mat_do': matDo,
        'che_phu': chePhu,
        'trang_thai': trangThai,
        'tb_moi_khung': trungBinhMoiKhung,
        'loai_cay': loaiCay,
        'loi': loi,
      };

  factory LanDoCho.tuJson(Map<String, dynamic> j) => LanDoCho(
        ma: j['ma'],
        tepAnh: j['tep_anh'],
        nguon: j['nguon'] ?? 'anh',
        nguoiDungId: j['nguoi_dung_id'],
        khuVucId: j['khu_vuc_id'],
        tenKhuVuc: j['ten_khu_vuc'] ?? '',
        thoiDiem: DateTime.parse(j['thoi_diem']),
        cheDo: j['che_do'],
        chieuCao: (j['chieu_cao'] as num).toDouble(),
        dienTich: (j['dien_tich'] as num).toDouble(),
        tinCay: (j['tin_cay'] as num).toDouble(),
        soCay: j['so_cay'],
        matDo: (j['mat_do'] as num?)?.toDouble(),
        chePhu: (j['che_phu'] as num?)?.toDouble(),
        trangThai: j['trang_thai'],
        trungBinhMoiKhung: (j['tb_moi_khung'] as num?)?.toDouble(),
        loaiCay: j['loai_cay'],
        loi: j['loi'] ?? '',
      );
}

/// Hàng chờ đồng bộ: lưu danh sách vào một tệp JSON, ảnh để cạnh bên.
/// Có mạng thì gửi lần lượt lên /dem-anh, máy chủ đếm lại bằng mô hình gốc
/// rồi lưu vào lịch sử như một lần đo bình thường.
class DongBo {
  /// Số lần đo đang chờ, để Trang chủ hiện ngay khi thay đổi.
  static final soCho = ValueNotifier<int>(0);
  static bool _dangGui = false;

  static Future<Directory> _thuMuc() async {
    final goc = await getApplicationDocumentsDirectory();
    return Directory('${goc.path}/cho_dong_bo').create(recursive: true);
  }

  static Future<File> _tepDs() async => File('${(await _thuMuc()).path}/ds.json');

  /// Các lần đo đang chờ của người đang đăng nhập.
  static Future<List<LanDoCho>> ds() async {
    final tep = await _tepDs();
    if (!await tep.exists()) return [];
    final j = jsonDecode(await tep.readAsString()) as List;
    final tatCa = j.map((e) => LanDoCho.tuJson(Map<String, dynamic>.from(e)));
    return tatCa.where((l) => l.nguoiDungId == ApiService.toi?.id).toList();
  }

  /// Ghi lại danh sách, giữ nguyên phần của tài khoản khác (nếu có).
  static Future<void> _ghi(List<LanDoCho> cuaToi) async {
    final tep = await _tepDs();
    var tatCa = <LanDoCho>[];
    if (await tep.exists()) {
      final j = jsonDecode(await tep.readAsString()) as List;
      tatCa = j.map((e) => LanDoCho.tuJson(Map<String, dynamic>.from(e))).toList();
    }
    tatCa.removeWhere((l) => l.nguoiDungId == ApiService.toi?.id);
    tatCa.addAll(cuaToi);
    await tep.writeAsString(jsonEncode(tatCa.map((l) => l.toJson()).toList()));
    soCho.value = cuaToi.length;
  }

  static Future<void> capNhatSo() async => soCho.value = (await ds()).length;

  static String _maMoi() {
    final r = Random.secure();
    return List.generate(12, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  /// Lưu một lần đo offline vào hàng chờ. Ảnh, video gốc được chép vào thư
  /// mục của app (tệp trong bộ nhớ tạm của camera có thể bị xoá). Quét trực
  /// tiếp không có tệp gốc, chỉ lưu ảnh khung tiêu biểu [anhKhung] nếu có.
  static Future<LanDoCho> them(KetQuaOffline kq, KhuVuc? kv, CaiDat cd,
      {File? tep, String nguon = 'anh', String? loaiCay, Uint8List? anhKhung}) async {
    final ma = _maMoi();
    final thuMuc = (await _thuMuc()).path;
    var duongDan = '';
    if (tep != null) {
      duongDan = (await tep.copy('$thuMuc/$ma.${tep.path.split('.').last}')).path;
    } else if (anhKhung != null) {
      duongDan = '$thuMuc/$ma.jpg';
      await File(duongDan).writeAsBytes(anhKhung);
    }
    final l = LanDoCho(
      ma: ma,
      tepAnh: duongDan,
      nguon: nguon,
      nguoiDungId: ApiService.toi?.id ?? 0,
      khuVucId: kv?.id,
      tenKhuVuc: kv?.tenDayDu ?? 'Không chọn khu vực',
      thoiDiem: DateTime.now(),
      cheDo: cd.cheDoDienTich,
      chieuCao: cd.chieuCao,
      dienTich: cd.dienTich,
      tinCay: cd.tinCay,
      soCay: kq.soCay,
      matDo: kq.matDo,
      chePhu: kq.chePhu,
      trangThai: kq.trangThai,
      trungBinhMoiKhung: kq.trungBinhMoiKhung,
      loaiCay: loaiCay,
    );
    await _ghi([...await ds(), l]);
    return l;
  }

  static Future<void> xoa(LanDoCho l) async {
    final con = (await ds()).where((x) => x.ma != l.ma).toList();
    await _ghi(con);
    if (l.tepAnh.isEmpty) return;
    try {
      await File(l.tepAnh).delete();
    } catch (_) {}
  }

  /// Gửi lần lượt các lần đo đang chờ. Trả về số lần đã gửi được. Mất mạng
  /// giữa chừng thì dừng, lần sau gửi tiếp; máy chủ báo lỗi thì ghi lỗi lại
  /// và bỏ qua lần đo đó.
  static Future<int> guiHet() async {
    if (_dangGui || ApiService.token == null) return 0;
    _dangGui = true;
    var daGui = 0;
    try {
      for (final l in await ds()) {
        try {
          await _gui(l);
          await xoa(l);
          daGui++;
        } on ApiLoi catch (e) {
          if (e.ma == 401) break;
          l.loi = e.noiDung;
          await _ghi((await ds()).map((x) => x.ma == l.ma ? l : x).toList());
        } catch (e) {
          if (ApiService.laLoiMang(e)) break;
          rethrow;
        }
      }
    } finally {
      _dangGui = false;
    }
    return daGui;
  }

  static Future<void> _gui(LanDoCho l) async {
    Future<LanDo> gui(int? khuVucId) {
      if (l.laTrucTiep) return ApiService.guiTrucTiepOffline(l, khuVucId);
      final ham = l.nguon == 'video' ? ApiService.demVideo : ApiService.demAnh;
      return ham(File(l.tepAnh),
          khuVucId: khuVucId,
          cheDoDienTich: l.cheDo,
          chieuCaoNguoi: l.chieuCao,
          dienTich: l.dienTich,
          tinCay: l.tinCay,
          maPhien: l.ma,
          thoiDiem: l.thoiDiem);
    }

    try {
      await gui(l.khuVucId);
    } on ApiLoi catch (e) {
      // khu vực đã bị xoá trong lúc chờ: vẫn lưu lần đo, không gắn khu vực
      if (e.ma == 400 && l.khuVucId != null && e.noiDung.contains('Khu vực')) {
        await gui(null);
      } else {
        rethrow;
      }
    }
  }
}
