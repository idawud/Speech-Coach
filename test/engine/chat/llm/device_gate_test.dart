import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/llm/device_gate.dart';

void main() {
  test('below 3400 MiB only the prepared questions', () {
    expect(partnerSupportFor(0), PartnerSupport.notAvailable);
    expect(partnerSupportFor(2700), PartnerSupport.notAvailable);
    expect(partnerSupportFor(3399), PartnerSupport.notAvailable);
  });

  test('from 3400 to below 6000 MiB it may be slow', () {
    expect(partnerSupportFor(3400), PartnerSupport.maySlow);
    expect(partnerSupportFor(3700), PartnerSupport.maySlow);
    expect(partnerSupportFor(5999), PartnerSupport.maySlow);
  });

  test('from 6000 MiB it is recommended', () {
    expect(partnerSupportFor(6000), PartnerSupport.recommended);
    expect(partnerSupportFor(11300), PartnerSupport.recommended);
  });

  test('unknown memory gets the warning, not a recommendation', () {
    expect(partnerSupportFor(null), PartnerSupport.maySlow);
  });
}
