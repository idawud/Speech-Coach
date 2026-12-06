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

  test('only arm64-v8a runs the model, whatever the memory', () {
    expect(
      partnerSupportFor(8000, abi: 'arm64-v8a'),
      PartnerSupport.recommended,
    );
    expect(
      partnerSupportFor(8000, abi: 'armeabi-v7a'),
      PartnerSupport.notAvailable,
    );
    expect(partnerSupportFor(8000, abi: 'x86_64'), PartnerSupport.notAvailable);
    expect(partnerSupportFor(null, abi: 'x86'), PartnerSupport.notAvailable);
    // An unknown instruction set is not held against the phone.
    expect(partnerSupportFor(8000, abi: null), PartnerSupport.recommended);
  });

  test('it is not offered off Android', () {
    expect(
      partnerSupportFor(12000, androidPhone: false),
      PartnerSupport.notAvailable,
    );
  });

  test('unknown memory gets the warning, not a recommendation', () {
    expect(partnerSupportFor(null), PartnerSupport.maySlow);
  });
}
