import { supabaseUrl, supabaseKey } from './config';

// Envoie l'e-mail et le mot de passe à Supabase Auth
export async function askAuth(path: string, email: string, password: string) {
  const response = await fetch(`${supabaseUrl}/auth/v1/${path}`, {
    method: 'POST',
    headers: { apikey: supabaseKey, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  return response.json();
}

// Projection des cartes du joueur
export async function getUserCards(accessToken: string) {
  const response = await fetch(`${supabaseUrl}/rest/v1/user_card?select=quantity,card_id,card(title,category,rarity)`, {
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}` },
  });
  return response.json();
}

// Identifiant du joueur connecté, lu dans le jeton (champ « sub »).
export function getUserId(accessToken: string) {
  return JSON.parse(atob(accessToken.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'))).sub;
}

// Solde de Stella du joueur connecté (fonction SQL get_my_stella).
export async function getMyStella(accessToken: string) {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/get_my_stella`, {
    method: 'POST',
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({}),
  });
  return response.json();
}
