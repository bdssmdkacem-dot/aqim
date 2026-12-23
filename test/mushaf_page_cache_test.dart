import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:aqim/services/mushaf_page_cache.dart';

const _validSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
  <path d="M 0 0 L 100 0 L 100 100 Z"/>
</svg>
''';

const _validMetadata = [
  {
    'surahNumber': 1,
    'ayahNumber': 1,
    'polygon': 'M 0 0 L 100 0 L 100 100 Z',
  },
];

Future<Directory> _temporaryRoot() async {
  final directory = await Directory.systemTemp.createTemp('aqim-mushaf-cache-');
  return directory;
}

void main() {
  late Directory root;
  late List<Uri> requests;
  late List<http.Client> clients;

  MushafPageCache createCache(
    Future<http.Response> Function(http.Request request) handler,
  ) {
    final client = MockClient((request) {
      requests.add(request.url);
      return handler(request);
    });
    clients.add(client);
    return MushafPageCache.forTesting(
      client: client,
      supportDirectoryProvider: () async => root,
    );
  }

  setUp(() async {
    root = await _temporaryRoot();
    requests = [];
    clients = [];
  });

  tearDown(() async {
    for (final client in clients) {
      client.close();
    }
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test('downloads and caches a complete SVG/metadata pair', () async {
    final cache = createCache((request) async {
      if (request.url.path.endsWith('.svg')) {
        return http.Response(_validSvg, HttpStatus.ok);
      }
      return http.Response(jsonEncode(_validMetadata), HttpStatus.ok);
    });

    final files = await cache.loadPage('hafs', 1);

    expect(await files.svg.exists(), isTrue);
    expect(await files.metadata.exists(), isTrue);
    expect(await files.svg.readAsString(), contains('viewBox'));
    expect(jsonDecode(await files.metadata.readAsString()), _validMetadata);
    expect(requests, hasLength(2));
    expect(
      requests.map((uri) => uri.path),
      containsAll([
        '/svg/pages/${MushafPageCache.release}/hafs-kfqc/001.svg',
        '/svg/pages/${MushafPageCache.release}/hafs-kfqc/001.json',
      ]),
    );

    await cache.loadPage('hafs', 1);
    expect(requests, hasLength(2), reason: 'A valid cached pair is reused.');
  });

  test('keeps Hafs and Warsh page caches in separate namespaces', () async {
    final cache = createCache((request) async {
      if (request.url.path.endsWith('.svg')) {
        return http.Response(_validSvg, HttpStatus.ok);
      }
      return http.Response(jsonEncode(_validMetadata), HttpStatus.ok);
    });

    final hafs = await cache.loadPage('hafs', 1);
    final warsh = await cache.loadPage('warsh', 1);

    expect(hafs.svg.parent.path, isNot(warsh.svg.parent.path));
    expect(hafs.svg.parent.path, contains('hafs-kfqc'));
    expect(warsh.svg.parent.path, contains('warsh-kfqc'));
    expect(requests, hasLength(4));
  });

  test('coalesces concurrent loads for the same riwaya and page', () async {
    final responseGate = Completer<void>();
    final bothRequestsReceived = Completer<void>();
    var requestsReceived = 0;
    final cache = createCache((request) async {
      requestsReceived++;
      if (requestsReceived == 2 && !bothRequestsReceived.isCompleted) {
        bothRequestsReceived.complete();
      }
      await responseGate.future;
      if (request.url.path.endsWith('.svg')) {
        return http.Response(_validSvg, HttpStatus.ok);
      }
      return http.Response(jsonEncode(_validMetadata), HttpStatus.ok);
    });

    final first = cache.loadPage('warsh', 7);
    final second = cache.loadPage('warsh', 7);
    await bothRequestsReceived.future.timeout(const Duration(seconds: 3));
    expect(requestsReceived, 2);

    responseGate.complete();
    final results = await Future.wait([first, second]);

    expect(results[0].svg.path, results[1].svg.path);
    expect(requestsReceived, 2);
  });

  test('redownloads a cache pair with malformed metadata', () async {
    final directory = Directory(
      '${root.path}${Platform.pathSeparator}quran_mushaf'
      '${Platform.pathSeparator}hafs-kfqc',
    );
    await directory.create(recursive: true);
    final cachedSvg = File('${directory.path}/001.svg');
    final cachedJson = File('${directory.path}/001.json');
    await cachedSvg.writeAsString(_validSvg);
    // Both files exceed the previous size-only threshold, but the JSON is
    // structurally invalid and must never be treated as a valid cached page.
    await cachedJson.writeAsString('{"broken":"metadata"}');

    final cache = createCache((request) async {
      if (request.url.path.endsWith('.svg')) {
        return http.Response(_validSvg, HttpStatus.ok);
      }
      return http.Response(jsonEncode(_validMetadata), HttpStatus.ok);
    });

    final files = await cache.loadPage('hafs', 1);

    expect(requests, hasLength(2));
    expect(jsonDecode(await files.metadata.readAsString()), _validMetadata);
  });

  test('rejects malformed server artwork and leaves no partial cache files',
      () async {
    final cache = createCache((request) async {
      if (request.url.path.endsWith('.svg')) {
        return http.Response('not an svg document', HttpStatus.ok);
      }
      return http.Response(jsonEncode(_validMetadata), HttpStatus.ok);
    });

    await expectLater(
      cache.loadPage('hafs', 3),
      throwsA(isA<FormatException>()),
    );

    final directory = Directory(
      '${root.path}${Platform.pathSeparator}quran_mushaf'
      '${Platform.pathSeparator}hafs-kfqc',
    );
    final entries = await directory.list().toList();
    expect(entries, isEmpty);
  });

  test('rejects incomplete page numbers and unsupported riwaya names', () async {
    final cache = createCache((request) async {
      return http.Response('', HttpStatus.notFound);
    });

    await expectLater(
      cache.loadPage('hafs', 0),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      cache.loadPage('hafs', 605),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      cache.loadPage('unknown', 1),
      throwsA(isA<ArgumentError>()),
    );
    expect(requests, isEmpty);
  });
}
