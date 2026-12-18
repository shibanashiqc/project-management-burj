# ---- build ----
FROM node:22-alpine AS build
WORKDIR /app
COPY package*.json ./
COPY prisma ./prisma
# npm ci runs `prisma generate` through the postinstall script.
RUN npm ci
COPY tsconfig*.json nest-cli.json ./
COPY src ./src
RUN npm run build && npm prune --omit=dev

# ---- run ----
FROM node:22-alpine
WORKDIR /app
ENV NODE_ENV=production
RUN apk add --no-cache openssl && addgroup -S app && adduser -S app -G app
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY --from=build /app/prisma ./prisma
COPY package.json ./
RUN mkdir -p /app/uploads && chown -R app:app /app/uploads
USER app
EXPOSE 3000
# On start the API applies pending migrations and, when ADMIN_PASSWORD is set,
# creates the Main Admin (safe to repeat). See src/startup.ts.
CMD ["node", "dist/main.js"]
