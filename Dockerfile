# SMQR Pay API image. Build from the repository root: docker build -t smqr-api .
# One image runs both processes: the API (default) and the job worker (command: node dist/worker.js).
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json tsconfig.base.json tsconfig.json ./
COPY packages/smqr/package.json packages/smqr/
RUN npm ci --ignore-scripts
COPY packages/smqr packages/smqr
COPY src src
RUN npm run build && npm prune --omit=dev

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
RUN apk add --no-cache tini
COPY --from=build --chown=node:node /app/package.json package.json
COPY --from=build --chown=node:node /app/node_modules node_modules
COPY --from=build --chown=node:node /app/packages/smqr/package.json packages/smqr/package.json
COPY --from=build --chown=node:node /app/packages/smqr/dist packages/smqr/dist
COPY --from=build --chown=node:node /app/dist dist
USER node
EXPOSE 8080
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["node", "dist/server.js"]
