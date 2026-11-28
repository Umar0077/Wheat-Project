import pathlib,subprocess
out=pathlib.Path('artifacts/screenshots');out.mkdir(exist_ok=True)
for name in ['login','home','registration','preview','classification','severity']:
 p=subprocess.run(['adb','exec-out','run-as','com.wheatguard.wheatguard','cat',f'files/{name}.png'],capture_output=True)
 if p.returncode==0 and p.stdout.startswith(b'\x89PNG'): (out/(name+'.png')).write_bytes(p.stdout)
