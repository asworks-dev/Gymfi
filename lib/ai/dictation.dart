// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

/// The state of one spoken message.
///
/// A recognizer can end a session after a pause, and it can send its final
/// words after the stop button. This class keeps the text that was already in
/// the field, accepts the final result of the current session even after a
/// stop, and rejects an old session after send, a new chat or a chat switch.
class DictationSession {
  int _session = 0;
  String _base = '';
  bool _wanted = false;

  /// The live session number. Every status or result carries the number of the
  /// session that produced it.
  int get session => _session;

  /// The words that were in the field when the session started.
  String get base => _base;

  /// True while the user wants the microphone on, including an automatic
  /// resume after the system ended a session.
  bool get wanted => _wanted;

  /// Starts a new session. The current field text becomes the base, so a
  /// resumed recording adds to the words that are already there.
  int start(String existing) {
    _wanted = true;
    _base = existing.trim();
    return ++_session;
  }

  /// The user asked to stop. The session stays valid, because the recognizer
  /// normally sends its last words after this call.
  void stop() {
    _wanted = false;
  }

  /// Drops every waiting result. Used by send, a new chat and a chat switch.
  void cancel() {
    _wanted = false;
    _base = '';
    _session++;
  }

  bool accepts(int session) => session == _session;

  /// True when an unexpected "done" should reopen the microphone.
  bool shouldResume(int session) => _wanted && accepts(session);

  /// The new field text, or null when the result is stale or empty.
  String? merge(int session, String spoken) {
    if (!accepts(session)) return null;
    final String clean = spoken.trim();
    if (clean.isEmpty) return null;
    return _base.isEmpty ? clean : '$_base $clean';
  }
}
