import 'package:flutter_test/flutter_test.dart';

import 'word_errors.dart';

void main() {
  test('ignores case and punctuation', () {
    final e = wordErrors('We should ship it.', 'we should ship it');
    expect(e.referenceWords, 4);
    expect(e.errors, 0);
    expect(e.rate, 0);
  });

  test('counts substitutions, deletions and insertions', () {
    final e = wordErrors('one two three four', 'one too three four five');
    expect((e.substitutions, e.deletions, e.insertions), (1, 0, 1));
    expect(wordErrors('one two three', 'one three').deletions, 1);
    expect(wordErrors('', 'one').insertions, 1);
    expect(wordErrors('', '').rate, 0);
  });

  test('tracks um and uh', () {
    final e = wordErrors('um we should uh ship', 'Uh, we should ship er');
    expect(e.referenceFillers, 2);
    expect(e.foundFillers, 1);
    expect(e.recognisedFillers, 2);
    final without = wordErrors(
      'um we should uh ship',
      'we should ship',
      ignoreFillers: true,
    );
    expect(without.errors, 0);
    expect(without.referenceWords, 3);
    expect((e + without).referenceWords, 8);
  });
}
