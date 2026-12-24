import 'package:flutter/material.dart';

import '../theme.dart';
import 'chung.dart';

/// Dải số liệu mỏng nằm sát mép trên màn quét trực tiếp, chừa chỗ cho
/// camera. Dùng chung cho quét qua máy chủ và quét trên điện thoại.
class DaiSoDem extends StatelessWidget {
  final bool dangDem;
  final int tong, trongKhung;
  final double? chePhu;
  final double fps;
  final String viTri, loaiCay;
  final String ghiChu; // chữ nhỏ bên phải dòng dưới, vd "đếm sau 5 khung"
  final VoidCallback onDong;

  const DaiSoDem({
    super.key,
    required this.dangDem,
    required this.tong,
    required this.trongKhung,
    required this.chePhu,
    required this.fps,
    required this.viTri,
    required this.loaiCay,
    required this.onDong,
    this.ghiChu = '',
  });

  static const _vang = Color(0xFFFFD166);
  static const _phu = TextStyle(
      fontFamily: Chu.font, fontSize: 12.5, height: 1.3, color: Colors.white70);

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.black.withValues(alpha: 0.6),
        padding: EdgeInsets.fromLTRB(dangDem ? 16 : 4,
            MediaQuery.of(context).padding.top + 2, 16, dangDem ? 8 : 2),
        child: dangDem ? _soLieu() : _tieuDe(),
      );

  Widget _tieuDe() => Row(
        children: [
          IconButton(
            tooltip: 'Đóng',
            onPressed: onDong,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
          Expanded(
            child: Text(viTri,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Chu.nhan.copyWith(fontSize: 16, color: Colors.white)),
          ),
          const SizedBox(width: KC.s),
          Text(loaiCay, style: _phu.copyWith(fontSize: 14)),
        ],
      );

  Widget _soLieu() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text('$tong',
                  style: Chu.conSo.copyWith(
                      fontSize: 28, color: const Color(0xFF9BE870))),
              const SizedBox(width: 5),
              Text('cây', style: Chu.nhan.copyWith(color: Colors.white)),
              const SizedBox(width: KC.m),
              // cỡ chữ hệ thống lớn thì thu nhỏ lại chứ không tràn ra ngoài
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(children: [
                    _o('Khung', '$trongKhung'),
                    if (chePhu != null) _o('Phủ', '${chePhu!.round()}%'),
                    _o('FPS', soVN(fps),
                        mau: fps > 0 && fps < 2 ? _vang : Colors.white),
                  ]),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text('$viTri · $loaiCay',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: _phu),
              ),
              if (ghiChu.isNotEmpty) Text(ghiChu, style: _phu),
            ],
          ),
        ],
      );

  Widget _o(String nhan, String gt, {Color mau = Colors.white}) => Padding(
        padding: const EdgeInsets.only(left: 14),
        child: Text.rich(TextSpan(
          text: '$nhan ',
          style: _phu,
          children: [
            TextSpan(
                text: gt, style: Chu.nhan.copyWith(fontSize: 14.5, color: mau)),
          ],
        )),
      );
}

enum BuocDem { dangMo, sanSang, dangKetNoi, dangDem, dangLuu }

/// Phần dưới màn quét trực tiếp: báo lỗi (nếu có), một câu nhắc và nút
/// bắt đầu / dừng.
class ThanhDuoiDem extends StatelessWidget {
  final BuocDem buoc;
  final String? loi;
  final String nhac;
  final bool nhacGap; // nhắc quan trọng thì đổi sang chữ vàng đậm
  final VoidCallback onBatDau, onDung;

  const ThanhDuoiDem({
    super.key,
    required this.buoc,
    required this.onBatDau,
    required this.onDung,
    this.loi,
    this.nhac = '',
    this.nhacGap = false,
  });

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.black.withValues(alpha: 0.6),
        padding: EdgeInsets.fromLTRB(
            16, 10, 16, MediaQuery.of(context).padding.bottom + 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (loi != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Mau.the, borderRadius: BorderRadius.circular(Bo.nho)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        color: Mau.datDam, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(loi!,
                            style: Chu.phu.copyWith(color: Mau.chu))),
                  ],
                ),
              ),
            if (nhac.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(nhac,
                    textAlign: TextAlign.center,
                    style: Chu.phu.copyWith(
                        fontSize: 14,
                        fontWeight: nhacGap ? FontWeight.w700 : FontWeight.w500,
                        color: nhacGap ? DaiSoDem._vang : Colors.white)),
              ),
            _nut(),
          ],
        ),
      );

  Widget _nut() {
    final (String chu, IconData? icon, VoidCallback? bam) = switch (buoc) {
      BuocDem.dangMo => ('Đang mở camera...', null, null),
      BuocDem.dangKetNoi => ('Đang kết nối máy chủ...', null, null),
      BuocDem.dangLuu => ('Đang lưu kết quả...', null, null),
      BuocDem.sanSang => ('Bắt đầu đếm', Icons.play_arrow_rounded, onBatDau),
      BuocDem.dangDem => ('Dừng và lưu', Icons.stop_rounded, onDung),
    };
    return FilledButton.icon(
      onPressed: bam,
      style: FilledButton.styleFrom(
        backgroundColor:
            buoc == BuocDem.dangDem ? const Color(0xFFC62828) : Mau.laVua,
        disabledBackgroundColor: Colors.white24,
        disabledForegroundColor: Colors.white,
      ),
      icon: icon != null
          ? Icon(icon, size: 28)
          : const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                  strokeWidth: 2.5, color: Colors.white)),
      label: Text(chu),
    );
  }
}
