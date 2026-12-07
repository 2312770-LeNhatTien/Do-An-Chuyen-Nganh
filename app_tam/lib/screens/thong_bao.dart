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
      });
    } catch (e) {
      if (mounted) setState(() => _dangTai = false);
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
    final chuaXem = _ds.where((c) => !c.daXem).length;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: const Text('Cảnh báo'),
        actions: [
          if (chuaXem > 0)
            TextButton(
              onPressed: _xemHet,
              child: const Text('Đánh dấu đã xem'),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: _dangTai
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: taiLai,
              child: _ds.isEmpty
                  ? _trong()
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
                      children: [
                        if (chuaXem > 0) ...[
                          _tomTat(chuaXem),
                          const SizedBox(height: 20),
                        ],
                        ..._ds.map(_the),
                      ],
                    ),
            ),
    );
  }

  Widget _trong() => ListView(
        children: [
          const SizedBox(height: 110),
          Center(
            child: Container(
              width: 104,
              height: 104,
              decoration: const BoxDecoration(
                  color: Mau.laNhat, shape: BoxShape.circle),
              child: const Icon(Icons.verified_rounded,
                  size: 52, color: Mau.laVua),
            ),
          ),
          const SizedBox(height: 18),
          const Text('Không có cảnh báo',
              style: Chu.tieuDeLon, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Các khu vực đã đo đều có mật độ trong khoảng hợp lý',
              style: Chu.phu,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );

  Widget _tomTat(int chuaXem) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Mau.terracottaNhat,
          borderRadius: BorderRadius.circular(Bo.vua),
          border: Border.all(color: Mau.datBazan.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                  color: Mau.datBazan,
                  borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.notifications_active_rounded,
                  color: Colors.white, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '$chuaXem cảnh báo chưa xem',
                style: const TextStyle(
                    fontFamily: Chu.font,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF8E4A31)),
              ),
            ),
          ],
        ),
      );

  Widget _the(CanhBao c) {
    final mau = Mau.theoTrangThai(c.loai);
    final t = c.thoiDiem;
    final khiNao = '${t.day}/${t.month} lúc '
        '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';

    return Opacity(
      opacity: c.daXem ? 0.55 : 1,
      child: Padding(
       padding: const EdgeInsets.only(bottom: KC.m),
       child: TheMem(
        onTap: () => _moLanDo(c),
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Mau.nenTrangThai(c.loai),
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(Bo.lon)),
              ),
              child: Row(
                children: [
                  Icon(Mau.iconTrangThai(c.loai), color: mau, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      Mau.nhanTrangThai(c.loai),
                      style: TextStyle(
                          fontFamily: Chu.font,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: Color.lerp(mau, Colors.black, 0.2)),
                    ),
                  ),
                  if (!c.daXem)
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                          color: mau, shape: BoxShape.circle),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.grass_rounded, size: 18, color: Mau.chuNhat),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          (c.tenKhuVuc == null || c.tenKhuVuc!.isEmpty)
                              ? 'Không thuộc khu vực'
                              : c.tenKhuVuc!,
                          style: Chu.nhan,
                        ),
                      ),
                      Text(khiNao, style: Chu.phu),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(c.noiDung, style: Chu.than),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _soLieu('${c.soCay}', 'cây'),
                      const SizedBox(width: 22),
                      if (c.matDo != null)
                        _soLieu(c.matDo!.toStringAsFixed(0), 'cây/m²'),
                      const Spacer(),
                      if (!c.daXem)
                        TextButton(
                          onPressed: () async {
                            try {
                              await ApiService.danhDauDaXem(c.id);
                            } catch (_) {}
                            await taiLai();
                            if (mounted) {
                              KhungChinh.cua(context)?.demCanhBao();
                            }
                          },
                          style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact),
                          child: const Text('Đã xem'),
                        ),
                    ],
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

  Widget _soLieu(String so, String nhan) => Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(so,
              style: const TextStyle(
                  fontFamily: Chu.font,
                  fontSize: 22,
                  fontWeight: FontWeight.w800)),
          const SizedBox(width: 4),
          Text(nhan, style: Chu.phu),
        ],
      );
}
