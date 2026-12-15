import subprocess
import sys

tscn = sys.argv[1] if len(sys.argv) > 1 else 'res://tests/verify_room_0001.tscn'
out = subprocess.run([
    r'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe',
    '--path', r'C:\Users\Aledroc\Desktop\game\boxhead_godot',
    '--headless',
    tscn
], capture_output=True, text=True)
print(f'=== {tscn} ===')
print('STDOUT:\n', out.stdout)
if out.stderr:
    print('STDERR:\n', out.stderr)
