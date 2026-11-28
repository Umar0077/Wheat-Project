exec(open('tools/fetch_samples.py').read().split('tail=get')[0])
import zlib
items=json.loads(pathlib.Path('artifacts/dataset_index.json').read_text())
print(sorted(set(''.join(c for c in i['name'].split('.')[0] if not c.isdigit()) for i in items)))
out=pathlib.Path('artifacts/samples');out.mkdir(exist_ok=True)
for prefix in ['BrownRust','Healthy','YellowRust','Septoria']:
 matches=[i for i in items if i['name'].lower().startswith(prefix.lower())]
 for item in matches[:2]:
  start=item['offset']; head=get(start,start+29);fields=struct.unpack('<4s5H3I2H',head);offset=start+30+fields[-2]+fields[-1]
  data=get(offset,offset+item['size']-1)
  if item['method']==8:data=zlib.decompress(data,-15)
  (out/item['name']).write_bytes(data);print(item['name'],len(data))
