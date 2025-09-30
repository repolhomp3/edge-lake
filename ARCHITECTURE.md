# Edge Lake System Architecture

![Edge Lake Architecture](Edge-Lake.png)

## Visual Layout Overview

The Edge Lake system consists of three distinct physical and logical tiers arranged in a left-to-right flow, with data moving from edge devices through cloud processing to end-user applications.

## Tier 1: Edge Computing Layer (Left Side)

### Physical Positioning
- **Airport Valley Location**: Wide open area with clear line-of-sight to municipal airport
- **Rover**: Ground-level autonomous vehicle patrolling designated area
- **GoPro Hero10**: Elevated fixed position with panoramic airport view
- **Jetson Nano**: Central processing hub in weatherproof enclosure
- **M4 Mac**: Indoor relay station connected via high-speed wireless

### Device Interconnections
```
Rover ──wireless──> M4 Mac ──ethernet/wifi──> Jetson Nano
                                                    ↑
GoPro Hero10 ──USB-C/HDMI──> Jetson Nano
```

### Edge Processing Flow
1. **Rover** continuously broadcasts telemetry (GPS, sensors, battery, status)
2. **M4 Mac** receives rover data, adds timestamps, forwards to Jetson
3. **GoPro** streams live video feed directly to Jetson via physical connection
4. **Jetson Nano** runs dual processing:
   - **Telemetry Path**: IoT Greengrass processes rover data → Kinesis Data Streams
   - **Video Path**: YOLOv8 AI model detects aircraft → KVS streaming

## Tier 2: AWS Cloud Infrastructure (Center)

### Data Ingestion Layer
```
Internet Gateway
    ↓
┌─────────────────────────────────────┐
│  Kinesis Data Streams               │ ← Telemetry from Jetson
│  (rover-telemetry-stream)           │
└─────────────────────────────────────┘
    ↓
┌─────────────────────────────────────┐
│  Kinesis Firehose                   │
│  (telemetry-to-datalake)            │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│  Kinesis Video Streams              │ ← Aircraft frames from Jetson
│  (aircraft-detection-stream)        │
└─────────────────────────────────────┘
```

### Processing and Streaming Layer
```
KVS → MediaLive Channel → Dual Output:
                           ├─ IVS Channel (Live Stream)
                           └─ S3 Archive (KLV Streams)

EventBridge → Lambda (KVS Processor) → Rekognition → Enhanced Metadata
```

### Storage and Database Layer
```
┌─────────────────┐    ┌──────────────────────┐
│  S3 Data Lake   │    │  Aurora Serverless   │
│  Bronze Tier    │    │  PostgreSQL          │
│                 │    │                      │
│ /telemetry/     │    │ aircraft_detections  │
│ /aircraft-      │    │ rover_telemetry      │
│  frames/        │    │ system_status        │
│ /klv-streams/   │    │                      │
└─────────────────┘    └──────────────────────┘
```

### Network Architecture
- **VPC**: 10.0.0.0/16 with private subnets in us-west-2a and us-west-2b
- **Aurora**: Private subnets with security group allowing PostgreSQL (5432)
- **Lambda**: VPC-connected with ENI for database access
- **API Gateway**: Public endpoint with CORS enabled

## Tier 3: Application and User Interface (Right Side)

### API Layer
```
┌─────────────────────────────────────┐
│  API Gateway (REST)                 │
│                                     │
│  GET /stats     → Lambda Handler    │
│  GET /detections → Lambda Handler   │
│  OPTIONS /*     → CORS              │
└─────────────────────────────────────┘
    ↓
┌─────────────────────────────────────┐
│  Lambda Function                    │
│  (api_handler.py)                   │
│                                     │
│  • Queries Aurora for live stats    │
│  • Fallback to S3 for reliability   │
│  • Returns JSON responses           │
└─────────────────────────────────────┘
```

### User Interface
```
┌─────────────────────────────────────┐
│  Web Dashboard                      │
│  (HTML5 + JavaScript)              │
│                                     │
│  ┌─────────────────────────────────┐ │
│  │  Leaflet Map (70% height)      │ │
│  │  • Aircraft detection markers  │ │
│  │  • Rover position indicator    │ │
│  │  • GoPro camera location       │ │
│  └─────────────────────────────────┘ │
│                                     │
│  ┌─────────────────────────────────┐ │
│  │  Stats Dashboard (30% height)  │ │
│  │  • Aircraft count today        │ │
│  │  • Rover status indicator      │ │
│  │  • Last detection timestamp    │ │
│  └─────────────────────────────────┘ │
└─────────────────────────────────────┘
```

## Data Flow Patterns

### Telemetry Data Flow (Blue Stream)
```
Rover → M4 Mac → Jetson (Greengrass) → Kinesis Data Streams → Firehose → S3
                                            ↓
                                       Lambda Processor → Aurora Database
                                            ↓
                                       API Gateway ← Dashboard
```

### Video Data Flow (Red Stream)
```
GoPro → Jetson (YOLOv8) → KVS → MediaLive → IVS (Live Stream)
                           ↓         ↓
                    EventBridge   S3 Archive
                           ↓
                    Lambda (Enhanced AI) → Rekognition → Aurora
                           ↓
                    API Gateway ← Dashboard
```

### Real-Time Streaming Flow (Green Stream)
```
Aircraft Detection → KVS → MediaLive → IVS Channel → Live Video Player
                                ↓
                           KLV Metadata → S3 Archive
```

## Security and Access Patterns

### IAM Role Hierarchy
```
┌─ Jetson Edge Device
│  └─ IoT Greengrass Role → Kinesis:PutRecord, KVS:PutMedia
│
├─ Firehose Delivery Role → S3:PutObject, Kinesis:GetRecords
│
├─ Lambda Execution Roles
│  ├─ KVS Processor → KVS:GetMedia, Rekognition:DetectLabels, S3:PutObject
│  └─ API Handler → RDS-Data:ExecuteStatement, S3:GetObject
│
└─ MediaLive Service Role → KVS:GetMedia, IVS:PutMetadata, S3:PutObject
```

### Network Security
- **Edge**: Private network with VPN tunnel to AWS
- **Aurora**: Private subnets, no internet access
- **Lambda**: VPC endpoints for AWS services
- **API Gateway**: Public with CORS, no authentication (demo)

## Monitoring and Observability

### CloudWatch Integration
```
┌─ Edge Devices → CloudWatch Logs (via Greengrass)
├─ Kinesis Streams → Metrics (throughput, errors)
├─ Lambda Functions → Logs + Metrics (duration, errors)
├─ Aurora → Performance Insights
└─ API Gateway → Access logs + metrics
```

### Alerting Hierarchy
1. **Critical**: Rover offline > 5 minutes
2. **Warning**: No aircraft detections > 1 hour
3. **Info**: High detection volume (> 50/hour)

## Scalability Considerations

### Horizontal Scaling Points
- **Multiple Rovers**: Each with unique ID, same telemetry stream
- **Multiple Cameras**: Additional KVS streams, shared MediaLive
- **Geographic Distribution**: Regional AWS deployments
- **Aurora Read Replicas**: For dashboard query performance

### Vertical Scaling Points
- **Jetson Processing**: GPU utilization for multiple AI models
- **Kinesis Shards**: Auto-scaling based on throughput
- **Lambda Concurrency**: Reserved capacity for API functions
- **Aurora ACUs**: Auto-scaling from 0.5 to 2+ based on load

This architecture enables a tech writer to create a comprehensive diagram showing the physical edge deployment, logical cloud services arrangement, data flow patterns, and user interface components with clear visual separation between the three tiers.