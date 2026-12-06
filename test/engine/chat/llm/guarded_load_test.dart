import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/llm/guarded_load.dart';

class _Handle {
  _Handle(this.n);
  final int n;
}

void main() {
  late List<_Handle> closed;
  late GuardedLoad<_Handle> held;
  var opened = 0;

  setUp(() {
    closed = [];
    opened = 0;
    held = GuardedLoad<_Handle>(close: (h) async => closed.add(h));
  });

  Future<_Handle> open([Duration delay = Duration.zero]) async {
    final handle = _Handle(++opened);
    await Future<void>.delayed(delay);
    return handle;
  }

  test('two loads at once open one handle', () async {
    final both = await Future.wait([held.load(open), held.load(open)]);
    expect(opened, 1);
    expect(both[0], same(both[1]));
    expect(held.handle, same(both[0]));
    expect(held.isLoaded, isTrue);
    // Loaded already: nothing opens.
    await held.load(open);
    expect(opened, 1);
  });

  test('unload frees the handle and allows another load', () async {
    final first = await held.load(open);
    await held.unload();
    expect(closed, [first]);
    expect(held.handle, isNull);
    await held.unload();
    expect(closed, [first]);
    final second = await held.load(open);
    expect(second, isNot(same(first)));
  });

  test('a handle that arrives after an unload is freed at once', () async {
    final loading = held.load(() => open(const Duration(milliseconds: 20)));
    await held.unload();
    await expectLater(loading, throwsA(isA<StateError>()));
    expect(closed.map((h) => h.n), [1]);
    expect(held.handle, isNull);
  });

  test('a failed open can be tried again', () async {
    await expectLater(
      held.load(() async => throw StateError('no memory')),
      throwsA(isA<StateError>()),
    );
    expect(await held.load(open), isA<_Handle>());
  });
}
