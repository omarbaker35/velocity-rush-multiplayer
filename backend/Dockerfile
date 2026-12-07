FROM python:3.12-slim
WORKDIR /app
COPY shared /app/shared
COPY backend /app/backend
ENV PYTHONPATH=/app
CMD ["python", "-m", "backend.src.main"]
