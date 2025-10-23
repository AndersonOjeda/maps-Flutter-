import 'package:latlong2/latlong.dart';

enum IncidentType {
  pothole('Hueco en la vía', '🕳️'),
  streetLight('Alumbrado dañado', '💡'),
  garbage('Basuras acumuladas', '🗑️'),
  brokenSidewalk('Andén roto', '🚶'),
  waterLeak('Fuga de agua', '💧'),
  trafficSign('Señal de tránsito dañada', '🚦'),
  other('Otro', '❓');

  const IncidentType(this.displayName, this.icon);
  final String displayName;
  final String icon;
}

enum IncidentStatus {
  pending('Pendiente', '⏳'),
  inProgress('En progreso', '🔄'),
  resolved('Resuelto', '✅'),
  rejected('Rechazado', '❌');

  const IncidentStatus(this.displayName, this.icon);
  final String displayName;
  final String icon;
}

class Incident {
  final String? id;
  final String title;
  final String description;
  final IncidentType type;
  final IncidentStatus status;
  final LatLng location;
  final String? imageUrl;
  final String reportedBy;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? adminNotes;

  const Incident({
    this.id,
    required this.title,
    required this.description,
    required this.type,
    this.status = IncidentStatus.pending,
    required this.location,
    this.imageUrl,
    required this.reportedBy,
    required this.createdAt,
    this.updatedAt,
    this.adminNotes,
  });

  // Convertir desde JSON (Supabase)
  factory Incident.fromJson(Map<String, dynamic> json) {
    return Incident(
      id: json['id']?.toString(),
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      type: IncidentType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => IncidentType.other,
      ),
      status: IncidentStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => IncidentStatus.pending,
      ),
      location: LatLng(
        json['latitude']?.toDouble() ?? 0.0,
        json['longitude']?.toDouble() ?? 0.0,
      ),
      imageUrl: json['image_url'],
      reportedBy: json['reported_by'] ?? '',
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
      updatedAt: json['updated_at'] != null 
          ? DateTime.parse(json['updated_at']) 
          : null,
      adminNotes: json['admin_notes'],
    );
  }

  // Convertir a JSON (para Supabase)
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'description': description,
      'type': type.name,
      'status': status.name,
      'latitude': location.latitude,
      'longitude': location.longitude,
      'image_url': imageUrl,
      'reported_by': reportedBy,
      'created_at': createdAt.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
      'admin_notes': adminNotes,
    };
  }

  // Crear copia con modificaciones
  Incident copyWith({
    String? id,
    String? title,
    String? description,
    IncidentType? type,
    IncidentStatus? status,
    LatLng? location,
    String? imageUrl,
    String? reportedBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? adminNotes,
  }) {
    return Incident(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      status: status ?? this.status,
      location: location ?? this.location,
      imageUrl: imageUrl ?? this.imageUrl,
      reportedBy: reportedBy ?? this.reportedBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      adminNotes: adminNotes ?? this.adminNotes,
    );
  }

  @override
  String toString() {
    return 'Incident(id: $id, title: $title, type: ${type.displayName}, status: ${status.displayName})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Incident && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}