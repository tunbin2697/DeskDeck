import 'package:material_ui/material_ui.dart';

enum AmbientEffect { fireflies, rain, stars, none }

enum ClockStyle { modern, retro, cozy }

class CityPreset {
  const CityPreset({
    required this.name,
    required this.lat,
    required this.lon,
  });

  final String name;
  final double lat;
  final double lon;
}

const List<CityPreset> kCityPresets = [
  CityPreset(name: 'TP. Hồ Chí Minh', lat: 10.8231, lon: 106.6297),
  CityPreset(name: 'Hà Nội', lat: 21.0285, lon: 105.8542),
  CityPreset(name: 'Đà Nẵng', lat: 16.0544, lon: 108.2022),
  CityPreset(name: 'Đà Lạt', lat: 11.9404, lon: 108.4583),
  CityPreset(name: 'Cần Thơ', lat: 10.0452, lon: 105.7469),
  CityPreset(name: 'Tokyo', lat: 35.6762, lon: 139.6503),
  CityPreset(name: 'Seoul', lat: 37.5665, lon: 126.9780),
];

class DailyBackdrop {
  const DailyBackdrop({
    required this.dateKey,
    required this.imageUrl,
    required this.title,
    required this.copyright,
  });

  final String dateKey;
  final String imageUrl;
  final String title;
  final String copyright;

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'imageUrl': imageUrl,
        'title': title,
        'copyright': copyright,
      };

  factory DailyBackdrop.fromJson(Map<String, dynamic> json) {
    return DailyBackdrop(
      dateKey: json['dateKey'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
      title: json['title'] as String? ?? '',
      copyright: json['copyright'] as String? ?? '',
    );
  }

  static List<DailyBackdrop> fromBingJson(Map<String, dynamic> json) {
    final rawList = json['images'];
    if (rawList is! List) return const [];
    final results = <DailyBackdrop>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final urlBase = item['urlbase'] as String?;
      final rawUrl = item['url'] as String?;
      String fullUrl = '';
      if (urlBase != null && urlBase.isNotEmpty) {
        fullUrl = 'https://www.bing.com${urlBase}_1366x768.jpg';
      } else if (rawUrl != null && rawUrl.isNotEmpty) {
        fullUrl = rawUrl.startsWith('http')
            ? rawUrl
            : 'https://www.bing.com$rawUrl';
      }
      if (fullUrl.isEmpty) continue;
      results.add(
        DailyBackdrop(
          dateKey: item['startdate'] as String? ?? '',
          imageUrl: fullUrl,
          title: item['title'] as String? ?? 'Daily Wallpaper',
          copyright: item['copyright'] as String? ?? '',
        ),
      );
    }
    return results;
  }
}

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.cityName,
    required this.tempC,
    required this.humidity,
    required this.weatherCode,
    required this.isDay,
    required this.fetchedAt,
  });

  final String cityName;
  final double tempC;
  final int humidity;
  final int weatherCode;
  final bool isDay;
  final DateTime fetchedAt;

  Map<String, dynamic> toJson() => {
        'cityName': cityName,
        'tempC': tempC,
        'humidity': humidity,
        'weatherCode': weatherCode,
        'isDay': isDay,
        'fetchedAt': fetchedAt.toIso8601String(),
      };

  factory WeatherSnapshot.fromJson(Map<String, dynamic> json) {
    return WeatherSnapshot(
      cityName: json['cityName'] as String? ?? 'TP. Hồ Chí Minh',
      tempC: (json['tempC'] as num?)?.toDouble() ?? 0.0,
      humidity: (json['humidity'] as num?)?.toInt() ?? 0,
      weatherCode: (json['weatherCode'] as num?)?.toInt() ?? 0,
      isDay: json['isDay'] as bool? ?? true,
      fetchedAt: DateTime.tryParse(json['fetchedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  factory WeatherSnapshot.fromOpenMeteoJson(
    String cityName,
    Map<String, dynamic> json, {
    DateTime? now,
  }) {
    final current = json['current'] as Map<String, dynamic>? ?? const {};
    return WeatherSnapshot(
      cityName: cityName,
      tempC: (current['temperature_2m'] as num?)?.toDouble() ?? 0.0,
      humidity: (current['relative_humidity_2m'] as num?)?.toInt() ?? 0,
      weatherCode: (current['weather_code'] as num?)?.toInt() ?? 0,
      isDay: ((current['is_day'] as num?)?.toInt() ?? 1) == 1,
      fetchedAt: now ?? DateTime.now(),
    );
  }
}

(String, IconData, Color) describeWeather(int code, bool isDay) {
  if (code == 0) {
    return isDay
        ? ('Trời quang', Icons.wb_sunny_rounded, const Color(0xFFFBBF24))
        : ('Đêm quang', Icons.nights_stay_rounded, const Color(0xFF93C5FD));
  }
  if (code >= 1 && code <= 3) {
    return isDay
        ? ('Có mây', Icons.wb_cloudy_rounded, const Color(0xFF94A3B8))
        : ('Đêm nhiều mây', Icons.cloud_rounded, const Color(0xFF94A3B8));
  }
  if (code == 45 || code == 48) {
    return ('Sương mù', Icons.foggy, const Color(0xFFCBD5E1));
  }
  if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) {
    return ('Có mưa', Icons.water_drop_rounded, const Color(0xFF38BDF8));
  }
  if (code >= 71 && code <= 77) {
    return ('Có tuyết', Icons.ac_unit_rounded, const Color(0xFFBAE6FD));
  }
  if (code >= 95 && code <= 99) {
    return ('Giông bão', Icons.thunderstorm_rounded, const Color(0xFFA78BFA));
  }
  return ('Ổn định', Icons.cloud_queue_rounded, const Color(0xFF94A3B8));
}

class DailyQuote {
  const DailyQuote({required this.text, required this.author});

  final String text;
  final String author;

  Map<String, dynamic> toJson() => {'text': text, 'author': author};

  factory DailyQuote.fromJson(Map<String, dynamic> json) {
    return DailyQuote(
      text: json['text'] as String? ?? '',
      author: json['author'] as String? ?? '',
    );
  }
}

const List<DailyQuote> kFallbackQuotes = [
  DailyQuote(
    text: 'Mỗi ngày một bước nhỏ cũng đủ tạo nên thay đổi lớn.',
    author: 'DeskDeck',
  ),
  DailyQuote(
    text: 'Uống một ngụm nước, hít thở sâu và tiếp tục nhé.',
    author: 'Cozy Cat',
  ),
  DailyQuote(
    text: 'Tĩnh lặng là nơi những ý tưởng đẹp nhất bắt đầu.',
    author: 'DeskDeck',
  ),
  DailyQuote(
    text: 'Focus on progress, not perfection.',
    author: 'Daily Note',
  ),
  DailyQuote(
    text: 'Làm việc vừa sức, nghỉ ngơi đúng lúc — năng suất bền lâu.',
    author: 'Pomodoro Tip',
  ),
  DailyQuote(
    text: 'Small steps every day build things that last.',
    author: 'Daily Note',
  ),
  DailyQuote(
    text: 'Đừng quên chớp mắt và nhìn ra xa vài giây cho đỡ mỏi mắt.',
    author: 'Cozy Cat',
  ),
  DailyQuote(
    text: 'Bàn làm việc gọn gàng giúp tâm trí nhẹ nhàng hơn.',
    author: 'DeskDeck',
  ),
];

class StandbyPreferences {
  const StandbyPreferences({
    this.cityIndex = 0,
    this.ambientEffect = AmbientEffect.fireflies,
    this.clockStyle = ClockStyle.modern,
    this.autoIdleMinutes = 2,
    this.useDailyPhoto = true,
    this.backdropIndex = 0,
  });

  final int cityIndex;
  final AmbientEffect ambientEffect;
  final ClockStyle clockStyle;
  final int autoIdleMinutes;
  final bool useDailyPhoto;
  final int backdropIndex;

  StandbyPreferences copyWith({
    int? cityIndex,
    AmbientEffect? ambientEffect,
    ClockStyle? clockStyle,
    int? autoIdleMinutes,
    bool? useDailyPhoto,
    int? backdropIndex,
  }) {
    return StandbyPreferences(
      cityIndex: cityIndex ?? this.cityIndex,
      ambientEffect: ambientEffect ?? this.ambientEffect,
      clockStyle: clockStyle ?? this.clockStyle,
      autoIdleMinutes: autoIdleMinutes ?? this.autoIdleMinutes,
      useDailyPhoto: useDailyPhoto ?? this.useDailyPhoto,
      backdropIndex: backdropIndex ?? this.backdropIndex,
    );
  }
}
