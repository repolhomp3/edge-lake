import json
import boto3
import base64
from datetime import datetime

def lambda_handler(event, context):
    rekognition = boto3.client('rekognition')
    s3 = boto3.client('s3')
    
    # Process Kinesis Video Stream records
    for record in event['Records']:
        # Decode video frame
        payload = base64.b64decode(record['kinesis']['data'])
        
        # Call Rekognition for detailed analysis
        response = rekognition.detect_labels(
            Image={'Bytes': payload},
            MaxLabels=10,
            MinConfidence=70
        )
        
        # Filter for aircraft-related labels
        aircraft_labels = [
            label for label in response['Labels']
            if any(keyword in label['Name'].lower() 
                  for keyword in ['airplane', 'aircraft', 'plane', 'jet'])
        ]
        
        if aircraft_labels:
            # Store enhanced metadata
            metadata = {
                'timestamp': datetime.utcnow().isoformat(),
                'rekognition_labels': aircraft_labels,
                'confidence_scores': [label['Confidence'] for label in aircraft_labels],
                'source': 'kinesis-video-stream'
            }
            
            # Store in S3 for further processing
            s3.put_object(
                Bucket='edge-lake-bronze',
                Key=f"aircraft-detections/{datetime.utcnow().strftime('%Y/%m/%d')}/{context.aws_request_id}.json",
                Body=json.dumps(metadata)
            )
    
    return {
        'statusCode': 200,
        'body': json.dumps('Aircraft processing completed')
    }