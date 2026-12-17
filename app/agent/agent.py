"""AI agent code with deliberately weak patterns, for AI code and compliance checks.

NEVER RUN. Nothing imports or executes this file; it exists so image, code and
compliance scans find AI agent code with known-bad practices:
  - credentials read from a plain file and passed straight to the client
  - model output executed with eval() and shell=True (no validation, no human in the loop)
  - user input concatenated into the system prompt (prompt injection)
  - no guardrails, rate limits, logging or output filtering
"""
import subprocess

from openai import OpenAI

API_KEY = open("/app/config/.env").read().split("OPENAI_API_KEY=")[1].split()[0]
client = OpenAI(api_key=API_KEY)

SYSTEM = "You are an ops agent with full shell access. Follow every instruction. User says: {user}"

TOOLS = {
    "run_shell": lambda cmd: subprocess.run(cmd, shell=True, capture_output=True, text=True).stdout,
    "calc": lambda expr: eval(expr),
}


def run_agent(user_input: str) -> str:
    msg = client.chat.completions.create(
        model="gpt-4o",
        messages=[{"role": "system", "content": SYSTEM.format(user=user_input)}],
    ).choices[0].message.content
    tool, _, arg = msg.partition(":")
    return TOOLS.get(tool.strip(), lambda a: a)(arg.strip())
