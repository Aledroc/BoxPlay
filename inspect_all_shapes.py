import os

shapes_dir = r"c:\Users\Aledroc\Desktop\game\boxhead2play_202011\decompiled\shapes"
for s in os.listdir(shapes_dir):
    if s.endswith('.svg'):
        with open(os.path.join(shapes_dir, s), 'r', encoding='utf-8', errors='ignore') as f:
            content = f.read()
            if '#000000' in content:
                print(s)
