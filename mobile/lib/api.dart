import 'dart:convert';

import 'package:http/http.dart' as http;

/// The web app's origin. For a local `next dev` from the Android emulator:
/// flutter run --dart-define=API_BASE=http://10.0.2.2:3000
const apiBase = String.fromEnvironment(
  'API_BASE',
  defaultValue: 'https://furama-cuisine.vercel.app',
);

typedef Json = Map<String, dynamic>;

class ApiError implements Exception {
  ApiError(this.status, this.code);
  final int status;
  final String? code;
  @override
  String toString() => 'ApiError($status, $code)';
}

/// A Media's address; the static files come as /assets/…, relative to the site.
String? mediaUrl(Object? media) {
  final url = (media as Json?)?['url'] as String?;
  if (url == null) return null;
  return url.startsWith('/') ? '$apiBase$url' : url;
}

/// A link the content gives as a site path (a story's href) made absolute.
String siteUrl(String href) => href.startsWith('/') ? '$apiBase$href' : href;

Future<Json> _get(String path, Map<String, String> query) async {
  final res = await http
      .get(Uri.parse('$apiBase$path').replace(queryParameters: query))
      .timeout(const Duration(seconds: 20));
  final body = jsonDecode(utf8.decode(res.bodyBytes));
  if (res.statusCode != 200) {
    throw ApiError(
      res.statusCode,
      body is Map ? body['error'] as String? : null,
    );
  }
  return body as Json;
}

/// GET /api/app/content: restaurants, destinations, cuisines, offers, stories, experiences, error copy, policy.
Future<Json> loadContent(String lang) =>
    _get('/api/app/content', {'lang': lang});

/// GET /api/app/restaurant: one restaurant page (only for those with hasDetailPage).
Future<Json> loadRestaurant(String slug, String lang) =>
    _get('/api/app/restaurant', {'slug': slug, 'lang': lang});

/// GET /api/availability, the calendar: today, maxParty, groupPhone, days[{date, state}].
Future<Json> loadCalendar(String restaurant, String lang) =>
    _get('/api/availability', {'restaurant': restaurant, 'lang': lang});

/// GET /api/availability, one day: periods[{meal, closed, reason?, slots[{time, left, bookable, block?}]}].
Future<Json> loadDay(String restaurant, String date, int guests, String lang) =>
    _get('/api/availability', {
      'restaurant': restaurant,
      'date': date,
      'guests': '$guests',
      'lang': lang,
    });

/// POST /api/app/chat: the conversation, the guest's question last; {reply, restaurants: [id]}.
Future<Json> askAssistant(String lang, List<Json> turns) async {
  final res = await http
      .post(
        Uri.parse('$apiBase/api/app/chat'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'lang': lang, 'turns': turns}),
      )
      .timeout(const Duration(seconds: 18));
  if (res.statusCode == 404) throw ApiError(404, null);
  final body = jsonDecode(utf8.decode(res.bodyBytes)) as Json;
  if (res.statusCode != 200) {
    throw ApiError(res.statusCode, body['error'] as String?);
  }
  return body;
}

/// The member's card (app/api/app/member/*): the answer, or an ApiError with the server's short code.
Future<Json> memberCall(
  String method,
  String path, {
  String? token,
  Json? body,
}) async {
  final req = http.Request(method, Uri.parse('$apiBase/api/app/member$path'));
  if (token != null) req.headers['authorization'] = 'Bearer $token';
  if (body != null) {
    req.headers['content-type'] = 'application/json';
    req.body = jsonEncode(body);
  }
  final client = http.Client();
  try {
    final res = await client
        .send(req)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 20));
    final answer = jsonDecode(utf8.decode(res.bodyBytes)) as Json;
    if (res.statusCode == 200) return answer;
    throw ApiError(res.statusCode, answer['error'] as String?);
  } finally {
    client.close();
  }
}

/// POST /api/reservations: {ok: true, data: {reference, date, status}} or {ok: false, code, params?}.
/// Never throws: a lost connection is the web's own `network` code.
Future<Json> submitBooking(Json body) async {
  try {
    final res = await http
        .post(
          Uri.parse('$apiBase/api/reservations'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    return decoded is Map && decoded.containsKey('ok')
        ? decoded as Json
        : {'ok': false, 'code': 'unknown'};
  } catch (_) {
    return {'ok': false, 'code': 'network'};
  }
}
