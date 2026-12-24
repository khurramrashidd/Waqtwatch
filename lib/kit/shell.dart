// The common frame: splash + intro, header, left menu, right settings
// sidebar, date/time/weather strip and footer.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'brand.dart';
import 'dates.dart';
import 'store.dart';
import 'update_gate.dart';
import 'weather.dart';
import 'widgets.dart';

Future<void> openLink(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// Runs an app with the Ibtidaa Tech frame around [home].
Future<void> runBrandApp(
  AppInfo info,
  WidgetBuilder home, {
  Future<void> Function()? setup,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  appInfo = info;
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      <String>['Figtree font'],
      'Copyright The Figtree Project Authors. SIL Open Font License 1.1, https://openfontlicense.org',
    );
  });
  await Store.init();
  settings.load();
  weather.loadCache();
  await setup?.call();
  runApp(BrandApp(info: info, home: home));
}

class BrandApp extends StatelessWidget {
  final AppInfo info;
  final WidgetBuilder home;
  const BrandApp({super.key, required this.info, required this.home});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (BuildContext context, _) => MaterialApp(
        title: info.name,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(info, Brightness.light),
        darkTheme: buildTheme(info, Brightness.dark),
        themeMode: settings.theme,
        builder: (BuildContext context, Widget? child) {
          // Respect the phone's text size, plus the in-app size, up to a
          // limit where every screen still fits.
          final MediaQueryData q = MediaQuery.of(context);
          final double s = (q.textScaler.scale(16) / 16 * settings.textScale)
              .clamp(.9, 1.5);
          return MediaQuery(
            data: q.copyWith(textScaler: TextScaler.linear(s)),
            child: UpdateGate(child: child!),
          );
        },
        home: settings.introDone ? Builder(builder: home) : const IntroScreen(),
      ),
    );
  }
}

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});
  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final PageController _pc = PageController();
  int _i = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _finish({required bool withWeather}) {
    settings.update((Settings s) => s.introDone = true);
    if (withWeather) unawaited(weather.enable());
  }

  @override
  Widget build(BuildContext context) {
    final List<IntroPage> pages = appInfo.intro;
    final bool last = _i == pages.length;
    const TextStyle white = TextStyle(color: Colors.white, height: 1.35);
    Widget page(Widget art, String title, String body) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Flexible(child: art),
          const SizedBox(height: 32),
          Text(
            title,
            style: white.copyWith(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: white.copyWith(fontSize: 17, color: const Color(0xFFD3E1F1)),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: kNavy,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Image.asset('assets/full_white.png', height: 40),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pc,
                  onPageChanged: (int i) => setState(() => _i = i),
                  children: <Widget>[
                    for (final IntroPage p in pages)
                      page(RingIcon(p.icon), p.title, p.body),
                    page(
                      const RingIcon(Icons.wb_sunny_outlined),
                      'Weather where you are',
                      'Allow approximate location to see local weather. It is '
                          'used only to fetch the forecast. You can switch it '
                          'off at any time in Settings.',
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    FilledButton(
                      key: const Key('intro-next'),
                      style: FilledButton.styleFrom(
                        backgroundColor: appInfo.accent,
                        foregroundColor: kInk,
                        minimumSize: const Size(0, 52),
                      ),
                      onPressed: () => last
                          ? _finish(withWeather: true)
                          : _pc.nextPage(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                            ),
                      child: Text(last ? 'Turn on weather' : 'Next'),
                    ),
                    TextButton(
                      key: const Key('intro-skip'),
                      onPressed: () => _finish(withWeather: false),
                      child: Text(
                        last ? 'Not now' : 'Skip',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NavItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const NavItem(this.icon, this.label, this.onTap);
}

class BrandShell extends StatelessWidget {
  final Widget body;
  final List<NavItem> menu;
  final List<Widget> actions;
  final List<Widget> extraSettings;
  final Widget? bottomNav;
  final String? title;
  final bool showFooter;
  const BrandShell({
    super.key,
    required this.body,
    required this.menu,
    this.actions = const <Widget>[],
    this.extraSettings = const <Widget>[],
    this.bottomNav,
    this.title,
    this.showFooter = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (BuildContext c) => IconButton(
            key: const Key('open-menu'),
            tooltip: 'Menu',
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(c).openDrawer(),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Image.asset('assets/emblem_white.png', width: 26, height: 28),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                title ?? appInfo.name,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          ...actions,
          IconButton(
            key: const Key('toggle-dark'),
            tooltip: 'Light or dark',
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: () => settings.toggleDark(Theme.of(context).brightness),
          ),
          Builder(
            builder: (BuildContext c) => IconButton(
              key: const Key('open-settings'),
              tooltip: 'Settings',
              icon: const Icon(Icons.tune),
              onPressed: () => Scaffold.of(c).openEndDrawer(),
            ),
          ),
        ],
      ),
      drawer: _Menu(menu),
      endDrawer: _SettingsBar(extraSettings),
      body: Column(
        children: <Widget>[
          const InfoStrip(),
          Expanded(child: body),
          if (showFooter && MediaQuery.viewInsetsOf(context).bottom == 0)
            const BrandFooter(),
        ],
      ),
      bottomNavigationBar: bottomNav == null
          ? null
          : MediaQuery.withNoTextScaling(child: bottomNav!),
    );
  }
}

/// Date, day, live time and weather, on the header colour.
class InfoStrip extends StatefulWidget {
  const InfoStrip({super.key});
  @override
  State<InfoStrip> createState() => _InfoStripState();
}

class _InfoStripState extends State<InfoStrip> with WidgetsBindingObserver {
  late Timer _t;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    unawaited(weather.refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) unawaited(weather.refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime n = DateTime.now();
    const TextStyle s = TextStyle(
      color: Colors.white,
      fontSize: 13.5,
      fontWeight: FontWeight.w500,
    );
    return Container(
      color: Brand.of(context).header,
      padding: const EdgeInsets.fromLTRB(16, 0, 10, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(text: '${day3(n)}, ${fmtDate(n)}   '),
                    TextSpan(
                      text: fmtTime(n, h24: settings.use24h, seconds: true),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: kTabular,
                      ),
                    ),
                  ],
                ),
                style: s,
                maxLines: 1,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ListenableBuilder(
            listenable: weather,
            builder: (BuildContext context, _) {
              final WeatherNow? w = settings.weatherOn ? weather.now : null;
              final String text = w != null
                  ? w.temp
                  : !settings.weatherOn
                  ? 'Weather'
                  : weather.busy
                  ? 'Updating'
                  : weather.problem ?? 'Weather';
              return InkWell(
                key: const Key('weather-chip'),
                borderRadius: BorderRadius.circular(6),
                onTap: () => _showWeather(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 5,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        w?.icon ?? Icons.wb_cloudy_outlined,
                        size: 18,
                        color: Brand.of(context).accent,
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Text(
                          w != null && w.place.isNotEmpty
                              ? '$text ${w.place}'
                              : text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: s.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

void _showWeather(BuildContext context) {
  if (!settings.weatherOn) unawaited(weather.enable());
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => ListenableBuilder(
      listenable: weather,
      builder: (BuildContext context, _) {
        final WeatherNow? w = weather.now;
        final Brand b = Brand.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (w == null)
                  Text(
                    weather.busy
                        ? 'Getting the weather for your area.'
                        : '${weather.problem ?? 'No weather yet'}. Check that '
                              'location and internet are on, then refresh.',
                    style: const TextStyle(fontSize: 17),
                  )
                else ...<Widget>[
                  Row(
                    children: <Widget>[
                      Icon(w.icon, size: 52, color: b.accentText),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              w.temp,
                              style: const TextStyle(
                                fontSize: 34,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              w.place.isEmpty
                                  ? w.label
                                  : '${w.label} in ${w.place}',
                              style: const TextStyle(fontSize: 16),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  KeyValue('Wind', '${(w.wind * 3.6).round()} km/h'),
                  KeyValue('Humidity', '${w.humidity.round()}%'),
                  KeyValue(
                    w.stale ? 'Last saved' : 'Updated',
                    '${day3(w.at)} ${fmtTime(w.at, h24: settings.use24h)}',
                  ),
                  if (weather.problem != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${weather.problem}. Showing the last saved weather.',
                        style: TextStyle(color: b.muted),
                      ),
                    ),
                ],
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: weather.busy
                      ? null
                      : () => weather.refresh(force: true, ask: true),
                  icon: const Icon(Icons.refresh),
                  label: Text(weather.busy ? 'Updating' : 'Refresh'),
                ),
                const SizedBox(height: 10),
                Text(
                  'Based on data from MET Norway (CC BY 4.0). Place name by BigDataCloud.',
                  style: TextStyle(fontSize: 12, color: b.muted),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class BrandFooter extends StatelessWidget {
  const BrandFooter({super.key});
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: b.card,
      child: InkWell(
        onTap: () => openLink('https://ibtidaatech.com/'),
        child: Container(
          height: 34,
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: b.line)),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Image.asset(
                'assets/emblem_${dark ? 'white' : 'navy'}.png',
                height: 17,
              ),
              const SizedBox(width: 8),
              Text(
                'Designed and developed by Ibtidaa Tech',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: b.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  final List<NavItem> items;
  const _Menu(this.items);
  @override
  Widget build(BuildContext context) {
    Widget tile(IconData i, String t, VoidCallback f) => ListTile(
      leading: Icon(i),
      title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
      visualDensity: VisualDensity.compact,
      onTap: () {
        Navigator.pop(context);
        f();
      },
    );
    return Drawer(
      child: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            color: Brand.of(context).header,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 20,
              20,
              18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Image.asset('assets/full_white.png', height: 46),
                const SizedBox(height: 16),
                Text(
                  appInfo.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  appInfo.tagline,
                  style: const TextStyle(
                    color: Color(0xFFC9DAEE),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: <Widget>[
                for (final NavItem n in items) tile(n.icon, n.label, n.onTap),
                const Divider(height: 17),
                tile(
                  Icons.share_outlined,
                  'Share ${appInfo.name}',
                  () => Share.share('${appInfo.shareLine}\n${appInfo.playUrl}'),
                ),
                tile(
                  Icons.star_outline,
                  'Rate on Play Store',
                  () => openLink(appInfo.playUrl),
                ),
                tile(
                  Icons.mail_outline,
                  'Send feedback',
                  () => openLink(
                    'mailto:ibtidaatech@gmail.com?subject=${appInfo.name}%20feedback',
                  ),
                ),
                tile(Icons.info_outline, 'About', () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AboutScreen(),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsBar extends StatelessWidget {
  final List<Widget> extra;
  const _SettingsBar(this.extra);

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: settings,
          builder: (BuildContext context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            children: <Widget>[
              const Text(
                'Settings',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SectionTitle('Theme'),
              Pick<ThemeMode>(
                value: settings.theme,
                options: const <ThemeMode, String>{
                  ThemeMode.light: 'Light',
                  ThemeMode.dark: 'Dark',
                  ThemeMode.system: 'Phone',
                },
                onChanged: (ThemeMode m) =>
                    settings.update((Settings s) => s.theme = m),
              ),
              const SectionTitle('Text size'),
              Pick<int>(
                value: settings.textStep,
                options: const <int, String>{
                  0: 'Normal',
                  1: 'Large',
                  2: 'Larger',
                },
                onChanged: (int m) =>
                    settings.update((Settings s) => s.textStep = m),
              ),
              ...extra,
              const SectionTitle('Date and weather'),
              _sw('Weather for my area', settings.weatherOn, (bool v) {
                if (v) {
                  unawaited(weather.enable());
                } else {
                  settings.update((Settings s) => s.weatherOn = false);
                }
              }),
              _sw(
                '24-hour clock',
                settings.use24h,
                (bool v) => settings.update((Settings s) => s.use24h = v),
              ),
              _sw(
                'Temperature in °F',
                settings.fahrenheit,
                (bool v) => settings.update((Settings s) => s.fahrenheit = v),
              ),
              const SectionTitle('Touch'),
              _sw(
                'Vibrate on tap',
                settings.haptics,
                (bool v) => settings.update((Settings s) => s.haptics = v),
              ),
              const SectionTitle('Your data'),
              Text(
                'Saved only on this phone. Back it up before you change phones.',
                style: TextStyle(
                  color: Brand.of(context).muted,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Share.share(
                        Store.exportAll(appInfo.slug),
                        subject: '${appInfo.name} backup',
                      ),
                      child: const Text('Back up'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _restore(context),
                      child: const Text('Restore'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sw(String t, bool v, ValueChanged<bool> f) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    title: Text(t, style: const TextStyle(fontSize: 15.5)),
    value: v,
    onChanged: f,
  );

  Future<void> _restore(BuildContext context) async {
    final TextEditingController c = TextEditingController();
    final String? text = await showDialog<String>(
      context: context,
      builder: (BuildContext d) => AlertDialog(
        title: const Text('Restore backup'),
        content: TextField(
          controller: c,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Paste the backup text here',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, c.text),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (text == null || !context.mounted) return;
    final String? err = Store.importAll(appInfo.slug, text);
    if (err == null) {
      settings.load();
      onRestored?.call();
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(err ?? 'Backup restored')));
  }
}

/// Each app sets this to reload its own saved data after a restore.
VoidCallback? onRestored;

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Brand b = Brand.of(context);
    Widget link(IconData i, String t, String url) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(i),
      title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: Icon(Icons.north_east, size: 18, color: b.muted),
      onTap: () => openLink(url),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: Image.asset(
              'assets/full_${dark ? 'white' : 'navy'}.png',
              height: 70,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            '${appInfo.name} ${AppInfo.version}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '${appInfo.tagline}. Designed and developed by Ibtidaa Tech.',
            style: TextStyle(fontSize: 16, color: b.muted),
          ),
          const SectionTitle('Ibtidaa Tech'),
          link(Icons.language, 'Website', 'https://ibtidaatech.com/'),
          link(
            Icons.smart_display_outlined,
            'YouTube',
            'https://www.youtube.com/@IbtidaaTech',
          ),
          link(
            Icons.photo_camera_outlined,
            'Instagram',
            'https://www.instagram.com/ibtidaatech/',
          ),
          link(
            Icons.work_outline,
            'LinkedIn',
            'https://www.linkedin.com/company/ibtidaatech/',
          ),
          link(
            Icons.campaign_outlined,
            'WhatsApp channel',
            'https://whatsapp.com/channel/0029Vb6R2Pq0wajovObeUw1d',
          ),
          link(
            Icons.mail_outline,
            'ibtidaatech@gmail.com',
            'mailto:ibtidaatech@gmail.com',
          ),
          const SectionTitle('Legal'),
          link(Icons.shield_outlined, 'Privacy policy', appInfo.privacyUrl),
          link(
            Icons.cloud_outlined,
            'Weather data by MET Norway, CC BY 4.0',
            'https://creativecommons.org/licenses/by/4.0/',
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.article_outlined),
            title: const Text(
              'Open-source licences',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            onTap: () => showLicensePage(
              context: context,
              applicationName: appInfo.name,
              applicationVersion: AppInfo.version,
            ),
          ),
        ],
      ),
    );
  }
}
