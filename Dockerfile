######################################################################
# Stage 1: Builder
# We need both Python and Node.js to build the package (which includes compiling frontend assets)
FROM python:3.12-slim AS builder

RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    ca-certificates \
    gnupg \
    && rm -rf /var/lib/apt/lists/*

# Nodejs
RUN mkdir -p /etc/apt/keyrings
RUN curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg
RUN echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_24.x nodistro main" | tee /etc/apt/sources.list.d/nodesource.list
RUN apt-get update && apt-get install -y nodejs build-essential && rm -rf /var/lib/apt/lists/*

WORKDIR /app

RUN pip install --no-cache-dir --upgrade pip build

COPY . .

# Build the wheel, includes frontend assets
RUN python -m build --wheel --outdir /app/dist


######################################################################
# Stage 2: Runtime
FROM python:3.12-slim AS runtime

# Environment variables for production
ENV PYTHONUNBUFFERED=1
ENV DJANGO_SETTINGS_MODULE=sacro.settings
ENV STATIC_ROOT=/app/staticfiles

WORKDIR /app

# Create a non-root user with home directory
RUN addgroup --system sacro && \
    adduser --system --ingroup sacro --home /home/sacro sacro

# Pre-built wheels
COPY --from=builder /app/dist /app/packages

RUN pip install --no-cache-dir /app/packages/*.whl

RUN python -m django collectstatic --noinput

USER sacro

EXPOSE 8000

CMD ["uvicorn", "sacro.asgi:application", "--host", "0.0.0.0", "--port", "8000"]

# To run this generate a results.json file, e.g. in the outputs/ directory
# and then run the container with the volume mount:
#
# docker run -it --rm -p 127.0.0.1:8000:8000 -v $PWD/outputs:/app/outputs sacro-viewer
# and open
# http://localhost:8000/researcher/?path=outputs/results.json
# or
# http://localhost:8000/checker/?path=outputs/results.json
# in your browser
