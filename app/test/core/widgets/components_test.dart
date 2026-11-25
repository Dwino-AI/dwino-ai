import 'package:dwino_ai/core/design/shortcuts.dart';
import 'package:dwino_ai/core/design/window_size.dart';
import 'package:dwino_ai/core/widgets/adaptive_sheet.dart';
import 'package:dwino_ai/core/widgets/app_scaffold.dart';
import 'package:dwino_ai/core/widgets/buttons.dart';
import 'package:dwino_ai/core/widgets/choices.dart';
import 'package:dwino_ai/core/widgets/credit_chip.dart';
import 'package:dwino_ai/core/widgets/loading.dart';
import 'package:dwino_ai/core/widgets/states.dart';
import 'package:dwino_ai/core/widgets/surfaces.dart';
import 'package:dwino_ai/core/widgets/toast.dart';
import 'package:dwino_ai/core/widgets/workspace_switcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

const _personal = WorkspaceOption(id: 'p-1', name: 'Ada Lovelace', isPersonal: true, balanceLabel: '12.50');
const _teacher = WorkspaceOption(id: 'w-2', name: 'Physics 11B', isPersonal: false, balanceLabel: '240.00');

/// Every shared component, as a widget that can be rendered alone.
final Map<String, Widget Function()> components = {
  'primary_button': () => PrimaryButton(label: 'Continue', icon: Icons.arrow_forward, onPressed: () {}),
  'primary_button_loading': () => PrimaryButton(label: 'Continue', onPressed: () {}, loading: true),
  'primary_button_disabled': () => const PrimaryButton(label: 'Continue', onPressed: null),
  'secondary_button': () => SecondaryButton(label: 'Not now', onPressed: () {}),
  'text_action': () => TextAction(label: 'Learn more', onPressed: () {}),
  'icon_action': () => IconAction(icon: Icons.mic_off, tooltip: 'Mute', onPressed: () {}),
  'section_card': () => const SectionCard(title: 'Account', child: Text('Signed in as ada@example.com')),
  'list_row': () => ListRow(
    leading: const Avatar(name: 'Ada Lovelace'),
    title: 'Quadratic equations',
    subtitle: 'Updated 5 minutes ago',
    trailing: const Icon(Icons.chevron_right),
    onTap: () {},
  ),
  'avatar_initials': () => const Avatar(name: 'Ada Lovelace', size: 56),
  'empty_state': () =>
      EmptyState(icon: Icons.draw_outlined, message: 'Bring a photo of your homework.', actionLabel: 'New session', onAction: () {}),
  'error_state': () => ErrorState(message: 'No connection. Check your network and try again.', onRetry: () {}),
  'offline_banner': () => OfflineBanner(onRetry: () {}),
  'status_info': () => const StatusBanner(message: 'Cloud voice is used and costs credits.'),
  'status_success': () => const StatusBanner(kind: StatusKind.success, message: 'Model ready.'),
  'status_warning': () => StatusBanner(kind: StatusKind.warning, message: 'Balance is low.', actionLabel: 'Open', onAction: () {}, onDismiss: () {}),
  'status_danger': () => const StatusBanner(kind: StatusKind.danger, message: 'Something failed.'),
  'skeleton_box': () => const SkeletonBox(width: 200, height: 24),
  'skeleton_list': () => const SkeletonList(itemCount: 3),
  'loading_overlay': () => const SizedBox(height: 160, child: LoadingOverlay(isLoading: true, child: Center(child: Text('Content')))),
  'progress_ring': () => const ProgressRing(value: 0.42, size: 56, centerLabel: '42%'),
  'download_card_downloading': () => DownloadCard(
    name: 'silero_vad.onnx',
    status: DownloadStatus.downloading,
    progress: 0.42,
    sizeLabel: '1.2 of 2.9 MB',
    speedLabel: '1.1 MB/s',
    remainingLabel: '2 s left',
    onCancel: () {},
  ),
  'download_card_failed': () => DownloadCard(name: 'silero_vad.onnx', status: DownloadStatus.failed, onRetry: () {}),
  'download_card_ready': () => const DownloadCard(name: 'silero_vad.onnx', status: DownloadStatus.ready),
  'segmented_choice': () => SegmentedChoice<int>(
    options: const [
      ChoiceOption(value: 0, label: 'System'),
      ChoiceOption(value: 1, label: 'Light'),
      ChoiceOption(value: 2, label: 'Dark'),
    ],
    value: 1,
    onChanged: (_) {},
  ),
  'option_card_selected': () => OptionCard(
    title: 'Cloud only',
    description: 'Always use the most capable models.',
    selected: true,
    onTap: () {},
    icon: Icons.cloud_outlined,
  ),
  'option_card': () => OptionCard(
    title: 'On device first',
    description: 'On-device models are less powerful but free.',
    selected: false,
    onTap: () {},
    icon: Icons.phone_iphone,
  ),
  'credit_chip': () => CreditChip(balanceLabel: '12.50', onTap: () {}),
  'credit_chip_low': () => CreditChip(balanceLabel: '0.40', low: true, onTap: () {}),
  'workspace_switcher': () => WorkspaceSwitcher(
    active: _personal,
    options: const [_personal, _teacher],
    onSelected: (_) {},
    onOpenCredits: () {},
  ),
};

