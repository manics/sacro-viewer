# Stage 1: Builder
# We need both Python and Node.js to build the package (which includes compiling frontend assets)
FROM python:3.12-slim AS builder

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    ca-certificates \
    gnupg \
    && rm -rf /var/lib/apt/lists/*

# Install Node.js
# Using version 18 as generic robust choice, or check package.json requirements
RUN mkdir -p /etc/apt/keyrings
RUN curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg
RUN echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_24.x nodistro main" | tee /etc/apt/sources.list.d/nodesource.list
RUN apt-get update && apt-get install -y nodejs build-essential && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Upgrade pip and install build tools
RUN pip install --no-cache-dir --upgrade pip build

# Copy all source code
COPY . .

# Build the wheel
# This triggers hatch_build.py which runs 'npm install' and 'npm run build'
RUN python -m build --wheel --outdir /app/dist


# Stage 2: Runtime
FROM python:3.12-slim AS runtime

# Environment variables for production
ENV PYTHONUNBUFFERED=1
ENV DJANGO_SETTINGS_MODULE=sacro.settings
ENV STATIC_ROOT=/app/staticfiles

WORKDIR /app

# Create a non-root user with home directory
RUN addgroup --system sacro && adduser --system --ingroup sacro --home /home/sacro sacro

# Copy wheels from builder
COPY --from=builder /app/dist /app/packages

# Install the application
RUN pip install --no-cache-dir /app/packages/*.whl

# Collect static files
RUN python -m django collectstatic --noinput

# Switch to non-root user
USER sacro

# Expose the application port
EXPOSE 8000

# Start command
# Adjust host/port as needed. Using 0.0.0.0 for container access.
CMD ["uvicorn", "sacro.asgi:application", "--host", "0.0.0.0", "--port", "8000"]

# To run this generate a results.json file, e.g. in the outputs/ directory
# and then run the container with the volume mount:

# docker run -it --rm -p 127.0.0.1:8000:8000 -v $PWD/outputs:/app/outputs sacro-viewer
# and open http://localhost:8000/?path=outputs/results.json in your browser
