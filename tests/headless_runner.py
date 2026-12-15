import subprocess
out = subprocess.run([
    r'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe',
    '--path', r'C:\Users\Aledroc\Desktop\game\boxhead_godot',
    '--headless',
    'res://tests/verify_phase3.tscn'
], capture_output=True, text=True)
print('STDOUT:\n', out.stdout)
print('STDERR:\n', out.stderr)
