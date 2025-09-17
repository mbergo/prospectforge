# Simple nginx container for ProspectForge
FROM nginx:alpine

# Copy website files
COPY . /usr/share/nginx/html/

# Copy nginx configuration for SPA routing
RUN echo 'server { \
    listen 80; \
    server_name localhost; \
    root /usr/share/nginx/html; \
    index index.html; \
    location / { \
        try_files $uri $uri/ /index.html; \
    } \
    location /api { \
        proxy_pass https://func-prospectforge-api-71205.azurewebsites.net; \
    } \
}' > /etc/nginx/conf.d/default.conf

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]