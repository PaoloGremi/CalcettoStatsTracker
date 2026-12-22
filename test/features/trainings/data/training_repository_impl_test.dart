import 'dart:io';

import 'package:calcetto_tracker/core/error/failure.dart';
import 'package:calcetto_tracker/features/trainings/data/datasources/training_local_datasource.dart';
import 'package:calcetto_tracker/features/trainings/data/models/training_model.dart';
import 'package:calcetto_tracker/features/trainings/data/repositories/training_repository_impl.dart';
import 'package:calcetto_tracker/features/trainings/domain/entities/training.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// Scrive come faceva l'app prima dei dati facoltativi: solo 8 campi.
class _OldAdapter extends TypeAdapter<TrainingModel> {
  @override
  int get typeId => 3;

  @override
  TrainingModel read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, TrainingModel obj) {
    final values = [
      obj.id, obj.date, obj.type, obj.durationMinutes, //
      obj.distanceKm, obj.runSeconds, obj.categories, obj.notes,
    ];
    writer.writeByte(values.length);
    for (final (i, value) in values.indexed) {
      writer
        ..writeByte(i)
        ..write(value);
    }
  }
}

Training _t(String id, DateTime date) => Training(
      id: id,
      date: date,
      type: TrainingType.running,
      distanceKm: 5,
      runSeconds: 1500,
    );

void main() {
  late Directory tempDir;
  late Box<TrainingModel> box;
  late TrainingRepositoryImpl repository;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('training_repository_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(TrainingModelAdapter());
    }
    box = await Hive.openBox<TrainingModel>('trainingsBox');
    repository = TrainingRepositoryImpl(
        localDataSource: TrainingLocalDataSource(box: box));
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  List<Training> all(result) =>
      result.fold((List<Training> v) => v, (_) => throw 'failure');

  test('empty box returns empty list', () async {
    expect(all(await repository.getAllTrainings()), isEmpty);
  });

  test('save then getAll returns it', () async {
    final result =
        await repository.saveTraining(_t('a', DateTime(2026, 10, 1)));

    expect(result.isSuccess, isTrue);
    final list = all(await repository.getAllTrainings());
    expect(list.single.id, 'a');
    expect(list.single.distanceKm, 5);
  });

  test('saving the same id updates instead of duplicating', () async {
    await repository.saveTraining(_t('a', DateTime(2026, 10, 1)));
    await repository
        .saveTraining(_t('a', DateTime(2026, 10, 1)).copyWith(distanceKm: 8));

    final list = all(await repository.getAllTrainings());
    expect(list, hasLength(1));
    expect(list.single.distanceKm, 8);
  });

  test('getAll is sorted newest first', () async {
    await repository.saveTraining(_t('old', DateTime(2026, 9, 1)));
    await repository.saveTraining(_t('new', DateTime(2026, 10, 1)));
    await repository.saveTraining(_t('mid', DateTime(2026, 9, 15)));

    expect(all(await repository.getAllTrainings()).map((t) => t.id),
        ['new', 'mid', 'old']);
  });

  test('delete removes it', () async {
    await repository.saveTraining(_t('a', DateTime(2026, 10, 1)));

    final result = await repository.deleteTraining('a');

    expect(result.isSuccess, isTrue);
    expect(all(await repository.getAllTrainings()), isEmpty);
  });

  test('closed box returns CacheFailure', () async {
    await box.close();

    final result =
        await repository.saveTraining(_t('a', DateTime(2026, 10, 1)));

    expect(result.fold((_) => null, (f) => f), isA<CacheFailure>());
  });

  test('reads trainings saved before the optional data existed', () async {
    Hive.registerAdapter(_OldAdapter(), override: true);
    await box.put(
        'old',
        TrainingModel(
            id: 'old',
            date: DateTime(2026, 10, 1),
            type: 'running',
            distanceKm: 5,
            runSeconds: 1500,
            notes: 'nota'));
    await box.close();
    Hive.registerAdapter(TrainingModelAdapter(), override: true);
    box = await Hive.openBox<TrainingModel>('trainingsBox');
    repository = TrainingRepositoryImpl(
        localDataSource: TrainingLocalDataSource(box: box));

    final t = all(await repository.getAllTrainings()).single;
    expect(t.paceSecondsPerKm, 300);
    expect(t.notes, 'nota');
    expect(t.details.kmPaces, isEmpty);
    expect(t.details.hasTrackerData, isFalse);
  });

  test('optional data survives closing the box', () async {
    await repository.saveTraining(_t('d', DateTime(2026, 10, 1)).copyWith(
        details: const RunDetails(
            kmPaces: [300, 300, 290, 310, 300],
            effort: 6,
            surface: RunSurface.track,
            kind: RunKind.race,
            avgHeartRate: 150,
            steps: 1)));
    await box.close();
    box = await Hive.openBox<TrainingModel>('trainingsBox');
    repository = TrainingRepositoryImpl(
        localDataSource: TrainingLocalDataSource(box: box));

    final d = all(await repository.getAllTrainings()).single.details;
    expect(d.kmPaces, [300, 300, 290, 310, 300]);
    expect(d.effort, 6);
    expect(d.surface, RunSurface.track);
    expect(d.kind, RunKind.race);
    expect(d.avgHeartRate, 150);
  });
}
