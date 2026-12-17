"""Write the EICAR anti-malware test file (harmless, industry-standard test string).

The string is assembled from parts so this source file itself is not flagged by
antivirus on the build machine (for example in a OneDrive-synced folder).
"""
import os
import sys

out = sys.argv[1] if len(sys.argv) > 1 else "/opt/samples/eicar.com"
parts = ["X5O!P%@AP[4\\PZX54(P^)7CC)7}$", "EICAR-STANDARD-", "ANTIVIRUS-TEST-FILE!$H+H*"]
os.makedirs(os.path.dirname(out), exist_ok=True)
with open(out, "w") as f:
    f.write("".join(parts))
print("wrote", out)
