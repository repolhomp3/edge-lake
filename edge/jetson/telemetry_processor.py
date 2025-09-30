import json
import boto3
from datetime import datetime
import greengrasssdk

class TelemetryProcessor:
    def __init__(self):
        self.iot_client = greengrasssdk.client('iot-data')
        self.kinesis_client = boto3.client('kinesis', region_name='us-west-2')
        
    def process_rover_data(self, raw_data):
        # Add timestamp and origin tags
        processed_data = {
            'timestamp': datetime.utcnow().isoformat(),
            'origin': 'jetson-nano',
            'source_device': 'rover',
            'data': raw_data,
            'location': {
                'lat': raw_data.get('gps_lat'),
                'lon': raw_data.get('gps_lon')
            }
        }
        return processed_data
    
    def send_to_kinesis(self, data):
        try:
            response = self.kinesis_client.put_record(
                StreamName='rover-telemetry-stream',
                Data=json.dumps(data),
                PartitionKey=data['source_device']
            )
            print(f"Sent telemetry data: {response['SequenceNumber']}")
        except Exception as e:
            print(f"Error sending to Kinesis: {e}")
    
    def lambda_handler(self, event, context):
        # Greengrass Lambda function handler
        raw_telemetry = json.loads(event.get('data', '{}'))
        processed_data = self.process_rover_data(raw_telemetry)
        self.send_to_kinesis(processed_data)
        
        return {
            'statusCode': 200,
            'body': json.dumps('Telemetry processed successfully')
        }