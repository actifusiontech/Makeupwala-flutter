
import 'dart:async';
import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:app/core/config/env.dart';

const String _authTokenKey = 'auth_token';

/// Reads the persisted JWT and posts a single safety location ping.
/// Fails closed (returns false and sends no request) when unauthenticated.
Future<bool> sendAuthenticatedLocation({
  required Dio dio,
  required FlutterSecureStorage secureStorage,
  required Future<Position> Function() getPosition,
}) async {
  final rawToken = await secureStorage.read(key: _authTokenKey);
  final token = rawToken?.trim();
  if (token == null || token.isEmpty) {
    return false;
  }

  final position = await getPosition();
  await dio.post(
    '/safety/location',
    data: {
      'lat': position.latitude,
      'lng': position.longitude,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    },
    options: Options(
      headers: {'Authorization': 'Bearer $token'},
    ),
  );
  return true;
}

// Entry point for the background service
@pragma('vm:entry-point')
Future<bool> onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  // Create a separate Dio instance for the background isolate using Env/dart-define
  final dio = Dio(BaseOptions(
    baseUrl: Env.apiBaseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 20),
    sendTimeout: const Duration(seconds: 10),
  ));
  const secureStorage = FlutterSecureStorage();

  if (service is AndroidServiceInstance) {
    service.on('setAsForeground').listen((event) {
      service.setAsForegroundService();
    });
    service.on('setAsBackground').listen((event) {
      service.setAsBackgroundService();
    });
  }

  service.on('stopService').listen((event) {
    service.stopSelf();
  });

  // Location tracking loop
  Timer.periodic(const Duration(seconds: 30), (timer) async {
    if (service is AndroidServiceInstance) {
      if (await service.isForegroundService()) {
        service.setForegroundNotificationInfo(
          title: "Makeupwala Safety Shield",
          content: "Active Location Tracking Enabled",
        );
      }
    }

    try {
      final sent = await sendAuthenticatedLocation(
        dio: dio,
        secureStorage: secureStorage,
        getPosition: () => Geolocator.getCurrentPosition(),
      );
      if (!sent && kDebugMode) {
        debugPrint('Skipping safety location ping: unauthenticated');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Safety location update failed');
      }
    }
  });
  return true;
}

Future<void> initializeBackgroundService() async {
  final service = FlutterBackgroundService();
  
  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: false,
      isForegroundMode: true,
      notificationChannelId: 'safety_service', 
      initialNotificationTitle: 'Safety Service',
      initialNotificationContent: 'Initializing...',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onStart,
      onBackground: onStart, // Requires specialized setup for iOS bg tasks
    ),
  );
}
