import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Abstracts device network connectivity monitoring so widgets and sync
/// coordinators remain deterministic in unit/widget tests.
abstract class ConnectivityService {
  Stream<bool> get onlineStatusStream;

  Future<bool> isOnline();
}

class PlatformConnectivityService implements ConnectivityService {
  static const MethodChannel _methodChannel = MethodChannel(
    'com.example.asisten_pribadi/connectivity_check',
  );
  static const EventChannel _eventChannel = EventChannel(
    'com.example.asisten_pribadi/connectivity',
  );

  bool get _isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<bool> isOnline() async {
    if (!_isAndroidNative) return true;
    try {
      final result = await _methodChannel.invokeMethod<bool>('isConnected');
      return result ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  @override
  Stream<bool> get onlineStatusStream {
    if (!_isAndroidNative) {
      return const Stream<bool>.empty();
    }
    return _eventChannel
        .receiveBroadcastStream()
        .map((event) => event == true)
        .handleError((_) {
          // Ignore MissingPluginException in non-native/widget-test environments.
        });
  }
}
