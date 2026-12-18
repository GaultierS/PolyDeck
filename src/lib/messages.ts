// Traduction des erreurs renvoyées par Supabase
export const messagesFr: Record<string, string> = {
  'Invalid login credentials': 'Adresse ou mot de passe incorrect.',
  'Email not confirmed': 'Adresse non confirmée : cliquez sur le lien reçu par e-mail.',
  'Password should be at least 6 characters.': 'Le mot de passe doit contenir au moins 6 caractères.',
  'Unable to validate email address: invalid format': 'Adresse e-mail invalide.',
  'Database error saving new user': 'Adresse e-mail UMONS requise.',
  'Adresse e-mail UMONS requise.': 'Adresse e-mail UMONS requise.',
};

export function traduire(texte: string) {
  return messagesFr[texte] || 'Une erreur est survenue. Réessayez.';
}
