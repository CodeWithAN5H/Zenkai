import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Incremented whenever the title-bar search or Ctrl+K is triggered, so the
/// Discover screen can focus its search field.
class SearchFocusNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void request() => state = state + 1;
}

final searchFocusTickProvider = NotifierProvider<SearchFocusNotifier, int>(SearchFocusNotifier.new);
