import 'dart:async';

import 'package:immich_ui/immich_ui.dart';

class ToastOption {
  final Duration? timeout;
  final FutureOr<void> Function()? onUndo;
  final String? actionLabel;
  final FutureOr<void> Function()? onAction;

  const ToastOption({this.timeout, this.onUndo, this.actionLabel, this.onAction});
}

class ToastService {
  const ToastService();

  FutureOr<void> success(String message, {ToastOption? toast}) {
    snackbar.success(message, duration: toast?.timeout, action: toast?.action);
  }

  FutureOr<void> error(String message, {ToastOption? toast}) {
    snackbar.error(message, duration: toast?.timeout, action: toast?.action);
  }
}

extension on ToastOption {
  SnackbarAction? get action {
    final callback = onAction ?? onUndo;
    if (callback == null) {
      return null;
    }

    return SnackbarAction(label: actionLabel, onPressed: callback);
  }
}
