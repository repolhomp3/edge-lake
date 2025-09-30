import cv2
import boto3
import json
from datetime import datetime
import threading
import time

class KVSStreamer:
    def __init__(self, stream_name="aircraft-detection-stream"):
        self.stream_name = stream_name
        self.kvs_client = boto3.client('kinesisvideo', region_name='us-west-2')
        self.producer_client = None
        self.setup_kvs_producer()
        
    def setup_kvs_producer(self):
        try:
            # Get data endpoint for producer
            response = self.kvs_client.get_data_endpoint(
                StreamName=self.stream_name,
                APIName='PUT_MEDIA'
            )
            self.endpoint = response['DataEndpoint']
            
            # Create producer client
            self.producer_client = boto3.client(
                'kinesis-video-media',
                endpoint_url=self.endpoint,
                region_name='us-west-2'
            )
            print(f"KVS Producer initialized for stream: {self.stream_name}")
            
        except Exception as e:
            print(f"Error setting up KVS producer: {e}")
    
    def stream_with_metadata(self, frame, detections):
        """Stream ALL aircraft frames to KVS→MediaLive→IVS pipeline"""
        try:
            # Encode frame for streaming
            _, buffer = cv2.imencode('.jpg', frame, [cv2.IMWRITE_JPEG_QUALITY, 85])
            
            # Enhanced KLV metadata for MediaLive processing
            klv_metadata = {
                'timestamp': datetime.utcnow().isoformat(),
                'aircraft_count': len(detections),
                'detections': detections,
                'frame_size': frame.shape,
                'encoding': 'jpeg',
                'source': 'jetson-gopro',
                'pipeline': 'kvs-medialive-ivs'
            }
            
            # Send to KVS (will be consumed by MediaLive)
            response = self.producer_client.put_media(
                StreamName=self.stream_name,
                Payload=buffer.tobytes(),
                ProducerStartTimestamp=datetime.utcnow(),
                FragmentMetadata=json.dumps(klv_metadata)
            )
            
            return True
            
        except Exception as e:
            print(f"Error in KVS→MediaLive→IVS pipeline: {e}")
            return False
    
    def create_klv_overlay(self, frame, detections):
        """Add KLV-style overlay to frame"""
        overlay_frame = frame.copy()
        
        # Add timestamp
        timestamp = datetime.utcnow().strftime('%Y-%m-%d %H:%M:%S UTC')
        cv2.putText(overlay_frame, timestamp, (10, 30), 
                   cv2.FONT_HERSHEY_SIMPLEX, 0.7, (0, 255, 0), 2)
        
        # Add detection boxes and metadata
        for i, detection in enumerate(detections):
            bbox = detection['bbox']
            confidence = detection['confidence']
            
            # Draw bounding box
            cv2.rectangle(overlay_frame, 
                         (int(bbox[0]), int(bbox[1])), 
                         (int(bbox[2]), int(bbox[3])), 
                         (0, 255, 0), 2)
            
            # Add confidence label
            label = f"Aircraft: {confidence:.2f}"
            cv2.putText(overlay_frame, label, 
                       (int(bbox[0]), int(bbox[1]) - 10),
                       cv2.FONT_HERSHEY_SIMPLEX, 0.5, (0, 255, 0), 2)
        
        # Add detection count
        count_text = f"Aircraft Count: {len(detections)}"
        cv2.putText(overlay_frame, count_text, (10, 60),
                   cv2.FONT_HERSHEY_SIMPLEX, 0.7, (0, 255, 0), 2)
        
        return overlay_frame

class IntegratedAircraftSystem:
    def __init__(self):
        from aircraft_detector import AircraftDetector
        self.detector = AircraftDetector()
        self.kvs_streamer = KVSStreamer()
        
    def run_integrated_pipeline(self, video_source=0):
        """Run complete pipeline: detection + KVS streaming"""
        cap = cv2.VideoCapture(video_source)
        
        while True:
            ret, frame = cap.read()
            if not ret:
                break
            
            # Detect aircraft
            detections = self.detector.detect_aircraft(frame)
            
            if detections:
                # Create overlay frame with KLV metadata
                overlay_frame = self.kvs_streamer.create_klv_overlay(frame, detections)
                
                # Stream to KVS with metadata
                success = self.kvs_streamer.stream_with_metadata(overlay_frame, detections)
                
                if success:
                    print(f"Sent aircraft frame to KVS→MediaLive→IVS: {len(detections)} detections")
            
            # Small delay to prevent overwhelming
            time.sleep(0.1)
        
        cap.release()

if __name__ == "__main__":
    system = IntegratedAircraftSystem()
    system.run_integrated_pipeline()