import { createClient } from "@eurobase/sdk";

export function getEurobase() {
  const url = process.env.EUROBASE_URL;
  const key = process.env.EUROBASE_SECRET_KEY;
  const projectId = process.env.EUROBASE_PROJECT_ID;

  if (!url || !key || !projectId) {
    throw new Error("Les variables Eurobase serveur sont manquantes.");
  }

  return createClient({
    url,
    apiKey: key,
    projectId,
    auth: {
      persistSession: false,
    },
  });
}
