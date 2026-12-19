import { supabaseUrl, supabaseKey } from './config';

// Nom français affiché pour chaque catégorie de carte.
export const categoryLabel: Record<string, string> = {
  campus: 'campus',
  professors: 'professeur',
  student_circle: 'cercle',
  student_life: 'vie étudiante',
};

// Reçoit un booster (fonction SQL collect_booster). Succès : réponse vide. Erreur : un message.
export async function collectBooster(accessToken: string) {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/collect_booster`, {
    method: 'POST',
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({}),
  });
  if (response.ok) {
    return null;
  }
  return response.json();
}

// Les boosters possédés, avec leur type et leur catégorie.
export async function getMyBoosters(accessToken: string) {
  const response = await fetch(`${supabaseUrl}/rest/v1/user_booster?select=id,category,booster_type(name,sellable)`, {
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}` },
  });
  return response.json();
}

// Ouvre un booster (fonction SQL open_booster). Renvoie les 3 cartes tirées, ou un message d'erreur.
export async function openBooster(accessToken: string, boosterId: number) {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/open_booster`, {
    method: 'POST',
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_booster_id: boosterId }),
  });
  return response.json();
}
