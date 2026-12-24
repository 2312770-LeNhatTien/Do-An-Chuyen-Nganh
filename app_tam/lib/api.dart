import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'dong_bo.dart';

// ---------------------------------------------------------------------------
// MÔ HÌNH DỮ LIỆU
// ---------------------------------------------------------------------------

double? _soThuc(dynamic v) => (v as num?)?.toDouble();
int _soNguyen(dynamic v) => (v as num?)?.toInt() ?? 0;

class NguoiDung {
  final int id;
  final String tenDangNhap, hoTen, vaiTro, tenVaiTro;
  final String? email, anh;
  final bool dangHoatDong, coMatKhau;
  final int soLanDo, soVuon;

  NguoiDung({
    required this.id,
    required this.tenDangNhap,
    required this.hoTen,
    required this.vaiTro,
    required this.tenVaiTro,
    required this.dangHoatDong,
    this.email,
    this.anh,
    this.coMatKhau = true,
    this.soLanDo = 0,
    this.soVuon = 0,
  });

  bool get laQuanLy => vaiTro == 'quan_ly';

  /// Tài khoản Google: không có mật khẩu riêng trên máy chủ.
  bool get laGoogle => !coMatKhau;

  factory NguoiDung.tuJson(Map<String, dynamic> j) => NguoiDung(
        id: _soNguyen(j['id']),
        tenDangNhap: j['ten_dang_nhap'] ?? '',
        hoTen: j['ho_ten'] ?? '',
        vaiTro: j['vai_tro'] ?? 'nguoi_dung',
        tenVaiTro: j['ten_vai_tro'] ?? '',
        dangHoatDong: _soNguyen(j['dang_hoat_dong']) == 1,
        email: j['email'],
        anh: j['anh'],
        coMatKhau: j['co_mat_khau'] != false,
        soLanDo: _soNguyen(j['so_lan_do']),
        soVuon: _soNguyen(j['so_vuon']),
      );
}

/// Một vườn của người dùng. Mỗi vườn có nhiều khu vực.
class Vuon {
  final int id;
  final String ten, diaChi, ghiChu;
  final int soKhuVuc;

  Vuon({
    required this.id,
    required this.ten,
    this.diaChi = '',
    this.ghiChu = '',
    this.soKhuVuc = 0,
  });

  factory Vuon.tuJson(Map<String, dynamic> j) => Vuon(
        id: _soNguyen(j['id']),
        ten: j['ten'] ?? '',
        diaChi: j['dia_chi'] ?? '',
        ghiChu: j['ghi_chu'] ?? '',
        soKhuVuc: _soNguyen(j['so_khu_vuc']),
      );
}

class LoaiRau {
  final String ma, ten, ghiChu;
  final double min, max;
  final int soKhuVuc;

  LoaiRau({
    required this.ma,
    required this.ten,
    required this.min,
    required this.max,
    this.ghiChu = '',
    this.soKhuVuc = 0,
  });

  factory LoaiRau.tuJson(Map<String, dynamic> j) => LoaiRau(
        ma: j['ma'] ?? '',
        ten: j['ten'] ?? '',
        min: _soThuc(j['mat_do_min']) ?? 0,
        max: _soThuc(j['mat_do_max']) ?? 0,
        ghiChu: j['ghi_chu'] ?? '',
        soKhuVuc: _soNguyen(j['so_khu_vuc']),
      );
}

/// Gợi ý việc cần làm sau lần đo: trồng dặm, tỉa bớt bao nhiêu cây.
class GoiY {
  /// 'dam' | 'tia' | 'theo_doi' | 'giu'
  final String hanhDong;
  final int soCay;
  final String noiDung;

  GoiY({required this.hanhDong, this.soCay = 0, this.noiDung = ''});

  bool get canLam => hanhDong == 'dam' || hanhDong == 'tia';

  /// "Dặm ~12 cây", "Tỉa ~5 cây"... cho ô nhỏ ở màn tổng quan.
  String get ngan => switch (hanhDong) {
        'dam' => 'Dặm khoảng $soCay cây',
        'tia' => 'Tỉa khoảng $soCay cây',
        'theo_doi' => 'Theo dõi thêm',
        _ => 'Giữ nguyên',
      };

  static GoiY? tuJson(dynamic j) => j is Map
      ? GoiY(
          hanhDong: j['hanh_dong'] ?? 'giu',
          soCay: _soNguyen(j['so_cay']),
          noiDung: j['noi_dung'] ?? '',
        )
      : null;
}

class KhuVuc {
  final int id;
  final int? vuonId;
  final String ten, tenVuon, loaiRau, tenLoaiRau, ghiChu;
  final double matDoMin, matDoMax;
  final double? dienTich;
  final DateTime? ngayTrong;
  final int soLanDo;
  final DateTime? lanDoCuoi;
  final int? soCayGanNhat;
  final double? matDoGanNhat, chePhuGanNhat;
  final String? trangThaiGanNhat;

