import cv2
import numpy as np
from ultralytics import YOLO
import boto3
import json
from datetime import datetime
import threading
import queue

class AircraftDetector:
    def __init__(self, model_path="yolov8n.pt", confidence_threshold=0.5):
        self.model = YOLO(model_path)
        self.confidence_threshold = confidence_threshold
        self.kinesis_client = boto3.client('kinesisvideo', region_name='us-west-2')
        self.frame_queue = queue.Queue(maxsize=10)
        
    def detect_aircraft(self, frame):
        results = self.model(frame, classes=[4])  # Class 4 is airplane in COCO
        detections = []
        
        for result in results:
            boxes = result.boxes
            if boxes is not None:
                for box in boxes:
                    confidence = box.conf[0].item()
                    if confidence > self.confidence_threshold:
                        x1, y1, x2, y2 = box.xyxy[0].tolist()
                        detections.append({
                            'bbox': [x1, y1, x2, y2],
                            'confidence': confidence,
                            'timestamp': datetime.utcnow().isoformat()
                        })
        return detections
    
    def process_video_stream(self, video_source=0):
        cap = cv2.VideoCapture(video_source)
        
        while True:
            ret, frame = cap.read()
            if not ret:
                break
                
            detections = self.detect_aircraft(frame)
            
            if detections:
                # Only forward frames with aircraft detections
                self.send_to_kinesis(frame, detections)
                
        cap.release()
    
    def send_to_kinesis(self, frame, detections):
        # Encode frame as JPEG
        _, buffer = cv2.imencode('.jpg', frame)
        
        metadata = {
            'detections': detections,
            'timestamp': datetime.utcnow().isoformat(),
            'source': 'jetson-gopro'
        }
        
        # Send to Kinesis Video Streams
        try:
            response = self.kinesis_client.put_media(
                StreamName='aircraft-detection-stream',
                Payload=buffer.tobytes(),
                ProducerStartTimestamp=datetime.utcnow()
            )
            print(f"Sent frame with {len(detections)} aircraft detections")
        except Exception as e:
            print(f"Error sending to Kinesis: {e}")

if __name__ == "__main__":
    detector = AircraftDetector()
    detector.process_video_stream()