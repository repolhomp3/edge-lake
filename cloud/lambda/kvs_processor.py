import json
import boto3
import base64
from datetime import datetime

def lambda_handler(event, context):
    kvs_client = boto3.client('kinesisvideo')
    kvs_media_client = boto3.client('kinesis-video-media')
    rekognition = boto3.client('rekognition')
    s3 = boto3.client('s3')
    
    stream_name = event['detail']['streamName']
    fragment_number = event['detail']['fragmentNumber']
    
    try:
        # Get data endpoint for KVS stream
        response = kvs_client.get_data_endpoint(
            StreamName=stream_name,
            APIName='GET_MEDIA'
        )
        endpoint = response['DataEndpoint']
        
        # Get media from KVS
        kvs_media_client = boto3.client('kinesis-video-media', endpoint_url=endpoint)
        media_response = kvs_media_client.get_media(
            StreamName=stream_name,
            StartSelector={
                'StartSelectorType': 'FRAGMENT_NUMBER',
                'AfterFragmentNumber': fragment_number
            }
        )
        
        # Process video frames for aircraft detection
        payload = media_response['Payload'].read(1024*1024)  # Read 1MB chunk
        
        # Enhanced Rekognition analysis
        rekognition_response = rekognition.detect_labels(
            Image={'Bytes': payload},
            MaxLabels=20,
            MinConfidence=60,
            Features=['GENERAL_LABELS', 'IMAGE_PROPERTIES']
        )
        
        # Filter aircraft-related detections
        aircraft_labels = [
            label for label in rekognition_response['Labels']
            if any(keyword in label['Name'].lower() 
                  for keyword in ['airplane', 'aircraft', 'plane', 'jet', 'helicopter'])
        ]
        
        if aircraft_labels:
            # Create enhanced metadata with KLV-style data
            klv_metadata = {
                'timestamp': datetime.utcnow().isoformat(),
                'stream_name': stream_name,
                'fragment_number': fragment_number,
                'aircraft_detections': aircraft_labels,
                'image_properties': rekognition_response.get('ImageProperties', {}),
                'confidence_scores': [label['Confidence'] for label in aircraft_labels],
                'bounding_boxes': [
                    {
                        'geometry': instance['BoundingBox'],
                        'confidence': instance['Confidence']
                    }
                    for label in aircraft_labels 
                    for instance in label.get('Instances', [])
                ],
                'source': 'kvs-rekognition-enhanced'
            }
            
            # Store enhanced detection data
            s3.put_object(
                Bucket=os.environ['S3_BUCKET'],
                Key=f"aircraft-detections/enhanced/{datetime.utcnow().strftime('%Y/%m/%d')}/{fragment_number}.json",
                Body=json.dumps(klv_metadata),
                ContentType='application/json'
            )
            
            # Store raw frame for further analysis
            s3.put_object(
                Bucket=os.environ['S3_BUCKET'],
                Key=f"aircraft-frames/{datetime.utcnow().strftime('%Y/%m/%d')}/{fragment_number}.jpg",
                Body=payload,
                ContentType='image/jpeg'
            )
    
    except Exception as e:
        print(f"Error processing KVS fragment: {e}")
        return {
            'statusCode': 500,
            'body': json.dumps(f'Error: {str(e)}')
        }
    
    return {
        'statusCode': 200,
        'body': json.dumps('KVS processing completed successfully')
    }