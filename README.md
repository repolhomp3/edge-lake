# Edge Lake - Airport Surveillance System

![Edge Lake Architecture](Edge-Lake.png)

## Overview
Multi-tier edge computing system for real-time aircraft detection and telemetry processing using rover, GoPro Hero10, Jetson Nano, and AWS cloud services. The system intelligently filters aircraft-containing video frames at the edge and streams them through a complete AWS pipeline for live viewing and analysis.

## System Architecture

### Edge Tier
- **Rover**: Autonomous telemetry data collection with GPS, sensors
- **M4 Mac**: Data relay and preprocessing hub
- **Jetson Nano**: IoT Greengrass, YOLOv8 aircraft detection, KVS streaming
- **GoPro Hero10**: Wide-angle airport surveillance video feed

### AWS Cloud Tier
- **Kinesis Data Streams**: Real-time telemetry ingestion
- **Kinesis Firehose**: Automated data lake delivery with partitioning
- **Kinesis Video Streams**: Aircraft video clips with KLV metadata
- **MediaLive**: KLV processing and dual-output streaming
- **IVS**: Live streaming with aircraft detection overlays
- **S3 Data Lake**: Partitioned bronze tier storage (telemetry + video)
- **Aurora Serverless v2**: Metadata and analytics PostgreSQL database
- **Rekognition**: Enhanced AI classification and analysis

### Application Tier
- **API Gateway**: RESTful API for dashboard data
- **Lambda Functions**: Serverless processing and API handlers
- **Web Dashboard**: Real-time map visualization with live stats

## Data Flow Architecture

### Telemetry Pipeline
```
Rover → M4 Mac → Jetson (IoT Greengrass) → Kinesis Data Streams → Firehose → S3
                                                    ↓
                                              Aurora Database
```

### Video Pipeline
```
GoPro → Jetson (YOLOv8 Detection) → KVS → MediaLive → IVS (Live Stream)
                                      ↓              ↓
                                 Lambda Processing   S3 Archive
                                      ↓
                                Aurora Database
```

## Project Structure
```
edge-lake/
├── edge/
│   ├── jetson/
│   │   ├── aircraft_detector.py    # YOLOv8 aircraft detection
│   │   ├── kvs_streamer.py         # KVS streaming with KLV metadata
│   │   ├── telemetry_processor.py  # IoT Greengrass telemetry handler
│   │   └── requirements.txt        # Python dependencies
│   └── rover/                      # Rover communication (TBD)
├── cloud/
│   ├── terraform/
│   │   ├── main.tf                 # Core infrastructure
│   │   ├── kvs.tf                  # Video streaming infrastructure
│   │   ├── api.tf                  # API Gateway + Lambda
│   │   └── database.tf             # Aurora Serverless v2
│   └── lambda/
│       ├── api_handler.py          # Dashboard API backend
│       ├── kvs_processor.py        # KVS fragment processing
│       ├── aircraft_processor.py   # Rekognition enhancement
│       └── db_init.sql             # Database schema
├── ui/
│   └── src/
│       ├── index.html              # Dashboard UI
│       └── app.js                  # Real-time map updates
├── data/
│   └── sample_telemetry.json       # Sample data structure
└── docs/
    └── pipeline-flow.md            # Detailed pipeline documentation
```

## Key Features

### Intelligent Edge Processing
- **Smart Filtering**: Only aircraft-containing frames sent to cloud
- **Local AI**: YOLOv8 aircraft detection on Jetson Nano
- **KLV Metadata**: Rich metadata with bounding boxes and timestamps
- **Real-time Processing**: Sub-second detection and streaming

### Cloud-Native Architecture
- **Serverless**: Auto-scaling Lambda functions and Aurora Serverless
- **Multi-Stream**: Parallel telemetry and video processing pipelines
- **Live Streaming**: Real-time IVS with aircraft detection overlays
- **Data Lake**: Partitioned S3 storage for historical analysis

### Real-Time Dashboard
- **Live Map**: Aircraft detections with GPS coordinates
- **System Status**: Rover health and connectivity monitoring
- **Historical Data**: Recent detection timeline and analytics

## Hardware Requirements

### Edge Devices
- **Rover**: [Autonomous rover with GPS/sensors](https://www.amazon.com/gp/product/B0BZJTQ5YP)
- **Jetson Nano**: [NVIDIA Jetson Nano Developer Kit](https://www.amazon.com/gp/product/B0CN8XK3GT)
- **GoPro Hero10**: [Wide-angle surveillance camera](https://www.amazon.com/GoPro-HERO10-Black-Commerce-Packaging/dp/B0B2FF8CP4)
- **M4 Mac**: Data relay and preprocessing hub

### Software Stack
- **Edge**: Python 3.9, OpenCV, YOLOv8, AWS IoT Greengrass
- **Cloud**: Terraform, AWS Lambda, Aurora PostgreSQL
- **UI**: HTML5, JavaScript, Leaflet maps

## Deployment Guide

### Prerequisites
- AWS CLI configured with appropriate permissions
- Terraform >= 1.0
- Python 3.9+
- NVIDIA JetPack on Jetson Nano

### Infrastructure Deployment
```bash
# Deploy AWS infrastructure
cd cloud/terraform
terraform init
terraform plan
terraform apply

# Initialize database
# Run db_init.sql on Aurora cluster
```

### Edge Device Setup
```bash
# On Jetson Nano
cd edge/jetson
pip install -r requirements.txt

# Configure AWS credentials and IoT Greengrass
# Deploy Greengrass components
```

### Dashboard Configuration
```bash
# Update API endpoint in ui/src/app.js
# Replace API_GATEWAY_URL_PLACEHOLDER with actual URL from terraform output
```

## Monitoring and Operations

### System Health
- **CloudWatch**: Lambda function metrics and logs
- **Aurora**: Database performance and connection monitoring
- **Kinesis**: Stream throughput and error rates
- **Dashboard**: Real-time system status indicators

### Data Retention
- **KVS**: 24 hours video retention
- **Kinesis Data Streams**: 24 hours telemetry retention
- **S3**: Long-term storage with lifecycle policies
- **Aurora**: Configurable backup retention

## Development Status

### ✅ Completed
- Core AWS infrastructure (Terraform)
- Edge AI processing (Jetson + YOLOv8)
- Video streaming pipeline (KVS → MediaLive → IVS)
- Telemetry ingestion (Kinesis → Firehose → S3)
- Database schema and API backend
- Real-time web dashboard

### 🔶 In Progress
- Rover communication implementation
- Lambda function packaging and deployment
- End-to-end testing and validation

### 📋 Roadmap
- Advanced analytics and ML models
- Mobile app for remote monitoring
- Multi-camera support
- Enhanced security and encryption

## Contributing
This is a personal edge computing project. For questions or collaboration, please open an issue.

## License
MIT License - See LICENSE file for details.