  /// Ảnh kết quả của lần đo gần nhất — làm ảnh thu nhỏ cho thẻ khu vực.
  final String? anhDaiDien;

  /// Gợi ý dặm / tỉa theo lần đo gần nhất.
  final GoiY? goiY;

  KhuVuc({
    required this.id,
    required this.ten,
    required this.loaiRau,
    required this.tenLoaiRau,
    required this.matDoMin,
    required this.matDoMax,
    this.vuonId,
    this.tenVuon = '',
    this.ghiChu = '',
    this.dienTich,
    this.ngayTrong,
    this.soLanDo = 0,
    this.lanDoCuoi,
    this.soCayGanNhat,
    this.matDoGanNhat,
    this.chePhuGanNhat,
    this.trangThaiGanNhat,
    this.anhDaiDien,
    this.goiY,
  });

  factory KhuVuc.tuJson(Map<String, dynamic> j) => KhuVuc(
        id: _soNguyen(j['id']),
        vuonId: (j['vuon_id'] as num?)?.toInt(),
        tenVuon: j['ten_vuon'] ?? '',
        ten: j['ten'] ?? '',
        loaiRau: j['loai_rau'] ?? '',
        tenLoaiRau: j['ten_loai_rau'] ?? '',
        matDoMin: _soThuc(j['mat_do_min']) ?? 0,
        matDoMax: _soThuc(j['mat_do_max']) ?? 0,
        ghiChu: j['ghi_chu'] ?? '',
        dienTich: _soThuc(j['dien_tich']),
        ngayTrong: DateTime.tryParse(j['ngay_trong'] ?? ''),
        soLanDo: _soNguyen(j['so_lan_do']),
        lanDoCuoi: DateTime.tryParse(j['lan_do_cuoi'] ?? ''),
        soCayGanNhat: (j['so_cay_gan_nhat'] as num?)?.toInt(),
        matDoGanNhat: _soThuc(j['mat_do_gan_nhat']),
        chePhuGanNhat: _soThuc(j['che_phu_gan_nhat']),
        trangThaiGanNhat: j['trang_thai_gan_nhat'],
        anhDaiDien: j['anh_dai_dien'],
        goiY: GoiY.tuJson(j['goi_y']),
      );

  /// "Vườn nhà · Khu A"
  String get tenDayDu => tenVuon.isEmpty ? ten : '$tenVuon · $ten';

  /// Có chứa chữ cần tìm (tên khu vực, tên vườn, loại cây), không phân
  /// biệt hoa thường và dấu.
  bool khop(String tim) =>
      boDau('$ten $tenVuon $tenLoaiRau $ghiChu').contains(boDau(tim));

  /// Số ngày từ lúc trồng đến hôm nay, null nếu chưa nhập ngày trồng.
  int? get soNgaySauTrong => ngayTrong == null
      ? null
      : DateTime.now().difference(ngayTrong!).inDays;
}

/// Một lần đo: từ ảnh, video quay sẵn hoặc đếm trực tiếp.
class LanDo {
  final int id;
  final DateTime thoiDiem;
  final int? khuVucId, nguoiDoId, vuonId;
  final String? tenKhuVuc, tenVuon, nguoiDo, tenLoaiRau;
  final String nguon, trangThai, thongBao, ghiChu;
  final int soCay;
  final double? dienTich, matDo, doChePhu;
  final double nguongMin, nguongMax;
  final String? anhKetQua, anhBanDo, video;
  final List<String> khungTieuBieu;
  final Map<String, dynamic> chiTiet;
  final GoiY? goiY;

  LanDo({
    required this.id,
    required this.thoiDiem,
    required this.nguon,
    required this.soCay,
    required this.trangThai,
    required this.thongBao,
    this.ghiChu = '',
    this.khuVucId,
    this.nguoiDoId,
    this.vuonId,
    this.tenVuon,
    this.tenKhuVuc,
    this.nguoiDo,
    this.tenLoaiRau,
    this.dienTich,
    this.matDo,
    this.doChePhu,
    this.nguongMin = 0,
    this.nguongMax = 0,
    this.anhKetQua,
    this.anhBanDo,
    this.video,
    this.khungTieuBieu = const [],
    this.chiTiet = const {},
    this.goiY,
  });

  /// Kết quả tạm đếm trên điện thoại, chưa lưu lên máy chủ (ảnh là tệp
  /// trên máy chứ không phải đường dẫn máy chủ).
  bool get tam => id == 0;

  /// Video quay sẵn và đếm trực tiếp đều là đếm cả khu vực bằng tracking.
  bool get laVideo => nguon == 'video' || nguon == 'truc_tiep';

  String get tenNguon => switch (nguon) {
        'video' => 'Video',
        'truc_tiep' => 'Đếm trực tiếp',
        _ => 'Ảnh',
      };

