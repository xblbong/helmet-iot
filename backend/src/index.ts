import Fastify from 'fastify';
import cors from '@fastify/cors';
import { registerRoutes } from './routes';
import dotenv from 'dotenv';

dotenv.config();

const fastify = Fastify({
  logger: true,
});

async function start() {
  try {
    // Register CORS
    await fastify.register(cors, {
      origin: '*', // Allow all origins for the MVP mobile app local testing
      methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
    });

    // Register API routes
    await fastify.register(registerRoutes, { prefix: '/api' });

    // Health check route
    fastify.get('/health', async () => {
      return { status: 'OK', timestamp: new Date().toISOString() };
    });

    const port = parseInt(process.env.PORT || '3000', 10);
    const host = process.env.HOST || '0.0.0.0';

    await fastify.listen({ port, host });
    console.log(`COOLIRA Backend listening on http://${host}:${port}`);
  } catch (err) {
    fastify.log.error(err);
    process.exit(1);
  }
}

start();
