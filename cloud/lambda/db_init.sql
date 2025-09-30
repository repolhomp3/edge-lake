-- Edge Lake Database Schema

-- Aircraft detections table
CREATE TABLE IF NOT EXISTS aircraft_detections (
    id SERIAL PRIMARY KEY,
    timestamp TIMESTAMP WITH TIME ZONE NOT NULL,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    confidence DOUBLE PRECISION,
    bounding_box JSONB,
    metadata JSONB,
    source VARCHAR(50),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Rover telemetry table
CREATE TABLE IF NOT EXISTS rover_telemetry (
    id SERIAL PRIMARY KEY,
    rover_id VARCHAR(50) NOT NULL,
    timestamp TIMESTAMP WITH TIME ZONE NOT NULL,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    battery_level INTEGER,
    temperature DOUBLE PRECISION,
    humidity DOUBLE PRECISION,
    speed DOUBLE PRECISION,
    heading DOUBLE PRECISION,
    status VARCHAR(20),
    sensor_data JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- System status table
CREATE TABLE IF NOT EXISTS system_status (
    id SERIAL PRIMARY KEY,
    component VARCHAR(50) NOT NULL,
    status VARCHAR(20) NOT NULL,
    last_heartbeat TIMESTAMP WITH TIME ZONE NOT NULL,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_aircraft_detections_timestamp ON aircraft_detections(timestamp);
CREATE INDEX IF NOT EXISTS idx_rover_telemetry_timestamp ON rover_telemetry(timestamp);
CREATE INDEX IF NOT EXISTS idx_rover_telemetry_rover_id ON rover_telemetry(rover_id);
CREATE INDEX IF NOT EXISTS idx_system_status_component ON system_status(component);