  /// Ảnh có viền cây: ảnh kết quả, hoặc khung video đầu tiên.
  String? get anhDaiDien => (anhKetQua != null && anhKetQua!.isNotEmpty)
      ? anhKetQua
      : (khungTieuBieu.isNotEmpty ? khungTieuBieu.first : null);

  /// Tên ngắn của nguồn cho danh sách lịch sử.
  String get tenNguonNgan => switch (nguon) {
        'video' => 'Video',
        'truc_tiep' => 'Realtime',
        _ => 'Ảnh',
      };

  String get tenHienThiKhuVuc =>
      (tenKhuVuc == null || tenKhuVuc!.isEmpty) ? 'Không thuộc khu vực' : tenKhuVuc!;

  /// "Vườn nhà · Khu A", lần đo không có khu vực thì ghi rõ.
  String get viTri => (tenKhuVuc == null || tenKhuVuc!.isEmpty)
      ? 'Không thuộc khu vực'
      : ((tenVuon ?? '').isEmpty ? tenKhuVuc! : '$tenVuon · $tenKhuVuc');

  factory LanDo.tuJson(Map<String, dynamic> j) => LanDo(
        id: _soNguyen(j['id']),
        thoiDiem: DateTime.tryParse(j['thoi_diem'] ?? '') ?? DateTime.now(),
        khuVucId: (j['khu_vuc_id'] as num?)?.toInt(),
        nguoiDoId: (j['nguoi_do_id'] as num?)?.toInt(),
        vuonId: (j['vuon_id'] as num?)?.toInt(),
        tenVuon: j['ten_vuon'],
        tenKhuVuc: j['ten_khu_vuc'],
        nguoiDo: j['nguoi_do'],
        tenLoaiRau: j['ten_loai_rau'],
        nguon: j['nguon'] ?? 'anh',
        soCay: _soNguyen(j['so_cay']),
        trangThai: j['trang_thai'] ?? 'chua_ro',
        thongBao: j['thong_bao'] ?? '',
        ghiChu: j['ghi_chu'] ?? '',
        dienTich: _soThuc(j['dien_tich']),
        matDo: _soThuc(j['mat_do']),
        doChePhu: _soThuc(j['do_che_phu']),
        nguongMin: _soThuc(j['nguong_min']) ?? 0,
        nguongMax: _soThuc(j['nguong_max']) ?? 0,
        anhKetQua: j['anh_ket_qua'],
        anhBanDo: j['anh_ban_do'],
        video: j['video'],
        khungTieuBieu: (j['khung_tieu_bieu'] is List)
            ? (j['khung_tieu_bieu'] as List).map((e) => '$e').toList()
            : const [],
        chiTiet: (j['chi_tiet'] is Map)
            ? Map<String, dynamic>.from(j['chi_tiet'] as Map)
            : const {},
        goiY: GoiY.tuJson(j['goi_y']),
      );
}

class DiemDienBien {
  final DateTime thoiDiem;
  final int soCay;
  final double? matDo, doChePhu;
  final String trangThai;

  DiemDienBien(this.thoiDiem, this.soCay, this.matDo, this.doChePhu,
      this.trangThai);

  factory DiemDienBien.tuJson(Map<String, dynamic> j) => DiemDienBien(
        DateTime.tryParse(j['thoi_diem'] ?? '') ?? DateTime.now(),
        _soNguyen(j['so_cay']),
        _soThuc(j['mat_do']),
        _soThuc(j['do_che_phu']),
        j['trang_thai'] ?? 'chua_ro',
      );
}

class CanhBao {
  final int id, lanDoId, soCay;
  final int? khuVucId;
  final String loai, noiDung, ghiChu;
  final String? tenKhuVuc, tenVuon;
  final bool daXem;
  final DateTime thoiDiem;
  final double? matDo;

  CanhBao({
    required this.id,
    required this.lanDoId,
    required this.loai,
    required this.noiDung,
    required this.daXem,
    required this.thoiDiem,
    this.khuVucId,
    this.tenKhuVuc,
    this.tenVuon,
    this.ghiChu = '',
    this.matDo,
    this.soCay = 0,
  });

  String? get viTri => tenKhuVuc == null
      ? null
      : ((tenVuon ?? '').isEmpty ? tenKhuVuc : '$tenVuon · $tenKhuVuc');

  factory CanhBao.tuJson(Map<String, dynamic> j) => CanhBao(
        id: _soNguyen(j['id']),
        lanDoId: _soNguyen(j['lan_do_id']),
        loai: j['loai'] ?? '',
        noiDung: j['noi_dung'] ?? '',
        daXem: _soNguyen(j['da_xem']) == 1,
        thoiDiem: DateTime.tryParse(j['thoi_diem'] ?? '') ?? DateTime.now(),
        khuVucId: (j['khu_vuc_id'] as num?)?.toInt(),
        tenKhuVuc: j['ten_khu_vuc'],
        tenVuon: j['ten_vuon'],
        ghiChu: j['ghi_chu'] ?? '',
        matDo: _soThuc(j['mat_do']),
        soCay: _soNguyen(j['so_cay']),
      );
}

