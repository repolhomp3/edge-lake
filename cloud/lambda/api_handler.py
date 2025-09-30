import json
import boto3
import os
from datetime import datetime, timedelta

def lambda_handler(event, context):
    path = event['path']
    method = event['httpMethod']
    
    headers = {
        'Content-Type': 'application/json',
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type'
    }
    
    try:
        if method == 'OPTIONS':
            return {
                'statusCode': 200,
                'headers': headers,
                'body': ''
            }
        
        if path == '/stats':
            return get_stats(headers)
        elif path == '/detections':
            return get_detections(headers)
        else:
            return {
                'statusCode': 404,
                'headers': headers,
                'body': json.dumps({'error': 'Not found'})
            }
            
    except Exception as e:
        return {
            'statusCode': 500,
            'headers': headers,
            'body': json.dumps({'error': str(e)})
        }

def get_stats(headers):
    rds_client = boto3.client('rds-data')
    s3_client = boto3.client('s3')
    
    cluster_arn = os.environ['DB_CLUSTER_ARN']
    secret_arn = os.environ['DB_SECRET_ARN']
    bucket = os.environ['S3_BUCKET']
    
    try:
        # Get aircraft count from database
        response = rds_client.execute_statement(
            resourceArn=cluster_arn,
            secretArn=secret_arn,
            database='edgelake',
            sql="""
                SELECT COUNT(*) as count 
                FROM aircraft_detections 
                WHERE DATE(timestamp) = CURRENT_DATE
            """
        )
        aircraft_count = response['records'][0][0]['longValue'] if response['records'] else 0
        
        # Get rover status from recent telemetry
        rover_response = rds_client.execute_statement(
            resourceArn=cluster_arn,
            secretArn=secret_arn,
            database='edgelake',
            sql="""
                SELECT status, timestamp 
                FROM rover_telemetry 
                ORDER BY timestamp DESC 
                LIMIT 1
            """
        )
        
        rover_status = 'Offline'
        if rover_response['records']:
            last_telemetry = rover_response['records'][0][1]['stringValue']
            last_time = datetime.fromisoformat(last_telemetry.replace('Z', '+00:00'))
            if datetime.now().replace(tzinfo=last_time.tzinfo) - last_time < timedelta(minutes=5):
                rover_status = rover_response['records'][0][0]['stringValue']
        
        # Get last detection time
        detection_response = rds_client.execute_statement(
            resourceArn=cluster_arn,
            secretArn=secret_arn,
            database='edgelake',
            sql="""
                SELECT timestamp 
                FROM aircraft_detections 
                ORDER BY timestamp DESC 
                LIMIT 1
            """
        )
        
        last_detection = None
        if detection_response['records']:
            last_detection = detection_response['records'][0][0]['stringValue']
        
        return {
            'statusCode': 200,
            'headers': headers,
            'body': json.dumps({
                'aircraftCount': aircraft_count,
                'roverStatus': rover_status,
                'lastDetection': last_detection
            })
        }
        
    except Exception as e:
        # Fallback to S3 data if database fails
        return get_stats_from_s3(headers, s3_client, bucket)

def get_stats_from_s3(headers, s3_client, bucket):
    try:
        # Count aircraft detection files from today
        today = datetime.now().strftime('%Y/%m/%d')
        response = s3_client.list_objects_v2(
            Bucket=bucket,
            Prefix=f'aircraft-detections/{today}/'
        )
        
        aircraft_count = response.get('KeyCount', 0)
        
        return {
            'statusCode': 200,
            'headers': headers,
            'body': json.dumps({
                'aircraftCount': aircraft_count,
                'roverStatus': 'Unknown',
                'lastDetection': None
            })
        }
    except:
        return {
            'statusCode': 200,
            'headers': headers,
            'body': json.dumps({
                'aircraftCount': 0,
                'roverStatus': 'Offline',
                'lastDetection': None
            })
        }

def get_detections(headers):
    rds_client = boto3.client('rds-data')
    
    cluster_arn = os.environ['DB_CLUSTER_ARN']
    secret_arn = os.environ['DB_SECRET_ARN']
    
    try:
        response = rds_client.execute_statement(
            resourceArn=cluster_arn,
            secretArn=secret_arn,
            database='edgelake',
            sql="""
                SELECT latitude, longitude, timestamp, confidence 
                FROM aircraft_detections 
                WHERE timestamp >= NOW() - INTERVAL '1 hour'
                ORDER BY timestamp DESC 
                LIMIT 50
            """
        )
        
        detections = []
        for record in response['records']:
            detections.append({
                'lat': record[0]['doubleValue'],
                'lon': record[1]['doubleValue'],
                'timestamp': record[2]['stringValue'],
                'confidence': record[3]['doubleValue']
            })
        
        return {
            'statusCode': 200,
            'headers': headers,
            'body': json.dumps({'detections': detections})
        }
        
    except Exception as e:
        return {
            'statusCode': 200,
            'headers': headers,
            'body': json.dumps({'detections': []})
        }