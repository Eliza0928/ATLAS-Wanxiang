"""Regenerate the file inventory from the project tree, including local source assets."""
import csv
import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / 'Godot Project/atlas-glitch'
REGISTRY = ROOT / 'ASSET-REGISTRY.csv'


def assets():
    for base in [ROOT / 'Project Assets', GAME]:
        for path in sorted(base.rglob('*')):
            rel = path.relative_to(base)
            if not path.is_file() or path.is_symlink() or any(part.startswith('.') for part in rel.parts):
                continue
            if base == GAME and rel.parts[0] in ('addons', 'tests'):
                continue
            if path.suffix.lower() not in {'.png','.jpg','.jpeg','.webp','.svg','.blend','.blend1','.glb','.gltf',
                                          '.fbx','.obj','.wav','.ogg','.mp3','.m4a','.mov','.mp4','.tscn','.gdshader','.tres'}:
                continue
            group = 'Godot' if base == GAME else rel.parts[0]
            with path.open('rb') as source:
                checksum = hashlib.file_digest(source, 'sha256').hexdigest()
            yield group, path.name, path.relative_to(ROOT).as_posix(), path.stat().st_size, checksum


if __name__ == '__main__':
    temp = REGISTRY.with_suffix('.tmp')
    with temp.open('w', encoding='utf-8-sig', newline='') as out:
        writer = csv.writer(out,lineterminator='\n')
        writer.writerow(['分类','文件名','项目相对路径','字节数','SHA-256'])
        writer.writerows(assets())
    temp.replace(REGISTRY)
