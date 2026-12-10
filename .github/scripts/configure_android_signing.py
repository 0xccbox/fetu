import base64
import binascii
import os
from pathlib import Path


def java_property(value):
    encoded = value.encode('utf-16-be')
    return ''.join('\\u' + encoded[i:i + 2].hex() for i in range(0, len(encoded), 2))


if not all(os.environ.get(name) for name in ('KS_B64', 'SP', 'KA', 'KP')):
    raise SystemExit('Missing Android signing GitHub Secrets for the selected target.')

try:
    keystore_bytes = base64.b64decode(os.environ['KS_B64'].strip(), validate=True)
except (ValueError, binascii.Error):
    raise SystemExit('The Android signing keystore must be valid base64.') from None
if not keystore_bytes:
    raise SystemExit('The Android signing keystore is empty.')

os.umask(0o077)
keystore = Path(os.environ['RUNNER_TEMP'], 'fetu-release.jks')
with keystore.open('xb') as output:
    output.write(keystore_bytes)
properties = {
    'storeFile': str(keystore),
    'storePassword': os.environ['SP'],
    'keyAlias': os.environ['KA'],
    'keyPassword': os.environ['KP'],
}
with Path('android/key.properties').open('x', encoding='ascii') as output:
    output.write(''.join(f'{key}={java_property(value)}\n' for key, value in properties.items()))
