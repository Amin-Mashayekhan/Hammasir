import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_app/testing.dart';
import 'package:lm_core/lm_core.dart';

/// Answers shaped like the two services document them; written by hand,
/// not recorded.
const String photonAnswer = '''
{"type":"FeatureCollection","features":[
 {"type":"Feature","geometry":{"type":"Point","coordinates":[51.3380,35.6997]},
  "properties":{"name":"برج آزادی","street":"میدان آزادی","city":"تهران",
                "state":"استان تهران","country":"ایران","osm_key":"tourism"}},
 {"type":"Feature","geometry":{"type":"Point","coordinates":[51.41,35.72]},
  "properties":{"street":"خیابان فاطمی","housenumber":"12","city":"تهران"}},
 {"type":"Feature","geometry":{"type":"Point","coordinates":[999,35]},
  "properties":{"name":"broken"}},
 {"type":"Feature","geometry":{"type":"Point","coordinates":[51,35]},
  "properties":{}}
]}''';

const String nominatimAnswer = '''
[{"lat":"35.6997","lon":"51.3380","name":"برج آزادی",
  "display_name":"برج آزادی, میدان آزادی, تهران, ایران"},
 {"lat":"35.72","lon":"51.41","name":"",
  "display_name":"خیابان فاطمی, تهران"},
 {"lat":"x","lon":"51","display_name":"broken"}]''';

