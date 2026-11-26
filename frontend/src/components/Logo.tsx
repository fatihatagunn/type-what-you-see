/**
 * Original logo: an eye whose iris is a blinking text cursor in four segments.
 * Colours come from the player tokens, so the logo follows the theme.
 */
export function Logo({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 120 120" className={className} role="img" aria-hidden="true">
      <path
        d="M8 60 C 30 24, 90 24, 112 60 C 90 96, 30 96, 8 60 Z"
        fill="none"
        stroke="currentColor"
        strokeWidth="6"
        strokeLinejoin="round"
        className="text-on-surface"
      />
      <g className="cursor-blink">
        <rect x="53" y="36" width="14" height="12" rx="2" className="fill-player-1" />
        <rect x="53" y="48" width="14" height="12" rx="2" className="fill-player-2" />
        <rect x="53" y="60" width="14" height="12" rx="2" className="fill-player-3" />
        <rect x="53" y="72" width="14" height="12" rx="2" className="fill-player-4" />
      </g>
    </svg>
  );
}
