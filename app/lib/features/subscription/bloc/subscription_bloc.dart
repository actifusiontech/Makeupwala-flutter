import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import '../data/subscription_repository.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

part 'subscription_event.dart';
part 'subscription_state.dart';
part 'subscription_bloc.freezed.dart';

class SubscriptionBloc extends Bloc<SubscriptionEvent, SubscriptionState> {
  final SubscriptionRepository _repository;
  final String? _userContact;
  final String? _userEmail;
  late final Razorpay _razorpay;

  SubscriptionBloc({
    SubscriptionRepository? repository,
    String? userContact,
    String? userEmail,
    Razorpay? razorpay,
  })  : _repository = repository ?? SubscriptionRepository(),
        _userContact = userContact,
        _userEmail = userEmail,
        super(const SubscriptionState()) {
    _razorpay = razorpay ?? Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);

    on<SubscriptionEvent>((event, emit) async {
      await event.when(
        fetchPlans: () => _onFetchPlans(emit),
        fetchMySubscription: () => _onFetchMySubscription(emit),
        subscribe: (planCode) => _onSubscribe(planCode, emit),
        paymentSuccess: (paymentId, orderId, signature) => _onPaymentSuccess(paymentId, orderId, signature, emit),
        paymentFailure: (message) => _onPaymentFailure(message, emit),
        upgradeSubscription: (planCode) => _onUpgradeSubscription(planCode, emit),
        pauseSubscription: (reason) => _onPauseSubscription(reason, emit),
        resumeSubscription: () => _onResumeSubscription(emit),
        fetchHistory: () => _onFetchHistory(emit),
      );
    });
  }

  // ... (close method)

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    add(SubscriptionEvent.paymentSuccess(
      paymentId: response.paymentId!,
      orderId: response.orderId!,
      signature: response.signature!,
    ));
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    add(SubscriptionEvent.paymentFailure(message: response.message ?? 'Payment Failed'));
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    // Handle external wallet
  }

  // ... (fetchPlans and fetchMySubscription)

  Future<void> _onPaymentSuccess(String paymentId, String orderId, String signature, Emitter<SubscriptionState> emit) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      await _repository.confirmPayment(
        orderId: orderId,
        paymentId: paymentId,
        signature: signature,
      );
      emit(state.copyWith(isLoading: false, successMessage: 'Subscription activated successfully!'));
      add(const SubscriptionEvent.fetchMySubscription());
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: 'Confirmation failed: ${e.toString()}'));
    }
  }

  Future<void> _onPaymentFailure(String message, Emitter<SubscriptionState> emit) async {
    emit(state.copyWith(error: 'Payment failed: $message'));
  }

  // ... (fetchPlans and fetchMySubscription remain same)

  Future<void> _onFetchPlans(Emitter<SubscriptionState> emit) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      final plans = await _repository.getPlans();
      emit(state.copyWith(isLoading: false, plans: plans));
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: e.toString()));
    }
  }

  Future<void> _onFetchMySubscription(Emitter<SubscriptionState> emit) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      final subscription = await _repository.getMySubscription();
      emit(state.copyWith(isLoading: false, subscription: subscription));
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: e.toString()));
    }
  }

  Map<String, dynamic> _buildCheckoutOptions(
    Map<String, dynamic> order,
    String description,
  ) {
    final rawKey = order['razorpay_key'];
    final key = rawKey is String ? rawKey.trim() : '';
    if (key.isEmpty) {
      throw StateError('Payment gateway key missing from server response.');
    }

    final prefill = <String, String>{};
    final contact = _userContact?.trim();
    final email = _userEmail?.trim();
    if (contact != null && contact.isNotEmpty) {
      prefill['contact'] = contact;
    }
    if (email != null && email.isNotEmpty) {
      prefill['email'] = email;
    }

    return {
      'key': key,
      'amount': order['amount'],
      'name': 'MakeupWala',
      'description': description,
      'order_id': order['id'],
      if (prefill.isNotEmpty) 'prefill': prefill,
    };
  }

  Future<void> _onSubscribe(String planCode, Emitter<SubscriptionState> emit) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      // 1. Initiate
      final order = await _repository.initiateSubscription(planCode);

      // 2. Open Razorpay (fail closed if server omits razorpay_key)
      final options = _buildCheckoutOptions(order, 'Subscription Plan');

      _razorpay.open(options);
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: 'Initiation failed: ${e.toString()}'));
    }
  }

  Future<void> _onUpgradeSubscription(String planCode, Emitter<SubscriptionState> emit) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      final order = await _repository.upgradeSubscription(planCode);
      final options = _buildCheckoutOptions(order, 'Upgrade Plan');

      _razorpay.open(options);
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: 'Upgrade failed: ${e.toString()}'));
    }
  }

  Future<void> _onPauseSubscription(String reason, Emitter<SubscriptionState> emit) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      await _repository.pauseSubscription(reason);
      emit(state.copyWith(isLoading: false, successMessage: 'Subscription paused successfully'));
      add(const SubscriptionEvent.fetchMySubscription());
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: 'Pause failed: ${e.toString()}'));
    }
  }

  Future<void> _onResumeSubscription(Emitter<SubscriptionState> emit) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      await _repository.resumeSubscription();
      emit(state.copyWith(isLoading: false, successMessage: 'Subscription resumed successfully'));
      add(const SubscriptionEvent.fetchMySubscription());
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: 'Resume failed: ${e.toString()}'));
    }
  }

  Future<void> _onFetchHistory(Emitter<SubscriptionState> emit) async {
    try {
      final history = await _repository.fetchHistory();
      emit(state.copyWith(history: history));
    } catch (e) {
      // Don't emit error state for history load failure to avoid blocking UI
      // Just log it
      print('Failed to fetch history: $e');
    }
  }
}
