"""Download log4j-core 2.14.1 from Maven Central (Log4Shell, CVE-2021-44228, CISA KEV).

It is a library jar that is never loaded; it exists only for SCA/vulnerability detection.
"""
import hashlib
import os
import sys
import urllib.request

out = sys.argv[1] if len(sys.argv) > 1 else "/opt/libs"
url = "https://repo1.maven.org/maven2/org/apache/logging/log4j/log4j-core/2.14.1/log4j-core-2.14.1.jar"
os.makedirs(out, exist_ok=True)
dst = os.path.join(out, "log4j-core-2.14.1.jar")
data = urllib.request.urlopen(url, timeout=60).read()
sha1 = urllib.request.urlopen(url + ".sha1", timeout=60).read().decode().split()[0]
if hashlib.sha1(data).hexdigest() != sha1:
    sys.exit("log4j jar checksum mismatch")
open(dst, "wb").write(data)
print(f"wrote {dst} ({len(data)} bytes, sha1 verified)")
