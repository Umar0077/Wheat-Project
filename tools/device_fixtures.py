import subprocess,pathlib,hashlib
package='com.wheatguard.wheatguard'
subprocess.run(['adb','shell','run-as',package,'mkdir','-p','files/samples'],check=True)
for p in pathlib.Path('artifacts/samples').iterdir():
 if p.suffix.lower() not in ['.png','.jpg'] or '.overlay.' in p.name: continue
 data=p.read_bytes()
 subprocess.run(['adb','push',str(p),'/data/local/tmp/wheatguard-fixture.png'],stdout=subprocess.DEVNULL,check=True)
 subprocess.run(['adb','shell','run-as',package,'cp','/data/local/tmp/wheatguard-fixture.png',f'files/samples/{p.name}'],check=True)
 received=subprocess.run(['adb','exec-out','run-as',package,'cat',f'files/samples/{p.name}'],capture_output=True,check=True).stdout
 assert received==data, f'Transfer corruption: {p.name}'
 subprocess.run(['adb','push',str(p),'/sdcard/Download/'+p.name],check=True,stdout=subprocess.DEVNULL)
 subprocess.run(['adb','shell','am','broadcast','-a','android.intent.action.MEDIA_SCANNER_SCAN_FILE','-d','file:///sdcard/Download/'+p.name],check=True,stdout=subprocess.DEVNULL)
 print(f'{p.name}: {len(data)} bytes, SHA256 {hashlib.sha256(data).hexdigest()} verified')
