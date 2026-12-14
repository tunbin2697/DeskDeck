import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:deskdeck_mobile/core/models/device_settings.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';

class StandbyService {
  StandbyService()
      : _http = HttpClient()..connectionTimeout = const Duration(seconds: 5);

  final HttpClient _http;

  static const _kCityIdx = 'standby_city_idx';
  static const _kAmbient = 'standby_ambient';
  static const _kClockStyle = 'standby_clock_style';
  static const _kAutoIdleMin = 'standby_auto_idle_min';
  static const _kUseDailyPhoto = 'standby_use_daily_photo';
  static const _kBackdropIdx = 'standby_backdrop_idx';
  static const _kCachedBackdrops = 'standby_cached_backdrops';
  static const _kCachedBackdropsDate = 'standby_cached_backdrops_date';
  static const _kCachedWeather = 'standby_cached_weather';
  static const _kCachedQuote = 'standby_cached_quote';
  static const _kCachedQuoteDate = 'standby_cached_quote_date';
  static const _kCachedAnimeUrls = 'standby_cached_anime_urls';
  static const _kCachedAnimeDate = 'standby_cached_anime_date';

  static String animeSlotKey(AnimeInterval interval, [DateTime? now]) {
    final t = now ?? DateTime.now();
    final y = t.year.toString().padLeft(4, '0');
    final m = t.month.toString().padLeft(2, '0');
    final d = t.day.toString().padLeft(2, '0');
    final slot = (t.hour * 60 + t.minute) ~/ interval.minutes;
    return '$y$m${d}_$slot';
  }

