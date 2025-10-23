import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/incident.dart';
import '../services/incident_service.dart';
import '../services/auth_service.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  List<Incident> _incidents = [];
  Map<String, dynamic> _stats = {};
  bool _isLoading = true;
  IncidentStatus? _statusFilter;
  IncidentType? _typeFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    try {
      final incidents = await IncidentService.getAllIncidents();
      final stats = await IncidentService.getIncidentStats();
      
      setState(() {
        _incidents = incidents;
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar datos: $e')),
        );
      }
    }
  }

  List<Incident> get _filteredIncidents {
    var filtered = _incidents;
    
    if (_statusFilter != null) {
      filtered = filtered.where((i) => i.status == _statusFilter).toList();
    }
    
    if (_typeFilter != null) {
      filtered = filtered.where((i) => i.type == _typeFilter).toList();
    }
    
    return filtered;
  }

  Future<void> _updateIncidentStatus(Incident incident, IncidentStatus newStatus) async {
    try {
      await IncidentService.updateIncidentStatus(
        incidentId: incident.id!,
        status: newStatus,
      );
      
      await _loadData(); // Recargar datos
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Estado actualizado exitosamente'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al actualizar estado: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showIncidentDetails(Incident incident) {
    showDialog(
      context: context,
      builder: (context) => _IncidentDetailDialog(
        incident: incident,
        onStatusUpdate: (status) => _updateIncidentStatus(incident, status),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel de Administración'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard), text: 'Estadísticas'),
            Tab(icon: Icon(Icons.list), text: 'Incidencias'),
            Tab(icon: Icon(Icons.map), text: 'Mapa'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
          ),
          PopupMenuButton(
            icon: const Icon(Icons.account_circle),
            itemBuilder: (context) => [
              PopupMenuItem(
                child: const Text('Cerrar sesión'),
                onTap: () async {
                  await AuthService.signOut();
                },
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildStatsTab(),
                _buildIncidentsTab(),
                _buildMapTab(),
              ],
            ),
    );
  }

  Widget _buildStatsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Estadísticas generales
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Resumen General',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          'Total Incidencias',
                          '${_stats['total'] ?? 0}',
                          Icons.report,
                          Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildStatCard(
                          'Pendientes',
                          '${(_stats['by_status'] as Map?)?['pending'] ?? 0}',
                          Icons.pending,
                          Colors.orange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          'En Progreso',
                          '${(_stats['by_status'] as Map?)?['inProgress'] ?? 0}',
                          Icons.work,
                          Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildStatCard(
                          'Resueltas',
                          '${(_stats['by_status'] as Map?)?['resolved'] ?? 0}',
                          Icons.check_circle,
                          Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          
          // Estadísticas por tipo
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Por Tipo de Incidencia',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  ...IncidentType.values.map((type) {
                    final count = (_stats['by_type'] as Map?)?[type.name] ?? 0;
                    return ListTile(
                      leading: Text(type.icon, style: const TextStyle(fontSize: 24)),
                      title: Text(type.displayName),
                      trailing: Text(
                        '$count',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            title,
            style: const TextStyle(fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildIncidentsTab() {
    return Column(
      children: [
        // Filtros
        Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<IncidentStatus?>(
                  value: _statusFilter,
                  decoration: const InputDecoration(
                    labelText: 'Filtrar por estado',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Todos los estados'),
                    ),
                    ...IncidentStatus.values.map((status) => DropdownMenuItem(
                      value: status,
                      child: Row(
                        children: [
                          Text(status.icon),
                          const SizedBox(width: 8),
                          Text(status.displayName),
                        ],
                      ),
                    )),
                  ],
                  onChanged: (value) {
                    setState(() => _statusFilter = value);
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: DropdownButtonFormField<IncidentType?>(
                  value: _typeFilter,
                  decoration: const InputDecoration(
                    labelText: 'Filtrar por tipo',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Todos los tipos'),
                    ),
                    ...IncidentType.values.map((type) => DropdownMenuItem(
                      value: type,
                      child: Row(
                        children: [
                          Text(type.icon),
                          const SizedBox(width: 8),
                          Text(type.displayName),
                        ],
                      ),
                    )),
                  ],
                  onChanged: (value) {
                    setState(() => _typeFilter = value);
                  },
                ),
              ),
            ],
          ),
        ),
        
        // Lista de incidencias
        Expanded(
          child: ListView.builder(
            itemCount: _filteredIncidents.length,
            itemBuilder: (context, index) {
              final incident = _filteredIncidents[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _getStatusColor(incident.status),
                    child: Text(incident.type.icon),
                  ),
                  title: Text(incident.title),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(incident.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(incident.status.icon),
                          const SizedBox(width: 4),
                          Text(incident.status.displayName),
                          const Spacer(),
                          Text(_formatDate(incident.createdAt)),
                        ],
                      ),
                    ],
                  ),
                  isThreeLine: true,
                  onTap: () => _showIncidentDetails(incident),
                  trailing: PopupMenuButton<IncidentStatus>(
                    onSelected: (status) => _updateIncidentStatus(incident, status),
                    itemBuilder: (context) => IncidentStatus.values
                        .where((status) => status != incident.status)
                        .map((status) => PopupMenuItem(
                              value: status,
                              child: Row(
                                children: [
                                  Text(status.icon),
                                  const SizedBox(width: 8),
                                  Text(status.displayName),
                                ],
                              ),
                            ))
                        .toList(),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMapTab() {
    return FlutterMap(
      options: MapOptions(
        initialCenter: const LatLng(4.6097, -74.0817),
        initialZoom: 11.0,
        minZoom: 5.0,
        maxZoom: 18.0,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.maps',
          maxZoom: 19,
        ),
        MarkerLayer(
          markers: _filteredIncidents.map((incident) {
            return Marker(
              point: incident.location,
              width: 40,
              height: 40,
              child: GestureDetector(
                onTap: () => _showIncidentDetails(incident),
                child: Container(
                  decoration: BoxDecoration(
                    color: _getStatusColor(incident.status),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      incident.type.icon,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Color _getStatusColor(IncidentStatus status) {
    switch (status) {
      case IncidentStatus.pending:
        return Colors.orange;
      case IncidentStatus.inProgress:
        return Colors.blue;
      case IncidentStatus.resolved:
        return Colors.green;
      case IncidentStatus.rejected:
        return Colors.red;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

class _IncidentDetailDialog extends StatefulWidget {
  final Incident incident;
  final Function(IncidentStatus) onStatusUpdate;

  const _IncidentDetailDialog({
    required this.incident,
    required this.onStatusUpdate,
  });

  @override
  State<_IncidentDetailDialog> createState() => _IncidentDetailDialogState();
}

class _IncidentDetailDialogState extends State<_IncidentDetailDialog> {
  final _notesController = TextEditingController();
  IncidentStatus? _selectedStatus;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.incident.status;
    _notesController.text = widget.incident.adminNotes ?? '';
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Text(widget.incident.type.icon),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.incident.title)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Descripción:', style: Theme.of(context).textTheme.titleSmall),
            Text(widget.incident.description),
            const SizedBox(height: 16),
            
            // Mostrar imagen si existe
            if (widget.incident.imageUrl != null && widget.incident.imageUrl!.isNotEmpty) ...[
              Text('Imagen:', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    widget.incident.imageUrl!,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: Colors.grey.shade200,
                        child: const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.error, color: Colors.red, size: 40),
                              SizedBox(height: 8),
                              Text('Error al cargar imagen'),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            
            Text('Estado actual:', style: Theme.of(context).textTheme.titleSmall),
            Row(
              children: [
                Text(widget.incident.status.icon),
                const SizedBox(width: 8),
                Text(widget.incident.status.displayName),
              ],
            ),
            const SizedBox(height: 16),
            
            Text('Cambiar estado:', style: Theme.of(context).textTheme.titleSmall),
            DropdownButtonFormField<IncidentStatus>(
              value: _selectedStatus,
              items: IncidentStatus.values.map((status) => DropdownMenuItem(
                value: status,
                child: Row(
                  children: [
                    Text(status.icon),
                    const SizedBox(width: 8),
                    Text(status.displayName),
                  ],
                ),
              )).toList(),
              onChanged: (value) {
                setState(() => _selectedStatus = value);
              },
            ),
            const SizedBox(height: 16),
            
            Text('Notas administrativas:', style: Theme.of(context).textTheme.titleSmall),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Agregar notas sobre el estado de la incidencia...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            
            Text('Información adicional:', style: Theme.of(context).textTheme.titleSmall),
            Text('Reportado: ${_formatDate(widget.incident.createdAt)}'),
            Text('Ubicación: ${widget.incident.location.latitude.toStringAsFixed(6)}, ${widget.incident.location.longitude.toStringAsFixed(6)}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => _showDeleteConfirmation(context),
          style: TextButton.styleFrom(
            foregroundColor: Colors.red,
          ),
          child: const Text('Eliminar'),
        ),
        ElevatedButton(
          onPressed: _selectedStatus != null && _selectedStatus != widget.incident.status
              ? () {
                  widget.onStatusUpdate(_selectedStatus!);
                  Navigator.of(context).pop();
                }
              : null,
          child: const Text('Actualizar'),
        ),
      ],
    );
  }

  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirmar eliminación'),
          content: const Text(
            '¿Estás seguro de que deseas eliminar esta incidencia? Esta acción no se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  Navigator.of(context).pop(); // Cerrar diálogo de confirmación
                  Navigator.of(context).pop(); // Cerrar diálogo de detalles
                  
                  // Mostrar indicador de carga
                  showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (context) => const Center(
                      child: CircularProgressIndicator(),
                    ),
                  );
                  
                  if (widget.incident.id != null) {
                    await IncidentService.deleteIncident(widget.incident.id!);
                  } else {
                    throw Exception('ID de incidencia no válido');
                  }
                  
                  Navigator.of(context).pop(); // Cerrar indicador de carga
                  
                  // Mostrar mensaje de éxito
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Incidencia eliminada exitosamente'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  
                  // Recargar datos
                  if (context.mounted) {
                    final adminState = context.findAncestorStateOfType<_AdminPanelScreenState>();
                    adminState?._loadData();
                  }
                } catch (e) {
                  Navigator.of(context).pop(); // Cerrar indicador de carga si está abierto
                  
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error al eliminar incidencia: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}