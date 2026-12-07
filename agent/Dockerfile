FROM python:3.12-slim
WORKDIR /app
COPY shared /app/shared
COPY agent /app/agent
ENV PYTHONPATH=/app
CMD ["python", "-m", "agent.src.main"]
