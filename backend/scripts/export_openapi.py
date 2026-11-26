"""Writes the OpenAPI schema to a file, for `make openapi` (spec §9.5).

Usage: python -m scripts.export_openapi <output-path>
The path is an argument rather than stdout, because app logs go to stdout.
"""

import json
import sys
from pathlib import Path

from app.config import Settings
from app.main import create_app

app = create_app(Settings(environment="local"))
Path(sys.argv[1]).write_text(json.dumps(app.openapi(), indent=2, sort_keys=True) + "\n")
