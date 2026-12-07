import 'package:flutter_test/flutter_test.dart';

import 'package:dem_than_la/widgets/chung.dart';

void main() {
  test('Hiện số gọn', () {
    expect(soGon(12), '12');
    expect(soGon(12.5), '12.5');
  });

  test('Đọc số có dấu phẩy', () {
    expect(docSo('0,48'), 0.48);
    expect(docSo('abc'), null);
  });
}
