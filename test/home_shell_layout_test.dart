// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:serb_tracker_client/api/dio_client.dart';
import 'package:serb_tracker_client/l10n/app_localizations.dart';
import 'package:serb_tracker_client/onboarding/product_tour.dart';
import 'package:serb_tracker_client/onboarding/tour_step.dart';
import 'package:serb_tracker_client/preferences.dart';
import 'package:serb_tracker_client/screens/home_shell.dart';
import 'package:serb_tracker_client/theme/brand.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _bgGeo = 'com.transistorsoft/flutter_background_geolocation';

/// Sizes and safe areas measured on the iPhone Duo simulator (iOS 27.1).
const _closedPortrait = (
  size: Size(466, 678),
  padding: EdgeInsets.only(right: 84, bottom: 34),
);
const _closedLandscape = (
  size: Size(678, 466),
  padding: EdgeInsets.only(left: 84, bottom: 34),
);
const _openLandscape = (
  size: Size(951, 669),
  padding: EdgeInsets.only(right: 84, bottom: 34),
);
const _openPortrait = (
  size: Size(669, 951),
  padding: EdgeInsets.only(top: 40, bottom: 34),
);
const _regularPortrait = (
  size: Size(402, 874),
  padding: EdgeInsets.only(top: 62, bottom: 34),
);
const _regularLandscape = (
  size: Size(874, 402),
  padding: EdgeInsets.only(left: 62, right: 62, bottom: 20),
);

typedef _Screen = ({Size size, EdgeInsets padding});

void _setScreen(WidgetTester tester, _Screen screen) {
  const ratio = 3.0;
  final p = screen.padding * ratio;
  final insets = FakeViewPadding(
    left: p.left,
    top: p.top,
    right: p.right,
    bottom: p.bottom,
  );
  tester.view
    ..devicePixelRatio = ratio
    ..physicalSize = screen.size * ratio
    ..padding = insets
    ..viewPadding = insets;
  addTearDown(tester.view.reset);
}

Future<void> _pumpShell(
  WidgetTester tester,
  _Screen screen, {
  Locale locale = const Locale('en'),
}) async {
  _setScreen(tester, screen);
  await tester.pumpWidget(
    MaterialApp(
      theme: Brand.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeShell(),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The showcase package consumes the step key, so match the wrapper instead.
Finder _step(GlobalKey key) =>
    find.byWidgetPredicate((w) => w is TourStep && w.stepKey == key);

Rect _tab(WidgetTester tester, GlobalKey key) => tester.getRect(_step(key));

/// The default test font is far wider than real ones and overflows falsely.
Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String file) async =>
      ByteData.sublistView(await File('$dir/$file').readAsBytes());
  for (final family in [
    'Roboto',
    'CupertinoSystemText',
    'CupertinoSystemDisplay',
  ]) {
    final loader = FontLoader(family);
    for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
      loader.addFont(read('Roboto-$weight.ttf'));
    }
    await loader.load();
  }
  await (FontLoader('MaterialIcons')
    ..addFont(read('MaterialIcons-Regular.otf'))).load();
}

