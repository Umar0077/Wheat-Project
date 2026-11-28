import pathlib,subprocess,sys
out=pathlib.Path('artifacts/screenshots');out.mkdir(exist_ok=True)
data=subprocess.run(['adb','exec-out','screencap','-p'],check=True,capture_output=True).stdout
assert data.startswith(b'\x89PNG')
(out/(sys.argv[1]+'.png')).write_bytes(data)
