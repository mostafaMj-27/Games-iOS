"""يبني طيارة أو أكثر في Blender ويصدّرها GLB + خامات مطبوعة.
  BLENDER_EXE=... python ~/.claude/skills/blender-core/scripts/run_in_blender.py models/blender/build.py -- shaheen oqab
لإعادة الطباعة (bake): REBAKE=1
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import jetlib  # noqa: E402
import planes  # noqa: E402

names = (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) or list(planes.PLANES)
for n in names:
    print("@@JSON@@" + json.dumps(jetlib.run(n, planes.PLANES[n])), flush=True)
