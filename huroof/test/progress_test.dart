import 'package:flutter_test/flutter_test.dart';
import 'package:huroof/game/data.dart';
import 'package:huroof/game/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameData sample() => GameData(
      [
        const Level(0, 'كتبا', ['كتب', 'كتاب', 'باك']),
        for (var i = 1; i < 25; i++) Level(i, 'رسمد', const ['رسم', 'درس', 'مدرس']),
      ],
      {'كتب', 'كتاب', 'باك', 'بات', 'تاب', 'رسم', 'درس', 'مدرس', 'سرد'},
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('found, again, bonus and wrong words', () async {
    final p = Progress(await SharedPreferences.getInstance(), sample());
    expect(p.coins, Progress.startCoins);
    expect(p.submit('كت'), Outcome.tooShort);
    expect(p.submit('كتب'), Outcome.found);
    expect(p.submit('كتب'), Outcome.again);
    expect(p.submit('تاب'), Outcome.bonus);
    expect(p.coins, Progress.startCoins + Progress.bonusReward);
    expect(p.submit('تاب'), Outcome.bonusAgain);
    expect(p.coins, Progress.startCoins + Progress.bonusReward);
    expect(p.submit('بتك'), Outcome.wrong);
    expect(p.complete, isFalse);
    expect(p.submit('كتاب'), Outcome.found);
    expect(p.submit('باك'), Outcome.found);
    expect(p.complete, isTrue);
  });

  test('hints show letters from the start of the shortest word and cost coins', () async {
    final p = Progress(await SharedPreferences.getInstance(), sample());
    p.submit('كتب');
    expect(p.hint(), 'باك');
    expect(p.revealed['باك'], {0});
    expect(p.coins, Progress.startCoins - Progress.hintCost);
    p.hint();
    p.hint();
    expect(p.isFound('باك'), isTrue, reason: 'all letters shown');
    p.coins = 10;
    expect(p.hint(), isNull);
  });

  test('finishing levels pays rewards, chapters pay more, and progress survives a restart', () async {
    final prefs = await SharedPreferences.getInstance();
    final p = Progress(prefs, sample());
    expect(await p.finishLevel(), 0, reason: 'not complete yet');
    for (final w in ['كتب', 'كتاب', 'باك']) {
      p.submit(w);
    }
    final start = p.coins;
    expect(await p.finishLevel(), Progress.levelReward);
    expect(p.level, 1);
    expect(p.coins, start + Progress.levelReward);
    expect(p.found, isEmpty);
    for (var i = 1; i < 19; i++) {
      for (final w in ['رسم', 'درس', 'مدرس']) {
        p.submit(w);
      }
      await p.finishLevel();
    }
    expect(p.level, 19);
    for (final w in ['رسم', 'درس']) {
      p.submit(w);
    }
    expect(await p.finishLevel(), 0);
    p.submit('مدرس');
    expect(await p.finishLevel(), Progress.levelReward + Progress.chapterReward, reason: 'level 20 ends the chapter');

    p.submit('رسم');
    p.submit('سرد');
    final again = Progress(prefs, sample());
    expect(again.level, 20);
    expect(again.coins, p.coins);
    expect(again.found, ['رسم']);
    expect(again.bonus, {'سرد'});
  });

  test('one gift a day', () async {
    final p = Progress(await SharedPreferences.getInstance(), sample());
    final day = DateTime(2026, 12, 12, 9);
    expect(p.giftReady(day), isTrue);
    expect(await p.claimGift(day), isTrue);
    expect(p.coins, Progress.startCoins + Progress.giftCoins);
    expect(await p.claimGift(day.add(const Duration(hours: 5))), isFalse);
    expect(p.giftReady(day.add(const Duration(days: 1))), isTrue);
  });
}
