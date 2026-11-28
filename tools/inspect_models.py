"""Inspect model schema and record checksums without executing the models.
Install inspection dependencies with: pip install --target tools/python_deps tflite flatbuffers
"""
import sys,json,pathlib,hashlib,struct
sys.path.insert(0,str(pathlib.Path(__file__).parent/'python_deps'))
import tflite
reports=[]
for p in pathlib.Path('assets/models').glob('*.tflite'):
 data=p.read_bytes();m=tflite.Model.GetRootAsModel(data,0);s=m.Subgraphs(0)
 def tensor(i):
  t=s.Tensors(i);return {'name':t.Name().decode(),'shape':t.ShapeAsNumpy().tolist(),'type':int(t.Type())}
 names=[s.Tensors(i).Name().decode() for i in range(s.TensorsLength())]
 constants=[]
 for i in range(s.TensorsLength()):
  t=s.Tensors(i);b=m.Buffers(t.Buffer());raw=b.DataAsNumpy()
  if hasattr(raw,'tobytes') and len(raw) in [2,4] and t.Type() in [0,1]:
   constants.append({'name':t.Name().decode(),'value':struct.unpack('<e' if t.Type()==1 else '<f',raw.tobytes())[0]})
 report={'file':p.name,'sha256':hashlib.sha256(data).hexdigest(),'inputs':[tensor(s.Inputs(i)) for i in range(s.InputsLength())],'outputs':[tensor(s.Outputs(i)) for i in range(s.OutputsLength())],'architecture':'EfficientNetV2-B0' if any('efficientnetv2-b0' in n for n in names) else 'MobileNetV2','operator_count':s.OperatorsLength(),'scalar_constants':constants,'final_operator':int(m.OperatorCodes(s.Operators(s.OperatorsLength()-1).OpcodeIndex()).BuiltinCode())}
 reports.append(report)
pathlib.Path('artifacts').mkdir(exist_ok=True)
pathlib.Path('artifacts/model_audit.json').write_text(json.dumps(reports,indent=2))
print(json.dumps(reports,indent=2))
