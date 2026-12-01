import json
import boto3
from decimal import Decimal

# Helper do obsługi typów Decimal z DynamoDB
class DecimalEncoder(json.JSONEncoder):
    def default(self, obj):
        if isinstance(obj, Decimal):
            return int(obj) if obj % 1 == 0 else float(obj)
        return super(DecimalEncoder, self).default(obj)

dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table('Produkty')

def lambda_handler(event, context):
    http_method = event.get('requestContext', {}).get('http', {}).get('method')

    # Obsługa zapytania GET – pobranie wszystkich produktów
    if http_method == 'GET':
        response = table.scan()
        return {
            'statusCode': 200,
            'headers': {'Content-Type': 'application/json'},
            'body': json.dumps(response.get('Items', []), cls=DecimalEncoder)
        }

    # Obsługa zapytania POST – dodanie nowego produktu
    elif http_method == 'POST':
        body = json.loads(event.get('body', '{}'))
        table.put_item(Item=body)
        return {
            'statusCode': 201,
            'headers': {'Content-Type': 'application/json'},
            'body': json.dumps({'message': 'Produkt zostal dodany pomyslnie!'})
        }

    return {
        'statusCode': 400,
        'body': json.dumps({'message': 'Nieobsługiwana metoda HTTP'})
    }