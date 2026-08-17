import 'package:flutter/foundation.dart';

/// Broadcasts whenever the food diary entries change so other parts of the app
/// (e.g. the homepage trackers) can refresh immediately.
class FoodDiarySync {
  static final ValueNotifier<int> diaryChangeNotifier =
      ValueNotifier<int>(0);

  static void notifyDiaryChanged() {
    diaryChangeNotifier.value++;
  }
}

