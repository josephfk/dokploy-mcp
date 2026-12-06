# ----- Build Stage -----
# node:lts-alpine moved to Node 26 on 2026-10-28. Those images do not ship
# corepack, so `corepack enable` exits 127. Node 24 is the previous LTS and
# still receives security updates. Install pnpm with npm so the build does
# not depend on corepack being in the base image.
FROM node:24-alpine AS builder
WORKDIR /app

# Install pnpm
RUN npm install -g pnpm@10.33.0

# Copy package and configuration
COPY package.json pnpm-lock.yaml tsconfig.json .npmrc ./

# Copy source code
COPY src ./src

# Install dependencies and build
RUN pnpm install --frozen-lockfile && pnpm run build

# ----- Production Stage -----
FROM node:24-alpine
WORKDIR /app

# Install pnpm
RUN npm install -g pnpm@10.33.0

# Copy built artifacts
COPY --from=builder /app/build ./build

# Copy package.json and lockfile for production install
COPY package.json pnpm-lock.yaml .npmrc ./

# Install only production dependencies
RUN pnpm install --prod --frozen-lockfile --ignore-scripts

# Expose port 3000 (internal container port)
EXPOSE 3000

# Add health check for HTTP mode
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD if [ "$MCP_TRANSPORT" = "http" ] || [ "$MCP_TRANSPORT" = "sse" ]; then \
        wget --no-verbose --tries=1 --spider http://localhost:3000/health || exit 1; \
      else \
        exit 0; \
      fi

# Default command supports both stdio and HTTP modes
CMD ["node", "build/index.js"]
