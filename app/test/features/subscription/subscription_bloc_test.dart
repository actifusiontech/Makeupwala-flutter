import 'package:flutter_test/flutter_test.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:app/core/config/env.dart';
import 'package:app/features/subscription/bloc/subscription_bloc.dart';
import 'package:app/features/subscription/data/subscription_repository.dart';
import 'package:app/features/corporate/presentation/screens/corporate_landing_screen.dart';
import 'package:app/features/corporate/presentation/screens/corporate_onboarding_screen.dart';
import 'package:app/features/education/presentation/screens/classroom_screen.dart';

class MockSubscriptionRepository extends Mock
    implements SubscriptionRepository {}

class MockRazorpay extends Mock implements Razorpay {}

void main() {
  group('Env & screen compilation regression', () {
    test('Env.apiBaseUrl works without dotenv initialized and has no trailing slash', () {
      expect(Env.apiBaseUrl, isNotEmpty);
      expect(Env.apiBaseUrl.endsWith('/'), isFalse);
      expect(Env.apiBaseUrl, isNot(contains('api.makeupwallah.com')));
      expect(Env.apiBaseUrl, isNot(contains('devtunnels.ms')));
    });

    test('fixed screens can be instantiated', () {
      expect(const CorporateOnboardingScreen(), isNotNull);
      expect(const CorporateLandingScreen(), isNotNull);
      expect(const ClassroomScreen(), isNotNull);
    });
  });

  group('SubscriptionBloc razorpay key & prefill hardening', () {
    late MockSubscriptionRepository repository;
    late MockRazorpay razorpay;

    setUp(() {
      repository = MockSubscriptionRepository();
      razorpay = MockRazorpay();
      when(() => razorpay.on(any(), any())).thenReturn(null);
    });

    blocTest<SubscriptionBloc, SubscriptionState>(
      'subscribe fails closed when razorpay_key is missing',
      build: () {
        when(() => repository.initiateSubscription('pro')).thenAnswer(
          (_) async => {'id': 'order_123', 'amount': 49900},
        );
        return SubscriptionBloc(
          repository: repository,
          razorpay: razorpay,
        );
      },
      act: (bloc) => bloc.add(const SubscriptionEvent.subscribe(planCode: 'pro')),
      expect: () => [
        const SubscriptionState(isLoading: true),
        predicate<SubscriptionState>(
          (s) =>
              !s.isLoading &&
              s.error != null &&
              s.error!.contains('Payment gateway key missing'),
        ),
      ],
      verify: (_) {
        verifyNever(() => razorpay.open(any()));
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'upgrade fails closed when razorpay_key is empty',
      build: () {
        when(() => repository.upgradeSubscription('studio')).thenAnswer(
          (_) async => {'id': 'order_456', 'amount': 99900, 'razorpay_key': '  '},
        );
        return SubscriptionBloc(
          repository: repository,
          razorpay: razorpay,
        );
      },
      act: (bloc) => bloc.add(
        const SubscriptionEvent.upgradeSubscription(planCode: 'studio'),
      ),
      expect: () => [
        const SubscriptionState(isLoading: true),
        predicate<SubscriptionState>(
          (s) =>
              !s.isLoading &&
              s.error != null &&
              s.error!.contains('Payment gateway key missing'),
        ),
      ],
      verify: (_) {
        verifyNever(() => razorpay.open(any()));
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'subscribe uses backend key and omits empty prefill',
      build: () {
        when(() => repository.initiateSubscription('pro')).thenAnswer(
          (_) async => {
            'id': 'order_789',
            'amount': 49900,
            'razorpay_key': 'server_supplied_key',
          },
        );
        return SubscriptionBloc(
          repository: repository,
          razorpay: razorpay,
        );
      },
      act: (bloc) => bloc.add(const SubscriptionEvent.subscribe(planCode: 'pro')),
      expect: () => [const SubscriptionState(isLoading: true)],
      verify: (_) {
        final captured = verify(() => razorpay.open(captureAny())).captured.single
            as Map<String, dynamic>;
        expect(captured['key'], 'server_supplied_key');
        expect(captured['order_id'], 'order_789');
        expect(captured['amount'], 49900);
        expect(captured.containsKey('prefill'), isFalse);
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'subscribe includes authenticated user contact and email in prefill',
      build: () {
        when(() => repository.initiateSubscription('pro')).thenAnswer(
          (_) async => {
            'id': 'order_999',
            'amount': 49900,
            'razorpay_key': 'server_supplied_key',
          },
        );
        return SubscriptionBloc(
          repository: repository,
          razorpay: razorpay,
          userContact: '+919900112233',
          userEmail: 'artist@makeupwallah.com',
        );
      },
      act: (bloc) => bloc.add(const SubscriptionEvent.subscribe(planCode: 'pro')),
      expect: () => [const SubscriptionState(isLoading: true)],
      verify: (_) {
        final captured = verify(() => razorpay.open(captureAny())).captured.single
            as Map<String, dynamic>;
        expect(captured['prefill'], {
          'contact': '+919900112233',
          'email': 'artist@makeupwallah.com',
        });
      },
    );
  });
}
