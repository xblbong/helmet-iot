import { FastifyInstance, FastifyPluginOptions, FastifyRequest } from 'fastify';
import { AiService, UserProfile, SessionStats } from './services/ai';
import { z } from 'zod';

// Define request body schema using Zod
const recommendationSchema = z.object({
  profile: z.object({
    name: z.string(),
    age: z.number(),
    gender: z.string(),
    scalpType: z.string(),
    hairType: z.string(),
    ridingFrequency: z.string(),
    avgDurationHours: z.number(),
  }),
  session: z.object({
    durationInMinutes: z.number(),
    avgTemperature: z.number(),
    avgHumidity: z.number(),
    riskScore: z.number(),
    alertCount: z.number(),
  })
});

export async function registerRoutes(fastify: FastifyInstance, options: FastifyPluginOptions) {
  
  fastify.post('/recommendation', async (request: FastifyRequest, reply) => {
    try {
      // Validate incoming request body
      const parseResult = recommendationSchema.safeParse(request.body);
      
      if (!parseResult.success) {
        reply.code(400);
        return {
          error: 'Invalid Request Body',
          details: parseResult.error.errors
        };
      }

      const { profile, session } = parseResult.data;

      // Run AI recommendation generator (will check APIs and fall back to mock)
      const recommendation = await AiService.getRecommendation(
        profile as UserProfile,
        session as SessionStats
      );

      return {
        recommendation,
        timestamp: new Date().toISOString()
      };
    } catch (error) {
      fastify.log.error(error);
      reply.code(500);
      return { error: 'Internal Server Error', message: (error as Error).message };
    }
  });

}
