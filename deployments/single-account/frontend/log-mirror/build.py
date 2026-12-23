"""Create a deterministic Lambda ZIP; run before terraform plan."""
from pathlib import Path
import zipfile
root=Path(__file__).parent
with zipfile.ZipFile(root/'handler.zip','w',compression=zipfile.ZIP_DEFLATED) as archive:
    info=zipfile.ZipInfo('handler.py',(2026,1,1,0,0,0));info.compress_type=zipfile.ZIP_DEFLATED;info.external_attr=0o644<<16
    archive.writestr(info,(root/'handler.py').read_bytes())
