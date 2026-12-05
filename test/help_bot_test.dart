import 'package:flutter_test/flutter_test.dart';
import 'package:shieldvault/core/help_bot.dart';

void main() {
  group('HelpBot intent matching', () {
    test('answers card questions', () {
      final answer = HelpBot.answer('Card kaise add karun?');
      expect(answer.text, contains('Add payment card'));
      expect(answer.followUps, isNotEmpty);
    });

    test('answers number format questions', () {
      final answer = HelpBot.answer('kaun se number formats accept hote hain?');
      expect(answer.text, contains('03001234567'));
      expect(answer.text, contains('Luhn'));
    });

    test('answers fingerprint troubleshooting', () {
      final answer = HelpBot.answer('fingerprint kaam kyun nahi karta');
      expect(answer.text, contains('Test fingerprint unlock'));
      expect(answer.text, contains('enrolled'));
    });

    test('answers backup questions in English', () {
      final answer = HelpBot.answer('how do I export a backup?');
      expect(answer.text, contains('.svault'));
      expect(answer.text, contains('AES-256-GCM'));
    });

    test('answers theme questions', () {
      final answer = HelpBot.answer('light theme kaise lagayein');
      expect(answer.text, contains('Appearance'));
      expect(answer.text, contains('Light'));
    });

    test('answers security questions', () {
      final answer = HelpBot.answer('kya mera data safe hai?');
      expect(answer.text, contains('SQLCipher'));
      expect(answer.text, contains('Argon2id'));
    });

    test('answers forgot PIN honestly', () {
      final answer = HelpBot.answer('PIN bhool gaya to?');
      expect(answer.text, contains('reset PIN'));
      expect(answer.text, contains('backup'));
    });

    test('falls back for unknown or empty input', () {
      expect(HelpBot.answer('').text, HelpBot.fallback.text);
      expect(HelpBot.answer('   ').text, HelpBot.fallback.text);
      expect(HelpBot.answer('xyzzy qwerty zzz').text, HelpBot.fallback.text);
    });

    test('greeting and quick questions are usable', () {
      expect(HelpBot.greeting, contains('offline'));
      expect(HelpBot.quickQuestions, hasLength(6));
      for (final question in HelpBot.quickQuestions) {
        expect(
          HelpBot.answer(question).text,
          isNot(HelpBot.fallback.text),
          reason: 'Quick question should match an intent: $question',
        );
      }
    });
  });
}
