"use client";

import { createContext, useContext, useEffect, useState, type ReactNode } from "react";

import { api, type PublicConfig } from "./api/client";
import { computeClockOffset } from "./clock";

export type RuntimeConfig = PublicConfig & { clockOffsetMs: number };

type State =
  { status: "loading" } | { status: "ready"; config: RuntimeConfig } | { status: "error" };

const RuntimeConfigContext = createContext<State>({ status: "loading" });

/** Loads /api/public-config once: a static export can't read Cloud Run env vars. */
export function RuntimeConfigProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<State>({ status: "loading" });

  useEffect(() => {
    let cancelled = false;
    const sentAt = Date.now();
    api
      .GET("/api/public-config")
      .then(({ data }) => {
        if (cancelled) return;
        if (!data) return setState({ status: "error" });
        const clockOffsetMs = computeClockOffset(data.serverTime, sentAt, Date.now());
        setState({ status: "ready", config: { ...data, clockOffsetMs } });
      })
      .catch(() => {
        if (!cancelled) setState({ status: "error" });
      });
    return () => {
      cancelled = true;
    };
  }, []);

  return <RuntimeConfigContext.Provider value={state}>{children}</RuntimeConfigContext.Provider>;
}

export function useRuntimeConfig(): State {
  return useContext(RuntimeConfigContext);
}
