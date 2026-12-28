import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:safar_driver_mobile/core/network/api_client.dart';
import 'package:safar_driver_mobile/core/network/live_updates.dart';
import 'package:safar_driver_mobile/shared/live_refresh.dart';

/// Answers every connection with a stream that the test writes to.
class _LiveServer extends http.BaseClient {
  final List<http.BaseRequest> requests = <http.BaseRequest>[];
  final List<StreamController<List<int>>> lines =
      <StreamController<List<int>>>[];
  int status = 200;
  String contentType = 'text/event-stream; charset=utf-8';
  bool unreachable = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    if (unreachable) throw http.ClientException('no network');
    final controller = StreamController<List<int>>();
    lines.add(controller);
    return http.StreamedResponse(
      controller.stream,
      status,
      headers: {'content-type': contentType},
    );
  }

  void write(String text) => lines.last.add(utf8.encode(text));
  void ready() => write('event: ready\ndata: {}\n\n');
  void change() => write('event: change\ndata: {"type":"trip","tripId":"t"}\n\n');
}

class _Probe extends StatefulWidget {
  final ValueListenable<int> tick;
  final Future<void> Function() onRefresh;
  const _Probe({required this.tick, required this.onRefresh});

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> with LiveRefreshMixin<_Probe> {
  @override
  ValueListenable<int>? get liveTickListenable => widget.tick;
  @override
  bool get isLoadingData => false;
  @override
  Future<void> refreshSilently() => widget.onRefresh();
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  late _LiveServer server;
  late int changes;
  late LiveUpdates live;

  setUp(() {
    server = _LiveServer();
    changes = 0;
    live = LiveUpdates(
      apiClient: ApiClient(
        client: server,
        baseUrl: 'http://localhost:3000',
        initialToken: 'driver-token',
      ),
      onChange: () => changes++,
    );
  });

  testWidgets('signs in and reports messages close together once', (tester) async {
    live.start();
    await tester.pump();
    expect(server.requests.single.url.path, '/api/drivers/live');
    expect(
      server.requests.single.headers['Authorization'],
      'Bearer driver-token',
    );

    server.ready();
    await tester.pump(const Duration(seconds: 1));
    expect(changes, 0);

    // The second message arrives in two pieces.
    server
      ..change()
      ..write('event: cha')
      ..write('nge\ndata: {}\n\n');
    await tester.pump(const Duration(milliseconds: 100));
    expect(changes, 0);
    await tester.pump(const Duration(milliseconds: 300));
    expect(changes, 1);

    server.change();
    await tester.pump(const Duration(milliseconds: 400));
    expect(changes, 2);
    live.stop();
  });

  testWidgets('reconnects after a lost line and refreshes what was missed',
      (tester) async {
    live.start();
    await tester.pump();
    server.ready();
    await tester.pump();

    unawaited(server.lines.last.close());
    await tester.pump();
    expect(server.requests, hasLength(1));
    await tester.pump(const Duration(seconds: 2));
    expect(server.requests, hasLength(2));

    server.ready();
    await tester.pump(const Duration(milliseconds: 400));
    expect(changes, 1);
    live.stop();
  });

  testWidgets('waits longer after each failure, and start tries at once',
      (tester) async {
    server.unreachable = true;
    live.start();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(server.requests, hasLength(2));
    await tester.pump(const Duration(seconds: 3));
    expect(server.requests, hasLength(2));
    await tester.pump(const Duration(seconds: 1));
    expect(server.requests, hasLength(3));

    live.start();
    await tester.pump();
    expect(server.requests, hasLength(4));
    live.stop();
  });

  testWidgets('treats a silent line as lost, but heartbeats keep it',
      (tester) async {
    live.start();
    await tester.pump();
    server.ready();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 25));
      server.write(': still here\n\n');
      await tester.pump();
    }
    expect(server.requests, hasLength(1));

    await tester.pump(const Duration(seconds: 60));
    await tester.pump(const Duration(seconds: 2));
    expect(server.requests, hasLength(2));
    live.stop();
  });

  testWidgets('does not retry when signed out or without live messages',
      (tester) async {
    for (final (status, type) in [
      (401, 'application/json'),
      (404, 'application/json'),
      (200, 'application/json'),
    ]) {
      server
        ..status = status
        ..contentType = type
        ..requests.clear();
      live.start();
      await tester.pump();
      await tester.pump(const Duration(minutes: 5));
      expect(server.requests, hasLength(1), reason: '$status $type');
    }
    expect(changes, 0);
  });

  testWidgets('stop ends the connection and reports nothing more',
      (tester) async {
    live.start();
    await tester.pump();
    server
      ..ready()
      ..change();
    await tester.pump();
    live.stop();
    await tester.pump(const Duration(minutes: 5));
    expect(changes, 0);
    expect(server.requests, hasLength(1));
    expect(server.lines.single.hasListener, isFalse);
  });

  testWidgets('a change during a refresh starts one more refresh after it',
      (tester) async {
    final tick = ValueNotifier<int>(0);
    addTearDown(tick.dispose);
    final running = <Completer<void>>[];
    await tester.pumpWidget(
      _Probe(
        tick: tick,
        onRefresh: () {
          running.add(Completer<void>());
          return running.last.future;
        },
      ),
    );

    tick.value++;
    tick.value++;
    tick.value++;
    expect(running, hasLength(1));
    running.first.complete();
    await tester.pump();
    expect(running, hasLength(2));
    running.last.complete();
    await tester.pump();
    expect(running, hasLength(2));
  });
}
