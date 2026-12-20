import { getEurobase } from "@/lib/eurobase/server";
import { datesDefis } from "@/lib/defi-date";

type DefiRow = { rue_id: number };
type RueNomRow = { nom: string };

export async function POST(request: Request) {
  try {
    const corps = await request.json();
    const rueId = Number(corps.rueId);

    if (!Number.isInteger(rueId) || rueId <= 0) {
      return Response.json(
        { erreur: "Identifiant de rue invalide." },
        { status: 400 }
      );
    }

    const eb = getEurobase();
    const { actif: dateActive } = datesDefis();

    const { data: defis, error: erreurDefi } = await eb.db
      .from("defis_quotidiens")
      .select("rue_id")
      .eq("date_defi", dateActive);

    if (erreurDefi) {
      console.error("Erreur lecture défi :", erreurDefi);
      return Response.json(
        { erreur: "Impossible de récupérer le défi." },
        { status: 500 }
      );
    }

    const defi = ((defis as DefiRow[] | null) ?? [])[0] ?? null;

    if (!defi) {
      return Response.json(
        { erreur: "Aucun défi enregistré pour aujourd'hui." },
        { status: 404 }
      );
    }

    if (rueId !== defi.rue_id) {
      return Response.json({ correcte: false });
    }

    const { data: rue, error: erreurRue } = await eb.db
      .from("rues")
      .select("nom")
      .eq("id", defi.rue_id)
      .single();

    if (erreurRue || !rue) {
      console.error("Erreur lecture rue :", erreurRue);
      return Response.json(
        { erreur: "Impossible de récupérer la rue." },
        { status: 500 }
      );
    }

    return Response.json({
      correcte: true,
      nom: (rue as RueNomRow).nom,
    });
  } catch (error) {
    console.error("Erreur vérification :", error);
    return Response.json(
      { erreur: "Impossible de vérifier la réponse." },
      { status: 500 }
    );
  }
}