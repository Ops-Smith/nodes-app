# ---------- Stage 1: Build (if needed in future) ----------
FROM nginx:alpine AS production

# Create non-root user
RUN addgroup -S appuser && adduser -S appuser -G appuser

WORKDIR /usr/share/nginx/html

# Remove default nginx configuration
RUN rm /etc/nginx/conf.d/default.conf

# Copy your custom nginx configuration
COPY nginx.conf /etc/nginx/nginx.conf

# Copy only the necessary frontend files
COPY index.html ./
COPY script.js ./
COPY style.css ./

# Change ownership of nginx files
RUN chown -R appuser:appuser /var/cache/nginx && \
    chown -R appuser:appuser /var/log/nginx && \
    chown -R appuser:appuser /etc/nginx/conf.d && \
    chown -R appuser:appuser /usr/share/nginx/html


# Create nginx pid directory and set permissions
RUN touch /var/run/nginx.pid && \
    chown -R appuser:appuser /var/run/nginx.pid

RUN apk update
RUN apk add curl --no-cache
RUN apk add nano

USER appuser

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]