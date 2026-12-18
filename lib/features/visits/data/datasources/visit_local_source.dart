import 'dart:async';

import 'package:hive_flutter/hive_flutter.dart';

import '../../domain/entities/visit.dart';
import '../models/visit_mapper.dart';

class VisitLocalSource {
  VisitLocalSource(this._box);
  final Box<dynamic> _box;

  static Future<VisitLocalSource> open() async {
    await Hive.initFlutter();
    return VisitLocalSource(
      await Hive.openBox<dynamic>('visits', crashRecovery: false),
    );
  }

  List<Visit> read() => List.unmodifiable([
    for (final key in _box.keys)
      VisitMapper.decode(key as Object, _box.get(key)),
  ]);

  Stream<List<Visit>> watch() => Stream.multi((controller) {
    void snapshot() {
      try {
        controller.add(read());
      } catch (error, stack) {
        controller.addError(error, stack);
      }
    }

    // Subscribe first so even writes triggered by the initial snapshot are seen.
    final subscription = _box.watch().listen(
      (_) => snapshot(),
      onError: controller.addError,
      onDone: controller.close,
    );
    controller.onCancel = subscription.cancel;
    snapshot();
  });

  Future<void> save(Visit visit) async {
    if (_box.containsKey(visit.id)) throw StateError('Visit already exists');
    await _box.put(visit.id, VisitMapper.encode(visit));
  }

  Future<void> update(Visit visit) async {
    if (!_box.containsKey(visit.id)) throw StateError('Visit does not exist');
    VisitMapper.decode(visit.id, _box.get(visit.id));
    await _box.put(visit.id, VisitMapper.encode(visit));
  }
}
