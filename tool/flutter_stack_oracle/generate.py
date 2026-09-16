#!/usr/bin/env python3
"""Run the Stack oracle in a disposable, pinned Flutter test project."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('--flutter', required=True, help='Flutter 3.47.2 executable')
args = parser.parse_args()
flutter = str(Path(args.flutter).resolve())
here = Path(__file__).resolve().parent
version = json.loads(subprocess.check_output([flutter, '--version', '--machine']))
if version['frameworkVersion'] != '3.47.2' or version['dartSdkVersion'].split()[0] != '3.13.2':
    raise SystemExit(f'Wrong oracle SDK: {version}')
with tempfile.TemporaryDirectory(prefix='natively-stack-oracle-') as work:
    project = Path(work)
    (project / 'test').mkdir()
    (project / 'pubspec.yaml').write_text('''name: natively_stack_oracle
environment:
  sdk: ^3.13.2
dev_dependencies:
  flutter_test:
    sdk: flutter
''')
    shutil.copyfile(here / 'oracle_test.dart.template', project / 'test/oracle_test.dart')
    (project / 'sdk.json').write_text(json.dumps(version))
    env = dict(os.environ, STACK_FIXTURES_DIR=str(here.parent / 'conformance/fixtures'))
    subprocess.run([flutter, 'pub', 'get'], cwd=project, env=env, check=True)
    subprocess.run([flutter, 'test', '--reporter', 'expanded'], cwd=project, env=env, check=True)