/// Bỏ dấu, viết thường để tìm kiếm: "Xà Lách" -> "xa lach".
String boDau(String s) {
  const co = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const khong = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final t = s.toLowerCase();
  final b = StringBuffer();
  for (final c in t.split('')) {
    final i = co.indexOf(c);
    b.write(i < 0 ? c : khong[i]);
  }
  return b.toString();
}

/// Lỗi máy chủ trả về, kèm lời nhắn tiếng Việt để hiện cho người dùng.
class ApiLoi implements Exception {
  final int ma;
  final String noiDung;
  ApiLoi(this.ma, this.noiDung);

  @override
  String toString() => noiDung;
}

// ---------------------------------------------------------------------------
// GỌI MÁY CHỦ
// ---------------------------------------------------------------------------

class ApiService {
  static const _khoaDiaChi = 'dia_chi_may_chu';
  static const _khoaToken = 'token_dang_nhap';
  static const macDinh = 'http://10.0.2.2:8000';

  /// Địa chỉ máy chủ, ví dụ http://192.168.1.10:8000
  static String diaChi = macDinh;

  /// Mã đăng nhập, gửi kèm mọi yêu cầu.
  static String? token;

  /// Người đang đăng nhập.
  static NguoiDung? toi;

  /// Gọi khi máy chủ báo phiên đăng nhập đã hết (lỗi 401) để đưa người
  /// dùng về màn hình đăng nhập. Gán ở main.dart.
  static void Function()? khiHetPhien;

  static bool get laQuanLy => toi?.laQuanLy ?? false;

  /// Đang không tới được máy chủ: đếm ảnh trên điện thoại, lưu chờ đồng bộ.
  static bool ngoaiTuyen = false;

  /// Lỗi do không tới được máy chủ (mất mạng, máy chủ tắt), khác với lỗi
  /// máy chủ trả về.
  static bool laLoiMang(Object e) =>
      e is SocketException || e is TimeoutException || e is http.ClientException;

  /// Đọc địa chỉ máy chủ, mã đăng nhập và tài khoản đã lưu. Gọi một lần khi
  /// mở app. Tài khoản lưu lại để mất mạng vẫn vào được app.
  static Future<void> khoiTao() async {
    final p = await SharedPreferences.getInstance();
    diaChi = p.getString(_khoaDiaChi) ?? macDinh;
    token = p.getString(_khoaToken);
    final t = p.getString('toi_luu');
    if (token != null && t != null) {
      toi = NguoiDung.tuJson(Map<String, dynamic>.from(jsonDecode(t)));
    }
  }

  // --- lưu tạm trên máy để dùng khi mất mạng ---

  static Future<void> _ghiLuu(String khoa, Object? j) async {
    final p = await SharedPreferences.getInstance();
    if (j == null) {
      await p.remove(khoa);
    } else {
      await p.setString(khoa, jsonEncode(j));
    }
  }

  static Future<List<Map<String, dynamic>>> _docLuu(String khoa) async {
    final s = (await SharedPreferences.getInstance()).getString(khoa);
    return s == null ? [] : _ds(jsonDecode(s));
  }

  /// Danh sách khu vực lần cuối lấy được từ máy chủ.
  static Future<List<KhuVuc>> khuVucDaLuu() async =>
      (await _docLuu('khu_vuc_luu')).map(KhuVuc.tuJson).toList();

  /// Danh sách loại cây lần cuối lấy được từ máy chủ.
  static Future<List<LoaiRau>> loaiRauDaLuu() async =>
      (await _docLuu('loai_rau_luu')).map(LoaiRau.tuJson).toList();

  static Future<void> luuDiaChi(String dc) async {
    var s = dc.trim();
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    if (s.isNotEmpty && !s.startsWith('http')) s = 'http://$s';
    diaChi = s.isEmpty ? macDinh : s;
    await (await SharedPreferences.getInstance())
        .setString(_khoaDiaChi, diaChi);
  }

  static Future<void> _luuToken(String? t) async {
    token = t;
    final p = await SharedPreferences.getInstance();
    if (t == null) {
      await p.remove(_khoaToken);
    } else {
      await p.setString(_khoaToken, t);
    }
  }

  /// Đường dẫn đầy đủ tới ảnh / video kết quả trên máy chủ.
  static String urlTep(String duongDan) => '$diaChi$duongDan';

  /// Ảnh thu nhỏ (máy chủ tự thu nhỏ và lưu lại) cho danh sách.
  static String urlThuNho(String duongDan, {int rong = 240}) {
    final ten = duongDan.split('/').last;
    return '$diaChi/thu-nho/${Uri.encodeComponent(ten)}?rong=$rong';
  }

