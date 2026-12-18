import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Safe replacement for `AsyncValue.when` that builds from `value` and state
/// flags directly. The stock `when` builder recurses deeply in AOT builds
/// (Windows release/profile), so the app avoids it everywhere.
extension SafeAsyncValueX<T> on AsyncValue<T> {
  R safeWhen<R>({
    required R Function() loading,
    required R Function(Object error, StackTrace? stack) error,
    required R Function(T data) data,
  }) {
    if (hasValue) return data(value as T);
    if (hasError) return error(this.error ?? 'Unknown error', stackTrace);
    return loading();
  }
}
