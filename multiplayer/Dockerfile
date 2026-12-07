FROM python:3.12-slim
WORKDIR /app
COPY shared /app/shared
COPY multiplayer /app/multiplayer
ENV PYTHONPATH=/app
CMD ["python", "-m", "multiplayer.src.main"]
