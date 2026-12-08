import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:lm_app/src/config.dart';
import 'package:lm_core/lm_core.dart';

/// Computes routes. Which engine answers (a server, or one day an engine on
/// the device) is hidden behind this.
abstract interface class RouteEngine {
  Future<RouteResult> route({
    required GeoPoint from,
    required GeoPoint to,
    required TravelMode mode,
  });
}

/// A Valhalla server reached over HTTP.
///
/// The address is not fixed in the code: it comes from the build or from
/// the settings. With none set every request answers
/// [RouteFailure.noEngine]. What leaves the device: the two end points and
/// the travel mode.
class ValhallaHttpEngine implements RouteEngine {
  ValhallaHttpEngine(
    this._client, {
    required this._endpoint,
    required bool sendUserAgent,
  }) : _headers = {
         'Content-Type': 'application/json',
         'Accept': 'application/json',
         if (sendUserAgent) 'User-Agent': AppConfig.userAgent,
       };

  static const Duration timeout = Duration(seconds: 20);

  final http.Client _client;
  final Uri? Function() _endpoint;
  final Map<String, String> _headers;

  @override
  Future<RouteResult> route({
    required GeoPoint from,
    required GeoPoint to,
    required TravelMode mode,
  }) async {
    final base = _endpoint();
    if (base == null) return const RouteNotFound(RouteFailure.noEngine);
    final path = base.path.endsWith('/') ? base.path : '${base.path}/';
    final http.Response response;
    try {
      response = await _client
          .post(
            base.replace(path: '${path}route'),
            headers: _headers,
            body: Valhalla.requestBody(from: from, to: to, mode: mode),
          )
          .timeout(timeout);
    } on TimeoutException {
      return const RouteNotFound(RouteFailure.timeout);
    } on Object {
      return const RouteNotFound(RouteFailure.offline);
    }
    final String body;
    try {
      body = utf8.decode(response.bodyBytes);
    } on FormatException {
      return const RouteNotFound(RouteFailure.unknown);
    }
    return Valhalla.parseResponse(
      statusCode: response.statusCode,
      body: body,
      mode: mode,
    );
  }
}
