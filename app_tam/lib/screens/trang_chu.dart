import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../dem_offline.dart';
import '../dong_bo.dart';
import '../khung_chinh.dart';
import '../theme.dart';
import '../widgets/chon_khu_vuc.dart';
import '../widgets/chung.dart';
import '../widgets/dong_lan_do.dart';
import 'cai_dat.dart';
import 'cho_dong_bo.dart';
import 'dem_truc_tiep.dart';
import 'dem_truc_tiep_offline.dart';
import 'huong_dan.dart';
import 'ket_qua.dart';
import 'ket_qua_loat.dart';
import 'ket_qua_offline.dart';
import 'sua_khu_vuc.dart';

/// Trang chủ "Đếm cây": chọn khu vực rồi chọn cách đếm — quét trực
/// tiếp, chọn/chụp ảnh, hoặc chọn video có sẵn.
///
/// Khu vực chọn từ danh sách chứ không gõ tên như trước — gõ sai một chữ
/// là thành khu vực mới, số liệu bị tách làm hai.
class TrangChu extends StatefulWidget {
  const TrangChu({super.key});
  @override
  State<TrangChu> createState() => TrangChuState();
}

class TrangChuState extends State<TrangChu> {
  final _picker = ImagePicker();

  bool _dangXuLy = false;
  bool _laVideo = false;

  /// Đang xử lý tệp thứ mấy / tổng số tệp khi chọn nhiều tệp một lúc.
  int _thu = 0, _tong = 0;

  /// Đếm video trên điện thoại: đã xong bao nhiêu khung / tổng số khung.
  String _tienDo = '';

  List<KhuVuc> _dsKhuVuc = [];
  KhuVuc? _khuVuc;
  bool _khongChonKhuVuc = false;
  List<LanDo> _ganDay = [];
  CaiDat? _caiDat;
  bool _daTai = false;

  @override
  void initState() {
    super.initState();
    taiLai();
  }

