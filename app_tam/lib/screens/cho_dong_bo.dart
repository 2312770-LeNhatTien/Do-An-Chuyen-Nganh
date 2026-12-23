import 'dart:io';

import 'package:flutter/material.dart';

import '../api.dart';
import '../dong_bo.dart';
import '../theme.dart';
import '../widgets/chung.dart';

/// Các lần đo làm lúc không có mạng, đang chờ gửi lên máy chủ.
class ManHinhChoDongBo extends StatefulWidget {
  const ManHinhChoDongBo({super.key});
  @override
  State<ManHinhChoDongBo> createState() => _ManHinhChoDongBoState();
}

class _ManHinhChoDongBoState extends State<ManHinhChoDongBo> {
  List<LanDoCho> _ds = [];
  bool _dangGui = false;

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    final ds = await DongBo.ds();
    if (mounted) setState(() => _ds = ds);
  }

  Future<void> _dongBo() async {
    setState(() => _dangGui = true);
    try {
      final n = await DongBo.guiHet();
      if (!mounted) return;
      await _tai();
      if (!mounted) return;
      baoXong(
          context,
          _ds.isEmpty
              ? 'Đã đồng bộ $n lần đo'
              : n == 0
                  ? 'Chưa kết nối được máy chủ, thử lại sau'
                  : 'Đã gửi $n lần đo, còn ${_ds.length} lần chưa gửi được');
    } catch (e) {
      if (mounted) baoLoi(context, e);
    } finally {
      if (mounted) setState(() => _dangGui = false);
    }
  }

  Future<void> _xoa(LanDoCho l) async {
    final ok = await xacNhan(context,
        tieuDe: 'Xoá lần đo này?',
        noiDung: 'Lần đo chưa gửi lên máy chủ, xoá rồi là mất luôn.',
        nutDongY: 'Xoá',
        nguyHiem: true);
    if (!ok) return;
    await DongBo.xoa(l);
    await _tai();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chờ đồng bộ')),
      body: _ds.isEmpty
          ? const TrangTrong(
              icon: Icons.cloud_done_rounded,
              tieuDe: 'Không có lần đo nào chờ',
              moTa: 'Mọi lần đo đã được gửi lên máy chủ.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
              children: [
                const Text(
                  'Có mạng (cùng Wi-Fi với máy chủ) thì app tự gửi khi mở Trang '
                  'chủ. Ảnh và video được máy chủ đếm lại bằng mô hình gốc.',
                  style: Chu.phu,
                ),
                const SizedBox(height: KC.l),
                ..._ds.map(_the),
              ],
            ),
      floatingActionButton: _ds.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _dangGui ? null : _dongBo,
              icon: const Icon(Icons.cloud_upload_rounded),
              label: Text(_dangGui ? 'Đang gửi...' : 'Đồng bộ ngay'),
            ),
    );
  }

  Widget _the(LanDoCho l) {
    final t = l.thoiDiem;
    final tenNguon = switch (l.nguon) {
      'video' => 'Video',
      'truc_tiep' => 'Quét trực tiếp',
      _ => 'Ảnh',
    };
    final soLieu = [
      if (l.soCay != null) '${l.soCay} cây',
      if (l.matDo != null) '${soVN(l.matDo!)} cây/m²',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: KC.m),
      child: TheMem(
        bo: Bo.vua,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            _anh(l),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${l.tenKhuVuc} · $tenNguon',
                      style: Chu.nhan, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (soLieu.isNotEmpty) Text(soLieu, style: Chu.than),
                  Text('${haiSo(t.day)}/${haiSo(t.month)} ${haiSo(t.hour)}:${haiSo(t.minute)}',
                      style: Chu.phu),
                  if (l.loi.isNotEmpty)
                    Text('Lỗi: ${l.loi}',
                        style: Chu.phu.copyWith(color: Mau.doTuoi)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Xoá',
              onPressed: () => _xoa(l),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _anh(LanDoCho l) {
    final icon = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
          color: Mau.laNhat, borderRadius: BorderRadius.circular(14)),
      child: Icon(
          l.nguon == 'anh' ? Icons.photo_rounded : Icons.videocam_rounded,
          color: Mau.laVua),
    );
    if (l.tepAnh.isEmpty || l.nguon == 'video') return icon;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.file(File(l.tepAnh),
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          cacheWidth: 168,
          errorBuilder: (_, __, ___) => icon),
    );
  }
}

/// Dòng nhắc trên Trang chủ: đang offline / còn lần đo chờ gửi.
class TheNgoaiTuyen extends StatelessWidget {
  final int soCho;
  final VoidCallback onTap;
  const TheNgoaiTuyen({super.key, required this.soCho, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final offline = ApiService.ngoaiTuyen;
    final chu = offline
        ? 'Không kết nối được máy chủ. Ảnh, video, quét trực tiếp sẽ đếm '
            'trên điện thoại${soCho > 0 ? ' · $soCho lần đo chờ đồng bộ' : ''}'
        : '$soCho lần đo làm lúc không có mạng đang chờ gửi lên máy chủ';
    return TheMem(
      onTap: onTap,
      mau: Mau.nenPhu,
      bo: Bo.vua,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(offline ? Icons.cloud_off_rounded : Icons.cloud_upload_rounded,
              color: Mau.chuNhat),
          const SizedBox(width: 12),
          Expanded(child: Text(chu, style: Chu.phu.copyWith(color: Mau.chu))),
          const Icon(Icons.chevron_right_rounded, color: Mau.chuNhat),
        ],
      ),
    );
  }
}
