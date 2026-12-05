import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/data/dictionary/word_of_day_settings.dart';

void main() {
  test('defaults: off, 08:00, one word', () {
    const d = WordOfDaySettings.defaults;
    expect((d.enabled, d.minutes, d.count), (false, 480, 1));
  });

  test('copyWith, equality and JSON round trip', () {
    final s = WordOfDaySettings.defaults.copyWith(
      enabled: true,
      minutes: 61,
      count: 3,
    );
    expect(WordOfDaySettings.fromJson(s.toJson()), s);
    expect(s.hashCode, WordOfDaySettings.fromJson(s.toJson()).hashCode);
    expect(s.copyWith(), s);
    expect(s, isNot(WordOfDaySettings.defaults));
    expect('$s', contains('61'));
  });

  test('bad values are clamped or defaulted', () {
    WordOfDaySettings read(Map<String, Object?> j) =>
        WordOfDaySettings.fromJson(j);
    expect(
      read({'enabled': 'yes', 'minutes': 'x'}),
      WordOfDaySettings.defaults,
    );
    expect(read({'minutes': -5}).minutes, 0);
    expect(read({'minutes': 5000}).minutes, 1439);
    expect(read({'count': 99}).count, 5);
    expect(read({'count': 0}).count, 1);
  });

  test('repository saves settings and recent words', () async {
    final container = ProviderContainer(
      overrides: [
        dictionaryStoreProvider.overrideWithValue(InMemoryCoachStore()),
      ],
    );
    addTearDown(container.dispose);
    final repo = container.read(dictionarySettingsRepositoryProvider);
    expect(await repo.load(), WordOfDaySettings.defaults);
    expect(await repo.recent(), isEmpty);

    const on = WordOfDaySettings(enabled: true, minutes: 90, count: 2);
    await repo.save(on);
    expect(await repo.load(), on);

    for (var i = 0; i < 25; i++) {
      await repo.addRecent('w$i');
    }
    await repo.addRecent('w10');
    final recent = await repo.recent();
    expect(recent, hasLength(DictionarySettingsRepository.maxRecent));
    expect(recent.take(2), ['w10', 'w24']);
    expect(recent.where((w) => w == 'w10'), hasLength(1));
  });

  test('the default store is its own file', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final store = container.read(dictionaryStoreProvider);
    expect((store as JsonFileCoachStore).fileName, 'dictionary_store.json');
  });
}
