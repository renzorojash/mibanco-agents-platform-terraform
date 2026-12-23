"""Copy allowlisted technical logs to the existing web reporting table."""
import base64
import gzip
import hashlib
import io
import json
import math
import os
import re
from datetime import datetime, timezone
from decimal import Decimal

ACCOUNT = '594207707372'
OTLP_GROUP = '/mibanco/observability/agents/dev'
WORKER_GROUP = '/aws/codebuild/mibanco-ai-private-deployer-dev'
MAX_BYTES = 6 * 1024 * 1024
SERVICE = re.compile(r'mibanco\.[a-z][a-z0-9-]{0,63}')
UUID = re.compile(r'[a-f0-9]{8}-[a-f0-9]{4}-[1-8][a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}')
EVENTS = {'operation.started', 'operation.completed', 'operation.failed'}
OPERATIONS = {'agent.run', 'tool.call', 'retrieval', 'chat'}
# GenAI usage fields admitted by the OTLP gateway contract (gen_ai.* semantic conventions + bounded cost).
PROVIDERS = {'aws.bedrock', 'azure.ai.openai', 'azure.ai.inference', 'openai', 'anthropic', 'gcp.vertex_ai', 'other'}
MODEL = re.compile(r'[A-Za-z0-9][A-Za-z0-9._:/-]{0,127}')

def number(value, maximum=86400000):
    return type(value) in (int,float) and math.isfinite(value) and 0 <= value <= maximum

def integer(value, maximum):
    # OTLP JSON encodes int64 attributes as decimal strings.
    if isinstance(value, str) and re.fullmatch(r'[0-9]{1,10}', value):
        value = int(value)
    return value if type(value) is int and 0 <= value <= maximum else None

def records(event):
    packed = base64.b64decode(event['awslogs']['data'], validate=True)
    if len(packed) > MAX_BYTES:
        raise ValueError('oversized compressed event')
    with gzip.GzipFile(fileobj=io.BytesIO(packed)) as stream:
        raw = stream.read(MAX_BYTES + 1)
    if len(raw) > MAX_BYTES:
        raise ValueError('oversized expanded event')
    envelope = json.loads(raw)
    if envelope.get('owner') != ACCOUNT or envelope.get('logGroup') not in (OTLP_GROUP,WORKER_GROUP):
        raise ValueError('untrusted CloudWatch source')
    if envelope.get('messageType') == 'CONTROL_MESSAGE':
        return []
    if envelope.get('messageType') != 'DATA_MESSAGE':
        raise ValueError('invalid CloudWatch message type')
    result=[]
    for event in envelope['logEvents']:
        if not isinstance(event.get('message'),str) or len(event['message']) > 262144:
            continue
        try:
            log=json.loads(event['message'])
            item=normalize(log,envelope['logGroup'],event)
        except (ValueError,TypeError,KeyError,OverflowError,AttributeError):
            continue  # Poison records never export raw message contents.
        if item:result.append(item)
    return result

def normalize(log,group,event):
    if not isinstance(log,dict):return None
    if group == WORKER_GROUP:
        name=log.get('real_inference')
        if name not in ('platform-assistant','document-rag','onboarding-demo'):return None
        start,end=log['start_unix_ns'],log['end_unix_ns']
        if type(start) is not int or type(end) is not int or not 0 < start <= end or end-start > 86400000000000:return None
        service='mibanco.'+name
        attributes={'operation':'agent.run','duration_ms':(end-start)/1000000,'count':1}
        status=log.get('status')
        if status != 'completed' and 'error_type' not in log:return None
        attributes['event']='operation.completed' if status=='completed' else 'operation.failed'
        item={'service_name':service,'cloud_provider':'aws','environment':'dev','body':'agent.event','provenance':'private-invocation-verification','severity_number':9 if status=='completed' else 17}
        timestamp=end
    else:
        if log.get('body') != 'agent.event':return None
        resource=log.get('resource',{}).get('attributes',{})
        service=resource.get('service.name','')
        if not isinstance(service,str) or not SERVICE.fullmatch(service):return None
        timestamp=log.get('timeUnixNano')
        if type(timestamp) is not int or timestamp <= 0:return None
        attributes=log.get('attributes',{})
        item={'service_name':service,'body':'agent.event','provenance':'filtered-otel','environment':resource.get('deployment.environment.name','dev') if resource.get('deployment.environment.name') in ('dev','test','staging','prod') else 'unknown','cloud_provider':resource.get('cloud.provider') if resource.get('cloud.provider') in ('aws','azure','gcp','other') else 'other'}
        severity=log.get('severityNumber',0)
        if type(severity) is int and 0 <= severity <= 24:item['severity_number']=severity
        for source,target,length in [('traceId','trace_id',32),('spanId','span_id',16)]:
            value=log.get(source,'')
            if isinstance(value,str) and re.fullmatch('[a-f0-9]{'+str(length)+'}',value) and int(value,16):item[target]=value
    when=datetime.fromtimestamp(timestamp//1000000000,timezone.utc)
    if not 2020 <= when.year <= 2100:return None
    item.update(timestamp_ns=str(timestamp),timestamp=when.strftime('%Y-%m-%dT%H:%M:%S')+'.'+str(timestamp%1000000000).zfill(9)+'Z',record_type='agent_log',source_log_group=group)
    for key in ('agent.id','run.id','event.id'):
        value=attributes.get(key,'')
        if isinstance(value,str) and UUID.fullmatch(value):item[key.replace('.','_')]=value
    for key,allowed in [('event',EVENTS),('operation',OPERATIONS),('error.type',{'timeout','dependency','validation','internal','cancelled'})]:
        if attributes.get(key) in allowed:item[key.replace('.','_')]=attributes[key]
    for key,maximum in [('duration_ms',86400000),('count',1000000000)]:
        if number(attributes.get(key),maximum):item[key]=attributes[key]
    if group == OTLP_GROUP:
        if attributes.get('gen_ai.provider.name') in PROVIDERS:item['gen_ai_provider_name']=attributes['gen_ai.provider.name']
        model=attributes.get('gen_ai.request.model')
        if isinstance(model,str) and MODEL.fullmatch(model):item['gen_ai_request_model']=model
        for key in ('gen_ai.usage.input_tokens','gen_ai.usage.output_tokens'):
            tokens=integer(attributes.get(key),1000000000)
            if tokens is not None:item[key.replace('.','_')]=tokens
        if number(attributes.get('mibanco.cost.usd'),1000000):item['mibanco_cost_usd']=attributes['mibanco.cost.usd']
    # Scope keys to service/day and stable source identity; retries overwrite the same item.
    stable=item.get('event_id') or str(event['id'])
    digest=hashlib.sha256((group+'|'+service+'|'+stable).encode()).hexdigest()[:32]
    item['PK']='SERVICE#'+service+'#DAY#'+when.strftime('%Y-%m-%d')
    item['SK']='LOG#'+str(timestamp).zfill(20)+'#'+digest
    return item

def handler(event,context,*,table=None):
    items=records(event)
    if table is None:
        import boto3
        from botocore.config import Config
        table=boto3.resource('dynamodb',config=Config(connect_timeout=2,read_timeout=5,retries={'mode':'standard','max_attempts':4})).Table(os.environ['TABLE_NAME'])
    for item in items:
        # SDK Decimal serialization avoids imprecise floats while keeping native DynamoDB numbers.
        data=json.loads(json.dumps(item),parse_float=Decimal)
        table.put_item(Item=data)
    return {'written':len(items)}
