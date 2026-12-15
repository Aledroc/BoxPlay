import subprocess
import time

proc = subprocess.Popen([
    r'D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe',
    '--path', r'C:\Users\Aledroc\Desktop\game\boxhead_godot',
    'res://world/world.tscn'
])
print('Started process:', proc.pid)
time.sleep(3)

ps_cmd = '''
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$bmp = New-Object System.Drawing.Bitmap $bounds.Width, $bounds.Height
$graphics = [System.Drawing.Graphics]::FromImage($bmp)
$graphics.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
$bmp.Save('C:/Users/Aledroc/.gemini/antigravity/brain/de45bd46-4afc-48f3-bfae-6f63ec61d49c/gameplay_snap.png')
$graphics.Dispose()
$bmp.Dispose()
'''
subprocess.run(['powershell', '-Command', ps_cmd])
proc.kill()
print('Done capture')
