-- Crear tabla de incidencias urbanas
CREATE TABLE IF NOT EXISTS incidents (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    type VARCHAR(50) NOT NULL CHECK (type IN ('pothole', 'streetLight', 'garbage', 'brokenSidewalk', 'waterLeak', 'trafficSign', 'other')),
    status VARCHAR(50) DEFAULT 'pending' CHECK (status IN ('pending', 'inProgress', 'resolved', 'rejected')),
    latitude DECIMAL(10, 8) NOT NULL,
    longitude DECIMAL(11, 8) NOT NULL,
    image_url TEXT,
    reported_by UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    admin_notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Crear índices para mejorar el rendimiento
CREATE INDEX IF NOT EXISTS idx_incidents_location ON incidents (latitude, longitude);
CREATE INDEX IF NOT EXISTS idx_incidents_type ON incidents (type);
CREATE INDEX IF NOT EXISTS idx_incidents_status ON incidents (status);
CREATE INDEX IF NOT EXISTS idx_incidents_created_at ON incidents (created_at);
CREATE INDEX IF NOT EXISTS idx_incidents_reported_by ON incidents (reported_by);

-- Función para actualizar updated_at automáticamente
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Trigger para actualizar updated_at
DROP TRIGGER IF EXISTS update_incidents_updated_at ON incidents;
CREATE TRIGGER update_incidents_updated_at
    BEFORE UPDATE ON incidents
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Eliminar políticas existentes si existen para evitar conflictos
DROP POLICY IF EXISTS "Anyone can view incidents" ON incidents;
DROP POLICY IF EXISTS "Authenticated users can create incidents" ON incidents;
DROP POLICY IF EXISTS "Users can update their own incidents" ON incidents;
DROP POLICY IF EXISTS "Users can delete their own incidents" ON incidents;
DROP POLICY IF EXISTS "Admins can update incident status" ON incidents;
DROP POLICY IF EXISTS "Admins can delete any incident" ON incidents;

-- Habilitar Row Level Security (RLS)
ALTER TABLE incidents ENABLE ROW LEVEL SECURITY;

-- Política: Los usuarios pueden ver todas las incidencias
CREATE POLICY "Anyone can view incidents" ON incidents
    FOR SELECT USING (true);

-- Política: Los usuarios autenticados pueden crear incidencias
CREATE POLICY "Authenticated users can create incidents" ON incidents
    FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

-- Política: Los usuarios pueden actualizar sus propias incidencias
CREATE POLICY "Users can update their own incidents" ON incidents
    FOR UPDATE USING (auth.uid() = reported_by);

-- Política: Los usuarios pueden eliminar sus propias incidencias
CREATE POLICY "Users can delete their own incidents" ON incidents
    FOR DELETE USING (auth.uid() = reported_by);

-- Política: Solo administradores pueden actualizar el estado y notas administrativas
-- (Esta política se puede ajustar según los roles de usuario que implementes)
CREATE POLICY "Admins can update incident status" ON incidents
    FOR UPDATE USING (
        auth.jwt() ->> 'role' = 'admin' OR 
        auth.jwt() ->> 'user_role' = 'admin'
    );

-- Política: Los administradores pueden eliminar cualquier incidencia
CREATE POLICY "Admins can delete any incident" ON incidents
    FOR DELETE USING (
        auth.jwt() ->> 'role' = 'admin' OR 
        auth.jwt() ->> 'user_role' = 'admin'
    );

-- Crear vista para estadísticas (opcional)
CREATE OR REPLACE VIEW incident_stats AS
SELECT 
    type,
    status,
    COUNT(*) as count,
    DATE_TRUNC('day', created_at) as date
FROM incidents
GROUP BY type, status, DATE_TRUNC('day', created_at)
ORDER BY date DESC;

-- Comentarios para documentación
COMMENT ON TABLE incidents IS 'Tabla para almacenar reportes de incidencias urbanas';
COMMENT ON COLUMN incidents.type IS 'Tipo de incidencia: pothole, streetLight, garbage, brokenSidewalk, waterLeak, trafficSign, other';
COMMENT ON COLUMN incidents.status IS 'Estado de la incidencia: pending, inProgress, resolved, rejected';
COMMENT ON COLUMN incidents.latitude IS 'Latitud de la ubicación de la incidencia';
COMMENT ON COLUMN incidents.longitude IS 'Longitud de la ubicación de la incidencia';
COMMENT ON COLUMN incidents.reported_by IS 'ID del usuario que reportó la incidencia';
COMMENT ON COLUMN incidents.admin_notes IS 'Notas administrativas sobre la incidencia';

-- Insertar algunos datos de ejemplo (opcional)
INSERT INTO incidents (title, description, type, latitude, longitude, reported_by) VALUES
('Hueco grande en la calle', 'Hay un hueco muy profundo que puede dañar los vehículos', 'pothole', 4.6097, -74.0817, (SELECT id FROM auth.users LIMIT 1)),
('Poste de luz sin funcionar', 'El alumbrado público no funciona desde hace una semana', 'streetLight', 4.6110, -74.0820, (SELECT id FROM auth.users LIMIT 1)),
('Acumulación de basura', 'Hay basura acumulada en la esquina desde hace varios días', 'garbage', 4.6120, -74.0825, (SELECT id FROM auth.users LIMIT 1))
ON CONFLICT DO NOTHING;

-- =====================================================
-- CONFIGURACIÓN DE SUPABASE STORAGE
-- =====================================================

-- Crear bucket 'maps' si no existe (esto se hace desde el dashboard de Supabase)
-- INSERT INTO storage.buckets (id, name, public) VALUES ('maps', 'maps', true);

-- Políticas de Storage para el bucket 'maps'
-- Permitir a usuarios autenticados subir archivos
CREATE POLICY "Authenticated users can upload images" ON storage.objects
    FOR INSERT WITH CHECK (
        bucket_id = 'maps' AND 
        auth.uid() IS NOT NULL AND
        (name LIKE auth.uid()::text || '/%' OR name = auth.uid()::text)
    );

-- Permitir a todos ver las imágenes (bucket público)
CREATE POLICY "Anyone can view images" ON storage.objects
    FOR SELECT USING (bucket_id = 'maps');

-- Permitir a usuarios autenticados actualizar sus propias imágenes
CREATE POLICY "Users can update their own images" ON storage.objects
    FOR UPDATE USING (
        bucket_id = 'maps' AND 
        auth.uid() IS NOT NULL AND
        (name LIKE auth.uid()::text || '/%' OR name = auth.uid()::text)
    );

-- Permitir a usuarios autenticados eliminar sus propias imágenes
CREATE POLICY "Users can delete their own images" ON storage.objects
    FOR DELETE USING (
        bucket_id = 'maps' AND 
        auth.uid() IS NOT NULL AND
        (name LIKE auth.uid()::text || '/%' OR name = auth.uid()::text)
    );