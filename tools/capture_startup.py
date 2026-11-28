import subprocess,pathlib,time
out=pathlib.Path('artifacts/screenshots')
subprocess.run(['adb','shell','am','force-stop','com.wheatguard.wheatguard'],check=True)
p=subprocess.Popen(['adb','shell','am','start','-n','com.wheatguard.wheatguard/.MainActivity'],stdout=subprocess.DEVNULL)
for i in range(5):
 data=subprocess.run(['adb','exec-out','screencap','-p'],capture_output=True,check=True).stdout
 (out/f'startup-{i}.png').write_bytes(data)
p.wait()
