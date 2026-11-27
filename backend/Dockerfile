# ---------- Stage 1: Build dependencies ----------
FROM node:18-slim AS development

WORKDIR /app

# Copy package files first for caching
COPY package*.json ./

# Install dependencies
RUN npm install

# Copy rest of the source code
COPY . .

# Create non-root user
RUN groupadd -r appuser -g 1001 && useradd -r -u 1001 -g appuser appuser \
    && chown -R appuser:appuser /app

USER appuser

# ---------- Stage 2: Production runtime ----------
FROM node:18-alpine AS production

# Create same non-root user
RUN addgroup -S appuser -g 1001 && adduser -S appuser -G appuser -u 1001

WORKDIR /app

# Copy package files and node_modules from development stage
COPY --from=development /app/package*.json ./
COPY --from=development /app/node_modules ./node_modules

# Copy application code
COPY --from=development /app/server.js ./
COPY --from=development /app/data ./data

# Fix ownership
RUN chown -R appuser:appuser /app/data

RUN chmod 755 /app/data

RUN apk update
RUN apk add curl --no-cache

USER appuser

# Expose port
EXPOSE 3001

CMD ["node", "server.js"]