import 'dart:async';

import 'package:flutter/widgets.dart';

import 'api_client.dart';

/// Sunucudan gelen "yenile" sinyali (`rt_events` satırı). Asıl veri ilgili REST ucundan çekilir.
@immutable
class RtEvent {
  const RtEvent({required this.seq, required this.channel, required this.kind, this.refId});

  /// Artan sıra numarası (imleç).
  final int seq;

  /// `agency:<id>`, `trip:<id>`, `sohbet:<id>`, `user:<uid>` …
  final String channel;

  /// `created`, `updated`, `deleted` ya da özelliğe özgü tür.
  final String kind;
  final String? refId;

  factory RtEvent.fromJson(Map<String, dynamic> j) => RtEvent(
    seq: (j['seq'] is num) ? (j['seq'] as num).toInt() : int.tryParse('${j['seq']}') ?? 0,
    channel: (j['k'] ?? j['channel'] ?? '').toString(),
    kind: (j['tur'] ?? j['kind'] ?? '').toString(),
    refId: (j['ref_id'] ?? j['ref'])?.toString(),
  );

  @override
  String toString() => 'RtEvent($seq, $channel, $kind, $refId)';
}

/// Gerçek zaman soyutlaması (`docs/POSTGRES_GECIS.md` §2.2). 1. aşama [PollingHub] (kısa yoklama),
/// 2. aşama Centrifugo (WebSocket) aynı arayüzle eklenir.
abstract class RealtimeHub {
  static RealtimeHub instance = PollingHub();

  /// Kanalın olayları. Dinleyici kalmayınca kanal yoklamadan çıkar.
  Stream<RtEvent> watch(String channel);

  /// "Yenile ve yay": ilk değer hemen [fetch] ile alınır, kanallardan herhangi birinde olay
  /// gelince yeniden çekilir. Firestore `snapshots()` akışlarının API karşılığı. Aynı değer
  /// art arda yayılmaz ([equals] verilirse onunla karşılaştırılır).
  Stream<T> refreshing<T>(Iterable<String> channels, Future<T> Function() fetch, {bool Function(T a, T b)? equals}) {
    late StreamController<T> c;
    final subs = <StreamSubscription<RtEvent>>[];
    var busy = false, again = false, has = false;
    late T last;

    Future<void> load() async {
      if (busy) {
        again = true;
        return;
      }
      busy = true;
      try {
        do {
          again = false;
          try {
            final v = await fetch();
            final same = has && (equals != null ? equals(last, v) : last == v);
            if (!same && !c.isClosed) {
              last = v;
              has = true;
              c.add(v);
            }
          } catch (e, st) {
            if (!c.isClosed) c.addError(e, st);
          }
        } while (again && !c.isClosed);
      } finally {
        busy = false;
      }
    }

    c = StreamController<T>(
      onListen: () {
        for (final ch in channels.toSet()) {
          subs.add(watch(ch).listen((_) => load()));
        }
        load();
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
        subs.clear();
      },
    );
    return c.stream;
  }

  /// Uygulama ön plana geldi / arka plana gitti.
  void setForeground(bool foreground);

  Future<void> dispose();
}

/// Kısa yoklama: `GET /v1/rt/poll?k=<kanal,…>&since=<seq>`. Yalnız dinlenen kanallar sorulur;
/// uygulama arka plandayken yoklama durur (önemli olaylar zaten push ile gelir).
class PollingHub extends RealtimeHub with WidgetsBindingObserver {
  PollingHub({
    ApiClient? client,
    this.interval = const Duration(seconds: 15),
    this.maxInterval = const Duration(minutes: 2),
  }) : _client = client;

  final ApiClient? _client;
  ApiClient get client => _client ?? ApiClient.instance;

  /// Olağan aralık. Kanal bazında daha kısa aralık [setInterval] ile istenebilir (mesajlaşma 4 sn).
  final Duration interval;

  /// Hata üst üste gelirse aralık bu sınıra kadar ikiye katlanır.
  final Duration maxInterval;

  final Map<String, StreamController<RtEvent>> _channels = {};
  final Map<String, Duration> _intervals = {};
  int _since = 0;
  Timer? _timer;
  bool _foreground = true;
  bool _observing = false;
  bool _polling = false;
  int _failures = 0;

  /// Son görülen olay sıra numarası.
  int get cursor => _since;

  @override
  Stream<RtEvent> watch(String channel) {
    final c = _channels.putIfAbsent(
      channel,
      () => StreamController<RtEvent>.broadcast(
        onCancel: () {
          final existing = _channels[channel];
          if (existing != null && !existing.hasListener) {
            _channels.remove(channel);
            _intervals.remove(channel);
            existing.close();
            if (_channels.isEmpty) _stop();
          }
        },
      ),
    );
    _ensureObserver();
    _schedule(immediate: _timer == null);
    return c.stream;
  }

  /// [channel] için yoklama aralığı (en kısa olan geçerli olur).
  void setInterval(String channel, Duration d) {
    _intervals[channel] = d;
    _schedule();
  }

  Duration get _currentInterval {
    var d = interval;
    for (final e in _intervals.entries) {
      if (_channels.containsKey(e.key) && e.value < d) d = e.value;
    }
    if (_failures > 0) {
      final backoff = d * (1 << _failures.clamp(0, 5));
      d = backoff > maxInterval ? maxInterval : backoff;
    }
    return d;
  }

  void _ensureObserver() {
    if (_observing) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    } catch (_) {
      // Bağlama yoksa (saf Dart testi) gözlem yapılmaz.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => setForeground(state == AppLifecycleState.resumed);

  @override
  void setForeground(bool foreground) {
    if (_foreground == foreground) return;
    _foreground = foreground;
    if (foreground) {
      _schedule(immediate: true);
    } else {
      _stop();
    }
  }

  void _schedule({bool immediate = false}) {
    if (!_foreground || _channels.isEmpty) return;
    _timer?.cancel();
    _timer = Timer(immediate ? Duration.zero : _currentInterval, _tick);
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _tick() async {
    if (_polling || _channels.isEmpty || !_foreground) return;
    _polling = true;
    try {
      final j = ApiClient.asMap(await client.get('/rt/poll', query: {'k': _channels.keys.join(','), 'since': _since}));
      final events = ApiClient.asList(j['events'] ?? const []).map(RtEvent.fromJson).toList();
      final next = j['next'] ?? j['since'] ?? j['cursor'];
      for (final e in events) {
        if (e.seq > _since) _since = e.seq;
        final c = _channels[e.channel];
        if (c != null && !c.isClosed) c.add(e);
      }
      final n = next is num ? next.toInt() : int.tryParse('${next ?? ''}');
      if (n != null && n > _since) _since = n;
      _failures = 0;
    } catch (e) {
      _failures++;
      debugPrint('PollingHub: $e');
    } finally {
      _polling = false;
      _schedule();
    }
  }

  @override
  Future<void> dispose() async {
    _stop();
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    for (final c in _channels.values) {
      await c.close();
    }
    _channels.clear();
  }
}
