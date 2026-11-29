import { useEffect, useState } from "react";

// Where the dashboard reads its data. Set in frontend/.env (see .env.example).
export const API_URL = (import.meta.env.VITE_API_URL || "").replace(/\/$/, "");
export const REFRESH_MS = Number(import.meta.env.VITE_REFRESH_MS) || 5000;

export default function useMetrics(intervalMs = REFRESH_MS) {
  const [data, setData] = useState(null);
  const [error, setError] = useState(null);

  useEffect(() => {
    if (!API_URL) return undefined;
    let alive = true;

    const load = async () => {
      try {
        const res = await fetch(`${API_URL}/metrics`);
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        const json = await res.json();
        if (alive) { setData(json); setError(null); }
      } catch (e) {
        if (alive) setError(e.message);
      }
    };

    load();
    const id = setInterval(load, intervalMs);
    return () => { alive = false; clearInterval(id); };
  }, [intervalMs]);

  return { data, error };
}
