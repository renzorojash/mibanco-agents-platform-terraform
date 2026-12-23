import base64,gzip,importlib.util,json,sys,unittest
from pathlib import Path
spec=importlib.util.spec_from_file_location('log_mirror',Path(__file__).parents[1]/'handler.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class Writer:
 def __init__(self):self.items=[]
 def put_item(self,**kwargs):self.items.append(kwargs['Item'])
class Tests(unittest.TestCase):
 def envelope(self,message,group='/mibanco/observability/agents/dev',ident='cw-123'):
  return {'awslogs':{'data':base64.b64encode(gzip.compress(json.dumps({'owner':'594207707372','logGroup':group,'logStream':'otel-gateway','messageType':'DATA_MESSAGE','logEvents':[{'id':ident,'timestamp':1796663436000,'message':json.dumps(message)}]}).encode())).decode()}}
 def test_filtered_otlp_and_stable_key(self):
  raw={'body':'agent.event','timeUnixNano':1796663436000000000,'resource':{'attributes':{'service.name':'mibanco.platform-assistant','cloud.provider':'aws','deployment.environment.name':'dev','oauth.client.id':'PRIVATE'}},'attributes':{'event':'operation.completed','operation':'agent.run','duration_ms':1859.4,'prompt':'NEVER_STORE'},'traceId':'f'*32}
  item=m.records(self.envelope(raw))[0]
  self.assertEqual(item['PK'],'SERVICE#mibanco.platform-assistant#DAY#2026-12-07')
  self.assertNotIn('PRIVATE',json.dumps(item));self.assertNotIn('NEVER_STORE',json.dumps(item))
  self.assertEqual(item,m.records(self.envelope(raw))[0])
 def test_real_worker_execution_provenance(self):
  raw={'real_inference':'document-rag','start_unix_ns':1796663436672267468,'end_unix_ns':1796663440499547310,'answer_length':223,'citations':1,'status':'completed','answer':'NEVER_STORE'}
  item=m.records(self.envelope(raw,'/aws/codebuild/mibanco-ai-private-deployer-dev'))[0]
  self.assertEqual(item['provenance'],'private-invocation-verification')
  self.assertEqual(item['service_name'],'mibanco.document-rag')
  self.assertAlmostEqual(float(item['duration_ms']),3827.279842)
  self.assertNotIn('NEVER_STORE',json.dumps(item))
 def test_reject_untrusted_source(self):
  with self.assertRaises(ValueError):m.records(self.envelope({},'/aws/other'))
 def test_skip_nontechnical_messages(self):
  self.assertEqual(m.records(self.envelope({'body':'secret','resource':{}})),[])
 def test_handler_writes_and_propagates_failure(self):
  table=Writer();m.handler(self.envelope({'real_inference':'platform-assistant','start_unix_ns':1796663434000000000,'end_unix_ns':1796663436000000000,'status':'completed'},'/aws/codebuild/mibanco-ai-private-deployer-dev'),None,table=table)
  self.assertEqual(len(table.items),1)
  class Broken:
   def put_item(self,**kw):raise RuntimeError('throttled')
  with self.assertRaises(RuntimeError):m.handler(self.envelope({'real_inference':'platform-assistant','start_unix_ns':1796663434000000000,'end_unix_ns':1796663436000000000,'status':'completed'},'/aws/codebuild/mibanco-ai-private-deployer-dev'),None,table=Broken())
 def test_genai_model_tokens_and_cost_are_mirrored(self):
  raw={'body':'agent.event','timeUnixNano':1796663436000000000,'resource':{'attributes':{'service.name':'mibanco.dummy-telemetry','cloud.provider':'aws','deployment.environment.name':'dev'}},'attributes':{'event':'operation.completed','operation':'chat','duration_ms':882.5,'count':1,'gen_ai.provider.name':'aws.bedrock','gen_ai.request.model':'amazon.nova-lite-v1:0','gen_ai.usage.input_tokens':'1529','gen_ai.usage.output_tokens':524,'mibanco.cost.usd':0.000217}}
  item=m.records(self.envelope(raw))[0]
  self.assertEqual((item['operation'],item['gen_ai_provider_name'],item['gen_ai_request_model']),('chat','aws.bedrock','amazon.nova-lite-v1:0'))
  self.assertEqual((item['gen_ai_usage_input_tokens'],item['gen_ai_usage_output_tokens']),(1529,524))
  self.assertAlmostEqual(item['mibanco_cost_usd'],0.000217)
 def test_invalid_genai_values_are_not_mirrored(self):
  raw={'body':'agent.event','timeUnixNano':1796663436000000000,'resource':{'attributes':{'service.name':'mibanco.dummy-telemetry'}},'attributes':{'gen_ai.provider.name':'NEVER_STORE','gen_ai.request.model':'bad model NEVER_STORE','gen_ai.usage.input_tokens':-1,'gen_ai.usage.output_tokens':'12a','mibanco.cost.usd':-3}}
  item=m.records(self.envelope(raw))[0]
  self.assertFalse([k for k in item if k.startswith(('gen_ai','mibanco_cost'))]);self.assertNotIn('NEVER_STORE',json.dumps(item))
if __name__=='__main__':unittest.main()
