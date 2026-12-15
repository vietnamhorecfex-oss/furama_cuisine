import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'member.dart';
import 'util.dart';

/*
 * The app's one piece of shared state: the language, the content the web
 * serves for it, the tab and the Explore filters, and the bookings made on
 * this phone. A booking needs no account (as on the web), so "My bookings" is
 * what this device sent, without the guest's own details. The member card,
 * for those who want one, is member.dart's.
 */
class AppState extends ChangeNotifier {
  late SharedPreferences _prefs;
  String lang = 'vi';
  bool welcomed = false;
  Json? content;
  Object? loadError;
  int tab = 0;
  bool newsStories = false; // the News tab shows the stories, not the offers
  int _loads = 0;
  String? cuisineFilter;
  String? destFilter;
  List<Json> bookings = [];

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    lang = _prefs.getString('lang') ?? 'vi';
    welcomed = _prefs.getBool('welcomed') ?? false;
    bookings = (_prefs.getStringList('bookings') ?? [])
        .map((s) => jsonDecode(s) as Json)
        .toList();
    member.init(_prefs);
    reload();
  }

  /// Only the latest request may set the content: languages can be tapped faster than they load.
  Future<void> reload() async {
    final mine = ++_loads;
    loadError = null;
    notifyListeners();
    try {
      final loaded = await loadContent(lang);
      if (mine != _loads) return;
      content = loaded;
    } catch (e) {
      if (mine != _loads) return;
      loadError = e;
    }
    notifyListeners();
  }

  Future<void> setLang(String code) async {
    if (code == lang) return;
    lang = code;
    await _prefs.setString('lang', code);
    await reload();
  }

  Future<void> welcome() async {
    welcomed = true;
    await _prefs.setBool('welcomed', true);
  }

  void goTab(int i, {String? cuisine, String? dest, bool stories = false}) {
    tab = i;
    if (i == 2) newsStories = stories;
    if (i == 3) member.refresh();
    if (i == 1) {
      cuisineFilter = cuisine;
      destFilter = dest;
    }
    notifyListeners();
  }

  void setFilters({String? cuisine, String? dest}) {
    cuisineFilter = cuisine;
    destFilter = dest;
    notifyListeners();
  }

  /// Keeps what the guest needs to find the booking again: no name, phone or email.
  Future<void> saveBooking(Json booking) async {
    bookings = [booking, ...bookings];
    await _prefs.setStringList('bookings', bookings.map(jsonEncode).toList());
    notifyListeners();
  }

  List<Json> _list(String key) =>
      ((content?[key] as List?) ?? const []).cast<Json>();
  List<Json> get restaurants => _list('restaurants');
  List<Json> get destinations => _list('destinations');
  List<Json> get cuisines => _list('cuisines');
  List<Json> get offers => _list('offers');
  List<Json> get stories => _list('stories');
  List<Json> get experiences => _list('experiences');

  /// The member programme {channels, consent, tiers}, or null while it is switched off: then the app shows no sign of it.
  Json? get members => content?['members'] as Json?;
  Json get policy => (content?['policy'] as Json?) ?? const {};

  Json? restaurant(String? id) =>
      restaurants.where((r) => r['id'] == id).firstOrNull;
  Json? destination(String? id) =>
      destinations.where((d) => d['id'] == id).firstOrNull;

  /// The web's copy for a booking failure (CMS-editable), its placeholders filled.
  String errorText(String code, [Map<String, Object?> params = const {}]) {
    final errors = (content?['errors'] as Json?) ?? const {};
    final text = (errors[code] ?? errors['unknown'] ?? code) as String;
    return fill(text, {...?(content?['errorParams'] as Json?), ...params});
  }
}

final app = AppState();
