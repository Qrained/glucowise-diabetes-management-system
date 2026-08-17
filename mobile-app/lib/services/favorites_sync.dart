import 'dart:collection';

import 'package:flutter/foundation.dart';

class FavoritesSync {
  static final ValueNotifier<Set<String>> articleFavoritesNotifier =
      ValueNotifier<Set<String>>({}); 
  static final ValueNotifier<Set<String>> videoFavoritesNotifier =
      ValueNotifier<Set<String>>({});
  static final ValueNotifier<Set<String>> recipeFavoritesNotifier =
      ValueNotifier<Set<String>>({});

  static void updateArticleFavorites(Set<String> favorites) {
    // Create a new hash set so listeners are notified even if the
    // incoming instance is mutated elsewhere.
    articleFavoritesNotifier.value = HashSet.of(favorites);
  }

  static void updateVideoFavorites(Set<String> favorites) {
    videoFavoritesNotifier.value = HashSet.of(favorites);
  }

  static void updateRecipeFavorites(Set<String> favorites) {
    recipeFavoritesNotifier.value = HashSet.of(favorites);
  }
}

