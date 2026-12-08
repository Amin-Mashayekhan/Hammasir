import 'dart:convert';

import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

void main() {
  group('ServerMessage.parse', () {
    test('hello', () {
      final m = ServerMessage.parse(
        '{"v":1,"t":"hello","nonce":"abc","now":1796700000000,'
        '"proto":{"min":1,"max":2},'
        '"app":{"min":"0.1.0","latest":"0.2.0","url":"https://x"}}',
      );
      expect(m, isA<HelloMessage>());
      m as HelloMessage;
      expect(m.nonce, 'abc');
      expect(m.now, 1796700000000);
      expect(m.protoMin, 1);
      expect(m.protoMax, 2);
      expect(m.appMin, '0.1.0');
      expect(m.appLatest, '0.2.0');
      expect(m.appUrl, 'https://x');
    });

    test('ok carries its result fields', () {
      final m = ServerMessage.parse('{"v":1,"t":"ok","re":7,"userId":"X"}');
      expect(m, isA<OkMessage>());
      m as OkMessage;
      expect(m.re, 7);
      expect(m.fields['userId'], 'X');
    });

    test('err with and without a request id', () {
      final a = ServerMessage.parse('{"v":1,"t":"err","re":3,"code":"self"}');
      final b = ServerMessage.parse('{"v":1,"t":"err","code":"rate"}');
      expect((a as ErrMessage).re, 3);
      expect(a.code, 'self');
      expect((b as ErrMessage).re, isNull);
      expect(b.code, 'rate');
    });

    test('state: malformed entries are skipped, good ones are kept', () {
      final m = ServerMessage.parse(
        jsonEncode({
          'v': 1,
          't': 'state',
          'now': 5,
          'userId': 'ME',
          'matches': [
            {
              'userId': 'A',
              'signPub': 's',
              'encPub': 'e',
              'since': 1,
              'online': true,
              'sharing': false,
            },
            {'userId': 'broken'},
            'nonsense',
          ],
          'incoming': [
            {'from': 'B', 'at': 2},
            {'at': 3},
          ],
          'blocked': ['C', 4],
          'recipients': 1,
        }),
      );
      expect(m, isA<StateMessage>());
      m as StateMessage;
      expect(m.userId, 'ME');
      expect(m.matches, hasLength(1));
      expect(m.matches.single.userId, 'A');
      expect(m.matches.single.online, isTrue);
      expect(m.incoming, [(from: 'B', at: 2)]);
      expect(m.blocked, ['C']);
      expect(m.recipients, 1);
    });

    test('pushes', () {
      expect(
        (ServerMessage.parse(
          '{"t":"request","from":"A","at":9}',
        ) as RequestMessage).from,
        'A',
      );
      expect(
        (ServerMessage.parse(
          '{"t":"request_gone","from":"A"}',
        ) as RequestGoneMessage).from,
        'A',
      );
      expect(
        (ServerMessage.parse(
          '{"t":"unmatched","userId":"A"}',
        ) as UnmatchedMessage).userId,
        'A',
      );
      final presence = ServerMessage.parse(
        '{"t":"presence","userId":"A","online":true,"sharing":true}',
      ) as PresenceMessage;
      expect(presence.online, isTrue);
      expect(presence.sharing, isTrue);
      expect(
        (ServerMessage.parse(
          '{"t":"recipients","online":2}',
        ) as RecipientsMessage).online,
        2,
      );
      expect(
        (ServerMessage.parse(
          '{"t":"key_req","from":"A"}',
        ) as KeyRequestMessage).from,
        'A',
      );
      final key = ServerMessage.parse(
        '{"t":"share_key","from":"A","sid":"s","key":"k","sig":"g"}',
      ) as ShareKeyMessage;
      expect([key.from, key.sid, key.key, key.sig], ['A', 's', 'k', 'g']);
      final loc = ServerMessage.parse(
        '{"t":"loc","from":"A","sid":"s","seq":4,"box":"b","at":77}',
      ) as LocMessage;
      expect(
        [loc.from, loc.sid, loc.seq, loc.box, loc.at],
        ['A', 's', 4, 'b', 77],
      );
    });

    test('anything malformed becomes UnknownMessage and never throws', () {
      const frames = [
        '',
        'pong',
        '[]',
        '{"v":1}',
        '{"t":7}',
        '{"t":"future_type","x":1}',
        '{"t":"hello"}',
        '{"t":"ok"}',
        '{"t":"err"}',
        '{"t":"state","userId":5}',
        '{"t":"loc","from":"A","sid":"s","seq":"4","box":"b","at":1}',
        '{"t":"loc","from":"A","sid":"s","box":"b","at":1}',
        '{"t":"matched","user":{"userId":"A"}}',
        '{"t":"presence"}',
        '{"t":"share_key","from":"A"}',
      ];
      for (final frame in frames) {
        expect(
          ServerMessage.parse(frame),
          isA<UnknownMessage>(),
          reason: frame,
        );
      }
    });
  });

  group('ClientFrames', () {
    Map<String, dynamic> decode(String frame) =>
        jsonDecode(frame) as Map<String, dynamic>;

    test('every frame carries the version and its type', () {
      final frames = {
        'register': ClientFrames.register(
          id: 1,
          signPub: 's',
          encPub: 'e',
          sig: 'g',
        ),
        'auth': ClientFrames.auth(id: 1, userId: 'u', sig: 'g'),
        'req': ClientFrames.request(id: 1, to: 'u'),
        'cancel': ClientFrames.cancel(id: 1, to: 'u'),
        'accept': ClientFrames.accept(id: 1, from: 'u'),
        'reject': ClientFrames.reject(id: 1, from: 'u'),
        'remove': ClientFrames.remove(id: 1, user: 'u'),
        'block': ClientFrames.block(id: 1, user: 'u'),
        'unblock': ClientFrames.unblock(id: 1, user: 'u'),
        'delete_account': ClientFrames.deleteAccount(id: 1, confirm: 'u'),
        'share_start': ClientFrames.shareStart(id: 1, sid: 's', keys: const {}),
        'key': ClientFrames.key(id: 1, to: 'u', sid: 's', key: 'k', sig: 'g'),
        'key_req': ClientFrames.keyRequest(id: 1, from: 'u'),
        'share_stop': ClientFrames.shareStop(id: 1),
        'loc': ClientFrames.loc(sid: 's', seq: 1, box: 'b'),
      };
      for (final MapEntry(key: type, value: frame) in frames.entries) {
        expect(
          decode(frame),
          allOf(containsPair('v', protocolVersion), containsPair('t', type)),
          reason: type,
        );
      }
    });

    test('loc has no id; requests have one', () {
      expect(
        decode(ClientFrames.loc(sid: 's', seq: 1, box: 'b')).containsKey('id'),
        isFalse,
      );
      expect(decode(ClientFrames.shareStop(id: 9))['id'], 9);
    });

    test('share_start nests one sealed key per match', () {
      final json = decode(
        ClientFrames.shareStart(
          id: 2,
          sid: 'sid',
          keys: const {
            'A': (key: 'ka', sig: 'sa'),
            'B': (key: 'kb', sig: 'sb'),
          },
        ),
      );
      expect(json['keys'], {
        'A': {'key': 'ka', 'sig': 'sa'},
        'B': {'key': 'kb', 'sig': 'sb'},
      });
    });

    test('a share_start for the largest number of matches fits a frame', () {
      // 80 bytes sealed key and 64 bytes signature, base64url.
      final key = b64(List<int>.filled(80, 7));
      final sig = b64(List<int>.filled(64, 7));
      final keys = {
        for (var i = 0; i < maxMatches; i++)
          'ABCDEFG${userIdAlphabet[i]}X': (key: key, sig: sig),
      };
      expect(keys, hasLength(maxMatches));
      final frame = ClientFrames.shareStart(
        id: 123456789,
        sid: b64(List<int>.filled(16, 7)),
        keys: keys,
      );
      expect(utf8.encode(frame).length, lessThan(maxFrameBytes));
    });
  });

  group('wire helpers', () {
    test('base64url has no padding and round-trips', () {
      for (var length = 0; length < 40; length++) {
        final bytes = List<int>.generate(length, (i) => (i * 37 + 250) % 256);
        final text = b64(bytes);
        expect(text.contains('='), isFalse);
        expect(text.contains('+'), isFalse);
        expect(text.contains('/'), isFalse);
        expect(unb64(text), bytes);
      }
    });

    test('padded or standard base64 is refused', () {
      expect(() => unb64('AA=='), throwsFormatException);
      expect(() => unb64('a+b/'), throwsFormatException);
    });

    test('signed strings are the documented lines', () {
      expect(
        utf8.decode(
          registerSigningInput(nonce: 'N', signPub: 'S', encPub: 'E'),
        ),
        'hammasir-v1-register\nN\nS\nE',
      );
      expect(
        utf8.decode(authSigningInput(nonce: 'N', userId: 'U')),
        'hammasir-v1-auth\nN\nU',
      );
      expect(
        utf8.decode(
          keySigningInput(senderId: 'A', recipientId: 'B', sid: 'S', key: 'K'),
        ),
        'hammasir-v1-key\nA\nB\nS\nK',
      );
      expect(
        utf8.decode(sessionKeyAad(senderId: 'A', recipientId: 'B', sid: 'S')),
        'A|B|S',
      );
      expect(
        utf8.decode(locationAad(senderId: 'A', sid: 'S', seq: 12)),
        'A|S|12',
      );
    });
  });
}
