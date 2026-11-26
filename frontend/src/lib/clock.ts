/**
 * Offset between the server clock and this browser, in ms (spec §7.4, §7.10).
 * Countdowns use `Date.now() + offset` so every player sees the same deadline.
 * Assumes the response was produced halfway through the round trip.
 */
export function computeClockOffset(serverTimeIso: string, sentAt: number, receivedAt: number) {
  const server = Date.parse(serverTimeIso);
  if (Number.isNaN(server)) return 0;
  const midpoint = sentAt + (receivedAt - sentAt) / 2;
  return Math.round(server - midpoint);
}
