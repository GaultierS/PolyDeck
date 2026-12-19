import { supabaseUrl, supabaseKey } from './config';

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

// Toutes les offres en cours (cartes et boosters), avec le nom, la catégorie et la date de fin.
export async function getActiveListings(accessToken: string) {
  const response = await fetch(`${supabaseUrl}/rest/v1/listing?select=id,seller_id,card_id,user_booster_id,mode,price,ends_at,card(title,category,rarity),user_booster(category,booster_type(name))&status=eq.active`, {
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}` },
  });
  return response.json();
}

// Met en vente une carte. hours : durée en heures d'une enchère (3, 6, 12, 24 ou 48). Une vente dure 2 jours.
export async function createListing(accessToken: string, cardId: number, mode: string, price: number, hours: number) {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/create_listing`, {
    method: 'POST',
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_card_id: cardId, p_mode: mode, p_price: price, p_hours: hours }),
  });
  return response.json();
}

// Met en vente un booster (fonction SQL create_booster_listing).
export async function createBoosterListing(accessToken: string, boosterId: number, mode: string, price: number, hours: number) {
  const response = await fetch(`${supabaseUrl}/rest/v1/rpc/create_booster_listing`, {
    method: 'POST',
    headers: { apikey: supabaseKey, Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_booster_id: boosterId, p_mode: mode, p_price: price, p_hours: hours }),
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
