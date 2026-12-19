import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Bảng màu nông nghiệp: xanh rêu, xanh bơ cho cây; terracotta nhạt và
/// trắng kem cho đất và nền. Tông ấm, dịu mắt khi dùng ngoài nắng nhưng
/// chữ vẫn đủ tương phản.
class Mau {
  // --- cây ---
  static const laGia = Color(0xFF3F5E2A); // xanh rêu đậm — màu chính
  static const laVua = Color(0xFF55773A); // xanh rêu vừa
  static const laNon = Color(0xFF7FA651); // xanh bơ
  static const laNhat = Color(0xFFDDE8C9); // xanh bơ rất nhạt (nền nhấn)

  // --- đất ---
  static const datBazan = Color(0xFFC4704F); // terracotta — nút xoá, cảnh báo
  static const datKho = Color(0xFFD9A23B); // vàng đất — mẹo, lưu ý
  static const terracottaNhat = Color(0xFFF3DED3);

  // --- trạng thái mật độ: đỏ và vàng tươi cho khỏi lẫn nhau ---
  static const doTuoi = Color(0xFFD63A2B); // trồng dày
  static const vangTuoi = Color(0xFFF2C200); // trồng thưa (tô khối, chấm)
  static const vangChu = Color(0xFFB58900); // trồng thưa (chữ, icon)
  static const vangDam = Color(0xFF8A6A00); // nền đầu màn kết quả, chữ nhãn

  // --- nền và chữ ---
  static const nen = Color(0xFFF7F3EA); // trắng kem
  static const the = Color(0xFFFFFDF8); // thẻ
  static const nenPhu = Color(0xFFF0EBDF); // ô nhập, khối phụ
  static const nenSau = Color(0xFFE6E0D2);
  static const chu = Color(0xFF22281D);
  static const chuNhat = Color(0xFF6E6A60);
  static const vien = Color(0xFFE6E0D2);

  /// Màu viền cây và ô số ID — cùng màu đỏ với ảnh/video ở máy chủ.
  static const vienCay = Color(0xFFFF3C3C);

  static Color theoTrangThai(String tt) => switch (tt) {
        'dat' => const Color(0xFF5E8C3A),
        'day' => doTuoi,
        'thua' => vangChu,
        _ => chuNhat,
      };

  /// Màu chữ đậm trên nền nhạt (nhãn viên thuốc), đủ tương phản khi ra nắng.
  static Color chuTrangThai(String tt) => switch (tt) {
        'dat' => const Color(0xFF46692C),
        'day' => const Color(0xFFB3261E),
        'thua' => vangDam,
        _ => chuNhat,
      };

  /// Màu khối đầu màn kết quả (chữ trắng nằm trên).
  static Color dauTrangThai(String tt) =>
      tt == 'thua' ? vangDam : theoTrangThai(tt);

  /// Màu tô cho thanh, chấm, điểm biểu đồ (vàng tươi hơn màu chữ).
  static Color toTrangThai(String tt) =>
      tt == 'thua' ? vangTuoi : theoTrangThai(tt);

  /// Nền nhạt cùng tông với màu trạng thái, dùng cho nhãn viên thuốc.
  static Color nenTrangThai(String tt) => switch (tt) {
        'dat' => const Color(0xFFE3EDD3),
        'day' => const Color(0xFFF9DCD8),
        'thua' => const Color(0xFFFCF0C2),
        _ => nenPhu,
      };

  static String nhanTrangThai(String tt) => switch (tt) {
        'dat' => 'Mật độ vừa',
        'day' => 'Trồng dày',
        'thua' => 'Trồng thưa',
        _ => 'Chưa rõ',
      };

  /// Nhãn ngắn trên thẻ lịch sử, dashboard.
  static String nhanNgan(String tt) => switch (tt) {
        'dat' => 'Phù hợp',
        'day' => 'Quá dày',
        'thua' => 'Quá thưa',
        _ => 'Hoàn tất',
      };

  static IconData iconTrangThai(String tt) => switch (tt) {
        'dat' => Icons.check_circle_outline_rounded,
        'day' => Icons.compress_rounded,
        'thua' => Icons.open_in_full_rounded,
        _ => Icons.help_outline_rounded,
      };

  /// Chuyển màu xanh dùng cho nút chính và khối nổi bật.
  static const gradientLa = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4E7135), Color(0xFF2F4A20)],
  );
}

/// Bóng đổ mềm, nhiều lớp nhẹ chồng lên nhau cho cảm giác nổi tự nhiên.
class Bong {
  static const mem = [
    BoxShadow(color: Color(0x0F2B3A1E), blurRadius: 24, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x0A2B3A1E), blurRadius: 4, offset: Offset(0, 1)),
  ];
  static const noi = [
    BoxShadow(color: Color(0x262B3A1E), blurRadius: 28, offset: Offset(0, 14)),
    BoxShadow(color: Color(0x0F2B3A1E), blurRadius: 6, offset: Offset(0, 2)),
  ];
}

/// Độ bo góc dùng chung.
class Bo {
  static const nho = 12.0;
  static const vua = 18.0;
  static const lon = 24.0;
}