  Future<void> taiLai() async {
    final cd = await CaiDat.doc();
    await DongBo.capNhatSo();
    try {
      final ds = await ApiService.layKhuVuc();
      ApiService.ngoaiTuyen = false;
      await ApiService.layLoaiRau(); // lưu sẵn ngưỡng để đếm offline
      final ganDay = await ApiService.layLichSu(gioiHan: 5);
      if (!mounted) return;
      setState(() {
        _caiDat = cd;
        _ganDay = ganDay;
      });
      await _datDsKhuVuc(ds);
      _guiLanDoCho();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _caiDat = cd;
        _daTai = true;
      });
      if (ApiService.laLoiMang(e)) {
        // không tới được máy chủ: dùng danh sách khu vực đã lưu, đếm offline
        setState(() => ApiService.ngoaiTuyen = true);
        await _datDsKhuVuc(await ApiService.khuVucDaLuu());
      } else {
        baoLoi(context, e);
      }
    }
  }

  Future<void> _datDsKhuVuc(List<KhuVuc> ds) async {
    final idTruoc = _khuVuc?.id ?? await CaiDat.khuVucLanTruoc();
    if (!mounted) return;
    setState(() {
      _dsKhuVuc = ds;
      _khuVuc = ds.where((k) => k.id == idTruoc).firstOrNull;
      if (_khuVuc == null && !_khongChonKhuVuc && ds.length == 1) {
        _khuVuc = ds.first;
      }
      _daTai = true;
    });
  }

  /// Có mạng lại thì gửi các lần đo làm lúc offline lên máy chủ.
  Future<void> _guiLanDoCho() async {
    if (DongBo.soCho.value == 0) return;
    try {
      final n = await DongBo.guiHet();
      if (n > 0 && mounted) {
        baoXong(context, 'Đã đồng bộ $n lần đo làm lúc không có mạng');
        final ganDay = await ApiService.layLichSu(gioiHan: 5);
        if (mounted) setState(() => _ganDay = ganDay);
        if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
      }
    } catch (_) {}
  }

  /// Hỏi nhanh máy chủ (4 giây) trước khi gửi tệp, khỏi chờ lâu khi mất mạng.
  Future<bool> _coMayChu() async {
    if (ApiService.ngoaiTuyen) {
      // thử lại, biết đâu đã có mạng
      if (!await ApiService.kiemTraKetNoi()) return false;
      ApiService.ngoaiTuyen = false;
      return true;
    }
    final co = await ApiService.kiemTraKetNoi();
    if (!co) ApiService.ngoaiTuyen = true;
    return co;
  }

  /// Gọi từ trang chi tiết khu vực ("Đo khu vực này").
  Future<void> chonKhuVucTheoId(int id) async {
    final kv = _dsKhuVuc.where((k) => k.id == id).firstOrNull;
    if (kv != null) {
      _chon(kv);
    } else {
      await CaiDat.nhoKhuVuc(id);
      await taiLai();
    }
  }

  void _chon(KhuVuc? kv) {
    setState(() {
      _khuVuc = kv;
      _khongChonKhuVuc = kv == null;
    });
    CaiDat.nhoKhuVuc(kv?.id);
  }

  // -------------------------------------------------------------------
  // ĐO
  // -------------------------------------------------------------------

  /// Chưa chọn khu vực thì hỏi trước, tránh đo xong mới biết lưu nhầm.
  Future<bool> _sanSangDo() async {
    if (_khuVuc != null || _khongChonKhuVuc) return true;
    await _moChonKhuVuc();
    return _khuVuc != null || _khongChonKhuVuc;
  }

  static const _duoiVideo = ['mp4', 'mov', '3gp', 'mkv', 'webm', 'avi', 'm4v'];

  static bool _laTepVideo(XFile f) =>
      _duoiVideo.contains(f.path.split('.').last.toLowerCase());

  /// Chụp một ảnh bằng camera.
  Future<void> _chupAnh() async {
    if (!await _sanSangDo()) return;
    // máy chủ chỉ cần cạnh dài 2048, thu nhỏ trước cho gửi lên nhanh hơn
    final f = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 90,
        maxWidth: 2048,
        maxHeight: 2048);
    if (f != null) await _xuLyLoat([f]);
  }

  /// Chọn một hoặc nhiều ảnh trong thư viện.
  Future<void> _chonNhieuAnh() async {
    if (!await _sanSangDo()) return;
    final ds = await _picker.pickMultiImage(
        imageQuality: 90, maxWidth: 2048, maxHeight: 2048);
    if (ds.isNotEmpty) await _xuLyLoat(ds);
  }

  /// Chọn một hoặc nhiều video (lỡ chọn kèm ảnh thì vẫn đếm ảnh).
  Future<void> _chonNhieuVideo() async {
    if (!await _sanSangDo()) return;
    final ds = await _picker.pickMultipleMedia();
    if (ds.isNotEmpty) await _xuLyLoat(ds);
  }

  /// Gửi lần lượt từng tệp lên máy chủ. Một tệp thì mở thẳng kết quả,
  /// nhiều tệp thì mở danh sách kết quả. Tệp lỗi không làm dừng cả loạt.
  /// Không tới được máy chủ thì đếm trên điện thoại và lưu chờ đồng bộ.
  Future<void> _xuLyLoat(List<XFile> ds) async {
    final cd = await CaiDat.doc();
    final kq = <LanDo>[];
    final kqOffline = <KetQuaOffline>[];
    final loi = <String>[];
    setState(() {
      _dangXuLy = true;
      _tong = ds.length;
    });
    final online = await _coMayChu();
    if (!online) {
      await _xuLyOffline(ds, cd, kqOffline, loi);
      return;
    }
    for (var i = 0; i < ds.length; i++) {
      final f = ds[i];
      final video = _laTepVideo(f);
      if (!mounted) return;
      setState(() {
        _thu = i + 1;
        _laVideo = video;
      });
      try {
        final ham = video ? ApiService.demVideo : ApiService.demAnh;
        kq.add(await ham(
          File(f.path),
          khuVucId: _khuVuc?.id,
          cheDoDienTich: cd.cheDoDienTich,
          chieuCaoNguoi: cd.chieuCao,
          dienTich: cd.dienTich,
          tinCay: cd.tinCay,
        ));
      } catch (e) {
        if (ApiService.laLoiMang(e)) {
          // mất mạng giữa chừng: các tệp còn lại đếm trên điện thoại
          ApiService.ngoaiTuyen = true;
          await _xuLyOffline(ds.sublist(i), cd, kqOffline, loi,
              daXong: i);
          return;
        }
        if (ds.length == 1) {
          _baoLoiDo(e);
        } else {
          loi.add('${f.name}: $e');
        }
      }
    }
    if (!mounted) return;
    setState(() => _dangXuLy = false);
    if (ds.length == 1) {
      if (kq.isNotEmpty) await _moKetQua(kq.first);
      return;
    }
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ManHinhKetQuaLoat(ketQua: kq, loi: loi)));
    if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
  }

  /// Đếm trên điện thoại từng tệp, lưu vào hàng chờ đồng bộ. [daXong] là
  /// số tệp đã gửi được lên máy chủ trước khi mất mạng.
  Future<void> _xuLyOffline(List<XFile> ds, CaiDat cd,
      List<KetQuaOffline> kq, List<String> loi,
      {int daXong = 0}) async {
    for (var i = 0; i < ds.length; i++) {
      final f = ds[i];
      final video = _laTepVideo(f);
      if (!mounted) return;
      setState(() {
        _thu = daXong + i + 1;
        _laVideo = video;
        _tienDo = '';
      });
      try {
        final tep = File(f.path);
        final r = video
            ? await DemOffline.demVideo(tep, _khuVuc, cd,
                tienDo: (xong, tong) {
                if (mounted) setState(() => _tienDo = 'Khung $xong / $tong');
              })
            : await DemOffline.dem(tep, _khuVuc, cd);
        await DongBo.them(r, _khuVuc, cd,
            tep: tep, nguon: video ? 'video' : 'anh');
        kq.add(r);
      } catch (e) {
        if (ds.length == 1 && daXong == 0) {
          _baoLoiDo(e);
        } else {
          loi.add('${f.name}: $e');
        }
      }
    }
    if (!mounted) return;
    setState(() => _dangXuLy = false);
    if (kq.length == 1 && daXong == 0 && loi.isEmpty) {
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ManHinhKetQuaOffline(
                  kq: kq.first,
                  tenKhuVuc: _khuVuc?.tenDayDu ?? 'Không chọn khu vực')));
    } else if (kq.isNotEmpty || loi.isNotEmpty) {
      if (loi.isNotEmpty) baoLoi(context, loi.join('\n'));
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => const ManHinhChoDongBo()));
    }
    if (mounted) setState(() {});
  }

  /// Màn hình camera tự chuyển sang màn hình kết quả khi bấm Dừng,
  /// nên quay về đây là đã xong. Không có mạng thì quét bằng mô hình trên máy.
  Future<void> _demTrucTiep() async {
    if (!await _sanSangDo()) return;
    final online = await _coMayChu();
    if (!mounted) return;
    if (!online) {
      final cd = await CaiDat.doc();
      if (!mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  ManHinhDemTrucTiepOffline(khuVuc: _khuVuc, caiDat: cd)));
      if (mounted) setState(() {});
      return;
    }
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ManHinhDemTrucTiep(khuVuc: _khuVuc)));
    if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
  }

  Future<void> _moKetQua(LanDo kq) async {
    if (!mounted) return;
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => ManHinhKetQua(lanDo: kq)));
    if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
  }

  /// Hiện cả lời khuyên lẫn lỗi thật — lỗi máy chủ và lỗi mạng cần xử lý
  /// khác nhau.
  void _baoLoiDo(Object loi) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Không xử lý được'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loi is! ApiLoi)
                const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: Text(
                    'Kiểm tra máy chủ đã bật chưa, và điện thoại có cùng mạng '
                    'Wi-Fi với máy tính không.',
                    style: Chu.than,
                  ),
                ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Mau.nenPhu,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text('$loi',
                    style: const TextStyle(
                        fontSize: 13.5, color: Mau.chuNhat, height: 1.4)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Đóng')),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------
  // CHỌN KHU VỰC
  // -------------------------------------------------------------------

  Future<void> _moChonKhuVuc() async {
    final chon = await chonKhuVuc(
      context,
      ds: _dsKhuVuc,
      dangChon: _khuVuc?.id,
      tieuDe: 'Chọn khu vực đo',
      nhanKhong: 'Không chọn khu vực',
      phuKhong: 'Đo thử, không gắn vào khu vực nào',
      iconKhong: Icons.science_rounded,
      dangChonKhong: _khongChonKhuVuc,
      choThem: true,
    );
    if (chon == null || !mounted) return;

    if (chon.themMoi) {
      final moi = await Navigator.push<KhuVuc>(context,
          MaterialPageRoute(builder: (_) => const ManHinhSuaKhuVuc()));
      if (moi == null || !mounted) return;
      await CaiDat.nhoKhuVuc(moi.id);
      _khongChonKhuVuc = false;
      _khuVuc = moi;
      await taiLai();
      if (mounted) KhungChinh.cua(context)?.duLieuDaDoi();
      return;
    }
    _chon(chon.khuVuc);
  }

  // -------------------------------------------------------------------
  // GIAO DIỆN
  // -------------------------------------------------------------------

  /// "Chọn/chụp ảnh": hỏi chụp mới hay lấy ảnh có sẵn.
  Future<void> _chonHoacChupAnh() async {
    final nguon = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _TayCam(),
              const SizedBox(height: 14),
              const Text('Chọn/chụp ảnh', style: Chu.tieuDe),
              const SizedBox(height: 4),
              const Text('Chụp thẳng từ trên xuống để đếm chính xác nhất',
                  style: Chu.phu),
              const SizedBox(height: 16),
              _LuaChonNguon(
                icon: Icons.photo_camera_rounded,
                nhan: 'Chụp ảnh',
                phu: 'Mở camera, chụp ảnh mới',
                onTap: () => Navigator.pop(c, ImageSource.camera),
              ),
              const SizedBox(height: 10),
              _LuaChonNguon(
                icon: Icons.photo_library_rounded,
                nhan: 'Ảnh có sẵn',
                phu: 'Chọn một hoặc nhiều ảnh, máy đếm lần lượt',
                onTap: () => Navigator.pop(c, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (nguon == ImageSource.camera) await _chupAnh();
    if (nguon == ImageSource.gallery) await _chonNhieuAnh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: const Text('Đếm cây'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline_rounded, size: 26),
            tooltip: 'Hướng dẫn',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ManHinhHuongDan())),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _dangXuLy
          ? _dangCho()
          : RefreshIndicator(onRefresh: taiLai, child: _noiDung()),
    );
  }

  Widget _dangCho() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 104,
                height: 104,
                padding: const EdgeInsets.all(22),
                decoration: const BoxDecoration(
                    color: Mau.laNhat, shape: BoxShape.circle),
                child: const CircularProgressIndicator(
                    strokeWidth: 5, color: Mau.laGia),
              ),
              const SizedBox(height: 30),
              Text(_laVideo ? 'Đang xử lý video' : 'Đang đếm cây',
                  style: Chu.tieuDeLon),
              if (ApiService.ngoaiTuyen) ...[
                const SizedBox(height: 8),
                Text('Đếm trên điện thoại (không có mạng)',
                    style: Chu.nhan.copyWith(color: Mau.chuNhat)),
              ],
              if (_tienDo.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_tienDo, style: Chu.nhan.copyWith(color: Mau.laGia)),
              ],
              if (_tong > 1) ...[
                const SizedBox(height: 8),
                Text('Tệp $_thu / $_tong',
                    style: Chu.nhan.copyWith(color: Mau.laGia)),
              ],
              const SizedBox(height: 10),
              Text(
                _laVideo
                    ? 'Video phải quét qua từng khung hình\nnên mất khoảng 20 giây'
                    : 'Khoảng năm giây',
                textAlign: TextAlign.center,
                style: Chu.phu,
              ),
            ],
          ),
        ),
      );

  Widget _noiDung() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 28),
      children: [
        ValueListenableBuilder<int>(
          valueListenable: DongBo.soCho,
          builder: (_, soCho, __) => !ApiService.ngoaiTuyen && soCho == 0
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: KC.m),
                  child: TheNgoaiTuyen(
                    soCho: soCho,
                    onTap: () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ManHinhChoDongBo()));
                      await taiLai();
                    },
                  ),
                ),
        ),
        _theKhuVuc(),
        const SizedBox(height: KC.l),
        _NutChinh(
          icon: Icons.center_focus_strong_rounded,
          nhan: 'Quét trực tiếp',
          phu: 'Lia camera, thấy số ngay',
          onTap: _demTrucTiep,
        ),
        const SizedBox(height: KC.m),
        Row(
          children: [
            Expanded(
              child: _NutPhu(
                mau: Mau.laVua,
                icon: Icons.add_a_photo_rounded,
                nhan: 'Chọn/chụp ảnh',
                phu: 'Đếm cây, mật độ và bản đồ mật độ',
                onTap: _chonHoacChupAnh,
              ),
            ),
            const SizedBox(width: KC.m),
            Expanded(
              child: _NutPhu(
                mau: Mau.datBazan,
                icon: Icons.video_library_rounded,
                nhan: 'Chọn video',
                phu: 'Đếm cả khu vực, chọn được nhiều video',
                onTap: _chonNhieuVideo,
              ),
            ),
          ],
        ),
        const SizedBox(height: KC.s),
        _dongCaiDat(),
        if (_ganDay.isNotEmpty) ...[
          TieuDeMuc(
            'Lần đo gần đây',
            benPhai: TextButton(
              onPressed: () => KhungChinh.cua(context)
                  ?.chuyenTab(KhungChinhState.tabLichSu),
              child: const Text('Xem tất cả'),
            ),
          ),
          ..._ganDay.map((l) => DongLanDo(
                l: l,
                onTap: () => _moKetQua(l),
              )),
        ] else if (_daTai)
          _goiYBatDau(),
      ],
    );
  }

  /// Thẻ khu vực đang chọn, có ảnh thu nhỏ lần đo gần nhất. Chạm để đổi.
  Widget _theKhuVuc() {
    final kv = _khuVuc;
    final chuaCo = _daTai && _dsKhuVuc.isEmpty;

    final String tieuDe;
    final String phu;
    if (kv != null) {
      tieuDe = kv.ten;
      phu = '${kv.tenVuon.isEmpty ? '' : '${kv.tenVuon} · '}${kv.tenLoaiRau} · '
          'vừa ${soGon(kv.matDoMin)}–${soGon(kv.matDoMax)} cây/m²';
    } else if (_khongChonKhuVuc) {
      tieuDe = 'Không chọn khu vực';
      phu = 'Đo thử, lần đo không gắn với khu vực nào';
    } else if (chuaCo) {
      tieuDe = 'Chưa có khu vực nào';
      phu = 'Chạm để tạo khu vực đầu tiên, hoặc đo thử';
    } else {
      tieuDe = 'Chọn khu vực';
      phu = 'Chạm để chọn khu vực sắp đo';
    }

    return TheMem(
      onTap: _moChonKhuVuc,
      bo: Bo.lon,
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      child: Row(
        children: [
          AnhThuNho(kv?.anhDaiDien,
              coi: 62,
              bo: 16,
              iconThay: kv == null ? Icons.grass_rounded : Icons.eco_rounded),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Text('Khu vực đo', style: Chu.phu),
                  if (kv?.trangThaiGanNhat != null) ...[
                    const SizedBox(width: 8),
                    NhanTrangThai(kv!.trangThaiGanNhat!),
                  ],
                ]),
                const SizedBox(height: 2),
                Text(tieuDe,
                    style: Chu.tieuDe.copyWith(fontSize: 20),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(phu, style: Chu.phu, maxLines: 2),
              ],
            ),
          ),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
                color: Mau.nenPhu, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.unfold_more_rounded,
                color: Mau.laGia, size: 22),
          ),
        ],
      ),
    );
  }

  /// Nhắc cách tính diện tích đang dùng, chạm để đổi.
  Widget _dongCaiDat() {
    final cd = _caiDat;
    if (cd == null) return const SizedBox.shrink();
    return InkWell(
      onTap: () async {
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ManHinhCaiDatDo()));
        final moi = await CaiDat.doc();
        if (mounted) setState(() => _caiDat = moi);
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            const Icon(Icons.straighten_rounded, size: 19, color: Mau.chuNhat),
            const SizedBox(width: 8),
            Expanded(
                child: Text('Diện tích: ${cd.moTa}', style: Chu.phu)),
            const Text('Đổi',
                style: TextStyle(
                    fontFamily: Chu.font,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Mau.laGia)),
          ],
        ),
      ),
    );
  }

  /// Khi chưa có dữ liệu, chỉ đường thay vì để màn hình trống.
  Widget _goiYBatDau() => Padding(
        padding: const EdgeInsets.only(top: 20),
        child: TheMem(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.tips_and_updates_rounded, color: Mau.datKho),
                SizedBox(width: 8),
                Text('Lần đầu dùng?', style: Chu.tieuDe),
              ]),
              const SizedBox(height: 8),
              const Text(
                'Chọn khu vực rồi chụp thẳng từ trên xuống. Xem hướng dẫn để '
                'biết cách chụp cho kết quả chính xác.',
                style: Chu.than,
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ManHinhHuongDan())),
                icon: const Icon(Icons.menu_book_rounded, size: 20),
                label: const Text('Xem hướng dẫn'),
              ),
            ],
          ),
        ),
      );
}

