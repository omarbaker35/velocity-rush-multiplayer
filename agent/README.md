# Agent

**Owner:** Omar Baker

## Purpose

The in-game coach. Other code calls `CoachAgent.initialize()`, `process(dict)`, `get_state()`, and `reset()`. The default provider is a local hint table, so the project runs with no paid API.

## Responsibilities

- Prompt file, hint tool, short memory
- Input and output checks via `AgentRequest` / `AgentResponse`
- Logging and a safe fallback when a configured provider fails
- No database access and no API keys inside Godot

## Layout

```text
agent/
├── src/         HTTP entry, public import, Godot AIService
├── agents/      CoachAgent
├── tools/       keyword hints from the documented rules
├── prompts/     coach_system.txt
├── memory/      last 20 turns in this process
├── services/    mock and optional OpenAI call
└── tests/
```

## Technology

Python 3.11+ standard library. Godot `HTTPRequest` in `ai_service.gd`. Set `AGENT_PROVIDER=openai` and `OPENAI_API_KEY` only on this process when you want a live model. If the key is missing or the call fails, the mock hint is returned.

## Run

```bash
python3 -m agent.src.main
curl -X POST http://127.0.0.1:8001/agent/process \
  -H 'Content-Type: application/json' \
  -d '{"request_id":"1","player_id":"omar","message":"How do I jump?"}'
```

From Python:

```python
from agent.agents.coach import CoachAgent
agent = CoachAgent()
agent.initialize()
print(agent.process({"request_id": "1", "player_id": "omar", "message": "ready?"}))
```

## Test

```bash
python3 -m unittest discover -s agent/tests -t .
```

## Talks to

The backend calls this HTTP API. The Godot client calls the backend, not OpenAI. `AIService` answers locally when mock mode is on.

## Next

Tighten the system prompt against real level names once they exist, keep replies short, and treat speech-to-text / text-to-speech as a bonus after the text coach is wired with mock mode off.
