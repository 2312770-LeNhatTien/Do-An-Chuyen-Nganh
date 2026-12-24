import 'package:flutter/material.dart';

import '../api.dart';
import '../khung_chinh.dart';
import '../theme.dart';
import '../widgets/chung.dart';
import 'ket_qua.dart';

/// Danh sách cảnh báo mật độ.
///
/// Cảnh báo sinh tự động ở máy chủ mỗi khi một lần đo cho kết quả ngoài
/// khoảng hợp lý. Người dùng không phải tự nhớ khu vực nào có vấn đề.
class ManHinhThongBao extends StatefulWidget {
  const ManHinhThongBao({super.key});
  @override
  State<ManHinhThongBao> createState() => ManHinhThongBaoState();
}

class ManHinhThongBaoState extends State<ManHinhThongBao> {
  List<CanhBao> _ds = [];
  bool _dangTai = true;
  Object? _loi;

  @override
  void initState() {
    super.initState();
    taiLai();
  }

  Future<void> taiLai() async {
    try {
      final ds = await ApiService.layCanhBao();
      if (!mounted) return;
      setState(() {
        _ds = ds;
        _dangTai = false;
        _loi = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dangTai = false;
        _loi = e;
      });
    }
  }

  Future<void> _xemHet() async {
    try {
      await ApiService.danhDauHet();
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
    await taiLai();
    if (mounted) KhungChinh.cua(context)?.demCanhBao();
  }

  Future<void> _daXem(CanhBao c) async {
    try {
      await ApiService.danhDauDaXem(c.id);
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
    await taiLai();
    if (mounted) KhungChinh.cua(context)?.demCanhBao();
  }

  /// Chạm vào cảnh báo thì mở lại lần đo đó, đánh dấu luôn là đã xem.
  Future<void> _moLanDo(CanhBao c) async {
    try {
      final l = await ApiService.layLanDo(c.lanDoId);
      if (!c.daXem) await ApiService.danhDauDaXem(c.id);
      if (!mounted) return;
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => ManHinhKetQua(lanDo: l)));
    } catch (e) {
      if (mounted) baoLoi(context, e);
    }
    await taiLai();
    if (mounted) KhungChinh.cua(context)?.demCanhBao();
  }

  @override
  Widget build(BuildContext context) {
    final moi = _ds.where((c) => !c.daXem).toList();
    final cu = _ds.where((c) => c.daXem).toList();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 20,
        title: const Text('Cảnh báo'),
        actions: [
          if (moi.length > 1)
            TextButton(onPressed: _xemHet, child: const Text('Xem hết')),
          const SizedBox(width: 6),
        ],
      ),
      body: _dangTai
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: taiLai,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                children: [
                  if (_loi != null) _khongTaiDuoc(),
                  if (_ds.isEmpty && _loi == null)
                    const TrangTrong(
                        icon: Icons.notifications_none_rounded,
                        tieuDe: 'Chưa có cảnh báo',
                        moTa: 'Đo ra chỗ nào trồng quá dày hoặc quá thưa thì '
                            'app sẽ báo ở đây.'),
                  if (moi.isNotEmpty) ..._nhom('Chưa xem (${moi.length})', moi),
                  if (cu.isNotEmpty) ..._nhom('Đã xem', cu),
                ],
              ),
            ),
    );
  }

  Widget _khongTaiDuoc() => _ds.isEmpty
      ? TrangTrong(
          icon: Icons.cloud_off_rounded,
          tieuDe: 'Không tải được cảnh báo',
          moTa: 'Kiểm tra máy chủ đã bật và điện thoại cùng Wi-Fi.',
          nut: OutlinedButton(onPressed: taiLai, child: const Text('Thử lại')))
      : const Padding(
          padding: EdgeInsets.only(top: KC.s),
          child: Text('Chưa cập nhật được, đang hiện danh sách tải lần trước.',
              style: Chu.phu),
        );

  List<Widget> _nhom(String ten, List<CanhBao> ds) => [
        TieuDeMuc(ten),
        TheMem(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final (i, c) in ds.indexed) ...[
              if (i > 0) const Divider(height: 1),
              _dong(c),
            ],
          ]),
        ),
      ];

  /// Một cảnh báo: ở đâu, dày hay thưa bao nhiêu, nên làm gì.
  Widget _dong(CanhBao c) {
    final viec = c.noiDung.indexOf('Nên ');
    return InkWell(
      onTap: () => _moLanDo(c),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.viTri ?? 'Không thuộc khu vực',
                      style: Chu.nhan.copyWith(
                          fontSize: 16,
                          fontWeight:
                              c.daXem ? FontWeight.w500 : FontWeight.w700)),
                  const SizedBox(height: 6),
                  Row(children: [
                    NhanTrangThai(c.loai),
                    const SizedBox(width: KC.s),
                    Expanded(
                      child: Text(
                          [
                            if (c.matDo != null) '${soVN(c.matDo!)} cây/m²',
                            '${c.soCay} cây',
                          ].join(' · '),
                          style: Chu.nhan.copyWith(fontSize: 14)),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  // câu nhận xét dày / thưa đã có ở nhãn, chỉ giữ việc cần làm
                  Text(viec < 0 ? c.noiDung : c.noiDung.substring(viec),
                      style: Chu.than.copyWith(fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(
                      [
                        ngayGio(c.thoiDiem),
                        if (c.ghiChu.isNotEmpty) c.ghiChu,
                      ].join(' · '),
                      style: Chu.phu),
                ],
              ),
            ),
            c.daXem
                ? const SizedBox(width: KC.m)
                : IconButton(
                    tooltip: 'Đánh dấu đã xem',
                    onPressed: () => _daXem(c),
                    icon: const Icon(Icons.check_rounded, color: Mau.laGia),
                  ),
          ],
        ),
      ),
    );
  }
}
