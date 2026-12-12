"""Generate and run offline checks against the actual library module, outside Roblox."""
from pathlib import Path
import os
import subprocess
import tempfile

ROOT = next(parent for parent in Path(__file__).resolve().parents if (parent / "libarly 2.5.48.txt").is_file() or (parent / "script").is_file())
library = Path(os.environ.get("ONRUSHA_LIBRARY", str(ROOT / ("script" if (ROOT / "script").is_file() else "libarly 2.5.48.txt"))))
source = library.read_text(encoding="utf-8-sig")
start = source.index('__onrusha_modules["Core/ConfigManager"] = function()')
end = source.index('-- ===== INTERNAL MODULE: Core/EffectsManager', start)
spec = (Path(__file__).parent / "config_manager.spec.luau").read_text(encoding="utf-8")
binary = Path(os.environ.get("LUAU_BIN_DIR", str(ROOT / "tools/luau-0.749")))
ext = ".exe" if os.name == "nt" else ""
subprocess.run([str(binary / ("luau-compile" + ext)), "-O0", "--null", str(library)], check=True)
with tempfile.TemporaryDirectory() as directory:
    test = Path(directory) / "config_manager.luau"
    test.write_text(spec.replace("-- PRODUCTION_MODULE", source[start:end]), encoding="utf-8")
    subprocess.run([str(binary / ("luau" + ext)), str(test)], check=True)
    studio_spec = (Path(__file__).parent / "config_studio.spec.luau").read_text(encoding="utf-8")
    bridge_start = source.index("function ui:ConfigReady()")
    bridge_end = source.index("ctx.RefreshKeybinds = function()", bridge_start)
    studio_spec = studio_spec.replace("-- PUBLIC_READY_BRIDGE", source[bridge_start:bridge_end])
    test.write_text(studio_spec.replace("-- PRODUCTION_MODULE", source[start:end]), encoding="utf-8")
    subprocess.run([str(binary / ("luau" + ext)), str(test)], check=True)
assert 'Name = "Config Library"' not in source, "Duplicate configuration tab returned"
assert 'system.config-import-json' not in source, "Parallel config interface returned"
assert "https://www.onrusha.fun" not in source, "Noncanonical API domain returned"
print("PASS: single Config Manager interface and canonical domain")
