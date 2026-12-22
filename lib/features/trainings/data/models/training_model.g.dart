// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'training_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TrainingModelAdapter extends TypeAdapter<TrainingModel> {
  @override
  final int typeId = 3;

  @override
  TrainingModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TrainingModel(
      id: fields[0] as String,
      date: fields[1] as DateTime,
      type: fields[2] as String,
      durationMinutes: fields[3] as int?,
      distanceKm: fields[4] as double?,
      runSeconds: fields[5] as int?,
      categories: (fields[6] as List).cast<String>(),
      notes: fields[7] as String?,
      kmPaces: (fields[8] as List?)?.cast<int>(),
      effort: fields[9] as int?,
      surface: fields[10] as String?,
      runKind: fields[11] as String?,
      avgHeartRate: fields[12] as int?,
      maxHeartRate: fields[13] as int?,
      elevationMeters: fields[14] as int?,
      calories: fields[15] as int?,
      cadence: fields[16] as int?,
      steps: fields[17] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, TrainingModel obj) {
    writer
      ..writeByte(18)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.date)
      ..writeByte(2)
      ..write(obj.type)
      ..writeByte(3)
      ..write(obj.durationMinutes)
      ..writeByte(4)
      ..write(obj.distanceKm)
      ..writeByte(5)
      ..write(obj.runSeconds)
      ..writeByte(6)
      ..write(obj.categories)
      ..writeByte(7)
      ..write(obj.notes)
      ..writeByte(8)
      ..write(obj.kmPaces)
      ..writeByte(9)
      ..write(obj.effort)
      ..writeByte(10)
      ..write(obj.surface)
      ..writeByte(11)
      ..write(obj.runKind)
      ..writeByte(12)
      ..write(obj.avgHeartRate)
      ..writeByte(13)
      ..write(obj.maxHeartRate)
      ..writeByte(14)
      ..write(obj.elevationMeters)
      ..writeByte(15)
      ..write(obj.calories)
      ..writeByte(16)
      ..write(obj.cadence)
      ..writeByte(17)
      ..write(obj.steps);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrainingModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
