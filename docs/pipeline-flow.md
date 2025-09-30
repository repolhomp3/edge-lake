# Edge Lake Pipeline Flow

## Complete Video Pipeline

### Edge Processing (Jetson Nano)
1. **GoPro Hero10** → Continuous video feed to Jetson
2. **Aircraft Detection** → YOLOv8 identifies aircraft frames
3. **KLV Overlay** → Adds bounding boxes, timestamps, metadata

### Cloud Streaming Pipeline
4. **KVS Stream** → ALL aircraft frames sent to `aircraft-detection-stream`
5. **MediaLive Channel** → Consumes KVS stream with KLV metadata
6. **Dual Output**:
   - **IVS Channel** → Live streaming with aircraft overlays
   - **S3 Archive** → KLV streams stored in data lake

### Data Flow Summary
```
GoPro → Jetson (AI Detection) → KVS → MediaLive → IVS (Live Stream)
                                  ↓
                               S3 (Archive)
```

### Key Features
- **Smart Edge Filtering**: Only aircraft-containing frames sent to cloud
- **KLV Metadata**: Rich metadata with detection data
- **Live Streaming**: Real-time IVS stream with overlays
- **Archive Storage**: All KLV streams stored for analysis
- **Dual Pipeline**: Live viewing + historical analysis