import os
import glob

sprites_dir = r"c:\Users\Aledroc\Desktop\game\boxhead2play_202011\decompiled\sprites"
for d in os.listdir(sprites_dir):
    full = os.path.join(sprites_dir, d)
    if os.path.isdir(full):
        files = os.listdir(full)
        if len(files) > 0 and any(k in d.lower() for k in ["bambo", "gijoe", "bond", "zombie", "devil"]):
            print(d, files)