  static Uri _uri(String duongDan, [Map<String, String>? thamSo]) {
    final u = Uri.parse('$diaChi$duongDan');
    return (thamSo == null || thamSo.isEmpty)
        ? u
        : u.replace(queryParameters: thamSo);
  }

  static Map<String, String> get _dauTrang => {
        if (token != null) 'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };

  /// Giải mã kết quả, ném ApiLoi nếu máy chủ báo lỗi.
  static dynamic _xuLy(http.Response r) {
    final than = utf8.decode(r.bodyBytes);
    dynamic j;
    try {
      j = than.isEmpty ? null : jsonDecode(than);
    } catch (_) {
      j = null;
    }
    if (r.statusCode >= 200 && r.statusCode < 300) return j;

    String noiDung = 'Máy chủ báo lỗi ${r.statusCode}';
    if (j is Map && j['detail'] is String) {
      noiDung = j['detail'];
    } else if (j is Map && j['detail'] is List) {
      noiDung = 'Dữ liệu nhập chưa hợp lệ';
    }
    if (r.statusCode == 401) hetPhien();
    throw ApiLoi(r.statusCode, noiDung);
  }

  /// Xoá phiên đăng nhập trên máy và quay về màn hình đăng nhập.
  static void hetPhien() {
    final coPhien = token != null;
    _luuToken(null);
    _ghiLuu('toi_luu', null);
    toi = null;
    if (coPhien) khiHetPhien?.call();
  }

  static const _cho = Duration(seconds: 12);

  static Future<dynamic> _get(String duongDan,
          [Map<String, String>? thamSo]) async =>
      _xuLy(await http
          .get(_uri(duongDan, thamSo), headers: _dauTrang)
          .timeout(_cho));

  static Future<dynamic> _post(String duongDan, [Object? than]) async =>
      _xuLy(await http
          .post(_uri(duongDan),
              headers: _dauTrang,
              body: than == null ? null : jsonEncode(than))
          .timeout(_cho));

  static Future<dynamic> _put(String duongDan, Object than) async =>
      _xuLy(await http
          .put(_uri(duongDan), headers: _dauTrang, body: jsonEncode(than))
          .timeout(_cho));

  static Future<dynamic> _delete(String duongDan) async => _xuLy(
      await http.delete(_uri(duongDan), headers: _dauTrang).timeout(_cho));

  static List<Map<String, dynamic>> _ds(dynamic j) => (j as List)
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();

  // --- kết nối ---

  static Future<bool> kiemTraKetNoi([String? dc]) async {
    try {
      final r = await http
          .get(Uri.parse(dc ?? diaChi))
          .timeout(const Duration(seconds: 4));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // --- tài khoản ---

  static Future<NguoiDung> dangNhap(String ten, String matKhau) async =>
      _nhanPhien(await _post('/dang-nhap',
          {'ten_dang_nhap': ten.trim(), 'mat_khau': matKhau}));

  /// Gửi ID token Google lấy được trên điện thoại cho máy chủ kiểm tra.
  static Future<NguoiDung> dangNhapGoogle(String idToken) async =>
      _nhanPhien(await _post('/dang-nhap-google', {'id_token': idToken}));

  static Future<NguoiDung> _nhanPhien(dynamic j) async {
    await _luuToken(j['token']);
    toi = NguoiDung.tuJson(Map<String, dynamic>.from(j['nguoi_dung']));
    await _ghiLuu('toi_luu', j['nguoi_dung']);
    ngoaiTuyen = false;
    return toi!;
  }

  /// Mã client Google do máy chủ giữ, rỗng nếu máy chủ chưa cài.
  static Future<String> layMaGoogle() async {
    final j = await _get('/cau-hinh');
    return (j is Map ? j['google_client_id'] : null) ?? '';
  }

  /// Kiểm tra mã đăng nhập đã lưu còn dùng được không.
  static Future<NguoiDung> layToi() async {
    final j = await _get('/toi');
    toi = NguoiDung.tuJson(Map<String, dynamic>.from(j));
    await _ghiLuu('toi_luu', j);
    ngoaiTuyen = false;
    return toi!;
  }

  /// Xoá mã đăng nhập trên máy trước, rồi báo máy chủ huỷ mã đó. Không đi
  /// qua _xuLy để lỗi 401 (mã đã hết hạn sẵn) không kích hoạt khiHetPhien.
  static Future<void> dangXuat() async {
    final t = token;
    await _luuToken(null);
    await _ghiLuu('toi_luu', null);
    toi = null;
    if (t == null) return;
    try {
      await http
          .post(_uri('/dang-xuat'), headers: {'Authorization': 'Bearer $t'})
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  static Future<void> doiMatKhau(String cu, String moi) =>
      _post('/doi-mat-khau', {'mat_khau_cu': cu, 'mat_khau_moi': moi});

  // --- người dùng (quản lý) ---

  static Future<List<NguoiDung>> layNguoiDung() async =>
      _ds(await _get('/nguoi-dung')).map(NguoiDung.tuJson).toList();

  static Future<void> themNguoiDung({
    required String tenDangNhap,
    required String matKhau,
    required String hoTen,
    required String vaiTro,
  }) =>
      _post('/nguoi-dung', {
        'ten_dang_nhap': tenDangNhap.trim(),
        'mat_khau': matKhau,
        'ho_ten': hoTen.trim(),
        'vai_tro': vaiTro,
      });

  static Future<void> suaNguoiDung(int id,
          {String? hoTen,
          String? vaiTro,
          bool? dangHoatDong,
          String? matKhau}) =>
      _put('/nguoi-dung/$id', {
        if (hoTen != null) 'ho_ten': hoTen.trim(),
        if (vaiTro != null) 'vai_tro': vaiTro,
        if (dangHoatDong != null) 'dang_hoat_dong': dangHoatDong,
        if (matKhau != null && matKhau.isNotEmpty) 'mat_khau': matKhau,
      });

  static Future<void> xoaNguoiDung(int id) => _delete('/nguoi-dung/$id');

  // --- loại cây ---

  static Future<List<LoaiRau>> layLoaiRau() async {
    final j = await _get('/loai-rau');
    await _ghiLuu('loai_rau_luu', j);
    return _ds(j).map(LoaiRau.tuJson).toList();
  }

  /// Thêm mới nếu [ma] là null, ngược lại sửa loại cây có mã đó.
  static Future<void> luuLoaiRau(
      {String? ma,
      required String ten,
      required double min,
      required double max,
      String ghiChu = ''}) {
    final than = {
      'ten': ten.trim(),
      'mat_do_min': min,
      'mat_do_max': max,
      'ghi_chu': ghiChu.trim(),
    };
    return ma == null ? _post('/loai-rau', than) : _put('/loai-rau/$ma', than);
  }

  static Future<void> xoaLoaiRau(String ma) => _delete('/loai-rau/$ma');

  // --- khu vực ---

  static Future<List<KhuVuc>> layKhuVuc({int? vuonId}) async {
    final j = await _get(
        '/khu-vuc', vuonId == null ? null : {'vuon_id': '$vuonId'});
    if (vuonId == null) await _ghiLuu('khu_vuc_luu', j);
    return _ds(j).map(KhuVuc.tuJson).toList();
  }

  // --- vườn ---

  static Future<List<Vuon>> layVuon() async =>
      _ds(await _get('/vuon')).map(Vuon.tuJson).toList();

  /// Thêm mới nếu [id] là null.
  static Future<Vuon> luuVuon(
      {int? id, required String ten, String diaChi = '', String ghiChu = ''}) async {
    final than = {'ten': ten.trim(), 'dia_chi': diaChi.trim(), 'ghi_chu': ghiChu.trim()};
    final j = id == null ? await _post('/vuon', than) : await _put('/vuon/$id', than);
    return Vuon.tuJson(Map<String, dynamic>.from(j));
  }

  static Future<void> xoaVuon(int id) => _delete('/vuon/$id');

  /// Thông tin mô hình AI: bộ dữ liệu, loại cây, kết quả đánh giá, giấy phép.
  static Future<Map<String, dynamic>> layMoHinh() async =>
      Map<String, dynamic>.from(await _get('/mo-hinh'));

  static Future<KhuVuc> layMotKhuVuc(int id) async =>
      KhuVuc.tuJson(Map<String, dynamic>.from(await _get('/khu-vuc/$id')));

  /// Thêm mới nếu [id] là null. Trả về khu vực sau khi lưu.
  static Future<KhuVuc> luuKhuVuc(
      {int? id,
      int? vuonId,
      required String ten,
      required String loaiRau,
      double? dienTich,
      DateTime? ngayTrong,
      String ghiChu = ''}) async {
    final than = {
      'ten': ten.trim(),
      'loai_rau': loaiRau,
      'vuon_id': vuonId,
      'dien_tich': dienTich,
      'ngay_trong': ngayTrong == null
          ? null
          : '${ngayTrong.year}-${_hai(ngayTrong.month)}-${_hai(ngayTrong.day)}',
      'ghi_chu': ghiChu.trim(),
    };
    final j = id == null
        ? await _post('/khu-vuc', than)
        : await _put('/khu-vuc/$id', than);
    return KhuVuc.tuJson(Map<String, dynamic>.from(j));
  }

  static String _hai(int n) => n.toString().padLeft(2, '0');

  static Future<void> xoaKhuVuc(int id) => _delete('/khu-vuc/$id');

  static Future<List<DiemDienBien>> layDienBien(int khuVucId) async =>
      _ds(await _get('/khu-vuc/$khuVucId/dien-bien'))
          .map(DiemDienBien.tuJson)
          .toList();

  // --- đo ---

  static Future<LanDo> _gui(
    String duongDan,
    String truongTep,
    File tep, {
    required int? khuVucId,
    required String cheDoDienTich,
    required double chieuCaoNguoi,
    required double dienTich,
    required Duration cho,
    double tinCay = 0.5,
    String ghiChu = '',
    String? maPhien,
    DateTime? thoiDiem,
  }) async {
    final req = http.MultipartRequest('POST', _uri(duongDan))
      ..headers['Authorization'] = 'Bearer ${token ?? ''}'
      ..fields['khu_vuc_id'] = khuVucId?.toString() ?? ''
      ..fields['che_do_dien_tich'] = cheDoDienTich
      ..fields['chieu_cao_nguoi_cm'] = chieuCaoNguoi.toString()
      ..fields['dien_tich_m2'] = dienTich.toString()
      ..fields['nguong_tin_cay'] = tinCay.toString()
      ..fields['ghi_chu'] = ghiChu
      ..files.add(await http.MultipartFile.fromPath(truongTep, tep.path));
    // lần đo offline gửi lại: mã riêng để máy chủ không lưu trùng, giờ chụp thật
    if (maPhien != null) req.fields['ma_phien'] = maPhien;
    if (thoiDiem != null) {
      req.fields['thoi_diem'] = thoiDiem.toIso8601String().split('.').first;
    }

    final res = await http.Response.fromStream(await req.send().timeout(cho));
    return LanDo.tuJson(Map<String, dynamic>.from(_xuLy(res)));
  }

  /// Ảnh điện thoại rất lớn, máy chủ còn phải vẽ ảnh kết quả và bản đồ
  /// mật độ, nên chờ tối đa 5 phút.
  static Future<LanDo> demAnh(File anh,
          {required int? khuVucId,
          required String cheDoDienTich,
          double chieuCaoNguoi = 165,
          double dienTich = 0,
          double tinCay = 0.5,
          String? maPhien,
          DateTime? thoiDiem}) =>
      _gui('/dem-anh', 'anh', anh,
          khuVucId: khuVucId,
          cheDoDienTich: cheDoDienTich,
          chieuCaoNguoi: chieuCaoNguoi,
          dienTich: dienTich,
          tinCay: tinCay,
          maPhien: maPhien,
          thoiDiem: thoiDiem,
          cho: const Duration(minutes: 5));

  /// Kết quả quét trực tiếp đếm trên điện thoại lúc không có mạng. Không có
  /// video nên máy chủ chỉ lưu số liệu (kèm ảnh một khung nếu có).
  static Future<LanDo> guiTrucTiepOffline(LanDoCho l, int? khuVucId) async {
    final req = http.MultipartRequest('POST', _uri('/dem-truc-tiep-offline'))
      ..headers['Authorization'] = 'Bearer ${token ?? ''}'
      ..fields['ma_phien'] = l.ma
      ..fields['thoi_diem'] = l.thoiDiem.toIso8601String().split('.').first
      ..fields['so_cay'] = '${l.soCay ?? 0}'
      ..fields['trung_binh_moi_khung'] = '${l.trungBinhMoiKhung ?? 0}'
      ..fields['loai_cay'] = l.loaiCay ?? ''
      ..fields['che_phu'] = '${l.chePhu ?? -1}'
      ..fields['khu_vuc_id'] = khuVucId?.toString() ?? ''
      ..fields['che_do_dien_tich'] = l.cheDo
      ..fields['chieu_cao_nguoi_cm'] = '${l.chieuCao}'
      ..fields['dien_tich_m2'] = '${l.dienTich}';
    if (l.tepAnh.isNotEmpty && File(l.tepAnh).existsSync()) {
      req.files.add(await http.MultipartFile.fromPath('anh', l.tepAnh));
    }
    final res = await http.Response.fromStream(
        await req.send().timeout(const Duration(minutes: 2)));
    return LanDo.tuJson(Map<String, dynamic>.from(_xuLy(res)));
  }

  /// Video xử lý lâu vì phải chạy qua từng khung hình rồi dựng lại video.
  static Future<LanDo> demVideo(File video,
          {required int? khuVucId,
          required String cheDoDienTich,
          double chieuCaoNguoi = 165,
          double dienTich = 0,
          double tinCay = 0.5,
          String? maPhien,
          DateTime? thoiDiem}) =>
      _gui('/dem-video', 'video', video,
          khuVucId: khuVucId,
          cheDoDienTich: cheDoDienTich,
          chieuCaoNguoi: chieuCaoNguoi,
          dienTich: dienTich,
          tinCay: tinCay,
          maPhien: maPhien,
          thoiDiem: thoiDiem,
          cho: const Duration(minutes: 15));

  /// Địa chỉ WebSocket cho chế độ đếm trực tiếp, kèm mã đăng nhập.
  static Uri diaChiTrucTiep() {
    final goc = Uri.parse(diaChi);
    return goc.replace(
      scheme: goc.scheme == 'https' ? 'wss' : 'ws',
      path: '/ws/truc-tiep',
      queryParameters: {'token': token ?? ''},
    );
  }

  // --- lịch sử, thống kê ---

  static Future<List<LanDo>> layLichSu(
          {int? khuVucId,
          int gioiHan = 100,
          DateTime? tuNgay,
          DateTime? denNgay,
          String? nguon}) async =>
      _ds(await _get('/lan-do', {
        if (khuVucId != null) 'khu_vuc_id': '$khuVucId',
        'gioi_han': '$gioiHan',
        if (tuNgay != null) 'tu_ngay': ngayIso(tuNgay),
        if (denNgay != null) 'den_ngay': ngayIso(denNgay),
        if (nguon != null) 'nguon': nguon,
      })).map(LanDo.tuJson).toList();

  /// 2026-10-13
  static String ngayIso(DateTime t) =>
      '${t.year}-${_hai(t.month)}-${_hai(t.day)}';

  static Future<LanDo> layLanDo(int id) async =>
      LanDo.tuJson(Map<String, dynamic>.from(await _get('/lan-do/$id')));

  static Future<void> xoaLanDo(int id) => _delete('/lan-do/$id');

  /// Đổi khu vực và ghi chú vị trí đo (ví dụ "Luống 1 - giữa").
  static Future<LanDo> suaLanDo(int id,
          {required int? khuVucId, required String ghiChu}) async =>
      LanDo.tuJson(Map<String, dynamic>.from(await _put(
          '/lan-do/$id', {'khu_vuc_id': khuVucId, 'ghi_chu': ghiChu.trim()})));

  /// Lần đo nào app cũng chỉ thấy của chính mình nên đều xoá được.
  static bool duocXoa(LanDo l) => true;

  static Future<Map<String, dynamic>> layThongKe() async =>
      Map<String, dynamic>.from(await _get('/thong-ke'));

  // --- cảnh báo ---

  static Future<List<CanhBao>> layCanhBao({bool chiChuaXem = false}) async =>
      _ds(await _get('/canh-bao', {'chi_chua_xem': '$chiChuaXem'}))
          .map(CanhBao.tuJson)
          .toList();

  static Future<void> danhDauDaXem(int id) => _post('/canh-bao/$id/da-xem');

  static Future<void> danhDauHet() => _post('/canh-bao/da-xem-het');

  // --- báo cáo ---

  static Map<String, String> _thamSoBaoCao(int? khuVucId, DateTime? tuNgay,
          DateTime? denNgay, List<String> noiDung) =>
      {
        if (khuVucId != null) 'khu_vuc_id': '$khuVucId',
        if (tuNgay != null) 'tu_ngay': ngayIso(tuNgay),
        if (denNgay != null) 'den_ngay': ngayIso(denNgay),
        'noi_dung': noiDung.join(','),
      };

  /// Số liệu cho thẻ xem trước: số lần đo, mật độ trung bình, số trang...
  static Future<Map<String, dynamic>> xemTruocBaoCao(
          {int? khuVucId,
          DateTime? tuNgay,
          DateTime? denNgay,
          List<String> noiDung = const []}) async =>
      Map<String, dynamic>.from(await _get('/bao-cao/xem-truoc',
          _thamSoBaoCao(khuVucId, tuNgay, denNgay, noiDung)));

  /// Tải file báo cáo (pdf / csv / zip). Trả về nội dung và tên file.
  /// PDF có ảnh nên máy chủ cần vài chục giây, chờ tối đa 3 phút.
  static Future<(List<int>, String)> taiBaoCao(
      {required String dinhDang,
      int? khuVucId,
      DateTime? tuNgay,
      DateTime? denNgay,
      List<String> noiDung = const []}) async {
    final r = await http
        .get(
            _uri('/bao-cao/xuat', {
              'dinh_dang': dinhDang,
              ..._thamSoBaoCao(khuVucId, tuNgay, denNgay, noiDung),
            }),
            headers: {if (token != null) 'Authorization': 'Bearer $token'})
        .timeout(const Duration(minutes: 3));
    if (r.statusCode != 200) _xuLy(r); // ném ApiLoi kèm lời nhắn
    final cd = r.headers['content-disposition'] ?? '';
    final m = RegExp(r'filename="?([^";]+)"?').firstMatch(cd);
    final ten = m?.group(1) ?? 'bao_cao.$dinhDang';
    return (r.bodyBytes.toList(), ten);
  }

  static Future<String> layBaoCaoTomTat({int? khuVucId}) async {
    final j = await _get('/bao-cao-tom-tat',
        khuVucId == null ? null : {'khu_vuc_id': '$khuVucId'});
    return j['noi_dung'] ?? '';
  }

  /// Địa chỉ tải CSV. Trình duyệt không gắn được header nên mã đăng nhập
  /// đi kèm trong địa chỉ.
  static String diaChiBaoCaoCsv({int? khuVucId}) => _uri('/bao-cao', {
        if (khuVucId != null) 'khu_vuc_id': '$khuVucId',
        'token': token ?? '',
      }).toString();
}
