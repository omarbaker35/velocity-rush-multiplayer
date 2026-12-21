# syntax=docker/dockerfile:1.7
# Ring Rush backend API. Build from the repository root:
#   docker build -f deploy/backend.Dockerfile -t ringrush-backend .
FROM node:26-slim AS deps
WORKDIR /app
COPY backend/package.json backend/package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts && npm cache clean --force

FROM node:26-slim
ENV NODE_ENV=production \
    APP_ENV=production \
    HOST=0.0.0.0 \
    PORT=8080 \
    LEVELS_FILE=/app/shared/levels.json
WORKDIR /app/backend
COPY --from=deps /app/node_modules ./node_modules
COPY backend/package.json ./
COPY backend/src ./src
COPY backend/migrations ./migrations
COPY shared/levels.json /app/shared/levels.json
# No secrets are baked in: DATABASE_URL, JWT_SECRET, MATCH_TICKET_SECRET, SERVER_API_KEY and
# ANTHROPIC_API_KEY come from the runtime environment / secret store.
USER node
EXPOSE 8080
HEALTHCHECK --interval=15s --timeout=3s --start-period=15s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+(process.env.PORT||8080)+'/healthz').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"
CMD ["node", "src/server.ts"]
