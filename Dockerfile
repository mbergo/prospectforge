FROM node:20-alpine

WORKDIR /app

# Copy package files
COPY package*.json ./
RUN npm install --production || true

# Copy application files
COPY . .

# Install a simple HTTP server for static files
RUN npm install -g http-server

EXPOSE 8080

# Serve static files
CMD ["http-server", "-p", "8080", "-c-1"]
