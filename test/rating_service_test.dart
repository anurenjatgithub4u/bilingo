import 'package:dmonly/services/rating_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final s = RatingService.instance;
  var now = DateTime(2026, 12, 16, 12);
  var asked = 0;

  Future<void> start([Map<String, Object> saved = const {}]) async {
    SharedPreferences.setMockInitialValues(saved);
    await s.load();
  }

  setUp(() async {
    now = DateTime(2026, 12, 16, 12);
    asked = 0;
    RatingService.clock = () => now;
    RatingService.requestReview = () async {
      asked++;
      return true;
    };
    await start();
  });

  test('waits for ten reels', () async {
    for (var i = 0; i < 9; i++) {
      s.recordReelAnswered();
    }
    expect(await s.ask(), isFalse);
    s.recordReelAnswered();
    expect(await s.ask(), isTrue);
    expect(asked, 1);
  });

  test('or three lessons, for learners who never open Reels', () async {
    s.recordLesson();
    s.recordLesson();
    expect(s.mayAsk, isFalse);
    s.recordLesson();
    expect(s.mayAsk, isTrue);
  });

  test('asks once a session, then not for 30 days', () async {
    for (var i = 0; i < 3; i++) {
      s.recordLesson();
    }
    expect(await s.ask(), isTrue);
    expect(await s.ask(), isFalse);
    await s.load(); // the app starts again
    now = now.add(const Duration(days: 29));
    expect(await s.ask(), isFalse);
    now = now.add(const Duration(days: 1));
    expect(await s.ask(), isTrue);
    expect(asked, 2);
  });

  test('no store dialog: nothing is counted as asked', () async {
    RatingService.requestReview = () async => false;
    for (var i = 0; i < 3; i++) {
      s.recordLesson();
    }
    expect(await s.ask(), isFalse);
    await s.load();
    expect(s.mayAsk, isTrue);
  });

  test('opening the store page counts as asked', () async {
    for (var i = 0; i < 3; i++) {
      s.recordLesson();
    }
    await s.storeOpened();
    expect(s.mayAsk, isFalse);
  });

  test("an earlier \"Don't ask again\" is kept; an earlier tap on Rate is not "
      'taken as a rating', () async {
    await start({'rating_dont_ask': true, 'rating_total_reels': 50});
    expect(s.mayAsk, isFalse);
    await start({'rating_has_rated': true, 'rating_total_reels': 50});
    expect(s.mayAsk, isTrue);
  });
}
