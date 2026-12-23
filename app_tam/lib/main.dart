import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'khung_chinh.dart';
import 'screens/dang_nhap.dart';
import 'theme.dart';
import 'widgets/chung.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await ApiService.khoiTao();
  runApp(const UngDungDemCay());
}

class UngDungDemCay extends StatefulWidget {
  const UngDungDemCay({super.key});
  @override
  State<UngDungDemCay> createState() => _UngDungDemCayState();
}

class _UngDungDemCayState extends State<UngDungDemCay> {
  final _dieuHuong = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    // Máy chủ báo phiên đăng nhập hết hạn (đổi mật khẩu, bị khoá...) ở bất
    // kỳ màn hình nào thì đưa về màn hình đăng nhập.
    ApiService.khiHetPhien = () {
      _dieuHuong.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(
            builder: (_) => const ManHinhDangNhap(hetPhien: true)),
        (_) => false,
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Đếm thân, lá',
      debugShowCheckedModeBanner: false,
      theme: taoTheme(),
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      navigatorKey: _dieuHuong,
      home: ApiService.token == null
          ? const ManHinhDangNhap()
          : const _KiemTraPhien(),
    );
  }
}

/// Mở app khi đã đăng nhập từ trước: hỏi máy chủ xem mã đăng nhập còn
/// dùng được không rồi vào thẳng màn hình chính.
class _KiemTraPhien extends StatefulWidget {
  const _KiemTraPhien();
  @override
  State<_KiemTraPhien> createState() => _KiemTraPhienState();
}

class _KiemTraPhienState extends State<_KiemTraPhien> {
  Object? _loi;

  @override
  void initState() {
    super.initState();
    _thu(lanDau: true);
  }

  Future<void> _thu({bool lanDau = false}) async {
    if (!lanDau) setState(() => _loi = null);
    try {
      await ApiService.layToi();
      if (!mounted) return;
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const KhungChinh()));
    } on ApiLoi catch (e) {
      // 401 thì ApiService đã tự đưa về màn hình đăng nhập
      if (e.ma != 401 && mounted) setState(() => _loi = e);
    } catch (e) {
      // không tới được máy chủ nhưng đã đăng nhập trên máy này rồi: vào
      // app ở chế độ offline, đếm trên điện thoại, có mạng thì đồng bộ
      if (ApiService.laLoiMang(e) && ApiService.toi != null && mounted) {
        ApiService.ngoaiTuyen = true;
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const KhungChinh()));
        return;
      }
      if (mounted) setState(() => _loi = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loi == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: SafeArea(
        child: TrangTrong(
          icon: Icons.wifi_off_rounded,
          tieuDe: 'Chưa kết nối được máy chủ',
          moTa: 'Kiểm tra máy tính đã chạy '
              'máy chủ và điện thoại cùng mạng Wi-Fi.',
          nut: Column(
            children: [
              FilledButton(onPressed: () => _thu(), child: const Text('Thử lại')),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ManHinhDangNhap())),
                child: const Text('Đổi máy chủ / đăng nhập lại'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