http.Response utf8Response(String body, int status) => http.Response.bytes(
  utf8.encode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('Photon', () {
    test('reads places and skips what it cannot use', () async {
      late http.Request seen;
      final search = PhotonSearch(
        MockClient((request) async {
          seen = request;
          return utf8Response(photonAnswer, 200);
        }),
        sendUserAgent: true,
      );
      final result = await search.search(
        'آزادی',
        languageCode: 'fa',
        near: const GeoPoint(35.689234, 51.389765),
      );

      final places = (result as SearchFound).places;
      expect(places, hasLength(2));
      expect(places[0].name, 'برج آزادی');
      expect(places[0].detail, 'میدان آزادی، تهران، استان تهران، ایران');
      expect(places[0].point, const GeoPoint(35.6997, 51.3380));
      expect(places[1].name, 'خیابان فاطمی 12');
      expect(places[1].detail, 'تهران');

      expect(seen.url.host, 'photon.komoot.io');
      expect(seen.url.queryParameters['q'], 'آزادی');
      expect(seen.url.queryParameters.containsKey('lang'), isFalse);
      // The point to search near is rounded: about 100 m, not the exact
      // position.
      expect(seen.url.queryParameters['lat'], '35.689');
      expect(seen.url.queryParameters['lon'], '51.390');
      expect(seen.headers['User-Agent'], AppConfig.userAgent);
    });

    test(
      'asks for English names in English; no own User-Agent in a browser',
      () async {
        late http.Request seen;
        final search = PhotonSearch(
          MockClient((request) async {
            seen = request;
            return utf8Response('{"features":[]}', 200);
          }),
          sendUserAgent: false,
        );
        final result = await search.search('azadi', languageCode: 'en');

        expect((result as SearchFound).places, isEmpty);
        expect(seen.url.queryParameters['lang'], 'en');
        expect(seen.url.queryParameters.containsKey('lat'), isFalse);
        expect(seen.headers.containsKey('User-Agent'), isFalse);
      },
    );

    test('asks for no language in Arabic, so places keep their local '
        'name', () async {
      // Photon has no Arabic names; the local name is the Arabic one in
      // Arab countries and the Persian one in Iran.
      late http.Request seen;
      await PhotonSearch(
        MockClient((request) async {
          seen = request;
          return utf8Response('{"features":[]}', 200);
        }),
        sendUserAgent: true,
      ).search('الرياض', languageCode: 'ar');
      expect(seen.url.queryParameters.containsKey('lang'), isFalse);
      expect(seen.url.queryParameters['q'], 'الرياض');
    });

    test('every kind of failure has its own value', () async {
      Future<SearchFailure> failureOf(MockClientHandler handler) async {
        final result = await PhotonSearch(
          MockClient(handler),
          sendUserAgent: true,
        ).search('tehran', languageCode: 'en');
        return (result as SearchFailed).failure;
      }

      expect(
        await failureOf((r) async => throw http.ClientException('down')),
        SearchFailure.offline,
      );
      expect(
        await failureOf((r) async => utf8Response('', 429)),
        SearchFailure.busy,
      );
      expect(
        await failureOf((r) async => utf8Response('', 503)),
        SearchFailure.busy,
      );
      expect(
        await failureOf((r) async => utf8Response('', 403)),
        SearchFailure.refused,
      );
      expect(
        await failureOf((r) async => utf8Response('', 500)),
        SearchFailure.unknown,
      );
      expect(
        await failureOf((r) async => utf8Response('<html>', 200)),
        SearchFailure.unknown,
      );
      expect(
        await failureOf((r) async => utf8Response('[]', 200)),
        SearchFailure.unknown,
      );
    });

    test('no answer in ten seconds is a timeout', () {
      fakeAsync((async) {
        SearchResult? result;
        unawaited(
          PhotonSearch(
            MockClient((r) => Completer<http.Response>().future),
            sendUserAgent: true,
          ).search('tehran', languageCode: 'en').then((r) => result = r),
        );
        async.elapse(const Duration(seconds: 9));
        expect(result, isNull);
        async.elapse(const Duration(seconds: 2));
        expect((result! as SearchFailed).failure, SearchFailure.timeout);
      });
    });
  });

  test('Nominatim: reads places, names its language', () async {
    late http.Request seen;
    final search = NominatimSearch(
      MockClient((request) async {
        seen = request;
        return utf8Response(nominatimAnswer, 200);
      }),
      sendUserAgent: true,
    );
    final result = await search.search('آزادی', languageCode: 'fa');

    final places = (result as SearchFound).places;
    expect(places, hasLength(2));
    expect(places[0].name, 'برج آزادی');
    expect(places[0].detail, 'میدان آزادی، تهران، ایران');
    expect(places[1].name, 'خیابان فاطمی');
    expect(places[1].detail, 'تهران');
    expect(seen.url.host, 'nominatim.openstreetmap.org');
    expect(seen.url.queryParameters['format'], 'jsonv2');
    expect(seen.url.queryParameters['accept-language'], 'fa');

    await search.search('الرياض', languageCode: 'ar');
    expect(seen.url.queryParameters['accept-language'], 'ar');
  });

  group('SearchController', () {
    late List<String> photonAsked;
    late List<String> nominatimAsked;
    late http.Response Function(String query) photon;
    late http.Response Function(String query) nominatim;
    late ManualClock clock;

    SearchController controller() => SearchController(
      typing: PhotonSearch(
        MockClient((request) async {
          final query = request.url.queryParameters['q']!;
          photonAsked.add(query);
          return photon(query);
        }),
        sendUserAgent: true,
      ),
      fallback: NominatimSearch(
        MockClient((request) async {
          final query = request.url.queryParameters['q']!;
          nominatimAsked.add(query);
          return nominatim(query);
        }),
        sendUserAgent: true,
      ),
      clock: clock,
      languageCode: () => 'fa',
      near: () => null,
    );

    setUp(() {
      photonAsked = [];
      nominatimAsked = [];
      photon = (_) => utf8Response(photonAnswer, 200);
      nominatim = (_) => utf8Response(nominatimAnswer, 200);
      clock = ManualClock();
    });

    test('typing a word costs one request, after a pause', () {
      fakeAsync((async) {
        final search = controller();
        for (final text in ['آ', 'آز', 'آزا', 'آزاد', 'آزادی']) {
          search.onChanged(text);
          async.elapse(const Duration(milliseconds: 120));
        }
        expect(photonAsked, isEmpty);
        expect(search.state.value.phase, SearchPhase.loading);

        async.elapse(const Duration(milliseconds: 400));
        expect(photonAsked, ['آزادی']);
        expect(search.state.value.phase, SearchPhase.results);
        expect(search.state.value.places, hasLength(2));
        expect(nominatimAsked, isEmpty);
      });
    });

    test('fewer than three characters are not searched while typing', () {
      fakeAsync((async) {
        final search = controller()..onChanged(' آز ');
        async.elapse(const Duration(seconds: 2));
        expect(search.state.value.phase, SearchPhase.tooShort);
        expect(photonAsked, isEmpty);

        search.onChanged('');
        expect(search.state.value.phase, SearchPhase.idle);
      });
    });

    test('an answer to an older question is dropped', () {
      fakeAsync((async) {
        final answers = <String, Completer<http.Response>>{};
        final search = SearchController(
          typing: PhotonSearch(
            MockClient((request) {
              final query = request.url.queryParameters['q']!;
              return (answers[query] = Completer<http.Response>()).future;
            }),
            sendUserAgent: true,
          ),
          fallback: NominatimSearch(
            MockClient((r) async => utf8Response('[]', 200)),
            sendUserAgent: true,
          ),
          clock: clock,
          languageCode: () => 'fa',
          near: () => null,
        )..onChanged('tehran');
        async.elapse(const Duration(milliseconds: 500));
        search.onChanged('tabriz');
        async.elapse(const Duration(milliseconds: 500));

        // The first question is answered last.
        answers['tabriz']!.complete(utf8Response('{"features":[]}', 200));
        async.flushMicrotasks();
        answers['tehran']!.complete(utf8Response(photonAnswer, 200));
        async.flushMicrotasks();

        expect(search.state.value.query, 'tabriz');
        expect(search.state.value.phase, SearchPhase.empty);
      });
    });

    test('found nothing and failed are different states', () {
      fakeAsync((async) {
        photon = (_) => utf8Response('{"features":[]}', 200);
        final search = controller()..onChanged('qqqqqq');
        async.elapse(const Duration(seconds: 1));
        expect(search.state.value.phase, SearchPhase.empty);

        photon = (_) => utf8Response('', 429);
        search.onChanged('tehran');
        async.elapse(const Duration(seconds: 1));
        expect(search.state.value.phase, SearchPhase.failed);
        expect(search.state.value.failure, SearchFailure.busy);
        expect(nominatimAsked, isEmpty, reason: 'never while typing');
      });
    });

    test(
      'pressing search asks at once and falls back to the second service',
      () {
        fakeAsync((async) {
          photon = (_) => utf8Response('', 503);
          final search = controller();
          unawaited(search.submit('آز'));
          async.flushMicrotasks();

          expect(photonAsked, ['آز']);
          expect(nominatimAsked, ['آز']);
          expect(search.state.value.phase, SearchPhase.results);
          expect(search.state.value.places.first.name, 'برج آزادی');
        });
      },
    );

    test('the second service is asked at most once a second', () {
      fakeAsync((async) {
        photon = (_) => utf8Response('', 503);
        final search = controller();
        unawaited(search.submit('tehran'));
        async.flushMicrotasks();
        clock.advance(const Duration(milliseconds: 300));
        unawaited(search.submit('tabriz'));
        async.flushMicrotasks();
        expect(nominatimAsked, ['tehran']);

        async.elapse(const Duration(milliseconds: 600));
        expect(nominatimAsked, ['tehran']);
        async.elapse(const Duration(milliseconds: 200));
        expect(nominatimAsked, ['tehran', 'tabriz']);
      });
    });

    test('when both services fail, the first reason is shown', () {
      fakeAsync((async) {
        photon = (_) => utf8Response('', 403);
        nominatim = (_) => utf8Response('', 500);
        final search = controller();
        unawaited(search.submit('tehran'));
        async.flushMicrotasks();

        expect(search.state.value.phase, SearchPhase.failed);
        expect(search.state.value.failure, SearchFailure.refused);
      });
    });

    test('clear forgets the question and its late answer', () {
      fakeAsync((async) {
        final search = controller()..onChanged('tehran');
        async.elapse(const Duration(milliseconds: 100));
        search.clear();
        async.elapse(const Duration(seconds: 2));

        expect(search.state.value.phase, SearchPhase.idle);
        expect(photonAsked, isEmpty);
      });
    });
  });
}