/// Thang chữ — Be Vietnam Pro, phông thiết kế riêng cho tiếng Việt.
/// Con số kết quả lớn hẳn so với mọi thứ khác: đó là thứ người dùng cần
/// thấy đầu tiên khi cầm máy lên.
class Chu {
  static const font = 'BeVietnamPro';

  static const conSoLon = TextStyle(
      fontFamily: font,
      fontSize: 96,
      fontWeight: FontWeight.w800,
      height: 0.95,
      letterSpacing: -4);
  static const conSo = TextStyle(
      fontFamily: font,
      fontSize: 32,
      fontWeight: FontWeight.w800,
      height: 1.05,
      letterSpacing: -1);
  static const tieuDeLon = TextStyle(
      fontFamily: font,
      fontSize: 28,
      fontWeight: FontWeight.w800,
      height: 1.2,
      letterSpacing: -0.6,
      color: Mau.chu);
  static const tieuDe = TextStyle(
      fontFamily: font,
      fontSize: 19,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: Mau.chu);
  static const than =
      TextStyle(fontFamily: font, fontSize: 16, height: 1.45, color: Mau.chu);
  static const nhan = TextStyle(
      fontFamily: font,
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: Mau.chu);
  static const phu = TextStyle(
      fontFamily: font, fontSize: 13.5, color: Mau.chuNhat, height: 1.4);
}

/// Khoảng cách theo lưới 4 điểm, dùng thống nhất cho mọi màn hình.
class KC {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 20.0;
  static const xxl = 28.0;

  /// Lề hai bên của mọi màn hình.
  static const le = EdgeInsets.symmetric(horizontal: 20);
}

/// Thẻ nền sáng, bo góc lớn, bóng mềm — khối cơ bản của mọi màn hình.
class TheMem extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color mau;
  final double bo;

  const TheMem({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.mau = Mau.the,
    this.bo = Bo.lon,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(bo);
    return Container(
      decoration: BoxDecoration(
        color: mau,
        borderRadius: r,
        boxShadow: Bong.mem,
        border: Border.all(color: const Color(0x0D2B3A1E)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        child: InkWell(
          onTap: onTap,
          borderRadius: r,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Lớp kính mờ: làm nhoè phần phía sau, phủ một lớp sáng trong suốt.
/// Dùng cho bảng điều khiển trên camera và thanh điều hướng.
class KinhMo extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double bo;
  final bool toi; // true = kính tối (đặt trên camera)

  const KinhMo({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.bo = Bo.lon,
    this.toi = false,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(bo),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: toi
                ? Colors.black.withValues(alpha: 0.38)
                : Colors.white.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(bo),
            border: Border.all(
                color: Colors.white.withValues(alpha: toi ? 0.18 : 0.6)),
          ),
          child: child,
        ),
      ),
    );
  }
}

ThemeData taoTheme() {
  const r = Bo.vua;
  return ThemeData(
    useMaterial3: true,
    fontFamily: Chu.font,
    scaffoldBackgroundColor: Mau.nen,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Mau.laGia,
      primary: Mau.laGia,
      secondary: Mau.laNon,
      tertiary: Mau.datBazan,
      surface: Mau.the,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Mau.nen,
      foregroundColor: Mau.chu,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: Chu.font,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: Mau.chu),
    ),
    // Nút cao 58px: người đeo găng hoặc tay bẩn vẫn bấm trúng.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Mau.laGia,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(58),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(r)),
        textStyle: const TextStyle(
            fontFamily: Chu.font, fontSize: 17, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Mau.laGia,
        backgroundColor: Mau.the,
        minimumSize: const Size.fromHeight(54),
        side: const BorderSide(color: Mau.vien, width: 1.4),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(r)),
        textStyle: const TextStyle(
            fontFamily: Chu.font, fontSize: 15.5, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Mau.laGia,
        textStyle: const TextStyle(
            fontFamily: Chu.font, fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Mau.laGia,
      foregroundColor: Colors.white,
      elevation: 4,
      extendedTextStyle: TextStyle(
          fontFamily: Chu.font, fontSize: 15, fontWeight: FontWeight.w700),
    ),
    cardTheme: CardThemeData(
      color: Mau.the,
      elevation: 0,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(Bo.lon)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Mau.the,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(Bo.lon)),
      titleTextStyle: Chu.tieuDe,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Mau.nen,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Mau.chu,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: const TextStyle(
          fontFamily: Chu.font, fontSize: 15, color: Colors.white),
    ),
    dividerTheme: const DividerThemeData(color: Mau.vien, thickness: 1),
    listTileTheme: const ListTileThemeData(iconColor: Mau.laGia),
    chipTheme: ChipThemeData(
      backgroundColor: Mau.the,
      selectedColor: Mau.laGia,
      side: const BorderSide(color: Mau.vien),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: const TextStyle(fontFamily: Chu.font, fontSize: 14),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: Mau.laGia,
        selectedForegroundColor: Colors.white,
        backgroundColor: Mau.the,
        side: const BorderSide(color: Mau.vien),
        textStyle: const TextStyle(
            fontFamily: Chu.font, fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
