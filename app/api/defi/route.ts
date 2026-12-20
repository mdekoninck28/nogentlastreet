import { connection } from "next/server";
import { getEurobase } from "@/lib/eurobase/server";
import { datesDefis } from "@/lib/defi-date";

type DefiRow = { rue_id: string; date_defi: string };
type RueNomRow = { nom: string };
type RueIndicesRow = {
  indice_1: string;
  indice_2: string;
  indice_3: string;
};

export async function GET() {
  await connection();

  try {
    const eb = getEurobase();

    const { actif: date, precedent: datePrecedente } = datesDefis();

    // 1. Réponse du défi précédent.
    const { data: defisPrecedents, error: erreurDefiPrecedent } =
      await eb.db
        .from("defis_quotidiens")
        .select("rue_id", "date_defi")
        .eq("date_defi", datePrecedente);

    if (erreurDefiPrecedent) {
      throw erreurDefiPrecedent;
    }

    const defiPrecedent =
      ((defisPrecedents as DefiRow[] | null) ?? [])[0] ?? null;

    let rueDHier: string | null = null;

    if (defiPrecedent) {
      const { data: ruePrecedente, error: erreurRuePrecedente } =
        await eb.db
          .from("rues")
          .select("nom")
          .eq("id", defiPrecedent.rue_id)
          .single();

      if (erreurRuePrecedente || !ruePrecedente) {
        throw (
          erreurRuePrecedente ??
          new Error("Rue du défi précédent introuvable.")
        );
      }

      rueDHier = (ruePrecedente as RueNomRow).nom;
    }

    // 2. Défi actif.
    const { data: defis, error: erreurDefi } = await eb.db
      .from("defis_quotidiens")
      .select("rue_id", "date_defi")
      .eq("date_defi", date);

    if (erreurDefi) {
      throw erreurDefi;
    }

    const defi = ((defis as DefiRow[] | null) ?? [])[0] ?? null;

    // Le défi actif n'a pas encore été généré.
    if (!defi) {
      return Response.json(
        { date, indices: [], rueDHier, defiDisponible: false },
        { headers: { "Cache-Control": "no-store" } }
      );
    }

    // 3. Indices du défi actif.
    const { data: rue, error: erreurRue } = await eb.db
      .from("rues")
      .select("indice_1", "indice_2", "indice_3")
      .eq("id", defi.rue_id)
      .single();

    if (erreurRue || !rue) {
      throw erreurRue ?? new Error("Rue du défi actif introuvable.");
    }

    const indices = rue as RueIndicesRow;

    // 4. Renvoyer la date réellement enregistrée (format YYYY-MM-DD).
    return Response.json(
      {
        date: String(defi.date_defi).slice(0, 10),
        indices: [indices.indice_1, indices.indice_2, indices.indice_3],
        rueDHier,
        defiDisponible: true,
      },
      { headers: { "Cache-Control": "no-store" } }
    );
  } catch (erreur) {
    console.error("Erreur lors du chargement du défi :", erreur);

    return Response.json(
      { erreur: "Impossible de charger le défi." },
      { status: 500 }
    );
  }
}