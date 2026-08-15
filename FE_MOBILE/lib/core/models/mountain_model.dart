class MountainModel {
  const MountainModel({
    required this.id,
    required this.name,
    required this.location,
    this.elevation = 0,
    this.difficulty = 'medium',
    this.imageUrl,
    this.description,
  });

  final String id;
  final String name;
  final String location;
  final double elevation;
  final String difficulty;
  final String? imageUrl;
  final String? description;

  factory MountainModel.fromJson(Map<String, dynamic> json) => MountainModel(
        id: json['id'] as String,
        name: json['name'] as String,
        location: json['location'] as String,
        elevation: (json['elevation'] as num?)?.toDouble() ?? 0,
        difficulty: json['difficulty'] as String? ?? 'medium',
        imageUrl: json['image_url'] as String?,
        description: json['description'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'location': location,
        'elevation': elevation,
        'difficulty': difficulty,
        'image_url': imageUrl,
        'description': description,
      };
}

class TrailModel {
  const TrailModel({
    required this.id,
    required this.mountainId,
    required this.name,
    this.distanceKm = 0,
    this.estimatedHours = 0,
  });

  final String id;
  final String mountainId;
  final String name;
  final double distanceKm;
  final double estimatedHours;

  factory TrailModel.fromJson(Map<String, dynamic> json) => TrailModel(
        id: json['id'] as String,
        mountainId: json['mountain_id'] as String,
        name: json['name'] as String,
        distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0,
        estimatedHours: (json['estimated_hours'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'mountain_id': mountainId,
        'name': name,
        'distance_km': distanceKm,
        'estimated_hours': estimatedHours,
      };
}
