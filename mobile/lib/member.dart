import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'state.dart';

/*
 * The member card of whoever is signed in on this phone. The last card read
 * is kept, so its QR opens without a network. No password: a one-time code,
 * then a token that stays here.
 * shortcut: token and card sit in shared_preferences (private to the app, not encrypted), move them to the
 * phone's key store if the card ever holds more than a name, a contact and visits.
 */
class Member extends ChangeNotifier {
  late SharedPreferences _prefs;
  String? _token;

  /// GET /api/app/member: code, name, email, phone, visits, tier, next, tiers, rewards, history, points.
  Json? card;

  bool get signedIn => card != null;

  void init(SharedPreferences prefs) {
    _prefs = prefs;
    _token = prefs.getString('member_token');
    final kept = prefs.getString('member_card');
    card = _token == null || kept == null ? null : jsonDecode(kept) as Json;
    refresh();
  }

  Future<void> _keep(String token, Json fresh) async {
    _token = token;
    card = fresh;
    notifyListeners();
    await _prefs.setString('member_token', token);
    await _prefs.setString('member_card', jsonEncode(fresh));
  }

  Future<void> _forget() async {
    _token = null;
    card = null;
    notifyListeners();
    await _prefs.remove('member_token');
    await _prefs.remove('member_card');
  }

  /// The card as it is now. Without a network, or while the programme is off, the kept one stays.
  Future<void> refresh() async {
    final token = _token;
    if (token == null) return;
    try {
      final fresh = await memberCall('GET', '', token: token);
      if (_token == token) await _keep(token, fresh);
    } on ApiError catch (e) {
      if (e.status == 401 && _token == token) await _forget();
    } catch (_) {
      // Offline: the kept card still opens.
    }
  }

  Future<void> requestCode(String channel, String to) => memberCall(
    'POST',
    '/code',
    body: {'channel': channel, 'to': to, 'lang': app.lang},
  );

  /// Throws ApiError `profile_needed` for a newcomer: the same code then comes again with [profile].
  Future<void> signIn(
    String channel,
    String to,
    String code, [
    Json? profile,
  ]) async {
    final answer = await memberCall(
      'POST',
      '/session',
      body: {
        'channel': channel,
        'to': to,
        'lang': app.lang,
        'code': code,
        if (profile != null)
          'profile': {
            ...profile,
            'consent': true,
            'consentVersion': app.policy['version'],
            'consentLocale': app.policy['locale'],
          },
      },
    );
    await _keep(answer['token'] as String, answer['card'] as Json);
  }

  Future<void> update(String name, String phone) async {
    final token = _token!;
    await _keep(
      token,
      await memberCall(
        'PATCH',
        '',
        token: token,
        body: {'name': name, 'phone': phone},
      ),
    );
  }

  /// This phone forgets the card at once; the server ends the session when it can be reached.
  Future<void> signOut() async {
    final token = _token;
    await _forget();
    try {
      await memberCall('DELETE', '/session', token: token);
    } catch (_) {}
  }

  /// Throws when the server did not erase the member: the card then stays.
  Future<void> erase() async {
    await memberCall('DELETE', '', token: _token);
    await _forget();
  }

  List<Json> _list(String key) =>
      ((card?[key] as List?) ?? const []).cast<Json>();
  List<Json> get tiers => _list('tiers');

  /// balance, expiring, expiringOn, bills; a card kept from before points has none.
  Json get points =>
      (card?['points'] as Json?) ??
      const {'balance': 0, 'expiring': 0, 'bills': []};

  /// The bills that earned points, newest first; one staff took back is not the guest's to see.
  List<Json> get bills => ((points['bills'] as List?) ?? const [])
      .cast<Json>()
      .where((b) => b['revoked'] != true)
      .toList();
  List<Json> get history => _list('history');

  /// The gifts still to enjoy.
  List<Json> get gifts =>
      _list('rewards')
          .where((r) => r['redeemedOn'] == null && r['expired'] != true)
          .toList();

  int get tierIndex =>
      tiers.indexWhere((x) => x['id'] == (card!['tier'] as Json)['id']);
}

final member = Member();

/// A gift in the guest's language: Vietnamese, or English for every other.
String? giftOf(Json x) => x[app.lang == 'vi' ? 'giftVi' : 'giftEn'] as String?;
