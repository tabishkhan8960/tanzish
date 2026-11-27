import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/constants/supabase_tables.dart';
import '../../../shared/models/profile.dart';
import '../../../shared/repositories/cart_repository.dart';

class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  GoTrueClient get _auth => _client.auth;

  Stream<AuthState> get authStateChanges => _auth.onAuthStateChange;

  User? get currentUser => _auth.currentUser;

  /// Visitors browse without an account: give them a silent guest
  /// (anonymous) session so cart and wishlist work. They choose guest, log
  /// in, or sign up only at checkout.
  Future<void> ensureSession() async {
    if (_auth.currentUser != null) return;
    try {
      await _auth.signInAnonymously();
    } catch (e) {
      debugPrint('Guest session failed: $e');
    }
  }

  Future<AuthResponse> signIn({required String email, required String password}) {
    return _keepingGuestCart(() => _auth.signInWithPassword(email: email, password: password));
  }

  /// Runs a log-in/sign-up and copies the guest's cart into the account it
  /// switches to, so a shopper who logs in at checkout keeps their items.
  Future<T> _keepingGuestCart<T>(Future<T> Function() action) async {
    final guest = _auth.currentUser;
    var items = const <Map<String, dynamic>>[];
    if (guest != null && guest.isAnonymous) {
      try {
        items = await _client.from(SupabaseTables.cart).select('product_id, variant_attributes, quantity').eq('user_id', guest.id);
      } catch (e) {
        debugPrint('Could not read guest cart: $e');
      }
    }
    final result = await action();
    final user = _auth.currentUser;
    if (items.isNotEmpty && user != null && user.id != guest?.id) {
      final cart = CartRepository(_client);
      for (final item in items) {
        try {
          await cart.addOrIncrement(
            userId: user.id,
            productId: item['product_id'] as String,
            variantAttributes: Map<String, dynamic>.from((item['variant_attributes'] as Map?) ?? const {}),
            quantity: item['quantity'] as int,
          );
        } catch (e) {
          debugPrint('Could not move cart item: $e');
        }
      }
    }
    return result;
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) {
    return _keepingGuestCart(() => _auth.signUp(
          email: email,
          password: password,
          data: {'full_name': fullName},
        ));
  }

  /// Signs in as a guest (Supabase anonymous user). The guest gets a real
  /// user id, so cart/addresses/orders work through the same RLS policies.
  Future<AuthResponse> signInAsGuest() => _auth.signInAnonymously();

  bool get isGuest => _auth.currentUser?.isAnonymous ?? false;

  /// Saves a guest's contact details collected at checkout: name/phone on
  /// their profile row, email in user metadata (setting the real auth email
  /// would trigger a confirmation email).
  Future<void> saveGuestDetails({
    required String userId,
    required String fullName,
    required String phone,
    required String email,
  }) async {
    await _auth.updateUser(UserAttributes(data: {'full_name': fullName, 'phone': phone, 'contact_email': email}));
    await updateProfile(userId, {'full_name': fullName, 'phone': phone});
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _auth.resetPasswordForEmail(email);
  }

  /// Signs out and drops back to a fresh guest session, so the shop stays
  /// browsable.
  Future<void> signOut() async {
    await _auth.signOut();
    await ensureSession();
  }

  Future<Profile> fetchProfile(String userId) async {
    final row = await _client.from(SupabaseTables.profiles).select().eq('id', userId).single();
    return Profile.fromJson(row);
  }

  Future<Profile> updateProfile(String userId, Map<String, dynamic> patch) async {
    final row = await _client
        .from(SupabaseTables.profiles)
        .update(patch)
        .eq('id', userId)
        .select()
        .single();
    return Profile.fromJson(row);
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(SupabaseConfig.client);
});
