import 'package:flutter/material.dart';
import '../theme.dart';

/// Hướng dẫn sử dụng cho người trồng rau.
///
/// Viết cho người không rành công nghệ: câu ngắn, từ thông dụng, mỗi ý
/// một dòng. Phần quan trọng nhất — cách chụp đúng — đặt ngay đầu, vì
/// chụp sai thì mọi thứ phía sau đều sai theo.
class ManHinhHuongDan extends StatelessWidget {
  const ManHinhHuongDan({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hướng dẫn')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
        children: [
          _khoiMoDau(),
          const SizedBox(height: 28),

          _tieuDe('Chụp thế nào cho đúng'),
          const SizedBox(height: 14),
          _buoc(1, 'Đứng thẳng, giơ điện thoại xuống',
              'Duỗi thẳng tay, hướng máy thẳng xuống đất. Đừng chụp '
              'nghiêng — chụp nghiêng thì cây ở xa trông nhỏ hơn, máy '
              'đếm sai.'),
          _buoc(2, 'Lấy khoảng 5 đến 15 cây trong một tấm',
              'Ít quá thì không đo được mật độ. Nhiều quá thì cây bé, '
              'máy khó nhận ra.'),
          _buoc(3, 'Giữ tư thế giống nhau giữa các lần',
              'Lần nào cũng đứng thẳng và duỗi tay như nhau. Lúc cao lúc '
              'thấp thì mật độ tính ra sẽ lệch.'),
          _buoc(4, 'Tránh để bóng người đổ vào khung',
              'Đứng sao cho bóng mình ngả ra ngoài. Chụp lúc trời nhiều '
              'mây hoặc sáng sớm là dễ nhất.'),

          const SizedBox(height: 30),
          _tieuDe('Nên chụp lúc nào'),
          const SizedBox(height: 12),
          _y(Icons.wb_twilight_rounded, 'Sáng sớm hoặc chiều mát',
              'Nắng gắt giữa trưa tạo bóng đen, máy dễ nhận nhầm.'),
          _y(Icons.water_drop_rounded, 'Sau khi tưới thì chờ lá ráo',
              'Nước đọng trên lá làm loá, ảnh khó nhìn.'),
          _y(Icons.calendar_month_rounded, 'Đo lại mỗi tuần một lần',
              'Đo nhiều lần cùng một khu vực mới thấy được cây đang phát '
              'triển ra sao.'),

          const SizedBox(height: 30),
          _tieuDe('Chọn khu vực để làm gì'),
          const SizedBox(height: 12),
          _khoiGiaiThich(
            'Ở Trang chủ, chọn khu vực trước khi chụp, ví dụ '
            '"Nhà kính A1". Mỗi khu vực gắn sẵn loại cây nên ứng dụng tự '
            'biết khoảng mật độ hợp lý để so.\n\n'
            'Lần sau đo lại đúng khu vực đó, ứng dụng vẽ biểu đồ mật độ '
            'và độ che phủ qua các lần đo — biết được cây có chết bớt '
            'hay không, có đang lớn đều không.\n\n'
            'Khu vực do tài khoản quản lý tạo, nên không lo gõ sai tên '
            'thành hai khu vực khác nhau.',
          ),

          const SizedBox(height: 30),
          _tieuDe('Chụp ảnh hay quay video'),
          const SizedBox(height: 14),
          _soSanh(),

          const SizedBox(height: 30),
          _tieuDe('Đọc kết quả'),
          const SizedBox(height: 14),
          _mauKetQua(Mau.dauTrangThai('dat'), 'Nền xanh lá', 'Mật độ vừa',
              'Cây có đủ chỗ phát triển. Không cần làm gì.'),
          _mauKetQua(Mau.dauTrangThai('day'), 'Nền đỏ', 'Trồng dày',
              'Cây chen nhau, dễ thiếu nắng và bí gió, hay bị nấm bệnh.'),
          _mauKetQua(Mau.dauTrangThai('thua'), 'Nền vàng', 'Trồng thưa',
              'Còn chỗ trống. Nên dặm thêm cây cho khỏi phí đất.'),
          const SizedBox(height: 8),
          _khoiGiaiThich(
            'Trên ảnh kết quả, mỗi cây được viền đỏ và có số thứ tự, đọc '
            'từ trên xuống, trái sang phải. Số lớn nhất là tổng số cây.\n\n'
            'Độ che phủ là phần trăm mặt đất được lá phủ. Cây càng lớn thì '
            'độ che phủ càng cao.',
          ),

          const SizedBox(height: 26),
          _tieuDe('Bản đồ mật độ'),
          const SizedBox(height: 12),
          _khoiGiaiThich(
            'Ở màn hình kết quả ảnh, chạm vào "Bản đồ mật độ".\n\n'
            'Ảnh được tô màu theo mật độ tại từng chỗ: vàng là thưa, xanh '
            'là vừa, đỏ là dày. Nhờ vậy biết được chỗ nào cần dặm thêm, '
            'chỗ nào cần tỉa bớt, chứ không chỉ biết con số trung bình.\n\n'
            'Với video và đếm trực tiếp, ứng dụng chia thành đoạn đầu, '
            'giữa, cuối và cho biết mật độ từng đoạn.',
          ),

          const SizedBox(height: 26),
          _tieuDe('Đếm trực tiếp'),
          const SizedBox(height: 14),
          _buoc(1, 'Bấm "Quét trực tiếp" ở Trang chủ',
              'Màn hình camera hiện lên. Đưa máy ra trước cây đầu tiên '
              'của khu vực rồi mới bấm Bắt đầu.'),
          _buoc(2, 'Đi thật chậm dọc khu vực',
              'Giữ máy thẳng xuống như khi chụp ảnh. Mỗi cây nên nằm trong '
              'khung khoảng năm giây. Đi nhanh quá máy sẽ đếm sót.'),
          _buoc(3, 'Cây viền đỏ, có số là đã được đếm',
              'Cây viền trắng là máy đã thấy nhưng chưa chắc chắn. Giữ máy '
              'thêm một chút là cây được đánh số.'),
          _buoc(4, 'Hết khu vực thì bấm Dừng',
              'Kết quả được lưu kèm video đã đánh dấu, xem lại được trong '
              'tab Lịch sử.'),

          const SizedBox(height: 30),
          _tieuDe('Dashboard và báo cáo'),
          const SizedBox(height: 12),
          _khoiGiaiThich(
            'Tab Dashboard cho xem toàn bộ khu vực, hoặc chọn một khu vực '
            'để xem số cây, mật độ, độ phủ so với lần đo trước và biểu '
            'đồ mật độ theo ngày sau trồng. Dải xanh trên biểu đồ là vùng '
            'phù hợp; điểm nằm ngoài dải được đánh dấu.\n\n'
            'Bấm nút "Xuất báo cáo" góc trên để tạo báo cáo PDF, bảng '
            'CSV hoặc file ZIP ảnh, rồi gửi qua Zalo, Gmail hay lưu vào máy.',
          ),

          const SizedBox(height: 30),
          _tieuDe('Tài khoản'),
          const SizedBox(height: 12),
          _y(Icons.login_rounded, 'Đăng nhập bằng Google',
              'Tài khoản Google nào cũng đăng nhập được. Mỗi người là chủ '
              'vườn của mình, chỉ thấy vườn, khu vực và lần đo của mình.'),
          _y(Icons.yard_rounded, 'Vườn và khu vực',
              'Tạo vườn, chia vườn thành các khu vực trong Cài đặt → Vườn và '
              'khu vực. Vị trí cụ thể trong khu vực (vd Luống 1 - giữa) ghi '
              'vào ghi chú của lần đo.'),
          _y(Icons.admin_panel_settings_rounded, 'Quản lý',
              'Có thêm phần xem người dùng, khoá tài khoản, chỉnh loại cây và '
              'khoảng mật độ hợp lý.'),

          const SizedBox(height: 30),
          _tieuDe('Khi máy báo không kết nối được'),
          const SizedBox(height: 12),
          _y(Icons.power_settings_new_rounded, 'Kiểm tra máy chủ đã bật chưa',
              'Máy tính phải đang chạy chương trình máy chủ.'),
          _y(Icons.wifi_rounded, 'Điện thoại và máy tính cùng một Wi-Fi',
              'Khác mạng thì không nối được.'),
          _y(Icons.dns_rounded, 'Kiểm tra địa chỉ máy chủ',
              'Ở màn hình đăng nhập, bấm "Đổi" cạnh dòng Máy chủ rồi bấm '
              '"Thử kết nối".'),

          const SizedBox(height: 32),
          _khoiLuuY(),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------

  Widget _khoiMoDau() => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: Mau.gradientLa,
          borderRadius: BorderRadius.circular(Bo.lon),
          boxShadow: Bong.noi,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ứng dụng này làm gì',
                style: TextStyle(
                    fontFamily: Chu.font,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
            const SizedBox(height: 10),
            const Text(
              'Chụp một tấm ảnh khu vực trồng rau, ứng dụng đếm số cây và cho '
              'biết trồng dày hay thưa so với mức hợp lý.',
              style: TextStyle(
                  fontFamily: Chu.font,
                  fontSize: 16,
                  color: Colors.white,
                  height: 1.45),
            ),
          ],
        ),
      );

  Widget _tieuDe(String s) => Text(s, style: Chu.tieuDeLon);

  Widget _buoc(int so, String tieuDe, String noiDung) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                  gradient: Mau.gradientLa, shape: BoxShape.circle),
              child: Text('$so',
                  style: const TextStyle(
                      fontFamily: Chu.font,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tieuDe, style: Chu.tieuDe),
                  const SizedBox(height: 5),
                  Text(noiDung, style: Chu.than),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _y(IconData icon, String tieuDe, String noiDung) => Padding(
        padding: const EdgeInsets.only(bottom: 15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: Mau.laNhat, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 21, color: Mau.laGia),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tieuDe, style: Chu.nhan),
                  const SizedBox(height: 3),
                  Text(noiDung, style: Chu.phu),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _khoiGiaiThich(String s) => TheMem(
        padding: const EdgeInsets.all(18),
        child: Text(s, style: Chu.than),
      );

  Widget _soSanh() => TheMem(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _hangSoSanh('', 'Ảnh', 'Video', 'Trực tiếp', dauDe: true),
            _hangSoSanh('Đếm được', 'Một khung hình', 'Cả khu vực',
                'Cả khu vực'),
            _hangSoSanh('Đo mật độ', 'Chính xác hơn', 'Trung bình',
                'Trung bình'),
            _hangSoSanh('Chờ bao lâu', 'Vài giây', 'Khoảng 20 giây',
                'Thấy ngay khi đi', cuoi: true),
          ],
        ),
      );

  Widget _hangSoSanh(String nhan, String a, String b, String c,
          {bool dauDe = false, bool cuoi = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: dauDe ? Mau.nenPhu : null,
          borderRadius: dauDe
              ? const BorderRadius.vertical(top: Radius.circular(Bo.lon))
              : null,
          border: cuoi
              ? null
              : const Border(bottom: BorderSide(color: Mau.vien)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 78,
              child: Text(nhan,
                  style: dauDe ? Chu.nhan : Chu.phu),
            ),
            Expanded(
              child: Text(a,
                  style: dauDe
                      ? Chu.nhan.copyWith(color: Mau.laGia)
                      : Chu.than),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(b,
                  style: dauDe
                      ? Chu.nhan.copyWith(color: Mau.laNon)
                      : Chu.than),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(c,
                  style: dauDe
                      ? Chu.nhan.copyWith(color: Mau.datBazan)
                      : Chu.than),
            ),
          ],
        ),
      );

  Widget _mauKetQua(Color mau, String ten, String nghia, String giaiThich) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: mau,
                borderRadius: BorderRadius.circular(Bo.nho),
                boxShadow: Bong.mem,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$ten — $nghia', style: Chu.nhan),
                  const SizedBox(height: 3),
                  Text(giaiThich, style: Chu.phu),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _khoiLuuY() => Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: Mau.datKho.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(Bo.vua),
          border: Border.all(color: Mau.datKho.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 21, color: Mau.datKho),
                const SizedBox(width: 9),
                Text('Điều nên biết',
                    style: Chu.tieuDe.copyWith(color: Mau.datKho)),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Con số mật độ là ước tính, không phải phép đo chính xác '
              'tuyệt đối. Ứng dụng đoán diện tích vùng chụp dựa trên '
              'chiều cao người dùng, nên tư thế chụp khác nhau sẽ cho '
              'kết quả hơi lệch.\n\n'
              'Dùng nó để so sánh giữa các lần đo và phát hiện chỗ bất '
              'thường thì tốt. Đừng dùng làm số liệu để tính toán chính '
              'xác diện tích hay sản lượng.',
              style: Chu.than,
            ),
          ],
        ),
      );
}