  static String _todayCompact() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }

  static String _todayIso() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<StandbyPreferences> loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final cityIdx =
        (prefs.getInt(_kCityIdx) ?? 0).clamp(0, kCityPresets.length - 1);
    final ambientIdx =
        (prefs.getInt(_kAmbient) ?? 0).clamp(0, AmbientEffect.values.length - 1);
    final clockIdx =
        (prefs.getInt(_kClockStyle) ?? 0).clamp(0, ClockStyle.values.length - 1);
    final autoIdle = prefs.getInt(_kAutoIdleMin) ?? 2;
    final usePhoto = prefs.getBool(_kUseDailyPhoto) ?? true;
    final backdropIdx = (prefs.getInt(_kBackdropIdx) ?? 0).clamp(0, 10);

    return StandbyPreferences(
      cityIndex: cityIdx,
      ambientEffect: AmbientEffect.values[ambientIdx],
      clockStyle: ClockStyle.values[clockIdx],
      autoIdleMinutes: autoIdle,
      useDailyPhoto: usePhoto,
      backdropIndex: backdropIdx,
    );
  }

  Future<void> savePreferences(StandbyPreferences value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kCityIdx, value.cityIndex);
    await prefs.setInt(_kAmbient, value.ambientEffect.index);
    await prefs.setInt(_kClockStyle, value.clockStyle.index);
    await prefs.setInt(_kAutoIdleMin, value.autoIdleMinutes);
    await prefs.setBool(_kUseDailyPhoto, value.useDailyPhoto);
    await prefs.setInt(_kBackdropIdx, value.backdropIndex);
  }

  Future<List<DailyBackdrop>> loadCachedBackdrops() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kCachedBackdrops);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(DailyBackdrop.fromJson)
          .where((b) => b.imageUrl.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<List<DailyBackdrop>> fetchDailyBackdrops({bool force = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayCompact();
    final cached = await loadCachedBackdrops();
    if (!force &&
        cached.isNotEmpty &&
        prefs.getString(_kCachedBackdropsDate) == today) {
      return cached;
    }

    try {
      final uri = Uri.parse(
        'https://www.bing.com/HPImageArchive.aspx?format=js&idx=0&n=5&mkt=en-US',
      );
      final body = await _getJsonBody(uri);
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final items = DailyBackdrop.fromBingJson(decoded);
        if (items.isNotEmpty) {
          await prefs.setString(
            _kCachedBackdrops,
            jsonEncode(items.map((e) => e.toJson()).toList()),
          );
          await prefs.setString(_kCachedBackdropsDate, today);
          return items;
        }
      }
    } catch (_) {
      // Fallback safely to cached backdrops
    }
    return cached;
  }

  Future<WeatherSnapshot?> loadCachedWeather(String cityName) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kCachedWeather);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final snap = WeatherSnapshot.fromJson(decoded);
      if (snap.cityName != cityName) return null;
      return snap;
    } catch (_) {
      return null;
    }
  }

  Future<WeatherSnapshot?> fetchWeather(
    CityPreset city, {
    bool force = false,
  }) async {
    final cached = await loadCachedWeather(city.name);
    if (!force &&
        cached != null &&
        DateTime.now().difference(cached.fetchedAt) <
            const Duration(minutes: 30)) {
      return cached;
    }

    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${city.lat}&longitude=${city.lon}'
        '&current=temperature_2m,relative_humidity_2m,weather_code,is_day'
        '&timezone=auto',
      );
      final body = await _getJsonBody(uri);
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final snap = WeatherSnapshot.fromOpenMeteoJson(city.name, decoded);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kCachedWeather, jsonEncode(snap.toJson()));
        return snap;
      }
    } catch (_) {
      // Return cached weather if network fails
    }
    return cached;
  }

  DailyQuote fallbackQuoteForToday({int offset = 0}) {
    final dayOfYear =
        DateTime.now().difference(DateTime(DateTime.now().year, 1, 1)).inDays;
    final idx = (dayOfYear + offset) % kFallbackQuotes.length;
    return kFallbackQuotes[idx];
  }

  Future<DailyQuote> loadCachedQuote() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kCachedQuote);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final q = DailyQuote.fromJson(decoded);
          if (q.text.isNotEmpty) return q;
        }
      } catch (_) {}
    }
    return fallbackQuoteForToday();
  }

  Future<DailyQuote> fetchDailyQuote({bool force = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayIso();
    if (!force && prefs.getString(_kCachedQuoteDate) == today) {
      return loadCachedQuote();
    }

    try {
      final uri = Uri.parse('https://zenquotes.io/api/today');
      final body = await _getJsonBody(uri);
      final decoded = jsonDecode(body);
      if (decoded is List && decoded.isNotEmpty) {
        final first = decoded.first;
        if (first is Map<String, dynamic>) {
          final text = (first['q'] as String? ?? '').trim();
          final author = (first['a'] as String? ?? 'Unknown').trim();
          if (text.isNotEmpty) {
            final quote = DailyQuote(text: text, author: author);
            await prefs.setString(_kCachedQuote, jsonEncode(quote.toJson()));
            await prefs.setString(_kCachedQuoteDate, today);
            return quote;
          }
        }
      }
    } catch (_) {
      // Fallback to built-in cozy quotes
    }
    return loadCachedQuote();
  }

  Future<String?> fetchAnimeWallpaperUrl(
    AnimeInterval interval, {
    bool force = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayCompact();
    var urls = prefs.getStringList(_kCachedAnimeUrls) ?? const <String>[];

    if (force ||
        urls.isEmpty ||
        prefs.getString(_kCachedAnimeDate) != today) {
      try {
        final uri = Uri.parse(
          'https://wallhaven.cc/api/v1/search'
          '?categories=010&purity=100&atleast=1280x720&ratios=16x9'
          '&sorting=toplist&topRange=1M',
        );
        final body = await _getJsonBody(uri);
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic> && decoded['data'] is List) {
          final parsed = <String>[];
          for (final item in decoded['data'] as List) {
            if (item is Map<String, dynamic>) {
              final path = (item['path'] as String? ?? '').trim();
              if (path.startsWith('http')) {
                parsed.add(path);
              }
            }
          }
          if (parsed.isNotEmpty) {
            urls = parsed;
            await prefs.setStringList(_kCachedAnimeUrls, urls);
            await prefs.setString(_kCachedAnimeDate, today);
          }
        }
      } catch (_) {
        // Keep cached anime URLs on network failure
      }
    }

    if (urls.isEmpty) return null;
    final key = animeSlotKey(interval);
    var hash = 0;
    for (final code in key.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return urls[hash % urls.length];
  }

  Future<String> _getJsonBody(Uri uri) async {
    final req = await _http.getUrl(uri).timeout(const Duration(seconds: 5));
    req.headers.set('Accept', 'application/json');
    final resp = await req.close().timeout(const Duration(seconds: 5));
    if (resp.statusCode != 200) {
      throw HttpException('HTTP ${resp.statusCode}', uri: uri);
    }
    return resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 5));
  }

  void dispose() {
    _http.close(force: true);
  }
}
