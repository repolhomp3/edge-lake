# Getting Started with Edge Lake

## Hardware Requirements

### Required Equipment
- **[Autonomous Rover with GPS/Sensors](https://www.amazon.com/gp/product/B0BZJTQ5YP)** - $299
- **[NVIDIA Jetson Nano Developer Kit](https://www.amazon.com/gp/product/B0CN8XK3GT)** - $149
- **[GoPro HERO10 Black](https://www.amazon.com/GoPro-HERO10-Black-Commerce-Packaging/dp/B0B2FF8CP4)** - $399
- **M4 Mac** (or similar) - Data relay hub
- **MicroSD Card** (64GB+) for Jetson Nano
- **USB-C to HDMI Cable** for GoPro connection
- **Ethernet Cable** for Jetson network connection

### Network Requirements
- **High-speed Internet** (50+ Mbps upload for video streaming)
- **WiFi Network** for M4 Mac and rover communication
- **Ethernet Connection** for Jetson Nano (recommended)

## Step 1: AWS Infrastructure Setup

### Prerequisites
```bash
# Install required tools
brew install awscli terraform

# Configure AWS CLI
aws configure
# Enter your AWS Access Key ID, Secret Key, Region (us-west-2), and output format (json)
```

### Deploy Infrastructure
```bash
# Clone and navigate to project
git clone <your-repo>
cd edge-lake/cloud/terraform

# Initialize and deploy
terraform init
terraform plan
terraform apply

# Note the outputs: API Gateway URL, Aurora endpoint, etc.
```

### Initialize Database
```bash
# Connect to Aurora cluster and run schema
# Use AWS RDS Query Editor or psql client
psql -h <aurora-endpoint> -U edgelake_admin -d edgelake -f ../lambda/db_init.sql
```

## Step 2: Jetson Nano Setup

### Install JetPack
1. **Download JetPack SDK** from [NVIDIA Developer](https://developer.nvidia.com/jetpack)
2. **Flash SD Card** with JetPack 4.6.1+ image
3. **Boot Jetson** and complete initial setup
4. **Enable SSH** for remote access

### System Configuration
```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install Python dependencies
sudo apt install python3-pip python3-dev -y
pip3 install --upgrade pip

# Install OpenCV with CUDA support
sudo apt install python3-opencv -y

# Verify CUDA installation
nvcc --version
```

### Install Project Dependencies
```bash
# Navigate to project directory
cd /home/jetson/edge-lake/edge/jetson

# Install Python packages
pip3 install -r requirements.txt

# Download YOLOv8 model
python3 -c "from ultralytics import YOLO; YOLO('yolov8n.pt')"
```

### Configure AWS Credentials
```bash
# Install AWS CLI
sudo apt install awscli -y

# Configure credentials
aws configure
# Use IAM user with Kinesis and KVS permissions
```

## Step 3: IoT Greengrass Setup

### Install Greengrass Core
```bash
# Download Greengrass Core software
curl -s https://d2s8p88vqu9w66.cloudfront.net/releases/greengrass-nucleus-latest.zip > greengrass-nucleus-latest.zip
unzip greengrass-nucleus-latest.zip -d GreengrassCore

# Install Java runtime
sudo apt install default-jre -y

# Run installer
sudo -E java -Droot="/greengrass/v2" -Dlog.store=FILE \
  -jar ./GreengrassCore/lib/Greengrass.jar \
  --aws-region us-west-2 \
  --thing-name EdgeLakeJetson \
  --thing-group-name EdgeLakeDevices \
  --component-default-user ggc_user:ggc_group \
  --provision true \
  --setup-system-service true
```

### Deploy Greengrass Components
```bash
# Create component for telemetry processing
sudo /greengrass/v2/bin/greengrass-cli deployment create \
  --recipeDir /home/jetson/edge-lake/edge/jetson \
  --artifactDir /home/jetson/edge-lake/edge/jetson
```

## Step 4: GoPro Configuration

### Camera Setup
1. **Update Firmware** to latest version via GoPro app
2. **Enable Developer Mode** in camera settings
3. **Set Video Quality** to 4K/1080p based on bandwidth
4. **Configure HDMI Output** for live feed

### Connect to Jetson
```bash
# Test video input
v4l2-ctl --list-devices

# Verify GoPro connection
ffmpeg -f v4l2 -i /dev/video0 -t 10 test.mp4
```

## Step 5: Rover Setup

### Initial Configuration
1. **Charge Battery** to full capacity
2. **Connect to WiFi** network (same as M4 Mac)
3. **Enable GPS** and sensor modules
4. **Test Communication** with included remote

### Network Setup
```bash
# On M4 Mac - install rover communication software
# (Specific steps depend on rover model and SDK)

# Test rover telemetry reception
python3 test_rover_connection.py
```

## Step 6: Network Configuration

### Jetson Network Setup
```bash
# Configure static IP (optional)
sudo nano /etc/netplan/01-network-manager-all.yaml

# Example configuration:
network:
  version: 2
  ethernets:
    eth0:
      addresses: [192.168.1.100/24]
      gateway4: 192.168.1.1
      nameservers:
        addresses: [8.8.8.8, 8.8.4.4]

# Apply configuration
sudo netplan apply
```

### Firewall Configuration
```bash
# Allow required ports
sudo ufw allow 22    # SSH
sudo ufw allow 8883  # MQTT (Greengrass)
sudo ufw allow 443   # HTTPS (AWS)
sudo ufw enable
```

## Step 7: Testing and Validation

### Test Individual Components
```bash
# Test aircraft detection
cd /home/jetson/edge-lake/edge/jetson
python3 aircraft_detector.py

# Test telemetry processing
python3 telemetry_processor.py

# Test KVS streaming
python3 kvs_streamer.py
```

### Verify AWS Connectivity
```bash
# Check Kinesis streams
aws kinesis list-streams --region us-west-2

# Test KVS stream
aws kinesisvideo list-streams --region us-west-2

# Verify S3 bucket access
aws s3 ls s3://your-edge-lake-bucket
```

### Dashboard Setup
```bash
# Update API endpoint in dashboard
cd /home/jetson/edge-lake/ui/src
nano app.js
# Replace API_GATEWAY_URL_PLACEHOLDER with actual URL

# Serve dashboard locally for testing
python3 -m http.server 8000
# Access at http://jetson-ip:8000
```

## Step 8: Production Deployment

### Systemd Services
```bash
# Create service for aircraft detection
sudo nano /etc/systemd/system/edge-lake-detection.service

[Unit]
Description=Edge Lake Aircraft Detection
After=network.target

[Service]
Type=simple
User=jetson
WorkingDirectory=/home/jetson/edge-lake/edge/jetson
ExecStart=/usr/bin/python3 aircraft_detector.py
Restart=always

[Install]
WantedBy=multi-user.target

# Enable and start service
sudo systemctl enable edge-lake-detection
sudo systemctl start edge-lake-detection
```

### Monitoring Setup
```bash
# Install monitoring tools
sudo apt install htop iotop -y

# Check system resources
htop
nvidia-smi  # GPU utilization
```

## Troubleshooting

### Common Issues

**Jetson Won't Boot**
- Check SD card integrity
- Verify power supply (5V 4A minimum)
- Try different SD card

**GoPro Not Detected**
- Check USB-C cable connection
- Verify camera is in correct mode
- Test with `lsusb` command

**AWS Connection Issues**
- Verify internet connectivity
- Check AWS credentials
- Confirm IAM permissions

**Poor Video Quality**
- Reduce resolution/bitrate
- Check network bandwidth
- Optimize encoding settings

### Log Locations
```bash
# Greengrass logs
sudo tail -f /greengrass/v2/logs/greengrass.log

# System logs
sudo journalctl -u edge-lake-detection -f

# Application logs
tail -f /home/jetson/edge-lake/logs/aircraft_detection.log
```

## Performance Optimization

### Jetson Optimization
```bash
# Enable maximum performance mode
sudo nvpmodel -m 0
sudo jetson_clocks

# Monitor temperatures
sudo tegrastats
```

### Network Optimization
```bash
# Optimize TCP settings for streaming
echo 'net.core.rmem_max = 134217728' | sudo tee -a /etc/sysctl.conf
echo 'net.core.wmem_max = 134217728' | sudo tee -a /etc/sysctl.conf
sudo sysctl -p
```

## Next Steps

1. **Monitor System** - Check CloudWatch metrics and logs
2. **Tune Detection** - Adjust confidence thresholds
3. **Scale Up** - Add additional cameras or rovers
4. **Enhance Security** - Implement VPN and certificates
5. **Add Features** - Integrate additional AI models

For support and updates, see the main [README.md](README.md) and [ARCHITECTURE.md](ARCHITECTURE.md) documentation.