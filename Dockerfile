# trurisk-insights lab image
# Purpose: make one container match the TotalAI / Container Security AI insights
# (CID 5184-5195) once it runs publicly exposed on a cluster with Qualys sensors.
# LAB USE ONLY. Every secret is fake and generated at build time. See README.md.

# Old base on purpose: old OS packages raise TruRisk and add critical CVEs.
ARG BASE=python:3.10.4-slim-bullseye
FROM ${BASE}

ARG INCLUDE_MODEL=true
ARG INCLUDE_SECRETS=true
ARG INCLUDE_EICAR=true
ARG HF_MODELS="sentence-transformers/all-MiniLM-L6-v2 hf-internal-testing/tiny-random-gpt2"
ARG ALLOW_OFFLINE=false
ARG INCLUDE_LOG4J=true

LABEL org.opencontainers.image.title="trurisk-insights-lab" \
      org.opencontainers.image.description="Deliberately risky AI container for Qualys TotalAI insight testing. Do not use in production."

ENV PYTHONDONTWRITEBYTECODE=1 PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1

COPY requirements-mcp.txt requirements-ai-vuln.txt /tmp/

# venv 1: the MCP server + an AI SDK (current versions so the server runs)
RUN python -m venv /opt/mcp \
 && /opt/mcp/bin/pip install -U pip \
 && /opt/mcp/bin/pip install -r /tmp/requirements-mcp.txt

# venv 2: AI/ML packages pinned to versions with published critical CVEs
RUN python -m venv /opt/ai-libs \
 && /opt/ai-libs/bin/pip install -U pip \
 && /opt/ai-libs/bin/pip install -r /tmp/requirements-ai-vuln.txt

COPY build/ /tmp/build/

# AI model files: a real tiny Hugging Face model (if reachable) + synthetic .safetensors/.gguf
ENV HF_HOME=/root/.cache/huggingface
RUN if [ "$INCLUDE_MODEL" = "true" ]; then ALLOW_OFFLINE=$ALLOW_OFFLINE /opt/ai-libs/bin/python /tmp/build/make_model.py "$HF_MODELS" /models; fi

# Known-exploited Java library (Log4Shell, CVE-2021-44228, CISA KEV) to push TruRisk and "critical exploitable"
RUN if [ "$INCLUDE_LOG4J" = "true" ]; then python /tmp/build/fetch_log4j.py /opt/libs; fi

# Fake secrets in common locations (AWS keys, GitHub/OpenAI tokens, private key)
RUN if [ "$INCLUDE_SECRETS" = "true" ]; then python /tmp/build/make_secrets.py; fi

# EICAR anti-malware test file (harmless industry test string), assembled at build time
RUN if [ "$INCLUDE_EICAR" = "true" ]; then python /tmp/build/make_eicar.py /opt/samples/eicar.com; fi

RUN rm -rf /tmp/build /tmp/requirements-*.txt

WORKDIR /app
COPY app/ /app/
RUN chmod +x /app/entrypoint.sh

EXPOSE 8000
# Runs as root on purpose (weak posture). Set RUNTIME_TRIGGERS=false to stay quiet.
ENV RUNTIME_TRIGGERS=true RUNTIME_TRIGGER_INTERVAL=600 MODEL_WORKER=true REFERENCE_MCP=true
ENTRYPOINT ["/app/entrypoint.sh"]
