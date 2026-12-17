"""Write FAKE, randomly generated secrets into common locations in the image.

Nothing here is a working credential: values are random strings shaped like
real ones so secret detection has something to find.
"""
import base64
import os
import random
import string

r = random.SystemRandom()


def rand(chars, n):
    return "".join(r.choice(chars) for _ in range(n))


up = string.ascii_uppercase + "234567"
alnum = string.ascii_letters + string.digits
aws_id = "AKIA" + rand(up, 16)
aws_secret = rand(alnum + "/+", 40)
gh = "ghp_" + rand(alnum, 36)
oai = "sk-proj-" + rand(alnum, 48)
pem_body = base64.encodebytes(os.urandom(1190)).decode()
pem = "-----BEGIN RSA PRIVATE KEY-----\n" + pem_body + "-----END RSA PRIVATE KEY-----\n"

files = {
    "/app/config/.env": (
        f"AWS_ACCESS_KEY_ID={aws_id}\nAWS_SECRET_ACCESS_KEY={aws_secret}\n"
        f"OPENAI_API_KEY={oai}\nGITHUB_TOKEN={gh}\nDB_PASSWORD={rand(alnum, 20)}\n"
    ),
    "/root/.aws/credentials": (
        f"[default]\naws_access_key_id = {aws_id}\naws_secret_access_key = {aws_secret}\n"
    ),
    "/app/config/settings.yaml": f"llm:\n  provider: openai\n  api_key: {oai}\nrepo_token: {gh}\n",
    "/app/config/id_rsa": pem,
}
for path, body in files.items():
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(body)
    print("wrote fake secret file", path)