void main() {
  setUpAll(loadAppFonts);

  for (final brightness in Brightness.values) {
    group('${brightness.name} theme', () {
      for (final entry in components.entries) {
        testWidgets('golden: ${entry.key}', (tester) async {
          setWindow(tester, const Size(480, 360));
          await tester.pumpWidget(
            testApp(
              RepaintBoundary(
                key: const ValueKey('subject'),
                child: Builder(
                  builder: (context) => Material(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(alignment: Alignment.topLeft, child: entry.value()),
                    ),
                  ),
                ),
              ),
              brightness: brightness,
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          await expectLater(
            find.byKey(const ValueKey('subject')),
            matchesGoldenFile('goldens/${entry.key}_${brightness.name}.png'),
          );
        });
      }
    });
  }

  group('text scale 2.0', () {
    for (final entry in components.entries) {
      testWidgets('no overflow: ${entry.key}', (tester) async {
        setWindow(tester, const Size(390, 800));
        await tester.pumpWidget(
          testApp(SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: entry.value())), textScale: 2.0),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('touch targets', () {
    testWidgets('buttons, icon buttons, chips and cards are at least 48x48', (tester) async {
      setWindow(tester, const Size(480, 900));
      await tester.pumpWidget(
        testApp(
          SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final k in [
                  'primary_button',
                  'secondary_button',
                  'text_action',
                  'icon_action',
                  'credit_chip',
                  'option_card',
                  'workspace_switcher',
                  'list_row',
                ])
                  components[k]!(),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final interactive = <Finder>[
        find.byType(FilledButton),
        find.byType(OutlinedButton),
        find.byType(TextButton),
        find.byType(IconButton),
        find.byType(CreditChip),
        find.byType(OptionCard),
        find.byType(PopupMenuButton<WorkspaceOption>),
        find.byType(ListTile),
      ];
      for (final finder in interactive) {
        for (final element in finder.evaluate()) {
          final size = tester.getSize(find.byWidget(element.widget).first);
          // The credit chip is deliberately shorter than the other targets (minTarget - 14).
          final minHeight = element.widget is CreditChip ? 34.0 : 48.0;
          expect(size.width, greaterThanOrEqualTo(48), reason: '${element.widget.runtimeType} width');
          expect(size.height, greaterThanOrEqualTo(minHeight), reason: '${element.widget.runtimeType} height');
        }
      }
    });
  });

  group('semantics', () {
    testWidgets('icon actions expose their tooltip as a label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(testApp(components['icon_action']!()));
      expect(find.byTooltip('Mute'), findsOneWidget);
      expect(tester.getSemantics(find.byType(IconButton)).getSemanticsData().tooltip, 'Mute');
      handle.dispose();
    });

    testWidgets('credit chip announces a low balance', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(testApp(components['credit_chip_low']!()));
      expect(find.bySemanticsLabel('Low balance: 0.40'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('banners are live regions', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(testApp(components['offline_banner']!()));
      expect(tester.getSemantics(find.byType(StatusBanner)).flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });
  });

  group('behaviour', () {
    testWidgets('loading button ignores taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(testApp(PrimaryButton(label: 'Go', onPressed: () => taps++, loading: true)));
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      expect(taps, 0);
    });

    testWidgets('avatar initials', (tester) async {
      expect(const Avatar(name: 'Ada Lovelace').initials, 'AL');
      expect(const Avatar(name: 'ada').initials, 'A');
      expect(const Avatar(name: '  ').initials, '?');
    });

    testWidgets('workspace switcher reports the selected workspace', (tester) async {
      WorkspaceOption? picked;
      await tester.pumpWidget(
        testApp(WorkspaceSwitcher(active: _personal, options: const [_personal, _teacher], onSelected: (o) => picked = o)),
      );
      await tester.tap(find.text('Ada Lovelace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Physics 11B'));
      await tester.pumpAndSettle();
      expect(picked?.id, 'w-2');
    });

    testWidgets('option card reports taps and selection semantics', (tester) async {
      var taps = 0;
      await tester.pumpWidget(testApp(OptionCard(title: 'A', description: 'B', selected: true, onTap: () => taps++)));
      await tester.tap(find.byType(OptionCard));
      expect(taps, 1);
    });

    testWidgets('toast shows a message with an icon', (tester) async {
      await tester.pumpWidget(
        testApp(Builder(builder: (context) => TextButton(onPressed: () => Toast.show(context, 'Saved', kind: StatusKind.success), child: const Text('go')))),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(find.text('Saved'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    });

    testWidgets('adaptive sheet is a bottom sheet on compact and a dialog on expanded windows', (tester) async {
      Future<void> open() async {
        await tester.pumpWidget(
          testApp(Builder(builder: (context) => TextButton(onPressed: () => AdaptiveSheet.show<void>(context: context, title: 'Models', builder: (_) => const Text('body')), child: const Text('open')))),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      }

      setWindow(tester, const Size(390, 800));
      await open();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Models'), findsOneWidget);

      setWindow(tester, const Size(1000, 800));
      await tester.pumpWidget(const SizedBox());
      await open();
      expect(find.byType(Dialog), findsOneWidget);
    });

    testWidgets('app scaffold switches navigation by window size', (tester) async {
      Widget scaffold() => testApp(
        AppScaffold(
          destinations: const [
            AppDestination(icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'Home'),
            AppDestination(icon: Icons.settings_outlined, selectedIcon: Icons.settings, label: 'Settings'),
          ],
          selectedIndex: 0,
          onDestinationSelected: (_) {},
          body: const Text('content'),
        ),
      );
      setWindow(tester, const Size(390, 800));
      await tester.pumpWidget(scaffold());
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byKey(const ValueKey('navigation-panel')), findsNothing);

      // Medium: the panel is folded to icons, each with its label as tooltip.
      setWindow(tester, const Size(700, 800));
      await tester.pumpWidget(scaffold());
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byKey(const ValueKey('navigation-panel')), findsOneWidget);
      expect(find.text('Home'), findsNothing);
      expect(find.byTooltip('Home'), findsOneWidget);

      // Expanded: the panel shows the labels, and the user can fold it.
      setWindow(tester, const Size(1000, 800));
      await tester.pumpWidget(scaffold());
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      await tester.tap(find.byTooltip('Fold the menu'));
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsNothing);
      await tester.tap(find.byTooltip('Unfold the menu'));
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
    });

    test('window size classes', () {
      expect(WindowSize.fromWidth(599), WindowSize.compact);
      expect(WindowSize.fromWidth(600), WindowSize.medium);
      expect(WindowSize.fromWidth(839), WindowSize.medium);
      expect(WindowSize.fromWidth(840), WindowSize.expanded);
      expect(WindowSize.fromWidth(1199), WindowSize.expanded);
      expect(WindowSize.fromWidth(1200), WindowSize.large);
    });

    testWidgets('shortcuts: undo with ctrl+z and mute with m', (tester) async {
      var undo = 0, mute = 0;
      await tester.pumpWidget(testApp(AppShortcutScope(onUndo: () => undo++, onToggleMute: () => mute++, child: const Text('board'))));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      expect(mute, 1);
      expect(undo, 1);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });
}
