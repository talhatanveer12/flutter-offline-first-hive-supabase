import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

/// A habit as the app sees it. Stored in Hive first, uploaded to Supabase later.
class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.updatedAt,
    this.ownerId,
  });

  /// Creates a new habit with a client-generated id, so it can be saved
  /// offline and uploaded later without the server assigning ids.
  factory Habit.create(String name, {String? ownerId}) => Habit(
    id: const Uuid().v4(),
    name: name,
    ownerId: ownerId,
    updatedAt: DateTime.now().toUtc(),
  );

  factory Habit.fromRow(Map<String, dynamic> row) => Habit(
    id: row['id'] as String,
    ownerId: row['user_id'] as String?,
    name: row['name'] as String,
    updatedAt: DateTime.parse(row['updated_at'] as String).toUtc(),
  );

  final String id;

  /// Null while the habit belongs to a guest.
  final String? ownerId;
  final String name;

  /// Always UTC. Used to resolve conflicts: the newest change wins.
  final DateTime updatedAt;

  Habit copyWith({String? ownerId, String? name, DateTime? updatedAt}) => Habit(
    id: id,
    ownerId: ownerId ?? this.ownerId,
    name: name ?? this.name,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  /// The row sent to the `public.habits` table.
  Map<String, dynamic> toRow() => {
    'id': id,
    'user_id': ownerId,
    'name': name,
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };
}

/// Hand-written Hive adapter, so the sample needs no code generation.
class HabitAdapter extends TypeAdapter<Habit> {
  @override
  final int typeId = 0;

  @override
  Habit read(BinaryReader reader) {
    final id = reader.readString();
    final hasOwner = reader.readBool();
    final ownerId = hasOwner ? reader.readString() : null;
    final name = reader.readString();
    final updatedAt = DateTime.fromMillisecondsSinceEpoch(
      reader.readInt(),
      isUtc: true,
    );
    return Habit(id: id, ownerId: ownerId, name: name, updatedAt: updatedAt);
  }

  @override
  void write(BinaryWriter writer, Habit obj) {
    writer
      ..writeString(obj.id)
      ..writeBool(obj.ownerId != null);
    if (obj.ownerId != null) writer.writeString(obj.ownerId!);
    writer
      ..writeString(obj.name)
      ..writeInt(obj.updatedAt.millisecondsSinceEpoch);
  }
}
