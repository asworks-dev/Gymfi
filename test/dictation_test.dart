// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/ai/dictation.dart';

void main() {
  test('a resumed recording adds to the words already in the field', () {
    final DictationSession dictation = DictationSession();
    final int first = dictation.start('Bench press');

    expect(dictation.merge(first, '60 kilos'), 'Bench press 60 kilos');

    // The microphone stops after a pause. The user taps it again; the screen
    // calls start() with the text that is already there.
    final int second = dictation.start('Bench press 60 kilos');
    expect(
      dictation.merge(second, 'for eight reps'),
      'Bench press 60 kilos for eight reps',
    );
  });

  test('the final words after Stop are kept', () {
    final DictationSession dictation = DictationSession();
    final int session = dictation.start('I ate');
    dictation.stop();

    // speech_to_text sends the final result after stop(). The same session
    // must still be accepted.
    expect(dictation.accepts(session), isTrue);
    expect(dictation.merge(session, 'two eggs'), 'I ate two eggs');
    expect(dictation.shouldResume(session), isFalse);
  });

  test('send and a chat switch drop an old result', () {
    final DictationSession dictation = DictationSession();
    final int session = dictation.start('old words');
    dictation.cancel();

    expect(dictation.accepts(session), isFalse);
    expect(dictation.merge(session, 'late words'), isNull);
    expect(dictation.wanted, isFalse);

    final int fresh = dictation.start('new chat');
    expect(dictation.merge(fresh, 'hello'), 'new chat hello');
  });

  test('an unexpected stop asks for a resume only while the mic is wanted', () {
    final DictationSession dictation = DictationSession();
    final int session = dictation.start('');

    expect(dictation.shouldResume(session), isTrue);
    dictation.stop();
    expect(dictation.shouldResume(session), isFalse);
  });
}
