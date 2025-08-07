# syntax=docker/dockerfile:1.4

# Base Image: Pinned to a specific PyTorch 2.3.0 version for reproducible builds.
#
# This is a multi-stage Dockerfile.
# - The 'builder' stage uses the large 'devel' image to compile and install dependencies.
# - The final stage uses the smaller 'runtime' image for a leaner final product.

# --- STAGE 1: Builder ---
FROM pytorch/pytorch:2.3.0-cuda12.1-cudnn8-devel AS builder

# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive
# Path for the virtual environment
ENV VIRTUAL_ENV=/opt/venv
# Add venv bin to the path
ENV PATH="$VIRTUAL_ENV/bin:$PATH"

# Set the working directory
WORKDIR /app

# Install git, which is required by pip to install dependencies from git URLs
# (e.g., nasbench is specified with a git+https URL in pyproject.toml)
RUN apt-get update && \
    apt-get install -y --no-install-recommends git && \
    rm -rf /var/lib/apt/lists/*

# Create a virtual environment to isolate our dependencies
RUN python3 -m venv $VIRTUAL_ENV

# Copy files required for dependency installation first to leverage layer caching.
# This layer will be rebuilt only if pyproject.toml or the core source code changes.
COPY pyproject.toml .
COPY src ./src

# Install the package and its dependencies into the virtual environment.
# The package is installed in editable mode (-e) so that scripts can import 'confopt'.
# Using --no-cache-dir keeps this layer smaller.
RUN pip install --no-cache-dir -e .


# --- STAGE 2: Final Image ---
FROM pytorch/pytorch:2.3.0-cuda12.1-cudnn8-runtime

# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive
# Add venv bin to the path
ENV PATH="/opt/venv/bin:$PATH"

# Set the working directory
WORKDIR /app

# Copy the virtual environment with installed dependencies from the builder stage
COPY --from=builder /opt/venv /opt/venv

# Copy the entire application source code into the final image
# This is done after installing dependencies to improve caching.
COPY . .

# The package is already installed in editable mode within the venv,
# so no further installation is needed.

# Specify the command to run the demo
CMD ["python", "examples/demo_light.py"]