/// Thanh nhỏ ở đầu bảng trượt lên.
class _TayCam extends StatelessWidget {
  const _TayCam();
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 44,
          height: 5,
          decoration: BoxDecoration(
            color: Mau.nenSau,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
}

class _LuaChonNguon extends StatelessWidget {
  final IconData icon;
  final String nhan, phu;
  final VoidCallback onTap;
  const _LuaChonNguon(
      {required this.icon,
      required this.nhan,
      required this.phu,
      required this.onTap});

  @override
  Widget build(BuildContext context) => TheMem(
        onTap: onTap,
        bo: Bo.vua,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                  color: Mau.laNhat, borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: Mau.laGia),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nhan, style: Chu.nhan.copyWith(fontSize: 16)),
                  Text(phu, style: Chu.phu),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Mau.chuNhat),
          ],
        ),
      );
}

/// Nút hành động lớn — mục tiêu chạm rộng cho người đeo găng hoặc tay bẩn.
/// Nền chuyển màu xanh rêu, hoạ tiết vòng tròn mờ, bóng nổi.
class _NutChinh extends StatelessWidget {
  final IconData icon;
  final String nhan, phu;
  final VoidCallback onTap;

  const _NutChinh({
    required this.icon,
    required this.nhan,
    required this.phu,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(Bo.lon);
    return Container(
      height: 156,
      decoration: BoxDecoration(
        gradient: Mau.gradientLa,
        borderRadius: r,
        boxShadow: Bong.noi,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              // hoạ tiết trang trí
              Positioned(
                right: -30,
                top: -40,
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
              ),
              Positioned(
                right: 40,
                bottom: -60,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Mau.laNon.withValues(alpha: 0.18),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.fiber_manual_record_rounded,
                                    size: 10, color: Color(0xFFB8E07F)),
                                SizedBox(width: 5),
                                Text('Realtime',
                                    style: TextStyle(
                                        fontFamily: Chu.font,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(nhan,
                              style: const TextStyle(
                                  fontFamily: Chu.font,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                  color: Colors.white)),
                          const SizedBox(height: 2),
                          Text(phu,
                              style: const TextStyle(
                                  fontFamily: Chu.font,
                                  fontSize: 14,
                                  color: Colors.white70)),
                        ],
                      ),
                    ),
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                            width: 1.5),
                      ),
                      child: Icon(icon, size: 40, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút phụ: thẻ sáng, biểu tượng trong ô màu.
class _NutPhu extends StatelessWidget {
  final Color mau;
  final IconData icon;
  final String nhan, phu;
  final VoidCallback onTap;

  const _NutPhu({
    required this.mau,
    required this.icon,
    required this.nhan,
    required this.phu,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TheMem(
      onTap: onTap,
      bo: Bo.lon,
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        height: 112,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: mau.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: mau, size: 25),
            ),
            const Spacer(),
            Text(nhan,
                style: Chu.nhan.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(phu,
                style: Chu.phu.copyWith(fontSize: 12.5, height: 1.3),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
