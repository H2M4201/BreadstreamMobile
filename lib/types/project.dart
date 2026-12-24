import '../utils/json.dart';

class Project {
  Project.fromJson(Json j)
    : id = j.str('id'),
      ownerId = j.str('ownerId'),
      name = j.str('name'),
      description = j.str('description'),
      product = j.str('product', 'breadstream'),
      streamKey = j.str('streamKey'),
      rawStreamKey = j.str('rawStreamKey'),
      isActive = j.boolean('isActive'),
      autoRecordEnabled = j.boolean('autoRecordEnabled'),
      status = j.str('status', 'offline'),
      destinationCount = j.integer('destinationCount'),
      createdAt = j.str('createdAt'),
      role = j.strN('role');

  Project._(Project p, this.streamKey, this.rawStreamKey)
    : id = p.id,
      ownerId = p.ownerId,
      name = p.name,
      description = p.description,
      product = p.product,
      isActive = p.isActive,
      autoRecordEnabled = p.autoRecordEnabled,
      status = p.status,
      destinationCount = p.destinationCount,
      createdAt = p.createdAt,
      role = p.role;

  Project withStreamKey(RotatedKey key) => Project._(this, key.streamKey, key.rawStreamKey);

  final String id, ownerId, name, description, createdAt;

  /// breadstream | breadplay
  final String product;
  final String streamKey, rawStreamKey;
  final bool isActive, autoRecordEnabled;

  /// live | offline
  final String status;
  final int destinationCount;

  /// owner | admin | editor | viewer
  final String? role;
}

typedef RotatedKey = ({String streamKey, String rawStreamKey});
