import 'package:hive/hive.dart';

part 'training_model.g.dart';

/// Record Hive di un allenamento. `type` e `categories` sono salvati come
/// nomi degli enum (non indici), così riordinarli non rompe i dati.
@HiveType(typeId: 3)
class TrainingModel extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  DateTime date;

  @HiveField(2)
  String type;

  @HiveField(3)
  int? durationMinutes;

  @HiveField(4)
  double? distanceKm;

  @HiveField(5)
  int? runSeconds;

  @HiveField(6)
  List<String> categories;

  @HiveField(7)
  String? notes;

  // Aggiunti dopo: null negli allenamenti salvati prima.

  @HiveField(8)
  List<int>? kmPaces;

  @HiveField(9)
  int? effort;

  @HiveField(10)
  String? surface;

  @HiveField(11)
  String? runKind;

  @HiveField(12)
  int? avgHeartRate;

  @HiveField(13)
  int? maxHeartRate;

  @HiveField(14)
  int? elevationMeters;

  @HiveField(15)
  int? calories;

  @HiveField(16)
  int? cadence;

  @HiveField(17)
  int? steps;

  TrainingModel({
    required this.id,
    required this.date,
    required this.type,
    this.durationMinutes,
    this.distanceKm,
    this.runSeconds,
    this.categories = const [],
    this.notes,
    this.kmPaces,
    this.effort,
    this.surface,
    this.runKind,
    this.avgHeartRate,
    this.maxHeartRate,
    this.elevationMeters,
    this.calories,
    this.cadence,
    this.steps,
  });
}
