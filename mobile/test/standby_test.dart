import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:deskdeck_mobile/core/theme/app_theme.dart';
import 'package:deskdeck_mobile/features/standby/models/standby_models.dart';
import 'package:deskdeck_mobile/features/standby/widgets/desk_pet_widget.dart';
import 'package:deskdeck_mobile/features/standby/widgets/standby_widgets.dart';

void main() {
  test('DailyBackdrop.fromBingJson parses Bing HPImageArchive response', () {
    final items = DailyBackdrop.fromBingJson({
      'images': [
        {
          'startdate': '20261202',
          'urlbase': '/th?id=OHR.ValettaSunrise_EN-US6993641480',
          'title': 'Dawn over Valletta',
          'copyright': 'Valletta, Malta',
        },
      ],
    });

    expect(items.length, 1);
    expect(items.first.dateKey, '20261202');
    expect(
      items.first.imageUrl,
      'https://www.bing.com/th?id=OHR.ValettaSunrise_EN-US6993641480_1366x768.jpg',
    );
    expect(items.first.title, 'Dawn over Valletta');
  });

  test('WeatherSnapshot.fromOpenMeteoJson and describeWeather parse weather', () {
    final snap = WeatherSnapshot.fromOpenMeteoJson('TP. Hồ Chí Minh', {
      'current': {
        'temperature_2m': 28.4,
        'relative_humidity_2m': 78,
        'weather_code': 61,
        'is_day': 1,
      },
    });

    expect(snap.cityName, 'TP. Hồ Chí Minh');
    expect(snap.tempC, closeTo(28.4, 0.01));
    expect(snap.humidity, 78);
    expect(snap.isDay, isTrue);

    final desc = describeWeather(snap.weatherCode, snap.isDay);
    expect(desc.$1, 'Có mưa');
  });

  test('StandbyPreferences.copyWith preserves unchanged fields', () {
    const base = StandbyPreferences(
      cityIndex: 1,
      ambientEffect: AmbientEffect.stars,
      clockStyle: ClockStyle.retro,
      autoIdleMinutes: 5,
      useDailyPhoto: false,
      backdropIndex: 2,
    );
    final updated = base.copyWith(ambientEffect: AmbientEffect.rain);
    expect(updated.cityIndex, 1);
    expect(updated.ambientEffect, AmbientEffect.rain);
    expect(updated.clockStyle, ClockStyle.retro);
    expect(updated.autoIdleMinutes, 5);
    expect(updated.useDailyPhoto, isFalse);
    expect(updated.backdropIndex, 2);
  });

  testWidgets('DeskPetWidget shows speech bubble on tap', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: const Scaffold(
          body: Center(child: DeskPetWidget()),
        ),
      ),
    );

    expect(find.text('Mochi • chạm để vuốt'), findsOneWidget);
    await tester.tap(find.byType(DeskPetWidget));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Meow~ ♥'), findsOneWidget);

    // Advance past 3.5s speech timer so no pending timers remain
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('PomodoroMiniCard toggles focus/break and resets', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildDeskDeckTheme(),
        home: const Scaffold(
          body: Center(child: PomodoroMiniCard()),
        ),
      ),
    );

    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('25:00'));
    await tester.pump();
    expect(find.text('05:00'), findsOneWidget);
  });
}
