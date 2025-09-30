# Edge Lake Cost Estimate

## Hardware Costs (One-Time)

### Core Equipment
| Component | Price | Link |
|-----------|-------|------|
| **Autonomous Rover with GPS/Sensors** | $299.00 | [Amazon](https://www.amazon.com/gp/product/B0BZJTQ5YP) |
| **NVIDIA Jetson Nano Developer Kit** | $149.00 | [Amazon](https://www.amazon.com/gp/product/B0CN8XK3GT) |
| **GoPro HERO10 Black** | $399.00 | [Amazon](https://www.amazon.com/GoPro-HERO10-Black-Commerce-Packaging/dp/B0B2FF8CP4) |

### Accessories & Peripherals
| Component | Price | Notes |
|-----------|-------|-------|
| **MicroSD Card (128GB)** | $25.00 | For Jetson Nano storage |
| **USB-C to HDMI Cable** | $15.00 | GoPro video connection |
| **Ethernet Cable (Cat6)** | $10.00 | Jetson network connection |
| **Power Supply (5V 4A)** | $20.00 | Jetson Nano power |
| **Weatherproof Enclosure** | $45.00 | Outdoor Jetson protection |
| **Mounting Hardware** | $30.00 | Camera and equipment mounts |

**Total Hardware Cost: $992.00**

## AWS Monthly Operating Costs

### Compute Services
| Service | Usage | Monthly Cost |
|---------|-------|--------------|
| **Aurora Serverless v2** | 0.5-2 ACUs, 24/7 | $43.80 - $175.20 |
| **Lambda Functions** | 1M requests, 512MB | $8.35 |
| **API Gateway** | 1M requests | $3.50 |

### Storage Services
| Service | Usage | Monthly Cost |
|---------|-------|--------------|
| **S3 Standard** | 100GB telemetry + video | $2.30 |
| **S3 Intelligent Tiering** | 500GB archived data | $11.25 |

### Streaming & Video Services
| Service | Usage | Monthly Cost |
|---------|-------|--------------|
| **Kinesis Data Streams** | 1 shard, 24/7 | $10.95 |
| **Kinesis Firehose** | 100GB/month | $0.29 |
| **Kinesis Video Streams** | 24hr retention, 1080p | $12.41 |
| **MediaLive** | Standard channel, 8hrs/day | $108.00 |
| **IVS** | Standard channel, 8hrs/day | $21.60 |

### AI & Analytics Services
| Service | Usage | Monthly Cost |
|---------|-------|--------------|
| **Rekognition** | 10K images/month | $10.00 |
| **CloudWatch** | Logs + metrics | $5.00 |

### Data Transfer
| Service | Usage | Monthly Cost |
|---------|-------|--------------|
| **Data Transfer Out** | 50GB/month | $4.50 |

## Cost Summary

### Initial Investment
```
Hardware Equipment:     $992.00
Setup & Installation:   $200.00 (estimated labor)
Total Initial Cost:    $1,192.00
```

### Monthly Operating Costs
```
Low Usage Scenario:     $241.95/month
Typical Usage:         $285.50/month  
High Usage Scenario:   $350.20/month
```

### Annual Operating Costs
```
Low Usage:    $2,903.40/year
Typical:      $3,426.00/year
High Usage:   $4,202.40/year
```

## Usage Scenarios

### Low Usage (Development/Testing)
- **Aurora**: 0.5 ACUs average
- **MediaLive**: 4 hours/day
- **Video Processing**: 5K images/month
- **Data Storage**: 50GB/month

### Typical Usage (Production)
- **Aurora**: 1 ACU average
- **MediaLive**: 8 hours/day
- **Video Processing**: 10K images/month
- **Data Storage**: 100GB/month

### High Usage (24/7 Operation)
- **Aurora**: 2 ACUs average
- **MediaLive**: 16 hours/day
- **Video Processing**: 20K images/month
- **Data Storage**: 200GB/month

## Cost Optimization Strategies

### Immediate Savings
1. **Aurora Serverless**: Auto-pause during low activity (-30%)
2. **S3 Lifecycle Policies**: Move old data to IA/Glacier (-40%)
3. **Reserved Capacity**: MediaLive reserved instances (-20%)
4. **Spot Instances**: Use for batch processing (-70%)

### Long-term Optimizations
1. **Edge Processing**: More filtering reduces cloud costs
2. **Compression**: Better video encoding reduces bandwidth
3. **Caching**: API Gateway caching reduces Lambda calls
4. **Monitoring**: CloudWatch cost alerts prevent overruns

## Break-Even Analysis

### Cost per Detection
```
Assuming 100 aircraft detections/day:
- Monthly detections: 3,000
- Cost per detection: $0.095 - $0.117
```

### ROI Considerations
- **Manual Surveillance**: $50/hour × 8 hours = $400/day
- **Edge Lake System**: $9.52/day (typical usage)
- **Monthly Savings**: $11,714.40
- **Payback Period**: 1.2 months

## Scaling Costs

### Additional Rovers
| Rovers | Hardware | Monthly AWS | Total Monthly |
|--------|----------|-------------|---------------|
| 1 | $992 | $285.50 | $285.50 |
| 2 | $1,291 | $320.75 | $320.75 |
| 3 | $1,590 | $356.00 | $356.00 |
| 5 | $2,188 | $426.50 | $426.50 |

### Additional Cameras
| Cameras | Hardware | Monthly AWS | Total Monthly |
|---------|----------|-------------|---------------|
| 1 | $399 | $285.50 | $285.50 |
| 2 | $798 | $397.50 | $397.50 |
| 3 | $1,197 | $509.50 | $509.50 |
| 5 | $1,995 | $733.50 | $733.50 |

## Budget Planning

### Year 1 Total Cost
```
Hardware:           $1,192.00
AWS (12 months):    $3,426.00
Maintenance:          $200.00
Total Year 1:       $4,818.00
```

### Years 2-3 (Annual)
```
AWS Operating:      $3,426.00
Hardware Refresh:     $200.00
Maintenance:          $300.00
Total Annual:       $3,926.00
```

## Cost Monitoring

### AWS Cost Alerts
- **Budget Alert**: $400/month threshold
- **Anomaly Detection**: 20% increase from baseline
- **Service Limits**: Prevent runaway costs

### Key Metrics to Track
1. **Aurora ACU Hours**: Primary cost driver
2. **MediaLive Channel Hours**: Second highest cost
3. **Data Transfer**: Can spike unexpectedly
4. **Lambda Invocations**: Monitor for loops
5. **S3 Storage Growth**: Implement lifecycle policies

## Alternative Configurations

### Budget Option ($150/month)
- Remove MediaLive (no live streaming)
- Use Lambda for video processing only
- Reduce Aurora to 0.5 ACU minimum
- Store only metadata, not raw video

### Enterprise Option ($800/month)
- Multiple Aurora read replicas
- 24/7 MediaLive channels
- Enhanced monitoring and alerting
- Multi-region deployment
- Professional support

For detailed AWS pricing, use the [AWS Pricing Calculator](https://calculator.aws) with your specific usage patterns.