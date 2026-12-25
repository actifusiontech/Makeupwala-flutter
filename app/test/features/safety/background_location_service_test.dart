import 'dart:convert';
import 'dart:typed_data';

import 'package:app/features/safety/domain/background_location_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mocktail/mocktail.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class _RecordingAdapter implements HttpClientAdapter {
  RequestOptions? lastRequest;
  int callCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    callCount++;
    lastRequest = options;
    return ResponseBody.fromString(
      jsonEncode({'status': 'ok'}),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Position _fakePosition() {
  return Position(
    longitude: 77.2090,
    latitude: 28.6139,
    timestamp: DateTime.utc(2026, 12, 25, 18, 0),
    accuracy: 5.0,
    altitude: 0.0,
    altitudeAccuracy: 0.0,
    heading: 0.0,
    headingAccuracy: 0.0,
    speed: 0.0,
    speedAccuracy: 0.0,
  );
}

void main() {
  late MockFlutterSecureStorage storage;
  late Dio dio;
  late _RecordingAdapter adapter;

  setUp(() {
    storage = MockFlutterSecureStorage();
    adapter = _RecordingAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://example.invalid/api/v1/makeupwala'))
      ..httpClientAdapter = adapter;
  });

  test('fails closed and skips GPS/HTTP when auth_token is missing', () async {
    when(() => storage.read(key: 'auth_token')).thenAnswer((_) async => null);
    var gpsCalled = false;

    final sent = await sendAuthenticatedLocation(
      dio: dio,
      secureStorage: storage,
      getPosition: () async {
        gpsCalled = true;
        return _fakePosition();
      },
    );

    expect(sent, isFalse);
    expect(gpsCalled, isFalse);
    expect(adapter.callCount, 0);
  });

  test('fails closed when auth_token is blank whitespace', () async {
    when(() => storage.read(key: 'auth_token')).thenAnswer((_) async => '   ');

    final sent = await sendAuthenticatedLocation(
      dio: dio,
      secureStorage: storage,
      getPosition: () async => _fakePosition(),
    );

    expect(sent, isFalse);
    expect(adapter.callCount, 0);
  });

  test('attaches Bearer JWT header when authenticated', () async {
    when(() => storage.read(key: 'auth_token'))
        .thenAnswer((_) async => 'jwt-token-value');

    final sent = await sendAuthenticatedLocation(
      dio: dio,
      secureStorage: storage,
      getPosition: () async => _fakePosition(),
    );

    expect(sent, isTrue);
    expect(adapter.callCount, 1);
    expect(adapter.lastRequest?.path, '/safety/location');
    expect(
      adapter.lastRequest?.headers['Authorization'],
      'Bearer jwt-token-value',
    );
  });
}
