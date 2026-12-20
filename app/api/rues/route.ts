import { connection } from "next/server";
import { getEurobase } from "@/lib/eurobase/server";

export async function GET(request: Request) {
  await connection();

  try {
    const { searchParams } = new URL(request.url);
    const terme = (searchParams.get("q") ?? "").trim();

    if (terme.length < 5) {
      return Response.json({ rues: [] });
    }

    const eb = getEurobase();

    const { data, error } = await eb.db
      .from("rues")
      .select("id", "nom")
      .eq("actif", true)
      .ilike("nom", `%${terme}%`)
      .order("nom")
      .limit(20);

    if (error) {
      console.error("Erreur Eurobase recherche :", error);
      return Response.json(
        { erreur: "Erreur lors de la recherche des rues." },
        { status: 500 }
      );
    }

    return Response.json({ rues: data ?? [] });
  } catch (error) {
    console.error("Erreur API rues :", error);
    return Response.json(
      { erreur: "Impossible de rechercher les rues." },
      { status: 500 }
    );
  }
}