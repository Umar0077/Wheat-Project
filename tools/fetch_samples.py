import urllib.request,struct,zipfile,io,pathlib,json
url='https://zenodo.org/api/records/7573133/files/Long%202023%20Plant%20Path%20999%20photos.zip/content'
size=1029380819
def get(a,b):
 req=urllib.request.Request(url,headers={'Range':f'bytes={a}-{b}'})
 with urllib.request.urlopen(req,timeout=45) as r:
  if r.status!=206: raise RuntimeError('Range not supported')
  return r.read()
tail=get(size-65536,size-1)
pos=tail.rfind(b'PK\x05\x06');fields=struct.unpack_from('<4s4H2IH',tail,pos);cdsize,offset=fields[5:7]
cd=get(offset,offset+cdsize-1)
# ZipFile can parse a central-directory-only buffer with adjusted end record.
z=zipfile.ZipFile(io.BytesIO(cd+struct.pack('<4s4H2IH',b'PK\x05\x06',0,0,fields[3],fields[4],cdsize,0,0)))
print([(i.filename,i.compress_size,i.header_offset) for i in z.infolist()[:12]])
pathlib.Path('artifacts/dataset_index.json').write_text(json.dumps([{'name':i.filename,'size':i.compress_size,'offset':i.header_offset,'method':i.compress_type} for i in z.infolist()]))
