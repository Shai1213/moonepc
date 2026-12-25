#!/usr/bin/env python3
"""Compare synthetic normative EPC-96 expectations with a pinned GS1 reference.

Python 3.10+ and Node 20+; only Python/Node standard libraries are used.
Downloads are verified before execution. No MoonEPC implementation is imported.
Upstream data/code remain in a temporary directory, not in the package.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import urllib.request
import zipfile
from generate_tds_vectors import SCHEMES, make_vector

REVISION = 'a655cc35bff6bad4f60b41c4d40d324e4caaef77'
ARTIFACTS = {
    'TDTtranslator.js': 'a36595d5708010794e8274e85f04e0e346ea9d7f28a51b67e7b03f9f7e32c1cc',
    'TDT_JSON_artefacts.zip': 'fc8cdf44267c3454a5d259796b15b36483944e0b43498ae53fb306bbcaa23120',
}


def check_counts(result):
    counts = (result['total'], result['encodePass'], result['decodePass'], result['unexpectedDifferences'])
    if counts != (1008, 960, 888, 0) or len(result['results']) != 1008:
        raise ValueError(f'Unexpected pinned comparison counts: {counts}')


def check_rows(inputs, result):
    # Totals alone cannot catch a skipped vector replaced by a duplicate.
    rows = result['results']
    if len(rows) != len(inputs):
        raise ValueError('Incomplete reference results')
    encoded = decoded = 0
    for i, (vector, row) in enumerate(zip(inputs, rows)):
        if any(row.get(k) != v for k, v in vector.items()):
            raise ValueError(f'Reference input mismatch at row {i}')
        encode_match = row.get('encoded', '').lower() == vector['hex']
        decode_match = row.get('decoded') == vector['uri']
        if row.get('encodeMatch') is not encode_match or row.get('decodeMatch') is not decode_match:
            raise ValueError(f'Incorrect reference match flag at row {i}')
        encoded += encode_match
        decoded += decode_match
    if (encoded, decoded) != (result['encodePass'], result['decodePass']):
        raise ValueError('Reference totals disagree with individual translations')


def compare(work, source_dir, node):
    for name, expected in ARTIFACTS.items():
        if source_dir is None:
            url = f'https://raw.githubusercontent.com/gs1/TDT/{REVISION}/demo/{name}'
            with urllib.request.urlopen(url, timeout=60) as response:
                data = response.read()
        else:
            data = (source_dir / ('tdt-' + name)).read_bytes()
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError('Pinned upstream SHA-256 mismatch: ' + name)
        (work / ('tdt-' + name)).write_bytes(data)
    with zipfile.ZipFile(work / 'tdt-TDT_JSON_artefacts.zip') as archive:
        entries = {n: archive.read(n).decode('utf-8') for n in archive.namelist()
                   if n.startswith('JSON/') and n.endswith('.json')}
    (work / 'tdt-zip-data.json').write_text(json.dumps(entries), encoding='utf-8')
    inputs = []
    for scheme in SCHEMES:
        for partition in range(7):
            for filt in range(8):
                for profile in ('zero', 'maximum', 'asymmetric'):
                    uri, hex_value = make_vector(scheme, partition, filt, profile)
                    inputs.append(dict(scheme=scheme, partition=partition, filter=filt,
                                       profile=profile, uri=uri, hex=hex_value))
    (work / 'interop-inputs.json').write_text(json.dumps(inputs), encoding='utf-8')
    subprocess.run([node, str(Path(__file__).with_suffix('.cjs')), str(work)], check=True)
    result = json.loads((work / 'official-interop-results.json').read_text(encoding='utf-8'))
    check_counts(result)
    check_rows(inputs, result)
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-dir', type=Path,
                        help='Offline pinned files named tdt-TDTtranslator.js and tdt-TDT_JSON_artefacts.zip')
    parser.add_argument('--output', type=Path, help='Optional complete comparison report outside the checkout')
    parser.add_argument('--node', default=shutil.which('node') or 'node')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='moonepc-gs1-') as folder:
        result = compare(Path(folder), args.source_dir, args.node)
        if args.output:
            args.output.write_text(json.dumps(result, indent=2), encoding='utf-8')
    print('Expected classified comparison: 960/1008 encode, 888/1008 decode; 0 unclassified differences')
