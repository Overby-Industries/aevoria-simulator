import { FACTIONS } from '@/lib/factions';
import game from '@/lib/game.json';
import { APP_VERSION } from '@/lib/version';

// What's in the simulator, for the download page. lib/game.json says which
// itch.io build each thing is in, and sync_version.ps1 moves APP_VERSION when a
// build goes out, so "next download" becomes "this download" by itself. A test
// in godot/tests/test_web_app.gd keeps the list and the game the same.
const BUILD = Number(APP_VERSION.split('.').pop());

type Entry = { title: string; summary: string; tier?: number };

function List({ entries }: { entries: Entry[] }) {
  return (
    <ul style={styles.list}>
      {entries.map((entry) => (
        <li key={entry.title} style={styles.item}>
          <strong style={styles.name}>{entry.title}</strong>
          {entry.tier !== undefined && <span style={styles.tier}> Tier {entry.tier}&apos;s goal</span>}
          <br />
          {entry.summary}
        </li>
      ))}
    </ul>
  );
}

export function GameContents() {
  const isOut = (entry: { build: number }) => entry.build <= BUILD;
  const coming: Entry[] = [...game.features, ...game.levels].filter((entry) => !isOut(entry));

  return (
    <section style={styles.section}>
      <h2 style={styles.heading}>What you can play</h2>
      <p style={styles.text}>
        A world war, like the end of days, left every government in disarray. The Code was written
        before it, and afterwards the world was asked to adopt it. Whoever did is the Commonwealth,
        and whoever didn&apos;t went their own way.
      </p>
      <List entries={game.features.filter(isOut)} />

      {FACTIONS.map((faction) => (
        <div key={faction.value}>
          <h3 style={{ ...styles.faction, color: faction.color }}>{faction.name}</h3>
          <p style={styles.text}>{faction.tagline}</p>
          <List
            entries={game.levels.filter((level) => level.faction === faction.value && isOut(level))}
          />
        </div>
      ))}

      {coming.length > 0 && (
        <>
          <h2 style={styles.heading}>Coming in the next download</h2>
          <p style={styles.text}>Built already, and not in build {BUILD} yet.</p>
          <List entries={coming} />
        </>
      )}
    </section>
  );
}

const styles: Record<string, React.CSSProperties> = {
  section: { textAlign: 'left' },
  heading: { margin: '28px 0 12px', fontSize: '1.15rem' },
  faction: { margin: '20px 0 6px', fontSize: '1rem' },
  text: { fontSize: '0.9rem', lineHeight: 1.6, color: '#9aa2b0', margin: '0 0 10px' },
  list: { listStyle: 'none', padding: 0, margin: 0 },
  item: { fontSize: '0.85rem', lineHeight: 1.5, color: '#9aa2b0', margin: '0 0 10px' },
  name: { color: '#e7e6e1' },
  tier: { color: '#e0ac3f', fontSize: '0.75rem' },
};
