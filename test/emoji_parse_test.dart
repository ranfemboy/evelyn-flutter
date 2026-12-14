import 'package:flutter_test/flutter_test.dart';
import 'package:evelyn/emoji.dart';

void main() {
  test('parser emoji: ZWJ, skin, bendera, keycap, teks campur', () {
    final p = (String s) => EmojiParser.parse(s);
    expect(p('halo').single.$2, 'halo');
    expect(p('\u{1F600}').single.$1, 'e');
    expect(p('\u{1F600}').single.$2, '1f600');
    final hs = p('\u{1FAF1}\u{1F3FB}\u{200D}\u{1FAF2}\u{1F3FD}').single;
    expect(hs.$1, 'e');
    expect(p('\u{1F1EE}\u{1F1E9}').single.$2, '1f1ee-1f1e9');
    expect(p('1\uFE0F\u20E3').single.$2, '0031-fe0f-20e3');
    final mix = p('hai \u{1F600} bro');
    expect(mix.length, 3);
    expect(mix[0].$1, 't');
    expect(mix[1].$1, 'e');
    expect(mix[2].$2, ' bro');
    expect(p('\u2764\uFE0F').single.$2, '2764-fe0f');
    expect(p('\u{1F600}\u{1F601}').length, 2);
  });
}
