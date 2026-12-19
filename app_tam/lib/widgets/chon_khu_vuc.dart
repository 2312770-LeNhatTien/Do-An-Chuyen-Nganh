import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import 'chung.dart';

/// Kết quả của bảng chọn khu vực.
class LuaChonKhuVuc {
  final KhuVuc? khuVuc;

  /// Chọn dòng đặc biệt ở đầu: "Không chọn khu vực" hoặc "Toàn bộ khu vực".
  final bool khong;
  final bool themMoi;
  const LuaChonKhuVuc(this.khuVuc, {this.khong = false, this.themMoi = false});
}

/// Bảng chọn khu vực dùng chung cho Trang chủ, Dashboard, Xuất báo cáo và
/// sửa lần đo. Có ô tìm theo tên khu vực / vườn, khu vực gom theo vườn.
Future<LuaChonKhuVuc?> chonKhuVuc(
  BuildContext context, {
  required List<KhuVuc> ds,
  int? dangChon,
  String tieuDe = 'Chọn khu vực',
  String? nhanKhong,
  String phuKhong = '',
  IconData iconKhong = Icons.dashboard_rounded,
  bool dangChonKhong = false,
  bool choThem = false,
}) =>
    showModalBottomSheet<LuaChonKhuVuc>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Mau.nen,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _BangChon(
        ds: ds,
        dangChon: dangChon,
        tieuDe: tieuDe,
        nhanKhong: nhanKhong,
        phuKhong: phuKhong,
        iconKhong: iconKhong,
        dangChonKhong: dangChonKhong,
        choThem: choThem,
      ),
    );

class _BangChon extends StatefulWidget {
  final List<KhuVuc> ds;
  final int? dangChon;
  final String tieuDe, phuKhong;
  final String? nhanKhong;
  final IconData iconKhong;
  final bool dangChonKhong, choThem;

  const _BangChon({
    required this.ds,
    required this.dangChon,
    required this.tieuDe,
    required this.nhanKhong,
    required this.phuKhong,
    required this.iconKhong,
    required this.dangChonKhong,
    required this.choThem,
  });

  @override
  State<_BangChon> createState() => _BangChonState();
}

class _BangChonState extends State<_BangChon> {
  String _tim = '';

  @override
  Widget build(BuildContext context) {
    final loc = widget.ds.where((k) => k.khop(_tim)).toList();
    // gom theo vườn, giữ thứ tự máy chủ trả về (đã xếp theo tên vườn)
    final nhom = <String, List<KhuVuc>>{};
    for (final k in loc) {
      nhom.putIfAbsent(k.tenVuon.isEmpty ? 'Khác' : k.tenVuon, () => []).add(k);
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.94,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: EdgeInsets.fromLTRB(
            20, 12, 20, 24 + MediaQuery.of(context).viewInsets.bottom),
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                  color: Mau.nenSau, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 14),
          Text(widget.tieuDe, style: Chu.tieuDeLon),
          const SizedBox(height: 12),
          if (widget.ds.length > 3)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OTimKiem(
                  goiY: 'Tìm khu vực hoặc vườn',
                  onDoi: (v) => setState(() => _tim = v)),
            ),
          if (widget.nhanKhong != null && _tim.isEmpty)
            _dong(
              dau: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                    gradient: Mau.gradientLa,
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(widget.iconKhong, color: Colors.white),
              ),
              ten: widget.nhanKhong!,
              phu: widget.phuKhong,
              chon: widget.dangChonKhong,
              kq: const LuaChonKhuVuc(null, khong: true),
            ),
          for (final e in nhom.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
              child: Row(children: [
                const Icon(Icons.yard_rounded, size: 18, color: Mau.laVua),
                const SizedBox(width: 6),
                Text(e.key, style: Chu.nhan.copyWith(color: Mau.laGia)),
              ]),
            ),
            ...e.value.map((kv) => _dong(
                  dau: AnhThuNho(kv.anhDaiDien, coi: 46, bo: 12),
                  ten: kv.ten,
                  phu: '${kv.tenLoaiRau}'
                      '${kv.lanDoCuoi != null ? ' · đo ${baoLau(kv.lanDoCuoi!)}' : ' · chưa đo'}',
                  chon: kv.id == widget.dangChon,
                  kq: LuaChonKhuVuc(kv),
                )),
          ],
          if (loc.isEmpty && _tim.isNotEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('Không tìm thấy khu vực nào', style: Chu.phu),
            ),
          if (widget.choThem)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading:
                  const Icon(Icons.add_circle_outline_rounded, color: Mau.laGia),
              title: const Text('Thêm khu vực mới',
                  style: TextStyle(
                      fontFamily: Chu.font,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Mau.laGia)),
              onTap: () => Navigator.pop(
                  context, const LuaChonKhuVuc(null, themMoi: true)),
            ),
        ],
      ),
    );
  }

  Widget _dong({
    required Widget dau,
    required String ten,
    required String phu,
    required bool chon,
    required LuaChonKhuVuc kq,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TheMem(
          bo: Bo.vua,
          padding: const EdgeInsets.all(10),
          mau: chon ? Mau.laNhat : Mau.the,
          onTap: () => Navigator.pop(context, kq),
          child: Row(
            children: [
              dau,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ten, style: Chu.nhan),
                    if (phu.isNotEmpty) Text(phu, style: Chu.phu),
                  ],
                ),
              ),
              if (chon) const Icon(Icons.check_circle_rounded, color: Mau.laGia),
            ],
          ),
        ),
      );
}

/// Ô tìm kiếm có biểu tượng kính lúp và nút xoá chữ.
class OTimKiem extends StatefulWidget {
  final String goiY;
  final ValueChanged<String> onDoi;
  const OTimKiem({super.key, required this.goiY, required this.onDoi});

  @override
  State<OTimKiem> createState() => _OTimKiemState();
}

class _OTimKiemState extends State<OTimKiem> {
  final _o = TextEditingController();

  @override
  void dispose() {
    _o.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _o,
        style: Chu.than,
        textInputAction: TextInputAction.search,
        onChanged: (v) {
          setState(() {});
          widget.onDoi(v.trim());
        },
        decoration: InputDecoration(
          hintText: widget.goiY,
          filled: true,
          fillColor: Mau.the,
          prefixIcon: const Icon(Icons.search_rounded, color: Mau.chuNhat),
          suffixIcon: _o.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Xoá ô tìm',
                  icon: const Icon(Icons.close_rounded, color: Mau.chuNhat),
                  onPressed: () {
                    _o.clear();
                    setState(() {});
                    widget.onDoi('');
                  },
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Bo.vua),
            borderSide: const BorderSide(color: Mau.vien),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Bo.vua),
            borderSide: const BorderSide(color: Mau.vien),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Bo.vua),
            borderSide: const BorderSide(color: Mau.laNon, width: 1.8),
          ),
        ),
      );
}
