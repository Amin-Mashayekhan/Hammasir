import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:lm_app/src/config.dart';
import 'package:lm_core/lm_core.dart';
import 'package:meta/meta.dart';

/// A place found by search or picked on the map.
@immutable
class Place {
  const Place({required this.name, required this.point, this.detail = ''});

  final String name;

  /// Street, district, city ... in one line; may be empty.
  final String detail;
  final GeoPoint point;
}

/// Why a search gave no list. Each has its own sentence on screen; "found
/// nothing" is not a failure and has its own sentence too.
enum SearchFailure {
  /// The service could not be reached at all.
  offline,

  /// It did not answer in time.
  timeout,

  /// It answered "too many requests" or is down.
  busy,

  /// It refuses this app or this network.
  refused,

  /// Its answer could not be understood.
  unknown,
}

@immutable
sealed class SearchResult {
  const SearchResult();
}

class SearchFound extends SearchResult {
  const SearchFound(this.places);

  final List<Place> places;
}

class SearchFailed extends SearchResult {
  const SearchFailed(this.failure);

  final SearchFailure failure;
}

/// Finds places by text. What it sends leaves the device: the text, the
/// language and, when given, a point to prefer results near.
abstract interface class PlaceSearch {
  Future<SearchResult> search(
    String query, {
    required String languageCode,
    GeoPoint? near,
  });
}

/// The shared HTTP part of the two search services.
abstract class _HttpPlaceSearch implements PlaceSearch {
  _HttpPlaceSearch(http.Client client, {required bool sendUserAgent})
    : _client = client,
      _headers = {
        'Accept': 'application/json',
        if (sendUserAgent) 'User-Agent': AppConfig.userAgent,
      };

  static const Duration timeout = Duration(seconds: 10);
  static const int limit = 8;

  final http.Client _client;
  final Map<String, String> _headers;

  Uri uriFor(String query, String languageCode, GeoPoint? near);

  /// Turns a decoded answer into places. Throws [FormatException] when the
  /// answer has another shape.
  List<Place> placesOf(Object? json);

  @override
  Future<SearchResult> search(
    String query, {
    required String languageCode,
    GeoPoint? near,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .get(uriFor(query, languageCode, near), headers: _headers)
          .timeout(timeout);
    } on TimeoutException {
      return const SearchFailed(SearchFailure.timeout);
    } on Object {
      // No route to the host, name not found, connection cut ...
      return const SearchFailed(SearchFailure.offline);
    }
    switch (response.statusCode) {
      case 200:
        break;
      case 403:
        return const SearchFailed(SearchFailure.refused);
      case 429 || 502 || 503 || 504:
        return const SearchFailed(SearchFailure.busy);
      default:
        return const SearchFailed(SearchFailure.unknown);
    }
    try {
      return SearchFound(placesOf(jsonDecode(utf8.decode(response.bodyBytes))));
    } on FormatException {
      return const SearchFailed(SearchFailure.unknown);
    }
  }
}

/// Photon (photon.komoot.io): made for search while typing.
class PhotonSearch extends _HttpPlaceSearch {
  PhotonSearch(super.client, {required super.sendUserAgent, Uri? endpoint})
    : _endpoint = endpoint ?? AppConfig.photonUrl;

  final Uri _endpoint;

  /// Photon has names in these languages only; for any other it returns
  /// the local name, which in Iran is the Persian one.
  static const Set<String> _languages = {'en', 'de', 'fr'};

  @override
  Uri uriFor(String query, String languageCode, GeoPoint? near) =>
      _endpoint.replace(
        queryParameters: {
          'q': query,
          'limit': '${_HttpPlaceSearch.limit}',
          if (_languages.contains(languageCode)) 'lang': languageCode,
          if (near != null) 'lat': near.lat.toStringAsFixed(3),
          if (near != null) 'lon': near.lon.toStringAsFixed(3),
        },
      );

  @override
  List<Place> placesOf(Object? json) {
    final features = json is Map<String, dynamic> ? json['features'] : null;
    if (features is! List) throw const FormatException('features');
    final places = <Place>[];
    for (final feature in features) {
      if (feature is! Map<String, dynamic>) continue;
      final geometry = feature['geometry'];
      final properties = feature['properties'];
      final coordinates = geometry is Map<String, dynamic>
          ? geometry['coordinates']
          : null;
      if (coordinates is! List || coordinates.length < 2) continue;
      if (properties is! Map<String, dynamic>) continue;
      final lon = coordinates[0];
      final lat = coordinates[1];
      if (lat is! num || lon is! num) continue;
      final point = GeoPoint(lat.toDouble(), lon.toDouble());
      if (!point.isValid) continue;

      String? text(String field) {
        final value = properties[field];
        return value is String && value.trim().isNotEmpty ? value.trim() : null;
      }

      final street = text('street');
      final number = text('housenumber');
      final address = street == null
          ? null
          : (number == null ? street : '$street $number');
      final name = text('name') ?? address;
      if (name == null) continue;
      final parts = <String>[];
      for (final part in [
        address,
        text('district'),
        text('city'),
        text('state'),
        text('country'),
      ]) {
        if (part != null && part != name && !parts.contains(part)) {
          parts.add(part);
        }
      }
      places.add(Place(name: name, detail: parts.join('، '), point: point));
    }
    return places;
  }
}

/// Nominatim (nominatim.openstreetmap.org). Its usage policy allows one
/// request a second and forbids search-as-you-type, so the app calls it
/// only when the user presses "search" and Photon did not answer.
class NominatimSearch extends _HttpPlaceSearch {
  NominatimSearch(super.client, {required super.sendUserAgent, Uri? endpoint})
    : _endpoint = endpoint ?? AppConfig.nominatimUrl;

  final Uri _endpoint;

  @override
  Uri uriFor(String query, String languageCode, GeoPoint? near) =>
      _endpoint.replace(
        queryParameters: {
          'q': query,
          'format': 'jsonv2',
          'limit': '${_HttpPlaceSearch.limit}',
          'accept-language': languageCode,
        },
      );

  @override
  List<Place> placesOf(Object? json) {
    if (json is! List) throw const FormatException('list');
    final places = <Place>[];
    for (final item in json) {
      if (item is! Map<String, dynamic>) continue;
      final lat = double.tryParse('${item['lat']}');
      final lon = double.tryParse('${item['lon']}');
      final display = item['display_name'];
      if (lat == null || lon == null || display is! String) continue;
      final point = GeoPoint(lat, lon);
      if (!point.isValid) continue;
      final parts = display
          .split(',')
          .map((p) => p.trim())
          .where((p) => p.isNotEmpty)
          .toList();
      if (parts.isEmpty) continue;
      final given = item['name'];
      final name = given is String && given.trim().isNotEmpty
          ? given.trim()
          : parts.first;
      places.add(
        Place(
          name: name,
          detail: parts.where((p) => p != name).join('، '),
          point: point,
        ),
      );
    }
    return places;
  }
}
