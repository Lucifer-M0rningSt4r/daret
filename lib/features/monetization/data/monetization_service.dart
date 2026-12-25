import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../../../core/constants/app_config.dart';

class SubscriptionState {
  const SubscriptionState({
    this.isPremium = false,
    this.activeProductId,
    this.isLoading = false,
    this.error,
  });

  final bool isPremium;
  final String? activeProductId;
  final bool isLoading;
  final String? error;

  SubscriptionState copyWith({
    bool? isPremium,
    String? activeProductId,
    bool? isLoading,
    String? error,
  }) {
    return SubscriptionState(
      isPremium: isPremium ?? this.isPremium,
      activeProductId: activeProductId ?? this.activeProductId,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

final subscriptionProvider =
    StateNotifierProvider<MonetizationNotifier, SubscriptionState>((ref) {
  return MonetizationNotifier();
});

final isPremiumProvider = Provider<bool>((ref) {
  return ref.watch(subscriptionProvider).isPremium;
});

/// Manages Google Play Billing subscriptions in test mode by default.
/// Never deletes user data when a subscription expires.
class MonetizationNotifier extends StateNotifier<SubscriptionState> {
  MonetizationNotifier() : super(const SubscriptionState()) {
    _init();
  }

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  Future<void> _init() async {
    try {
      final available = await _iap.isAvailable();
      if (!available) return;
      _purchaseSub = _iap.purchaseStream.listen(_handlePurchases);
    } catch (_) {
      // Safe fallback in environments without Google Play Services
    }
  }

  Future<void> purchaseSubscription(String productId) async {
    state = state.copyWith(isLoading: true, error: null);
    if (!AppConfig.enableLiveMonetization) {
      // Test-mode entitlement simulation without real billing charges
      await Future<void>.delayed(const Duration(milliseconds: 400));
      state = state.copyWith(
        isPremium: true,
        activeProductId: productId,
        isLoading: false,
      );
      return;
    }

    try {
      final response = await _iap.queryProductDetails({productId});
      if (response.productDetails.isEmpty) {
        state = state.copyWith(isLoading: false, error: 'Product not found');
        return;
      }
      final param = PurchaseParam(productDetails: response.productDetails.first);
      await _iap.buyNonConsumable(purchaseParam: param);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> restorePurchases() async {
    state = state.copyWith(isLoading: true);
    try {
      await _iap.restorePurchases();
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  void _handlePurchases(List<PurchaseDetails> purchases) {
    for (final p in purchases) {
      if (p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored) {
        state = state.copyWith(
          isPremium: true,
          activeProductId: p.productID,
          isLoading: false,
        );
      }
      if (p.pendingCompletePurchase) {
        _iap.completePurchase(p);
      }
    }
  }

  @override
  void dispose() {
    _purchaseSub?.cancel();
    super.dispose();
  }
}
