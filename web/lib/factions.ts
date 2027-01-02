// The game's three factions, as the website shows them. `value` is what the
// database stores (the public.faction enum in supabase/migrations/0004) and
// stays as it is; the names are the ones in the game
// (godot/scripts/level_catalog.gd), and docs/FACTIONS.md has their story.
export const FACTIONS = [
  {
    value: 'commonwealth',
    name: 'Aevoric Commonwealth',
    tagline: 'Adopted the Code after the war. One citizen, one vote.',
    color: '#4a7fd6',
  },
  {
    value: 'syndicate',
    name: 'Oligarch Combine',
    tagline: "Wouldn't give up votes by ownership, and writes laws of its own.",
    color: '#d67a4a',
  },
  {
    value: 'nomads',
    name: 'Nomad Flotilla',
    tagline: 'Had enough of governments. Free of both, and protected by neither.',
    color: '#8a7fd6',
  },
];

export const FACTION_NAMES: Record<string, string> = Object.fromEntries(
  FACTIONS.map((faction) => [faction.value, faction.name])
);
