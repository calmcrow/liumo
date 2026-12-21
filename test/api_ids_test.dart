import 'package:flutter_test/flutter_test.dart';
import 'package:liumo/core/api_ids.dart';

void main() {
  test('generated configuration IDs remain stable', () {
    expect(ApiIds.baseUrl, 1000);
    expect(ApiIds.cdn, 1001);
    expect(ApiIds.signSecret, 1002);
    expect(ApiIds.epFeatured, 1003);
    expect(ApiIds.epRubbingSuggest, 1024);
  });
}
