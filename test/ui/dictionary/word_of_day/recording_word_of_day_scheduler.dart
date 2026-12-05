// Test double for the word-of-the-day scheduler.
import 'package:speech_coach/data/dictionary/dictionary.dart';
import 'package:speech_coach/data/dictionary/word_of_day_settings.dart';
import 'package:speech_coach/ui/dictionary/word_of_day/word_of_day_scheduler.dart';

/// Records calls instead of scheduling notifications.
class RecordingWordOfDayScheduler implements WordOfDayScheduler {
  RecordingWordOfDayScheduler({
    this.supported = true,
    this.allow = true,
    this.fail = false,
  });

  final bool supported;
  bool allow;

  /// When true, every call throws.
  bool fail;
  final List<WordOfDaySettings> scheduled = [];
  int cancelCount = 0;

  /// Whether notifications are booked now.
  bool booked = false;

  /// When set, [schedule] waits for it.
  Future<void>? gate;

  /// When true, [schedule] books some notifications and then throws.
  bool failAfterBooking = false;

  @override
  bool get isSupported => supported;

  @override
  Future<bool> requestPermission() async {
    if (fail) throw Exception('plug-in failed');
    return allow;
  }

  @override
  Future<void> schedule(
    WordOfDaySettings settings,
    Dictionary dictionary,
  ) async {
    if (fail) throw Exception('plug-in failed');
    await gate;
    scheduled.add(settings);
    booked = settings.enabled;
    if (failAfterBooking) throw Exception('plug-in failed half way');
  }

  @override
  Future<void> cancelAll() async {
    cancelCount++;
    if (fail) throw Exception('plug-in failed');
    booked = false;
  }
}