void main() {
  final iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

  setUpAll(() async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = binding.defaultBinaryMessenger;
    await _loadFonts();
    final tempDir = Directory.systemTemp.createTempSync('serb_tracker_test');

    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => tempDir.path,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('$_bgGeo/methods'),
      (_) async => <String, Object>{
        'enabled': true,
        'isMoving': false,
        'isFirstBoot': false,
        'trackingMode': 1,
        'schedulerEnabled': false,
        'odometer': 0.0,
      },
    );
    for (final event in ['enabledchange', 'motionchange']) {
      messenger.setMockMethodCallHandler(
        MethodChannel('$_bgGeo/events/$event'),
        (_) async => null,
      );
    }
    PackageInfo.setMockInitialValues(
      appName: 'SerbTracker',
      packageName: 'test',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );

    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await Preferences.init();
    await Preferences.instance.setString(Preferences.username, 'abbas');
    await Preferences.instance.setString(Preferences.roles, 'RepMan');
    await ProductTour.markSeen();

    await DioClient.init();
    DioClient.instance.interceptors.insert(
      0,
      InterceptorsWrapper(
        onRequest:
            (options, handler) => handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: [
                  for (var i = 1; i <= 3; i++)
                    {
                      'S_O_Sub_Id': i,
                      'S_O_No': 'SO-$i',
                      'Cust_Name': 'Customer $i',
                      'S_O_Date': '29/12/2026',
                      'PickupTime': '10:30',
                      'Trans_Name': 'Airport transfer',
                      'Car_No': '1234',
                      'TrackerStatus': i - 1,
                    },
                ],
              ),
            ),
      ),
    );
  });

  for (final (name, screen) in [
    ('closed portrait', _closedPortrait),
    ('closed landscape', _closedLandscape),
    ('open landscape', _openLandscape),
  ]) {
    for (final locale in const [Locale('en'), Locale('ar'), Locale('de')]) {
      testWidgets('iPhone Duo $name ($locale): tabs sit in the vertical bar', (
        tester,
      ) async {
        await _pumpShell(tester, screen, locale: locale);
        expect(tester.takeException(), isNull);

        final onRight = screen.padding.right > 0;
        final bar =
            onRight
                ? Rect.fromLTRB(
                  screen.size.width - 84,
                  0,
                  screen.size.width,
                  screen.size.height,
                )
                : Rect.fromLTRB(0, 0, 84, screen.size.height);
        final tabs = [
          _tab(tester, TourKeys.tabServices),
          _tab(tester, TourKeys.tabTracking),
          _tab(tester, TourKeys.tabSettings),
        ];
        for (final tab in tabs) {
          expect(tab.left, greaterThanOrEqualTo(bar.left));
          expect(tab.right, lessThanOrEqualTo(bar.right));
          // Clear of the camera at whichever end it is.
          expect(tab.top, greaterThanOrEqualTo(84));
          expect(tab.bottom, lessThanOrEqualTo(screen.size.height - 84));
        }
        expect(tabs[0].bottom, lessThanOrEqualTo(tabs[1].top));
        expect(tabs[1].bottom, lessThanOrEqualTo(tabs[2].top));

        final card = _tab(tester, TourKeys.serviceCard);
        expect(card.overlaps(bar), isFalse);
        expect(_tab(tester, TourKeys.logout).overlaps(bar), isFalse);
      }, variant: iOS);
    }
  }

  for (final (name, screen) in [
    ('iPhone Duo open portrait', _openPortrait),
    ('regular iPhone portrait', _regularPortrait),
    ('regular iPhone landscape', _regularLandscape),
  ]) {
    testWidgets('$name: tabs stay at the bottom', (tester) async {
      await _pumpShell(tester, screen);
      expect(tester.takeException(), isNull);
      final services = _tab(tester, TourKeys.tabServices);
      final settings = _tab(tester, TourKeys.tabSettings);
      // The selected tab is slightly taller, so compare centres loosely.
      expect(services.center.dy, closeTo(settings.center.dy, 6));
      expect(services.top, greaterThan(screen.size.height * 0.7));
    }, variant: iOS);
  }

  testWidgets(
    'Android with a one-sided inset keeps the bottom bar',
    (tester) async {
      await _pumpShell(tester, _closedLandscape);
      expect(
        _tab(tester, TourKeys.tabServices).center.dy,
        closeTo(_tab(tester, TourKeys.tabSettings).center.dy, 6),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('orders use two columns only when there is room', (tester) async {
    Rect card(String no) => tester.getRect(
      find.ancestor(of: find.textContaining(no), matching: find.byType(Card)),
    );

    await _pumpShell(tester, _openLandscape);
    expect(card('SO-1').top, card('SO-2').top);
    expect(card('SO-1').right, lessThan(card('SO-2').left));

    await _pumpShell(tester, _closedPortrait);
    expect(card('SO-1').bottom, lessThanOrEqualTo(card('SO-2').top));
  }, variant: iOS);

  testWidgets('folding keeps the selected tab and its state', (tester) async {
    await _pumpShell(tester, _closedPortrait);
    await tester.tap(_step(TourKeys.tabTracking));
    await tester.pump(const Duration(milliseconds: 400));
    final before = tester.state(
      find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'TrackingScreen',
      ),
    );

    for (final screen in [_openPortrait, _closedLandscape, _openLandscape]) {
      _setScreen(tester, screen);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      final after = tester.state(
        find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == 'TrackingScreen',
        ),
      );
      expect(after, same(before));
      expect(_step(TourKeys.trackingSwitch).hitTestable(), findsOneWidget);
    }
  }, variant: iOS);

  testWidgets('settings and tracking fit every Duo posture', (tester) async {
    for (final screen in [
      _closedPortrait,
      _closedLandscape,
      _openLandscape,
      _openPortrait,
    ]) {
      await _pumpShell(tester, screen);
      for (final tab in [TourKeys.tabTracking, TourKeys.tabSettings]) {
        await tester.tap(_step(tab));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
      }
    }
  }, variant: iOS);

  testWidgets('tracking switch is brand green with a white thumb', (
    tester,
  ) async {
    await _pumpShell(tester, _regularPortrait);
    await tester.tap(_step(TourKeys.tabTracking));
    await tester.pump(const Duration(milliseconds: 400));
    final tile = tester.widget<SwitchListTile>(
      find.descendant(
        of: _step(TourKeys.trackingSwitch),
        matching: find.byType(SwitchListTile),
      ),
    );
    expect(tile.value, isTrue);
    expect(tile.activeTrackColor, Brand.green);
    expect(tile.thumbColor!.resolve({WidgetState.selected}), Colors.white);
  }, variant: iOS);
}
