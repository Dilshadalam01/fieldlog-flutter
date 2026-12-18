import 'dart:async';

import 'package:fieldlog/app.dart';
import 'package:fieldlog/features/visits/data/datasources/fake_visit_remote.dart';
import 'package:fieldlog/features/visits/domain/entities/visit.dart';
import 'package:fieldlog/features/visits/domain/enums/sync_status.dart';
import 'package:fieldlog/features/visits/domain/enums/visit_outcome.dart';
import 'package:fieldlog/features/visits/domain/services/visit_sync_service.dart';
import 'package:fieldlog/features/visits/presentation/widgets/sync_status_badge.dart';
import 'package:fieldlog/features/visits/presentation/widgets/visit_summary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/memory_visit_repository.dart';

void main() {
  late MemoryVisitRepository repo;
  late DateTime now;
  setUp(() {
    now = DateTime(2026, 3, 10, 12);
    repo = MemoryVisitRepository();
    addTearDown(() => repo.changes.close());
  });

  Future<void> tap(WidgetTester t, String label) async {
    final target = find.text(label);
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(
      FieldLogApp(
        repository: repo,
        now: () => now,
        remote: FakeVisitRemote(mode: 'success', latency: Duration.zero),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('No visits yet'), findsOneWidget);
    expect(find.text('Log visit'), findsOneWidget);
    await tap(t, 'Log visit');
  }

  testWidgets(
    'validates fields, saves offline and updates the list and counts',
    (t) async {
      await open(t);
      for (final input in ['', '   ']) {
        await t.enterText(find.byType(TextField).first, input);
        await tap(t, 'Save visit');
        expect(find.text('Enter a shop name'), findsOneWidget);
        expect(find.text('Select a visit outcome'), findsOneWidget);
        expect(repo.writes, 0);
      }
      await t.enterText(find.byType(TextField).first, '  Central  ');
      await tap(t, 'No order');
      await tap(t, 'Save visit');
      expect(find.text('Central'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SyncStatusBadge),
          matching: find.text('Synced'),
        ),
        findsOneWidget,
      );
      expect(repo.visits.single.note, isEmpty);
      expect(repo.visits.single.createdAt.isUtc, isTrue);
      expect(repo.visits.single.retryCount, 0);
      now = now.add(const Duration(minutes: 1));
      await t.pump(const Duration(seconds: 3));
      await tap(t, 'Log visit');
      await t.enterText(find.byType(TextField).first, 'Market');
      await tap(t, 'Order placed');
      await t.enterText(find.byType(TextField).last, '  Paid  ');
      await tap(t, 'Save visit');
      expect(find.text('Paid'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SyncStatusBadge),
          matching: find.text('Synced'),
        ),
        findsNWidgets(2),
      );
      expect(
        t.getTopLeft(find.text('Market')).dy,
        lessThan(t.getTopLeft(find.text('Central')).dy),
      );
      final summary = t.widget<VisitSummary>(find.byType(VisitSummary));
      expect([summary.total, summary.synced, summary.outstanding], [2, 2, 0]);
    },
  );

  testWidgets('failed write preserves values and rapid taps save once', (
    t,
  ) async {
    await open(t);
    await t.enterText(find.byType(TextField).first, 'Acme');
    await tap(t, 'Shop closed');
    await t.enterText(find.byType(TextField).last, 'Back tomorrow');
    repo.fail = true;
    await tap(t, 'Save visit');
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(find.text('Acme'), findsOneWidget);
    expect(find.text('Back tomorrow'), findsOneWidget);
    repo.fail = false;
    final gate = repo.gate = Completer<void>();
    final save = find.text('Save visit');
    await t.ensureVisible(save);
    await t.pumpAndSettle();
    await t.tap(save);
    await t.tap(save);
    await t.pump();
    expect(repo.writes, 2);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    gate.complete();
    await t.pumpAndSettle();
    expect(repo.visits.single.note, 'Back tomorrow');
    expect(
      find.descendant(
        of: find.byType(SyncStatusBadge),
        matching: find.text('Synced'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('narrow screen and large text handle long visits', (t) async {
    t.view.physicalSize = const Size(320, 560);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await open(t);
    await t.enterText(find.byType(TextField).first, 'Market ' * 20);
    await tap(t, 'Shop closed');
    await t.enterText(find.byType(TextField).last, 'Long note ' * 50);
    await tap(t, 'Save visit');
    await t.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(SyncStatusBadge),
        matching: find.text('Synced'),
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('reload recovers from a stream error', (t) async {
    await t.pumpWidget(
      FieldLogApp(
        repository: repo,
        now: () => now,
        remote: FakeVisitRemote(mode: 'success', latency: Duration.zero),
      ),
    );
    await t.pumpAndSettle();
    repo.changes.addError(StateError('read failed'));
    await t.pumpAndSettle();
    await tap(t, 'Reload');
    expect(find.text('No visits yet'), findsOneWidget);
  });

  testWidgets('failed visits can be retried individually and together', (
    t,
  ) async {
    final visit = Visit(
      id: '1',
      shopName: 'Store',
      outcome: VisitOutcome.shopClosed,
      createdAt: now,
      syncStatus: SyncStatus.failed,
      retryCount: 4,
    );
    repo.visits.addAll([
      visit,
      visit.copyWith(id: '2'),
      visit.copyWith(id: '3'),
    ]);
    await t.pumpWidget(
      FieldLogApp(
        repository: repo,
        now: () => now,
        remote: FakeVisitRemote(mode: 'success', latency: Duration.zero),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Failed'), findsWidgets);
    await t.ensureVisible(find.text('Retry').first);
    await t.tap(find.text('Retry').first);
    await t.pumpAndSettle();
    expect(
      repo.visits.where((v) => v.syncStatus == SyncStatus.synced),
      hasLength(1),
    );
    await tap(t, 'Retry all');
    expect(repo.visits.every((v) => v.syncStatus == SyncStatus.synced), isTrue);
  });

  testWidgets(
    'one active timer retries when due and resume catches missed deadlines',
    (tester) async {
      var now = DateTime.utc(2026);
      final service = VisitSyncService(
        repo,
        FakeVisitRemote(mode: 'fail', latency: Duration.zero),
        now: () => now,
        onError: (e, s) => fail(e.toString()),
      );
      repo.visits.add(
        Visit(
          id: 'a',
          shopName: 'Shop',
          outcome: VisitOutcome.shopClosed,
          createdAt: now,
        ),
      );
      service.resume();
      await tester.pump();
      await tester.pump(Duration.zero);
      expect(repo.visits.single.retryCount, 1);
      now = now.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      expect(repo.visits.single.retryCount, 2);
      service.pause();
      now = now.add(const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 15));
      expect(repo.visits.single.retryCount, 2);
      service.resume();
      await tester.pump();
      await tester.pump(Duration.zero);
      expect(repo.visits.single.retryCount, 3);
      service.dispose();
    },
  );

  testWidgets('badges distinguish all four states without relying on color', (
    t,
  ) async {
    for (final (status, label) in [
      (SyncStatus.pending, 'Pending'),
      (SyncStatus.syncing, 'Syncing'),
      (SyncStatus.synced, 'Synced'),
      (SyncStatus.failed, 'Failed'),
    ]) {
      await t.pumpWidget(
        MaterialApp(home: Scaffold(body: SyncStatusBadge(status))),
      );
      expect(find.text(label), findsOneWidget);
      expect(
        find.byType(CircularProgressIndicator),
        status == SyncStatus.syncing ? findsOneWidget : findsNothing,
      );
    }
  });
}
