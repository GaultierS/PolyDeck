import { supabaseUrl, supabaseKey } from './config';

// Offres en cours (ventes et enchères), avec le nom de la carte.
export async function getMarketListings(accessToken: string) {
  const response = await fetch(`${supabaseUrl}/rest/v1/listing?select=id,seller_id,mode,price,card(title,category,rarity)&status=eq.active`, {
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}` },
  });
  return response.json();
}

// Achète une offre avec la fonction SQL buy_listing.
// Succès : Supabase renvoie une réponse vide. Erreur : un message (texte en français).
export async function buyListing(accessToken: string, listingId: number) {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/buy_listing`, {
    method: 'POST',
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_listing_id: listingId }),
  });
  if (response.ok) {
    return null;
  }
  return response.json();
}

// Toutes les offres en cours : la page garde celles du joueur connecté.
export async function getActiveListings(accessToken: string) {
  const response = await fetch(`${supabaseUrl}/rest/v1/listing?select=card_id,seller_id&status=eq.active`, {
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}` },
  });
  return response.json();
}

export async function createListing(accessToken: string, cardId: number, mode: string, price: number) {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/create_listing`, {
    method: 'POST',
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_card_id: cardId, p_mode: mode, p_price: price }),
  });
  return response.json();
}

// Montant minimum de la prochaine mise (fonction SQL next_bid_amount).
export async function getNextBid(accessToken: string, listingId: number) {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/next_bid_amount`, {
    method: 'POST',
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_listing_id: listingId }),
  });
  return response.json();
}

// Place une mise sur une enchère (fonction SQL place_bid).
export async function placeBid(accessToken: string, listingId: number, amount: number) {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/place_bid`, {
    method: 'POST',
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_listing_id: listingId, p_amount: amount }),
  });
  if (response.ok) {
    return null;
  }
  return response.json();
}
