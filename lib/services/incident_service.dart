import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/incident.dart';
import 'auth_service.dart';

class IncidentService {
  static final _client = Supabase.instance.client;

  /// Obtener todas las incidencias
  static Future<List<Incident>> getAllIncidents() async {
    try {
      final response = await _client
          .from('incidents')
          .select()
          .order('created_at', ascending: false);

      return (response as List).map((json) => Incident.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Error al obtener incidencias: $e');
    }
  }

  /// Obtener incidencias por tipo
  static Future<List<Incident>> getIncidentsByType(IncidentType type) async {
    try {
      final response = await _client
          .from('incidents')
          .select()
          .eq('type', type.name)
          .order('created_at', ascending: false);

      return (response as List).map((json) => Incident.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Error al obtener incidencias por tipo: $e');
    }
  }

  /// Obtener incidencias por estado
  static Future<List<Incident>> getIncidentsByStatus(
    IncidentStatus status,
  ) async {
    try {
      final response = await _client
          .from('incidents')
          .select()
          .eq('status', status.name)
          .order('created_at', ascending: false);

      return (response as List).map((json) => Incident.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Error al obtener incidencias por estado: $e');
    }
  }

  /// Crear una nueva incidencia
  /// Subir imagen al bucket de Supabase Storage
  static Future<String?> _uploadImage(XFile imageFile) async {
    try {
      print('📸 Iniciando subida de imagen...');

      final user = AuthService.currentUser;
      if (user == null) {
        throw Exception('Usuario no autenticado');
      }

      // Generar nombre único para el archivo con estructura de carpeta por usuario
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final extension = imageFile.path.split('.').last;
      final fileName = '${user.id}/${timestamp}.$extension';

      print('📁 Nombre del archivo: $fileName');

      // Leer el archivo como bytes (compatible con web)
      final Uint8List bytes = await imageFile.readAsBytes();

      // Subir al bucket 'maps'
      final response = await _client.storage
          .from('maps')
          .uploadBinary(fileName, bytes);

      print('✅ Imagen subida exitosamente: $response');

      // Obtener la URL pública
      final publicUrl = _client.storage.from('maps').getPublicUrl(fileName);

      print('🔗 URL pública: $publicUrl');
      return publicUrl;
    } catch (e) {
      print('❌ Error al subir imagen: $e');
      throw Exception('Error al subir imagen: $e');
    }
  }

  static Future<Incident> createIncident({
    required String title,
    required String description,
    required IncidentType type,
    required double latitude,
    required double longitude,
    XFile? imageFile,
  }) async {
    try {
      print('🔍 Iniciando creación de incidencia...');

      final user = AuthService.currentUser;
      if (user == null) {
        print('❌ Usuario no autenticado');
        throw Exception('Usuario no autenticado');
      }

      print('✅ Usuario autenticado: ${user.id}');

      // Subir imagen si se proporciona
      String? imageUrl;
      if (imageFile != null) {
        imageUrl = await _uploadImage(imageFile);
      }

      final incidentData = {
        'title': title,
        'description': description,
        'type': type.name,
        'status': IncidentStatus.pending.name,
        'latitude': latitude,
        'longitude': longitude,
        'image_url': imageUrl,
        'reported_by': user.id,
      };

      print('📝 Datos a insertar: $incidentData');

      final response = await _client
          .from('incidents')
          .insert(incidentData)
          .select()
          .single();

      print('✅ Incidencia creada exitosamente: $response');
      return Incident.fromJson(response);
    } catch (e) {
      print('❌ Error al crear incidencia: $e');
      throw Exception('Error al crear incidencia: $e');
    }
  }

  /// Actualizar el estado de una incidencia (solo administradores)
  static Future<Incident> updateIncidentStatus({
    required String incidentId,
    required IncidentStatus status,
    String? adminNotes,
  }) async {
    try {
      final user = AuthService.currentUser;
      if (user == null) {
        throw Exception('Usuario no autenticado');
      }

      final updateData = {
        'status': status.name,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (adminNotes != null) {
        updateData['admin_notes'] = adminNotes;
      }

      final response = await _client
          .from('incidents')
          .update(updateData)
          .eq('id', incidentId)
          .select()
          .single();

      return Incident.fromJson(response);
    } catch (e) {
      throw Exception('Error al actualizar incidencia: $e');
    }
  }

  /// Obtener incidencias del usuario actual
  static Future<List<Incident>> getUserIncidents() async {
    try {
      final user = AuthService.currentUser;
      if (user == null) {
        throw Exception('Usuario no autenticado');
      }

      final response = await _client
          .from('incidents')
          .select()
          .eq('reporter_id', user.id)
          .order('created_at', ascending: false);

      return (response as List).map((json) => Incident.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Error al obtener incidencias del usuario: $e');
    }
  }

  /// Obtener incidencias en un área específica
  static Future<List<Incident>> getIncidentsInArea({
    required double centerLat,
    required double centerLng,
    required double radiusKm,
  }) async {
    try {
      // Usar la función de Supabase para buscar por proximidad
      // Nota: Esto requiere que la tabla tenga configurada la extensión PostGIS
      final response = await _client.rpc(
        'get_incidents_in_radius',
        params: {
          'center_lat': centerLat,
          'center_lng': centerLng,
          'radius_km': radiusKm,
        },
      );

      return (response as List).map((json) => Incident.fromJson(json)).toList();
    } catch (e) {
      // Fallback: obtener todas las incidencias y filtrar localmente
      final allIncidents = await getAllIncidents();
      return _filterIncidentsByDistance(
        allIncidents,
        centerLat,
        centerLng,
        radiusKm,
      );
    }
  }

  /// Filtrar incidencias por distancia (fallback local)
  static List<Incident> _filterIncidentsByDistance(
    List<Incident> incidents,
    double centerLat,
    double centerLng,
    double radiusKm,
  ) {
    return incidents.where((incident) {
      final distance = _calculateDistance(
        centerLat,
        centerLng,
        incident.location.latitude,
        incident.location.longitude,
      );
      return distance <= radiusKm;
    }).toList();
  }

  /// Calcular distancia entre dos puntos usando la fórmula de Haversine
  static double _calculateDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const double earthRadius = 6371; // Radio de la Tierra en km

    final double dLat = _degreesToRadians(lat2 - lat1);
    final double dLng = _degreesToRadians(lng2 - lng1);

    final double a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degreesToRadians(lat1)) *
            math.cos(_degreesToRadians(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);

    final double c = 2 * math.asin(math.sqrt(a));

    return earthRadius * c;
  }

  static double _degreesToRadians(double degrees) {
    return degrees * (math.pi / 180);
  }

  /// Actualizar una incidencia (solo el creador)
  static Future<Incident> updateIncident(
    Incident incident, {
    File? newImage,
    bool removeCurrentImage = false,
  }) async {
    try {
      final user = AuthService.currentUser;
      if (user == null) {
        throw Exception('Usuario no autenticado');
      }

      if (incident.id == null) {
        throw Exception('ID de incidencia no válido');
      }

      String? imageUrl = incident.imageUrl;

      // Manejar la imagen
      if (removeCurrentImage && incident.imageUrl != null && incident.imageUrl!.isNotEmpty) {
        // Eliminar imagen actual
        try {
          final uri = Uri.parse(incident.imageUrl!);
          final pathSegments = uri.pathSegments;
          if (pathSegments.length >= 3 && pathSegments[pathSegments.length - 3] == 'maps') {
            final fileName = '${pathSegments[pathSegments.length - 2]}/${pathSegments.last}';
            await _client.storage.from('maps').remove([fileName]);
          }
        } catch (storageError) {
          print('Error eliminando imagen actual: $storageError');
        }
        imageUrl = null;
      } else if (newImage != null) {
        // Eliminar imagen anterior si existe
        if (incident.imageUrl != null && incident.imageUrl!.isNotEmpty) {
          try {
            final uri = Uri.parse(incident.imageUrl!);
            final pathSegments = uri.pathSegments;
            if (pathSegments.length >= 3 && pathSegments[pathSegments.length - 3] == 'maps') {
              final fileName = '${pathSegments[pathSegments.length - 2]}/${pathSegments.last}';
              await _client.storage.from('maps').remove([fileName]);
            }
          } catch (storageError) {
            print('Error eliminando imagen anterior: $storageError');
          }
        }

        // Subir nueva imagen
        final fileName = '${DateTime.now().millisecondsSinceEpoch}_${user.id}.jpg';
        final filePath = '${user.id}/$fileName';

        if (kIsWeb) {
          final bytes = await newImage.readAsBytes();
          await _client.storage.from('maps').uploadBinary(filePath, bytes);
        } else {
          await _client.storage.from('maps').upload(filePath, newImage);
        }

        imageUrl = _client.storage.from('maps').getPublicUrl(filePath);
      }

      // Actualizar incidencia en la base de datos
      final updateData = <String, dynamic>{
        'title': incident.title,
        'description': incident.description,
        'type': incident.type.name,
        'latitude': incident.location.latitude,
        'longitude': incident.location.longitude,
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (imageUrl != incident.imageUrl) {
        updateData['image_url'] = imageUrl;
      }

      final response = await _client
          .from('incidents')
          .update(updateData)
          .eq('id', incident.id!)
          .select()
          .single();

      return Incident.fromJson(response);
    } catch (e) {
      throw Exception('Error al actualizar incidencia: $e');
    }
  }

  /// Eliminar una incidencia (solo el creador o administrador)
  /// Eliminar una incidencia
  static Future<void> deleteIncident(String incidentId) async {
    try {
      final user = AuthService.currentUser;
      if (user == null) {
        throw Exception('Usuario no autenticado');
      }

      // Primero obtener la incidencia para verificar si tiene imagen
      final incident = await _client
          .from('incidents')
          .select('image_url, reported_by')
          .eq('id', incidentId)
          .single();

      // Eliminar la imagen del Storage si existe
      if (incident['image_url'] != null && incident['image_url'].isNotEmpty) {
        try {
          // Extraer el nombre del archivo de la URL
          final imageUrl = incident['image_url'] as String;
          final uri = Uri.parse(imageUrl);
          final pathSegments = uri.pathSegments;
          
          // El nombre del archivo está en el último segmento después de 'maps/'
          if (pathSegments.length >= 3 && pathSegments[pathSegments.length - 3] == 'maps') {
            final fileName = '${pathSegments[pathSegments.length - 2]}/${pathSegments.last}';
            await _client.storage.from('maps').remove([fileName]);
          }
        } catch (storageError) {
          // Si hay error eliminando la imagen, continuar con la eliminación de la incidencia
          print('Error eliminando imagen del storage: $storageError');
        }
      }

      // Eliminar la incidencia de la base de datos
      await _client
          .from('incidents')
          .delete()
          .eq('id', incidentId);

    } catch (e) {
      throw Exception('Error al eliminar incidencia: $e');
    }
  }

  /// Obtener estadísticas de incidencias
  static Future<Map<String, dynamic>> getIncidentStats() async {
    try {
      final response = await _client.rpc('get_incident_statistics');

      return response as Map<String, dynamic>;
    } catch (e) {
      // Fallback: calcular estadísticas localmente
      final incidents = await getAllIncidents();
      return _calculateStatsLocally(incidents);
    }
  }

  /// Calcular estadísticas localmente (fallback)
  static Map<String, dynamic> _calculateStatsLocally(List<Incident> incidents) {
    final stats = <String, dynamic>{
      'total': incidents.length,
      'by_status': <String, int>{},
      'by_type': <String, int>{},
    };

    for (final incident in incidents) {
      // Contar por estado
      final statusKey = incident.status.name;
      stats['by_status'][statusKey] = (stats['by_status'][statusKey] ?? 0) + 1;

      // Contar por tipo
      final typeKey = incident.type.name;
      stats['by_type'][typeKey] = (stats['by_type'][typeKey] ?? 0) + 1;
    }

    return stats;
  }
}

/// Extensiones para facilitar el uso de los enums
extension IncidentTypeExtension on IncidentType {
  String get dbValue {
    switch (this) {
      case IncidentType.pothole:
        return 'pothole';
      case IncidentType.streetLight:
        return 'streetLight';
      case IncidentType.garbage:
        return 'garbage';
      case IncidentType.brokenSidewalk:
        return 'brokenSidewalk';
      case IncidentType.waterLeak:
        return 'waterLeak';
      case IncidentType.trafficSign:
        return 'trafficSign';
      case IncidentType.other:
        return 'other';
    }
  }

  static IncidentType fromDbValue(String value) {
    switch (value) {
      case 'pothole':
        return IncidentType.pothole;
      case 'streetLight':
        return IncidentType.streetLight;
      case 'garbage':
        return IncidentType.garbage;
      case 'brokenSidewalk':
        return IncidentType.brokenSidewalk;
      case 'waterLeak':
        return IncidentType.waterLeak;
      case 'trafficSign':
        return IncidentType.trafficSign;
      case 'other':
        return IncidentType.other;
      default:
        return IncidentType.other;
    }
  }

  String get displayName {
    switch (this) {
      case IncidentType.pothole:
        return 'Hueco en la vía';
      case IncidentType.streetLight:
        return 'Alumbrado público';
      case IncidentType.garbage:
        return 'Basuras acumuladas';
      case IncidentType.brokenSidewalk:
        return 'Andén roto';
      case IncidentType.waterLeak:
        return 'Fuga de agua';
      case IncidentType.trafficSign:
        return 'Señal de tránsito';
      case IncidentType.other:
        return 'Otro';
    }
  }

  String get icon {
    switch (this) {
      case IncidentType.pothole:
        return '🕳️';
      case IncidentType.streetLight:
        return '💡';
      case IncidentType.garbage:
        return '🗑️';
      case IncidentType.brokenSidewalk:
        return '🚶';
      case IncidentType.waterLeak:
        return '💧';
      case IncidentType.trafficSign:
        return '🚦';
      case IncidentType.other:
        return '❓';
    }
  }
}

extension IncidentStatusExtension on IncidentStatus {
  String get displayName {
    switch (this) {
      case IncidentStatus.pending:
        return 'Pendiente';
      case IncidentStatus.inProgress:
        return 'En progreso';
      case IncidentStatus.resolved:
        return 'Resuelto';
      case IncidentStatus.rejected:
        return 'Rechazado';
    }
  }

  String get icon {
    switch (this) {
      case IncidentStatus.pending:
        return '⏳';
      case IncidentStatus.inProgress:
        return '🔄';
      case IncidentStatus.resolved:
        return '✅';
      case IncidentStatus.rejected:
        return '❌';
    }
  }
}
